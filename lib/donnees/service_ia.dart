// Appel au service d'IA pour générer les cartes (US-05, DT-07) : un seul point d'accès, Claude ou Mistral selon
// le fournisseur de la clé enregistrée (US-21). Réponse reçue au fil de l'eau (une génération dure une à deux
// minutes) ; le texte reçu jusque-là est transmis pour suivre l'avancement.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../configuration.dart';
import 'cle_acces.dart';
import 'modeles_ia.dart';

/// Ce qu'a rendu le service : le texte (JSON des cartes) et le modèle qui a vraiment répondu.
class ReponseIa {
  const ReponseIa({required this.texte, required this.modele, this.jetonsEntree, this.jetonsSortie});

  final String texte;
  final String modele;

  /// Jetons envoyés et écrits (réflexion comprise), tels que le service les compte ; vides s'il ne les dit pas
  /// (T-17 CA-7, pour mesurer le coût d'une génération).
  final int? jetonsEntree;
  final int? jetonsSortie;
}

/// Une génération ne peut pas aboutir à cause du service : le message est montré à l'auteur (US-05 CA-6).
sealed class ErreurServiceIa implements Exception {
  const ErreurServiceIa();
  String get message;

  @override
  String toString() => message;
}

class SansConnexion extends ErreurServiceIa {
  const SansConnexion();
  @override
  String get message => 'Pas de connexion à internet. Vérifiez la connexion, puis relancez la génération.';
}

class CleRefuseeParLeService extends ErreurServiceIa {
  const CleRefuseeParLeService();
  @override
  String get message => 'Le service d’IA refuse la clé d’accès. Remplacez-la dans les Paramètres.';
}

class ServiceIndisponible extends ErreurServiceIa {
  const ServiceIndisponible();
  @override
  String get message => 'Le service d’IA est indisponible pour le moment. Relancez la génération plus tard.';
}

class ReponseCoupee extends ErreurServiceIa {
  const ReponseCoupee();
  @override
  String get message => 'La réponse du service d’IA a été coupée avant la fin. Relancez la génération.';
}

/// Le service ne connaît pas (ou plus) le modèle choisi dans Paramètres (US-39 CA-6).
class ModeleRefuse extends ErreurServiceIa {
  const ModeleRefuse(this.fournisseur);
  final Fournisseur fournisseur;
  @override
  String get message => '${fournisseur.nomCourt} ne propose plus ce modèle : choisissez-en un autre dans Paramètres.';
}

class RefusDuService extends ErreurServiceIa {
  const RefusDuService();
  @override
  String get message => 'Le service d’IA a refusé de traiter ce module. Vérifiez ses ressources, puis relancez.';
}

/// La génération a été arrêtée par l'auteur (« Arrêter », RG-53).
class GenerationArretee implements Exception {
  const GenerationArretee();
}

/// Permet d'arrêter un appel en cours.
class Annulation {
  final _ecouteurs = <void Function()>[];
  bool _annulee = false;

  bool get annulee => _annulee;

  void annuler() {
    if (_annulee) return;
    _annulee = true;
    for (final e in List.of(_ecouteurs)) {
      e();
    }
  }

  void ecouter(void Function() ecouteur) => _ecouteurs.add(ecouteur);
  void oublier(void Function() ecouteur) => _ecouteurs.remove(ecouteur);
}

/// Le service d'IA, vu par la génération ; remplacé par une doublure dans les tests d'écran.
abstract interface class ServiceIa {
  Future<ReponseIa> generer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,

    /// La forme JSON de la réponse ; null : du texte libre (la transcription d'une photo, US-82).
    required Map<String, Object>? schema,
    void Function(String recu)? progression,
    Annulation? annulation,

    /// Une photo en JPEG, envoyée avant le message (US-82) ; null : le message seul.
    Uint8List? image,

    /// Le modèle choisi dans Paramètres (US-39) ; null : celui fixé à la construction.
    String? modele,

    /// L'effort de Claude ou de Mistral Large et le plafond de jetons écrits, pour une demande courte (US-48) ; null : ceux d'une
    /// génération.
    String? effort,
    int? maxJetons,
  });
}

/// Le service d'IA par internet.
class ServiceIaHttp implements ServiceIa {
  ServiceIaHttp({http.Client Function()? client, Future<void> Function(Duration)? attendre})
    : _client = client ?? http.Client.new,
      _attendre = attendre ?? Future<void>.delayed;

  final http.Client Function() _client;
  final Future<void> Function(Duration) _attendre;

  /// Essais au plus quand le service est surchargé ou limite le débit (erreurs 429, 500 et plus).
  static const essais = 4;

  /// Sans rien recevoir pendant ce délai, l'appel est abandonné.
  static const silenceMax = Duration(minutes: 3);

