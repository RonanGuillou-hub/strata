// US-84 : générer les cartes en différé, par le service par lot du fournisseur, facturé à moitié prix. La demande est
// celle de la génération directe (consigne, message, schéma, modèle), sans flux : le lot ne rend sa réponse qu'une
// fois fini, en général en moins d'une heure, au plus en 24 h. Essai réel : spikes/us84_lot/essai_lot.py.
//
// Un lot n'a pas le repli du service sur un autre modèle (US-39) : refusé, il échoue, et l'auteur relance
// « Maintenant ».
//
// US-87 : un lot porte toutes les demandes d'une génération (un paquet de mots, un sujet de grammaire chacun), chacune
// sous son identifiant ; les deux services les acceptent et rendent un résultat par demande.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../configuration.dart' show effortClaude;
import 'cle_acces.dart';
import 'service_ia.dart';

/// Où en est un lot.
sealed class EtatLot {
  const EtatLot();
}

/// Encore dans la file du fournisseur, ou en cours de traitement.
class LotEnCours extends EtatLot {
  const LotEnCours();
}

/// Fini : la réponse de chaque demande, par identifiant, comme celle d'une génération directe ; [echecs] : celles qui
/// n'en ont pas, avec le détail pour le journal (US-87 CA-4).
class LotRecu extends EtatLot {
  const LotRecu(this.reponses, {this.echecs = const {}});
  final Map<String, ReponseIa> reponses;
  final Map<String, String> echecs;
}

/// Une demande d'un lot, sous son identifiant [id] (lettres, chiffres, « - » et « _ », 64 au plus).
class DemandeLot {
  const DemandeLot({
    required this.id,
    required this.consigne,
    required this.message,
    required this.schema,
    this.effort,
  });
  final String id;
  final String consigne;
  final String message;
  final Map<String, Object> schema;

  /// L'effort de Claude, s'il diffère du réglage commun (un sujet de grammaire, US-66).
  final String? effort;
}

/// Fini sans réponse utilisable : échoué, expiré ou annulé chez le fournisseur ; [detail] va au journal.
class LotEchoue extends EtatLot {
  const LotEchoue(this.detail);
  final String detail;
}

/// Le service par lot, remplacé par une doublure dans les tests.
abstract interface class ServiceLot {
  /// Envoie les [demandes] en un lot ; rend l'identifiant du lot.
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String modele,
    required List<DemandeLot> demandes,
  });

  Future<EtatLot> etat({required String cle, required Fournisseur fournisseur, required String lotId});

  /// Demande l'arrêt du lot (US-84 CA-4).
  Future<void> annuler({required String cle, required Fournisseur fournisseur, required String lotId});
}

class ServiceLotHttp implements ServiceLot {
  ServiceLotHttp({http.Client Function()? client}) : _client = client ?? http.Client.new;

  final http.Client Function() _client;

  static const _claude = 'https://api.anthropic.com/v1/messages/batches';
  static const _mistral = 'https://api.mistral.ai/v1/batch/jobs';

