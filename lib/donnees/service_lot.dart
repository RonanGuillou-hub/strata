// US-84 : générer les cartes en différé, par le service par lot du fournisseur, facturé à moitié prix. La demande est
// celle de la génération directe (consigne, message, schéma, modèle), sans flux : le lot ne rend sa réponse qu'une
// fois fini, en général en moins d'une heure, au plus en 24 h. Essai réel : spikes/us84_lot/essai_lot.py.
//
// Un lot n'a pas le repli du service sur un autre modèle (US-39) : refusé, il échoue, et l'auteur relance
// « Maintenant ».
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

/// Fini : la réponse, comme celle d'une génération directe.
class LotRecu extends EtatLot {
  const LotRecu(this.reponse);
  final ReponseIa reponse;
}

/// Fini sans réponse utilisable : échoué, expiré ou annulé chez le fournisseur ; [detail] va au journal.
class LotEchoue extends EtatLot {
  const LotEchoue(this.detail);
  final String detail;
}

/// Le service par lot, remplacé par une doublure dans les tests.
abstract interface class ServiceLot {
  /// Envoie la demande en lot ; rend l'identifiant du lot.
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,
    required Map<String, Object> schema,
    required String modele,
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

  /// Une seule demande par lot : un module.
  static const _id = 'module';

  @override
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,
    required Map<String, Object> schema,
    required String modele,
  }) async {
    final corps = switch (fournisseur) {
      // Les réglages de la génération directe (service_ia.dart), sans flux ni repli.
      Fournisseur.claude => {
        'requests': [
          {
            'custom_id': _id,
            'params': {
              'model': modele,
              'max_tokens': 64000,
              'system': consigne,
              'messages': [
                {'role': 'user', 'content': message},
              ],
              'thinking': {'type': 'adaptive'},
              'output_config': {
                'effort': effortClaude,
                'format': {'type': 'json_schema', 'schema': schema},
              },
            },
          },
        ],
      },
      Fournisseur.mistral => {
        'endpoint': '/v1/chat/completions',
        'model': modele,
        'requests': [
          {
            'custom_id': _id,
            'body': {
              'max_tokens': 32000,
              'messages': [
                {'role': 'system', 'content': consigne},
                {'role': 'user', 'content': message},
              ],
              'response_format': {
                'type': 'json_schema',
                'json_schema': {'name': 'cartes', 'schema': schema, 'strict': true},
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
    final ligne = _premiereLigne(await _appeler(cle, Fournisseur.claude, 'GET', lot['results_url']! as String));
    final resultat = ligne['result']! as Map<String, Object?>;
    if (resultat['type'] != 'succeeded') return LotEchoue('Claude : ${jsonEncode(resultat)}');
    final m = resultat['message']! as Map<String, Object?>;
    final usage = m['usage'] as Map<String, Object?>?;
    return LotRecu(
      ReponseIa(
        texte: [
          for (final b in m['content']! as List)
            if ((b as Map)['type'] == 'text') b['text'] as String,
        ].join(),
        modele: m['model']! as String,
        jetonsEntree: usage?['input_tokens'] as int?,
        jetonsSortie: usage?['output_tokens'] as int?,
      ),
    );
  }

  Future<EtatLot> _etatMistral(String cle, String lotId) async {
    final lot = jsonDecode(await _appeler(cle, Fournisseur.mistral, 'GET', '$_mistral/$lotId')) as Map<String, Object?>;
    final statut = lot['status'];
    if (statut == 'QUEUED' || statut == 'RUNNING' || statut == 'CANCELLATION_REQUESTED') return const LotEnCours();
    final fichier = lot['output_file'] as String?;
    if (statut != 'SUCCESS' || fichier == null) return LotEchoue('Mistral : $statut, ${jsonEncode(lot['errors'])}');
    final ligne = _premiereLigne(
      await _appeler(cle, Fournisseur.mistral, 'GET', 'https://api.mistral.ai/v1/files/$fichier/content'),
    );
    final reponse = ligne['response']! as Map<String, Object?>;
    if (reponse['status_code'] != 200) return LotEchoue('Mistral : ${jsonEncode(reponse)}');
    final corps = reponse['body']! as Map<String, Object?>;
    final contenu = (((corps['choices']! as List).first as Map)['message']! as Map)['content'];
    final usage = corps['usage'] as Map<String, Object?>?;
    return LotRecu(
      ReponseIa(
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
      ),
    );
  }

  @override
  Future<void> annuler({required String cle, required Fournisseur fournisseur, required String lotId}) =>
      _appeler(cle, fournisseur, 'POST', '${fournisseur == Fournisseur.claude ? _claude : _mistral}/$lotId/cancel');

  /// Les résultats viennent en lignes JSON ; le lot n'a qu'une demande.
  Map<String, Object?> _premiereLigne(String texte) =>
      jsonDecode(const LineSplitter().convert(texte).firstWhere((l) => l.trim().isNotEmpty)) as Map<String, Object?>;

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
