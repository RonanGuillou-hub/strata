// US-05 : appel au service d'IA (DT-07), Claude ou Mistral, éprouvé avec un faux serveur (aucun appel réel).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/configuration.dart';
import 'package:strata/donnees/service_ia.dart';

/// Un flux SSE comme celui de l'API Messages d'Anthropic, en morceaux.
List<String> fluxClaude(List<String> textes, {String stop = 'end_turn', String modele = 'claude-opus-5-5'}) => [
  'event: message_start\ndata: ${jsonEncode({
    'type': 'message_start',
    'message': {'model': modele, 'content': []},
  })}\n\n',
  'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}}\n\n',
  'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":""}}\n\n',
  'event: content_block_start\ndata: {"type":"content_block_start","index":1,"content_block":{"type":"text","text":""}}\n\n',
  for (final t in textes)
    'event: content_block_delta\ndata: ${jsonEncode({
      'type': 'content_block_delta',
      'index': 1,
      'delta': {'type': 'text_delta', 'text': t},
    })}\n\n',
  'event: content_block_stop\ndata: {"type":"content_block_stop","index":1}\n\n',
  'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"$stop"},"usage":{"output_tokens":12}}\n\n',
  'event: message_stop\ndata: {"type":"message_stop"}\n\n',
];

/// Un flux SSE comme celui de Mistral : des morceaux de réflexion puis de texte (Mistral Large 4), puis [DONE].
List<String> fluxMistral(List<String> textes, {String fin = 'stop'}) => [
  'data: ${jsonEncode({
    'model': 'mistral-large-latest',
    'choices': [
      {
        'delta': {
          'content': [
            {
              'type': 'thinking',
              'thinking': [
                {'type': 'text', 'text': 'Je réfléchis'},
              ],
            },
          ],
        },
      },
    ],
  })}\n\n',
  for (final t in textes)
    'data: ${jsonEncode({
      'model': 'mistral-large-latest',
      'choices': [
        {
          'delta': {'content': t},
          'finish_reason': null,
        },
      ],
    })}\n\n',
  'data: ${jsonEncode({
    'model': 'mistral-large-latest',
    'choices': [
      {
        'delta': {'content': ''},
        'finish_reason': fin,
      },
    ],
  })}\n\n',
  'data: [DONE]\n\n',
];

http.StreamedResponse reponseFlux(List<String> morceaux, {int statut = 200}) => http.StreamedResponse(
  Stream.fromIterable(morceaux.map(utf8.encode)),
  statut,
  headers: {'content-type': 'text/event-stream'},
);

http.StreamedResponse reponseErreur(int statut, {Map<String, String> entetes = const {}}) =>
    http.StreamedResponse(Stream.value(utf8.encode('{"type":"error"}')), statut, headers: entetes);

Future<ReponseIa> appeler(
  ServiceIaHttp service, {
  Fournisseur fournisseur = Fournisseur.claude,
  void Function(String)? progression,
  Annulation? annulation,
  String? modele,
  String? effort,
  int? maxJetons,
}) => service.generer(
  cle: fournisseur == Fournisseur.claude ? 'sk-ant-essai' : 'mstrl_essai',
  fournisseur: fournisseur,
  consigne: 'Consigne',
  message: 'Message',
  schema: const {'type': 'object'},
  progression: progression,
  annulation: annulation,
  modele: modele,
  effort: effort,
  maxJetons: maxJetons,
);