  @override
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String modele,
    required List<DemandeLot> demandes,
  }) async {
    final corps = switch (fournisseur) {
      // Les réglages de la génération directe (service_ia.dart), sans flux ni repli.
      Fournisseur.claude => {
        'requests': [
          for (final d in demandes)
            {
              'custom_id': d.id,
              'params': {
                'model': modele,
                'max_tokens': 64000,
                'system': d.consigne,
                'messages': [
                  {'role': 'user', 'content': d.message},
                ],
                'thinking': {'type': 'adaptive'},
                'output_config': {
                  'effort': d.effort ?? effortClaude,
                  'format': {'type': 'json_schema', 'schema': d.schema},
                },
              },
            },
        ],
      },
      Fournisseur.mistral => {
        'endpoint': '/v1/chat/completions',
        'model': modele,
        'requests': [
          for (final d in demandes)
            {
              'custom_id': d.id,
              'body': {
                'max_tokens': 32000,
                'messages': [
                  {'role': 'system', 'content': d.consigne},
                  {'role': 'user', 'content': d.message},
                ],
                'response_format': {
                  'type': 'json_schema',
                  'json_schema': {'name': 'cartes', 'schema': d.schema, 'strict': true},
                },
              },
            },
        ],
      },
    };
    final url = fournisseur == Fournisseur.claude ? _claude : _mistral;
    final lot = jsonDecode(await _appeler(cle, fournisseur, 'POST', url, corps)) as Map<String, Object?>;
    return lot['id']! as String;
  }

  @override
  Future<EtatLot> etat({required String cle, required Fournisseur fournisseur, required String lotId}) async {
    try {
      return await (fournisseur == Fournisseur.claude ? _etatClaude(cle, lotId) : _etatMistral(cle, lotId));
    } on _Introuvable {
      // Effacé chez le fournisseur, ou envoyé avec une autre clé : il ne viendra plus.
      return LotEchoue('${fournisseur.code} : lot $lotId introuvable');
    }
  }

  Future<EtatLot> _etatClaude(String cle, String lotId) async {
    final lot = jsonDecode(await _appeler(cle, Fournisseur.claude, 'GET', '$_claude/$lotId')) as Map<String, Object?>;
    if (lot['processing_status'] != 'ended') return const LotEnCours();
    final reponses = <String, ReponseIa>{}, echecs = <String, String>{};
    for (final ligne in _lignes(await _appeler(cle, Fournisseur.claude, 'GET', lot['results_url']! as String))) {
      final id = ligne['custom_id']! as String;
      final resultat = ligne['result']! as Map<String, Object?>;
      if (resultat['type'] != 'succeeded') {
        echecs[id] = 'Claude : ${jsonEncode(resultat)}';
        continue;
      }
      final m = resultat['message']! as Map<String, Object?>;
      final usage = m['usage'] as Map<String, Object?>?;
      reponses[id] = ReponseIa(
        texte: [
          for (final b in m['content']! as List)
            if ((b as Map)['type'] == 'text') b['text'] as String,
        ].join(),
        modele: m['model']! as String,
        jetonsEntree: usage?['input_tokens'] as int?,
        jetonsSortie: usage?['output_tokens'] as int?,
      );
    }
    return LotRecu(reponses, echecs: echecs);
  }

  Future<EtatLot> _etatMistral(String cle, String lotId) async {
    final lot = jsonDecode(await _appeler(cle, Fournisseur.mistral, 'GET', '$_mistral/$lotId')) as Map<String, Object?>;
    final statut = lot['status'];
    if (statut == 'QUEUED' || statut == 'RUNNING' || statut == 'CANCELLATION_REQUESTED') return const LotEnCours();
    // Fini, même en partie échoué : le fichier des résultats porte ceux des demandes qui ont abouti (US-87 CA-4).
    final fichier = lot['output_file'] as String?;
    if (fichier == null) return LotEchoue('Mistral : $statut, ${jsonEncode(lot['errors'])}');
    final reponses = <String, ReponseIa>{}, echecs = <String, String>{};
    for (final ligne in _lignes(
      await _appeler(cle, Fournisseur.mistral, 'GET', 'https://api.mistral.ai/v1/files/$fichier/content'),
    )) {
      final id = ligne['custom_id']! as String;
      final reponse = ligne['response'] as Map<String, Object?>?;
      if (reponse == null || reponse['status_code'] != 200) {
        echecs[id] = 'Mistral : ${jsonEncode(ligne)}';
        continue;
      }
      final corps = reponse['body']! as Map<String, Object?>;
      final contenu = (((corps['choices']! as List).first as Map)['message']! as Map)['content'];
      final usage = corps['usage'] as Map<String, Object?>?;
      reponses[id] = ReponseIa(
        // Large réfléchit : son contenu est une liste de blocs, la réflexion puis le texte.
        texte: contenu is String
            ? contenu
            : [
                for (final b in contenu! as List)
                  if ((b as Map)['type'] == 'text') b['text'] as String,
              ].join(),
        modele: corps['model']! as String,
        jetonsEntree: usage?['prompt_tokens'] as int?,
        jetonsSortie: usage?['completion_tokens'] as int?,
      );
    }
    return LotRecu(reponses, echecs: echecs);
  }

  @override
  Future<void> annuler({required String cle, required Fournisseur fournisseur, required String lotId}) =>
      _appeler(cle, fournisseur, 'POST', '${fournisseur == Fournisseur.claude ? _claude : _mistral}/$lotId/cancel');

  /// Les résultats viennent en lignes JSON, une par demande.
  List<Map<String, Object?>> _lignes(String texte) => [
    for (final l in const LineSplitter().convert(texte))
      if (l.trim().isNotEmpty) jsonDecode(l) as Map<String, Object?>,
  ];

  Future<String> _appeler(String cle, Fournisseur fournisseur, String methode, String url, [Object? corps]) async {
    final client = _client();
    try {
      final demande = http.Request(methode, Uri.parse(url))
        ..headers.addAll({
          if (fournisseur == Fournisseur.claude) ...{'x-api-key': cle, 'anthropic-version': '2023-06-01'},
          if (fournisseur == Fournisseur.mistral) 'authorization': 'Bearer $cle',
          'content-type': 'application/json',
        });
      if (corps != null) demande.body = jsonEncode(corps);
      final http.Response reponse;
      try {
        reponse = await http.Response.fromStream(await client.send(demande)).timeout(const Duration(seconds: 60));
      } on http.ClientException {
        throw const SansConnexion();
      } on TimeoutException {
        throw const ServiceIndisponible();
      }
      final statut = reponse.statusCode;
      if (statut == 401 || statut == 403) throw const CleRefuseeParLeService();
      final envoi = methode == 'POST' && corps != null;
      if (statut == 404 && !envoi) throw const _Introuvable();
      if (statut == 404 || (statut == 400 && reponse.body.contains('model'))) throw ModeleRefuse(fournisseur);
      if (statut != 200) throw const ServiceIndisponible();
      return utf8.decode(reponse.bodyBytes);
    } finally {
      client.close();
    }
  }
}

/// Le lot demandé n'existe pas chez le fournisseur.
class _Introuvable implements Exception {
  const _Introuvable();
}
