// US-84 : le service par lot d'Anthropic et de Mistral (envoi, état, réception, annulation), sans réseau : les
// réponses ont la forme de celles de l'essai réel du 14/12/2026.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/service_lot.dart';

const _schema = <String, Object>{'type': 'object'};

/// Un fichier de résultats, en UTF-8 comme chez les fournisseurs.
http.Response lignes(String texte) => http.Response.bytes(utf8.encode(texte), 200);

http.Response json(Object corps, [int statut = 200]) =>
    http.Response(jsonEncode(corps), statut, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('US-84 CA-2 : Claude reçoit la demande en lot, avec les réglages de la génération et sans flux', () async {
    late http.Request recue;
    final service = ServiceLotHttp(
      client: () => MockClient((r) async {
        recue = r;
        return json({'id': 'msgbatch_1', 'processing_status': 'in_progress'});
      }),
    );
    final id = await service.envoyer(
      cle: 'sk-ant-x',
      fournisseur: Fournisseur.claude,
      consigne: 'Consigne',
      message: 'Module',
      schema: _schema,
      modele: 'claude-sonnet-5-5',
    );
    expect(id, 'msgbatch_1');
    expect(recue.url.toString(), 'https://api.anthropic.com/v1/messages/batches');
    expect(recue.headers['x-api-key'], 'sk-ant-x');
    final demande = (jsonDecode(recue.body) as Map)['requests'] as List;
    final params = (demande.single as Map)['params'] as Map;
    expect(params['model'], 'claude-sonnet-5-5');
    expect(params['system'], 'Consigne');
    expect(params['messages'], [
      {'role': 'user', 'content': 'Module'},
    ]);
    expect(params['stream'], isNull);
    expect(params['fallbacks'], isNull);
    expect((params['output_config'] as Map)['format'], {'type': 'json_schema', 'schema': _schema});
  });

  test('US-84 CA-2 : Mistral reçoit la demande en lot, dans le corps même de l’appel', () async {
    late http.Request recue;
    final service = ServiceLotHttp(
      client: () => MockClient((r) async {
        recue = r;
        return json({'id': 'lot-7', 'status': 'QUEUED'});
      }),
    );
    final id = await service.envoyer(
      cle: 'mistral-x',
      fournisseur: Fournisseur.mistral,
      consigne: 'Consigne',
      message: 'Module',
      schema: _schema,
      modele: 'mistral-large-latest',
    );
    expect(id, 'lot-7');
    expect(recue.url.toString(), 'https://api.mistral.ai/v1/batch/jobs');
    expect(recue.headers['authorization'], 'Bearer mistral-x');
    final corps = jsonDecode(recue.body) as Map;
    expect(corps['endpoint'], '/v1/chat/completions');
    expect(corps['model'], 'mistral-large-latest');
    final body = ((corps['requests'] as List).single as Map)['body'] as Map;
    expect(body['messages'], [
      {'role': 'system', 'content': 'Consigne'},
      {'role': 'user', 'content': 'Module'},
    ]);
    expect((body['response_format'] as Map)['type'], 'json_schema');
    expect(body['stream'], isNull);
  });

  test('US-84 CA-2 : un lot Claude en cours, puis fini : le texte, le modèle et les jetons sont rendus', () async {
    var fini = false;
    final service = ServiceLotHttp(
      client: () => MockClient((r) async {
        if (r.url.path.endsWith('/results')) {
          return lignes(
            '${jsonEncode({
              'custom_id': 'module',
              'result': {
                'type': 'succeeded',
                'message': {
                  'model': 'claude-sonnet-5-5',
                  'content': [
                    {'type': 'thinking', 'thinking': '…'},
                    {'type': 'text', 'text': '{"cartes":[]}'},
                  ],
                  'usage': {'input_tokens': 6901, 'output_tokens': 10894},
                },
              },
            })}\n',
          );
        }
        return json({
          'id': 'msgbatch_1',
          'processing_status': fini ? 'ended' : 'in_progress',
          'results_url': fini ? 'https://api.anthropic.com/v1/messages/batches/msgbatch_1/results' : null,
        });
      }),
    );
    Future<EtatLot> etat() => service.etat(cle: 'k', fournisseur: Fournisseur.claude, lotId: 'msgbatch_1');
    expect(await etat(), isA<LotEnCours>());
    fini = true;
    final recu = await etat() as LotRecu;
    expect(recu.reponse.texte, '{"cartes":[]}');
    expect(recu.reponse.modele, 'claude-sonnet-5-5');
    expect(recu.reponse.jetonsEntree, 6901);
    expect(recu.reponse.jetonsSortie, 10894);
  });

  test('US-84 CA-2 : un lot Mistral fini est lu dans son fichier de résultats, sans la réflexion', () async {
    final service = ServiceLotHttp(
      client: () => MockClient((r) async {
        if (r.url.path == '/v1/files/f-1/content') {
          return lignes(
            jsonEncode({
              'custom_id': 'module',
              'response': {
                'status_code': 200,
                'body': {
                  'model': 'mistral-large-latest',
                  'choices': [
                    {
                      'message': {
                        'content': [
                          {
                            'type': 'thinking',
                            'thinking': [
                              {'type': 'text', 'text': 'je réfléchis'},
                            ],
                          },
                          {'type': 'text', 'text': '{"cartes":[]}'},
                        ],
                      },
                      'finish_reason': 'stop',
                    },
                  ],
                  'usage': {'prompt_tokens': 4488, 'completion_tokens': 13363},
                },
              },
            }),
          );
        }
        return json({'id': 'lot-7', 'status': 'SUCCESS', 'output_file': 'f-1'});
      }),
    );
    final recu = await service.etat(cle: 'k', fournisseur: Fournisseur.mistral, lotId: 'lot-7') as LotRecu;
    expect(recu.reponse.texte, '{"cartes":[]}');
    expect(recu.reponse.modele, 'mistral-large-latest');
    expect(recu.reponse.jetonsEntree, 4488);
    expect(recu.reponse.jetonsSortie, 13363);
  });

  test('US-84 CA-2 : un lot expiré ou échoué est rendu comme tel, chez les deux fournisseurs', () async {
    final claude = ServiceLotHttp(
      client: () => MockClient((r) async {
        if (r.url.path.endsWith('/results')) {
          return lignes(
            jsonEncode({
              'custom_id': 'module',
              'result': {'type': 'expired'},
            }),
          );
        }
        return json({
          'processing_status': 'ended',
          'results_url': 'https://api.anthropic.com/v1/messages/batches/b/results',
        });
      }),
    );
    expect(await claude.etat(cle: 'k', fournisseur: Fournisseur.claude, lotId: 'b'), isA<LotEchoue>());
    for (final statut in ['FAILED', 'TIMEOUT_EXCEEDED', 'CANCELLED']) {
      final mistral = ServiceLotHttp(client: () => MockClient((_) async => json({'status': statut})));
      expect(
        await mistral.etat(cle: 'k', fournisseur: Fournisseur.mistral, lotId: 'l'),
        isA<LotEchoue>(),
        reason: statut,
      );
    }
  });

  test('US-84 CA-2 : une clé refusée ou un service injoignable lèvent les erreurs de la génération', () async {
    final refusee = ServiceLotHttp(client: () => MockClient((_) async => json({'error': 'x'}, 401)));
    expect(
      () => refusee.etat(cle: 'k', fournisseur: Fournisseur.claude, lotId: 'b'),
      throwsA(isA<CleRefuseeParLeService>()),
    );
    final coupe = ServiceLotHttp(client: () => MockClient((_) async => throw http.ClientException('réseau')));
    expect(() => coupe.etat(cle: 'k', fournisseur: Fournisseur.mistral, lotId: 'l'), throwsA(isA<SansConnexion>()));
    final occupe = ServiceLotHttp(client: () => MockClient((_) async => json({'error': 'x'}, 529)));
    expect(
      () => occupe.etat(cle: 'k', fournisseur: Fournisseur.claude, lotId: 'b'),
      throwsA(isA<ServiceIndisponible>()),
    );
  });

  test('US-84 CA-4 : « Annuler » demande l’arrêt du lot au fournisseur', () async {
    final urls = <String>[];
    final service = ServiceLotHttp(
      client: () => MockClient((r) async {
        urls.add('${r.method} ${r.url}');
        return json({});
      }),
    );
    await service.annuler(cle: 'k', fournisseur: Fournisseur.claude, lotId: 'msgbatch_1');
    await service.annuler(cle: 'k', fournisseur: Fournisseur.mistral, lotId: 'lot-7');
    expect(urls, [
      'POST https://api.anthropic.com/v1/messages/batches/msgbatch_1/cancel',
      'POST https://api.mistral.ai/v1/batch/jobs/lot-7/cancel',
    ]);
  });
}