void main() {
  final attentes = <Duration>[];
  Future<void> sansAttendre(Duration d) async => attentes.add(d);
  setUp(attentes.clear);

  test(
    'US-05 CA-3 : Claude reçoit la consigne, le schéma, l’effort élevé et le repli ; seul le texte est gardé',
    () async {
      late http.BaseRequest demande;
      late Map<String, dynamic> corps;
      final service = ServiceIaHttp(
        client: () => MockClient.streaming((r, octets) async {
          demande = r;
          corps = jsonDecode(await utf8.decodeStream(octets)) as Map<String, dynamic>;
          return reponseFlux(fluxClaude(['{"cartes": [', '{"question": "Q ?"}', ']}']));
        }),
        attendre: sansAttendre,
      );
      final recus = <String>[];
      final r = await appeler(service, progression: recus.add);

      expect(demande.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(demande.headers['x-api-key'], 'sk-ant-essai');
      expect(demande.headers['anthropic-version'], '2023-06-01');
      expect(demande.headers['anthropic-beta'], 'server-side-fallback-2026-07-01');
      expect(corps['model'], modeleClaude, reason: '« Équilibré » par défaut (17/12/2026)');
      expect(corps['stream'], isTrue);
      expect(corps['system'], 'Consigne');
      expect(corps['messages'], [
        {'role': 'user', 'content': 'Message'},
      ]);
      expect(corps['thinking'], {'type': 'adaptive'});
      expect(corps['output_config'], {
        'effort': 'high',
        'format': {
          'type': 'json_schema',
          'schema': {'type': 'object'},
        },
      });
      expect(corps['fallbacks'], 'default');
      expect(corps['max_tokens'], greaterThanOrEqualTo(32000));

      expect(r.texte, '{"cartes": [{"question": "Q ?"}]}');
      expect(r.modele, 'claude-opus-5-5');
      expect(recus.last, r.texte, reason: 'la progression reçoit le texte reçu jusque-là');
    },
  );

  test('US-05 CA-3 : le modèle noté est celui qui a vraiment répondu, après un repli', () async {
    final morceaux = fluxClaude(['{"cartes": []}'])
      ..insert(
        1,
        'event: content_block_start\ndata: ${jsonEncode({
          'type': 'content_block_start',
          'index': 0,
          'content_block': {
            'type': 'fallback',
            'from': {'model': 'claude-opus-5-5'},
            'to': {'model': 'claude-opus-4-8'},
          },
        })}\n\n',
      );
    final service = ServiceIaHttp(client: () => MockClient.streaming((_, _) async => reponseFlux(morceaux)));
    expect((await appeler(service)).modele, 'claude-opus-4-8');
  });

  test(
    'US-05 CA-3 : Mistral reçoit le schéma en mode strict ; sa réflexion est ignorée, seul le texte est gardé',
    () async {
      late http.BaseRequest demande;
      late Map<String, dynamic> corps;
      final service = ServiceIaHttp(
        client: () => MockClient.streaming((r, octets) async {
          demande = r;
          corps = jsonDecode(await utf8.decodeStream(octets)) as Map<String, dynamic>;
          return reponseFlux(fluxMistral(['{"cartes": ', '[]}']));
        }),
      );
      final r = await appeler(service, fournisseur: Fournisseur.mistral);
      expect(demande.url.toString(), 'https://api.mistral.ai/v1/chat/completions');
      expect(demande.headers['authorization'], 'Bearer mstrl_essai');
      expect(corps['model'], modeleMistral);
      expect(corps['stream'], isTrue);
      expect(corps['messages'], [
        {'role': 'system', 'content': 'Consigne'},
        {'role': 'user', 'content': 'Message'},
      ]);
      expect(corps['response_format'], {
        'type': 'json_schema',
        'json_schema': {
          'name': 'cartes',
          'schema': {'type': 'object'},
          'strict': true,
        },
      });
      expect(r.texte, '{"cartes": []}');
      expect(r.modele, 'mistral-large-latest');
    },
  );

  test('US-05 CA-6 : après une limite de débit ou une surcharge, l’appel est relancé', () async {
    var appels = 0;
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((_, _) async {
        appels++;
        if (appels == 1) return reponseErreur(429, entetes: {'retry-after': '7'});
        if (appels == 2) return reponseErreur(529);
        return reponseFlux(fluxClaude(['{"cartes": []}']));
      }),
      attendre: sansAttendre,
    );
    expect((await appeler(service)).texte, '{"cartes": []}');
    expect(appels, 3);
    expect(attentes.first, const Duration(seconds: 7), reason: 'le délai demandé par le service est respecté');
  });

  test('US-05 CA-6 : un service toujours surchargé finit par un message clair', () async {
    var appels = 0;
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((_, _) async {
        appels++;
        return reponseErreur(503);
      }),
      attendre: sansAttendre,
    );
    await expectLater(appeler(service), throwsA(isA<ServiceIndisponible>()));
    expect(appels, ServiceIaHttp.essais);
  });

  test(
    'US-05 CA-6 : une clé refusée, une absence de connexion, une réponse coupée ou un refus ont chacun leur message',
    () async {
      Future<void> attendu(http.StreamedResponse Function() reponse, Matcher erreur) async {
        final service = ServiceIaHttp(
          client: () => MockClient.streaming((_, _) async => reponse()),
          attendre: sansAttendre,
        );
        await expectLater(appeler(service), throwsA(erreur));
      }

      await attendu(() => reponseErreur(401), isA<CleRefuseeParLeService>());
      await attendu(() => throw const SocketException('pas de réseau'), isA<SansConnexion>());
      await attendu(() => reponseFlux(fluxClaude(['{"cartes": ['], stop: 'max_tokens')), isA<ReponseCoupee>());
      await attendu(() => reponseFlux(fluxClaude([], stop: 'refusal')), isA<RefusDuService>());
      await attendu(
        () => reponseFlux([
          'event: error\ndata: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}\n\n',
        ]),
        isA<ServiceIndisponible>(),
      );
      for (final e in [
        const CleRefuseeParLeService(),
        const SansConnexion(),
        const ReponseCoupee(),
        const RefusDuService(),
        const ServiceIndisponible(),
      ]) {
        expect(e.message, isNotEmpty);
      }
      expect(const CleRefuseeParLeService().message, contains('Paramètres'), reason: 'renvoie vers les paramètres');
    },
  );

  test('US-05 CA-10 : « Arrêter » coupe l’appel en cours', () async {
    final annulation = Annulation();
    final flux = StreamController<List<int>>();
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((_, _) async => http.StreamedResponse(flux.stream, 200)),
    );
    final appel = appeler(service, annulation: annulation);
    flux.add(utf8.encode(fluxClaude(['{"cartes": [']).first));
    await Future<void>.delayed(Duration.zero);
    annulation.annuler();
    await expectLater(appel, throwsA(isA<GenerationArretee>()));
    await flux.close();
  });

  test('US-39 CA-3 : le modèle choisi part dans la demande ; Haiku, sans repli du service', () async {
    final corps = <Map<String, dynamic>>[];
    final betas = <String?>[];
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((r, octets) async {
        betas.add(r.headers['anthropic-beta']);
        corps.add(jsonDecode(await utf8.decodeStream(octets)) as Map<String, dynamic>);
        return reponseFlux(fluxClaude(['{"cartes": []}']));
      }),
      attendre: sansAttendre,
    );
    await appeler(service, modele: 'claude-sonnet-5-5');
    await appeler(service, modele: 'claude-haiku-5-5');
    expect(corps[0]['model'], 'claude-sonnet-5-5');
    expect(corps[0]['fallbacks'], 'default');
    expect(betas[0], 'server-side-fallback-2026-07-01');
    expect(corps[1]['model'], 'claude-haiku-5-5');
    expect(corps[1].containsKey('fallbacks'), isFalse);
    expect(betas[1], isNull);
  });

  test('US-56 CA-8 : l’effort d’une demande courte va à Mistral Large seulement', () async {
    late Map<String, dynamic> corps;
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((requete, octets) async {
        corps = jsonDecode(await octets.bytesToString()) as Map<String, dynamic>;
        return reponseFlux(fluxMistral(['{"cartes": []}']));
      }),
      attendre: sansAttendre,
    );
    await appeler(service, fournisseur: Fournisseur.mistral, modele: 'mistral-large-latest', effort: 'low');
    expect(corps['reasoning_effort'], 'low');
    await appeler(service, fournisseur: Fournisseur.mistral, modele: 'mistral-medium-latest', effort: 'low');
    expect(corps, isNot(contains('reasoning_effort')));
    await appeler(service, fournisseur: Fournisseur.mistral, modele: 'mistral-large-latest');
    expect(corps, isNot(contains('reasoning_effort')), reason: 'une génération garde l’effort du modèle');
  });

  test('US-39 CA-3 : Mistral reçoit le modèle choisi', () async {
    late Map<String, dynamic> corps;
    final service = ServiceIaHttp(
      client: () => MockClient.streaming((r, octets) async {
        corps = jsonDecode(await utf8.decodeStream(octets)) as Map<String, dynamic>;
        return reponseFlux(fluxMistral(['{"cartes": []}']));
      }),
      attendre: sansAttendre,
    );
    await appeler(service, fournisseur: Fournisseur.mistral, modele: 'mistral-small-latest');
    expect(corps['model'], 'mistral-small-latest');
  });

  test(
    'US-48 CA-2 : une demande courte fixe l’effort et le plafond de jetons ; sans eux, ceux d’une génération',
    () async {
      final corps = <Map<String, dynamic>>[];
      MockClient client(List<String> Function() flux) => MockClient.streaming((r, octets) async {
        corps.add(jsonDecode(await utf8.decodeStream(octets)) as Map<String, dynamic>);
        return reponseFlux(flux());
      });
      final claude = ServiceIaHttp(client: () => client(() => fluxClaude(['{}'])), attendre: sansAttendre);
      await appeler(claude, effort: 'low', maxJetons: 6000);
      await appeler(claude);
      expect((corps[0]['output_config'] as Map)['effort'], 'low');
      expect(corps[0]['max_tokens'], 6000);
      expect((corps[1]['output_config'] as Map)['effort'], 'high');
      expect(corps[1]['max_tokens'], 64000);
      final mistral = ServiceIaHttp(client: () => client(() => fluxMistral(['{}'])), attendre: sansAttendre);
      await appeler(mistral, fournisseur: Fournisseur.mistral, effort: 'low', maxJetons: 6000);
      expect(corps[2]['max_tokens'], 6000);
    },
  );

  test('US-39 CA-6 : un modèle que le service ne connaît pas arrête la génération avec un message clair', () async {
    for (final statut in [404, 400]) {
      final service = ServiceIaHttp(
        client: () => MockClient.streaming(
          (_, _) async => http.StreamedResponse(
            Stream.value(utf8.encode('{"type":"error","error":{"type":"not_found_error","message":"model: x"}}')),
            statut,
          ),
        ),
        attendre: sansAttendre,
      );
      await expectLater(
        appeler(service, modele: 'claude-retire'),
        throwsA(
          isA<ModeleRefuse>().having(
            (e) => e.message,
            'message',
            'Claude ne propose plus ce modèle : choisissez-en un autre dans Paramètres.',
          ),
        ),
        reason: 'statut $statut',
      );
    }
  });

  group('T-17 CA-7 : les jetons de la génération', () {
    test('T-17 CA-7 : Claude dit les jetons envoyés au début, et les jetons écrits à la fin', () async {
      final morceaux = fluxClaude(['{"cartes": []}']);
      morceaux[0] =
          'event: message_start\ndata: ${jsonEncode({
            'type': 'message_start',
            'message': {
              'model': 'claude-sonnet-5-5',
              'content': [],
              'usage': {'input_tokens': 2100, 'cache_read_input_tokens': 400, 'output_tokens': 1},
            },
          })}\n\n';
      final service = ServiceIaHttp(client: () => MockClient.streaming((_, _) async => reponseFlux(morceaux)));
      final r = await appeler(service);
      expect((r.jetonsEntree, r.jetonsSortie), (2500, 12));
    });

    test('T-17 CA-7 : Mistral les dit dans son dernier morceau ; sans compte, ils restent vides', () async {
      final morceaux = fluxMistral(['{"cartes": []}']);
      final dernier = morceaux.length - 2;
      final fin = jsonDecode(morceaux[dernier].substring(6)) as Map<String, dynamic>;
      fin['usage'] = {'prompt_tokens': 1800, 'completion_tokens': 950, 'total_tokens': 2750};
      morceaux[dernier] = 'data: ${jsonEncode(fin)}\n\n';
      var service = ServiceIaHttp(client: () => MockClient.streaming((_, _) async => reponseFlux(morceaux)));
      var r = await appeler(service, fournisseur: Fournisseur.mistral);
      expect((r.jetonsEntree, r.jetonsSortie), (1800, 950));
      service = ServiceIaHttp(
        client: () => MockClient.streaming((_, _) async => reponseFlux(fluxMistral(['{"cartes": []}']))),
      );
      r = await appeler(service, fournisseur: Fournisseur.mistral);
      expect((r.jetonsEntree, r.jetonsSortie), (null, null));
    });
  });
}