  @override
  Future<ReponseIa> generer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,
    required Map<String, Object>? schema,
    void Function(String recu)? progression,
    Annulation? annulation,
    Uint8List? image,
    String? modele,
    String? effort,
    int? maxJetons,
  }) async {
    final choisi = modele ?? modeleParDefaut(fournisseur);
    final demande = switch (fournisseur) {
      Fournisseur.claude => _demandeClaude(
        cle,
        consigne,
        message,
        schema,
        choisi,
        image: image,
        effort: effort ?? effortClaude,
        maxJetons: maxJetons ?? 64000,
      ),
      Fournisseur.mistral => _demandeMistral(
        cle,
        consigne,
        message,
        schema,
        choisi,
        image: image,
        effort: effort,
        maxJetons: maxJetons ?? 32000,
      ),
    };
    // Le journal dit la durée, les relances et les jetons d'un appel, jamais son contenu.
    final chrono = Stopwatch()..start();
    String secondes(Duration d) => '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
    for (var essai = 1; ; essai++) {
      if (annulation?.annulee ?? false) throw const GenerationArretee();
      final client = _client();
      try {
        final http.StreamedResponse reponse;
        try {
          reponse = await client.send(demande()).timeout(silenceMax);
        } on SocketException {
          throw const SansConnexion();
        } on http.ClientException {
          throw const SansConnexion();
        } on TimeoutException {
          throw const ServiceIndisponible();
        }
        final statut = reponse.statusCode;
        if (statut == 401 || statut == 403) throw const CleRefuseeParLeService();
        if (statut == 429 || statut >= 500) {
          await reponse.stream.drain<void>();
          if (essai >= essais) throw const ServiceIndisponible();
          final delai = _delai(reponse.headers['retry-after'], essai);
          _journal('Service d’IA : $choisi occupé ($statut), essai ${essai + 1} dans ${delai.inSeconds} s');
          await _attendre(delai);
          continue;
        }
        if (statut != 200) {
          final corps = await reponse.stream.bytesToString();
          // Modèle inconnu ou retiré : 404, ou 400 qui le nomme (US-39 CA-6).
          if (statut == 404 || (statut == 400 && corps.contains('model'))) {
            _journal('US-39 service d’IA : modèle $choisi refusé ($statut) : $corps');
            throw ModeleRefuse(fournisseur);
          }
          // Demande mal formée : rien que l'auteur puisse corriger ; le détail va au journal.
          _journal('US-05 service d’IA : statut $statut : $corps');
          throw const ServiceIndisponible();
        }
        Duration? premier;
        final lue = await _lireFlux(reponse.stream, fournisseur, choisi, (recu) {
          premier ??= chrono.elapsed;
          progression?.call(recu);
        }, annulation);
        _journal(
          'Service d’IA : ${lue.modele}, ${secondes(chrono.elapsed)}, premier texte à '
          '${premier == null ? '?' : secondes(premier!)}, essai $essai, '
          '${lue.jetonsEntree ?? '?'} jetons lus, ${lue.jetonsSortie ?? '?'} écrits',
        );
        return lue;
      } finally {
        client.close();
      }
    }
  }

  http.Request Function() _demandeClaude(
    String cle,
    String consigne,
    String message,
    Map<String, Object>? schema,
    String modele, {
    required Uint8List? image,
    required String effort,
    required int maxJetons,
  }) =>
      () => http.Request('POST', Uri.parse('https://api.anthropic.com/v1/messages'))
        ..headers.addAll({
          'x-api-key': cle,
          'anthropic-version': '2023-06-01',
          // Si le modèle refuse la demande, le service la relance lui-même sur un autre modèle (pas pour Haiku).
          if (avecRepliDuService(modele)) 'anthropic-beta': 'server-side-fallback-2026-07-01',
          'content-type': 'application/json',
        })
        ..body = jsonEncode({
          'model': modele,
          'max_tokens': maxJetons,
          'stream': true,
          'system': consigne,
          'messages': [
            {
              'role': 'user',
              'content': image == null
                  ? message
                  : [
                      {
                        'type': 'image',
                        'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': base64Encode(image)},
                      },
                      {'type': 'text', 'text': message},
                    ],
            },
          ],
          'thinking': {'type': 'adaptive'},
          // Effort élevé, comme dans le prototype T-09 (99 % de cartes acceptées) ; le défaut du modèle est moyen.
          'output_config': {
            'effort': effort,
            if (schema != null) 'format': {'type': 'json_schema', 'schema': schema},
          },
          if (avecRepliDuService(modele)) 'fallbacks': 'default',
        });

  http.Request Function() _demandeMistral(
    String cle,
    String consigne,
    String message,
    Map<String, Object>? schema,
    String modele, {
    required Uint8List? image,
    required String? effort,
    required int maxJetons,
  }) =>
      () => http.Request('POST', Uri.parse('https://api.mistral.ai/v1/chat/completions'))
        ..headers.addAll({'authorization': 'Bearer $cle', 'content-type': 'application/json'})
        ..body = jsonEncode({
          'model': modele,
          'max_tokens': maxJetons,
          // Large réfléchit toujours, au plus fort si on ne dit rien : lent et cher pour une demande courte. Les autres
          // modèles n'ont pas les mêmes valeurs : rien ne leur est envoyé.
          if (effort != null && modele.startsWith('mistral-large')) 'reasoning_effort': effort,
          'stream': true,
          'messages': [
            {'role': 'system', 'content': consigne},
            {
              'role': 'user',
              'content': image == null
                  ? message
                  : [
                      {'type': 'image_url', 'image_url': 'data:image/jpeg;base64,${base64Encode(image)}'},
                      {'type': 'text', 'text': message},
                    ],
            },
          ],
          if (schema != null)
            'response_format': {
              'type': 'json_schema',
              'json_schema': {'name': 'cartes', 'schema': schema, 'strict': true},
            },
        });

  /// Lit les événements envoyés au fil de l'eau (lignes « data: … » séparées par une ligne vide).
  Future<ReponseIa> _lireFlux(
    Stream<List<int>> octets,
    Fournisseur fournisseur,
    String demande,
    void Function(String)? progression,
    Annulation? annulation,
  ) {
    final fini = Completer<ReponseIa>();
    final texte = StringBuffer();
    var modele = demande;
    String? fin;
    int? entree, sortie;
    int? entier(Object? v) => v is num ? v.toInt() : null;

    void echouer(Object erreur) {
      if (!fini.isCompleted) fini.completeError(erreur);
    }

    void evenement(Map<String, dynamic> e) {
      if (fournisseur == Fournisseur.claude) {
        switch (e['type']) {
          case 'message_start':
            final message = e['message'] as Map;
            modele = message['model'] as String? ?? modele;
            // Jetons envoyés : ceux lus normalement, plus ceux écrits ou lus dans le cache.
            if (message['usage'] case final Map u) {
              entree = [
                u['input_tokens'],
                u['cache_creation_input_tokens'],
                u['cache_read_input_tokens'],
              ].map(entier).nonNulls.fold<int>(0, (a, b) => a + b);
            }
          case 'content_block_start':
            final bloc = e['content_block'] as Map;
            if (bloc['type'] == 'fallback') modele = (bloc['to'] as Map)['model'] as String? ?? modele;
          case 'content_block_delta':
            final delta = e['delta'] as Map;
            if (delta['type'] == 'text_delta') {
              texte.write(delta['text']);
              progression?.call(texte.toString());
            }
          case 'message_delta':
            fin = (e['delta'] as Map)['stop_reason'] as String? ?? fin;
            sortie = entier((e['usage'] as Map?)?['output_tokens']) ?? sortie;
          case 'error':
            _journal('US-05 service d’IA : erreur en cours de réponse : $e');
            echouer(const ServiceIndisponible());
        }
      } else {
        modele = e['model'] as String? ?? modele;
        if (e['usage'] case final Map u) {
          entree = entier(u['prompt_tokens']) ?? entree;
          sortie = entier(u['completion_tokens']) ?? sortie;
        }
        final choix = (e['choices'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
        if (choix.isEmpty) return;
        final contenu = (choix.first['delta'] as Map?)?['content'];
        // Mistral Large 4 envoie sa réflexion, puis le texte, en morceaux typés : on ne garde que le texte.
        final morceau = switch (contenu) {
          String s => s,
          List l => l.whereType<Map>().where((m) => m['type'] == 'text').map((m) => m['text'] ?? '').join(),
          _ => '',
        };
        if (morceau.isNotEmpty) {
          texte.write(morceau);
          progression?.call(texte.toString());
        }
        fin = choix.first['finish_reason'] as String? ?? fin;
      }
    }

    late StreamSubscription<String> abonnement;
    void arreter() {
      abonnement.cancel();
      echouer(const GenerationArretee());
    }

    annulation?.ecouter(arreter);
    abonnement = octets
        .timeout(silenceMax)
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (ligne) {
            if (!ligne.startsWith('data:')) return;
            final donnees = ligne.substring(5).trim();
            if (donnees.isEmpty || donnees == '[DONE]') return;
            try {
              evenement(jsonDecode(donnees) as Map<String, dynamic>);
            } on FormatException {
              _journal('US-05 service d’IA : ligne illisible : $donnees');
            }
          },
          onError: (Object e) {
            abonnement.cancel();
            echouer(e is TimeoutException ? const ServiceIndisponible() : const SansConnexion());
          },
          onDone: () {
            switch (fin) {
              case 'end_turn' || 'stop':
                if (!fini.isCompleted) {
                  fini.complete(
                    ReponseIa(texte: texte.toString(), modele: modele, jetonsEntree: entree, jetonsSortie: sortie),
                  );
                }
              case 'max_tokens' || 'length':
                echouer(const ReponseCoupee());
              case 'refusal':
                echouer(const RefusDuService());
              default:
                echouer(const ServiceIndisponible());
            }
          },
          cancelOnError: false,
        );
    return fini.future.whenComplete(() => annulation?.oublier(arreter));
  }

  /// Délai avant de relancer : celui que demande le service, sinon 2, 4, 8 secondes…
  static Duration _delai(String? retryAfter, int essai) {
    final secondes = int.tryParse(retryAfter ?? '');
    return Duration(seconds: secondes ?? (1 << essai));
  }

  static void _journal(String texte) {
    // ignore: avoid_print
    print(texte);
  }
}
