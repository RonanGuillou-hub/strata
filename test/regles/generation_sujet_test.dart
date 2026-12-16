// US-56 : un sujet de grammaire, de son ajout au module jusqu'à la série du jour. Base en mémoire, faux service d'IA.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/regles/exercices_mot.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/regles/generation.dart' show GenerationEchouee;
import 'package:strata/regles/generation_sujet.dart';

import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/travail.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';

Map<String, Object> phrase(String p, String r, {List<String> autres = const []}) => {
  'phrase': p,
  'reponse': r,
  'autres_reponses': autres,
  'explication': 'Explication.',
};

String reponseDe(
  List<Map<String, Object>> phrases, {
  String precision = '',
  List<Map<String, Object>>? qcm,
  List<Map<String, Object>>? traductions,
}) => jsonEncode({'precision': precision, 'phrases': phrases, 'qcm': ?qcm, 'traductions': ?traductions});

Map<String, Object> qcm(List<String> propositions, String reponse) => {
  'question': 'Quelle phrase est correcte ?',
  'propositions': propositions,
  'reponse': reponse,
  'explication': 'Pourquoi.',
};

Map<String, Object> traduction(String phrase, String reponse) => {
  'phrase': phrase,
  'reponse': reponse,
  'explication': 'Quel mot.',
};

/// Un sujet qui oppose deux mots (US-66 CA-1) : cinq phrases, trois QCM, deux traductions.
String reponseOpposition() => reponseDe(
  [for (var i = 1; i <= 5; i++) phrase('It ___ (seem / look) that he is $i.', 'seems')],
  qcm: [
    qcm(['It looks that he is late.', 'It seems that he is late.', 'He seems late that.'], 'It seems that he is late.'),
    qcm([
      'She looks like a teacher.',
      'She seems like to be a teacher.',
      'She look like a teacher.',
    ], 'She looks like a teacher.'),
    qcm(['They seem to be happy.', 'They seem be happy.', 'They seems to be happy.'], 'They seem to be happy.'),
  ],
  traductions: [
    traduction('Il a l’air fatigué.', 'He looks tired.'),
    traduction('Il semble que tout le monde soit parti.', 'It seems that everyone has left.'),
  ],
);

final dixPhrases = [
  phrase('She ___ (live) here since 2019.', 'has lived', autres: ["'s lived"]),
  for (var i = 2; i <= 10; i++) phrase('They ___ (be) here for $i days.', 'have been'),
];

class TravailFactice implements Travail {
  final dits = <String>[];
  @override
  bool horsEcran = false;
  @override
  void commencer() => dits.add('commencer');
  @override
  void avancer(int faites, {int? total}) => dits.add('$faites/$total');
  @override
  void terminer() => dits.add('terminer');
}

void main() {
  sqfliteFfiInit();
  var maintenant = DateTime(2026, 12, 10, 12);
  late Database base;
  late ServiceIaFactice service;
  late Generateur generateur;
  late TravailFactice travail;
  late DepotMots mots;
  late DepotVerification verification;
  late DepotSeances seances;
  late int coursId, module;

  setUp(() async {
    maintenant = DateTime(2026, 12, 10, 12);
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle, travail: travail = TravailFactice());
    final depot = DepotCours(base);
    coursId = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    await depot.reglerNiveau(coursId, 'B1');
    module = (await DepotModules(base).creer(coursId: coursId, nom: 'Semaine 1')).id;
    mots = DepotMots(base);
    verification = DepotVerification(base);
    seances = DepotSeances(base, horloge: () => maintenant);
  });
  tearDown(() => base.close());

  Future<void> generer(String reponse) async {
    final fin = generateur.lancerMots(module);
    for (var i = 0; i < 100 && !service.enAttente; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    service.repondre(reponse);
    await fin;
  }

  Future<List<Map<String, Object?>>> cartes() =>
      base.rawQuery('SELECT c.*, t.code FROM carte c JOIN type_carte t USING (type_carte_id) ORDER BY carte_id');

  Future<void> toutAccepter() async {
    for (final c in await verification.cartes(module)) {
      await verification.accepter(c.id);
    }
    await verification.valider(module);
  }

  test('US-56 CA-1 : un sujet s’ajoute à côté des mots, en attente, avec dix cartes prévues', () async {
    await mots.ajouter(module, 'to wear');
    final s = await mots.ajouter(module, ' present perfect ', sujet: true);
    expect((s.mot, s.sujet, s.enAttente, s.prevues(4)), ('present perfect', true, true, 10));
    expect((await mots.lister(module)).map((m) => m.sujet), [true, false]);
    expect(() => mots.ajouter(module, 'Present perfect', sujet: true), throwsA(isA<MotDejaPresent>()));
    await mots.retirer(s.id);
    expect((await mots.lister(module)).single.mot, 'to wear');
  });

  test('US-56 CA-1 : un module presque plein refuse un sujet ; vide, il en a toujours la place', () async {
    await mots.ajouter(module, 'un', sujet: true);
    await mots.ajouter(module, 'deux', sujet: true);
    final plafond = await plafondDuModule(base, module);
    expect(await mots.aDeLaPlace(module, sujet: true), 30 <= plafond);
    await DepotCours(base)
        .enregistrerReglages(coursId, (await DepotCours(base).lire(coursId)).copie(plafondChoisi: () => 10));
    final vide = (await DepotModules(base).creer(coursId: coursId, nom: 'Semaine 2')).id;
    expect(await mots.aDeLaPlace(vide, sujet: true), isTrue);
    expect(await mots.aDeLaPlace(module, sujet: true), isFalse);
  });

  test('US-56 CA-2 : un seul appel, la consigne « sujet », dix phrases', () async {
    final s = await mots.ajouter(module, 'present perfect', sujet: true);
    await generer(reponseDe(dixPhrases));
    final appel = service.appels.single;
    expect(appel.consigne, consigneSujetV14);
    expect(service.efforts.single, 'medium', reason: 'US-66 : l’effort bas ne choisit pas sûrement le format');
    expect(appel.message, allOf(contains('Niveau : B1'), contains('<sujet>present perfect</sujet>')));
    final l = await cartes();
    expect([for (final c in l) c['code']], List.filled(10, 'phrase_a_completer'));
    expect({for (final c in l) c['ressource_id']}, {s.id});
    expect((generateur.suivre(module).value! as GenerationTerminee).annonce, '10 cartes générées');
    expect((await mots.lister(module)).single.enAttente, isFalse);
  });

  test('US-67 CA-3 : une génération est déclarée à Android, jusqu’à sa fin', () async {
    await mots.ajouter(module, 'present perfect', sujet: true);
    await generer(reponseDe(dixPhrases));
    expect(travail.dits, ['commencer', 'terminer']);
  });

  test('US-67 CA-5 : la notification suit les cartes rédigées, sur celles prévues', () async {
    await mots.ajouter(module, 'present perfect', sujet: true);
    await mots.ajouter(module, 'past simple', sujet: true);
    final fin = generateur.lancerMots(module);
    for (var tour = 0; tour < 2; tour++) {
      for (var i = 0; i < 100 && !service.enAttente; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      service.recevoir('{"phrases": [{"phrase": "a"');
      service.repondre(reponseDe(dixPhrases));
      await Future<void>.delayed(Duration.zero);
    }
    await fin;
    expect(travail.dits, ['commencer', '1/20', '11/20', 'terminer']);
  });

  test('US-67 CA-4 : coupée hors de l’écran, elle le dit ; à l’écran, c’est le réseau', () async {
    await mots.ajouter(module, 'present perfect', sujet: true);
    for (final (hors, message) in [(true, 'plus à l’écran'), (false, 'Pas de connexion')]) {
      travail.horsEcran = hors;
      final fin = generateur.lancerMots(module);
      for (var i = 0; i < 100 && !service.enAttente; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      service.echouer(const SansConnexion());
      await fin;
      expect((generateur.suivre(module).value! as GenerationEchoueeEtat).message, contains(message));
    }
    expect(travail.dits, ['commencer', 'terminer', 'commencer', 'terminer']);
  });

  test('US-67 CA-1 : le service et ses autorisations sont déclarés', () {
    final manifeste = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifeste, contains('android.permission.FOREGROUND_SERVICE_DATA_SYNC'));
    expect(manifeste, allOf(contains('.TravailService'), contains('foregroundServiceType="dataSync"')));
  });

  test('US-56 CA-10 : l’avancement dit le sujet en cours et ne compte que ses cartes', () async {
    await mots.ajouter(module, 'seem vs look', sujet: true);
    final vus = <(String?, int)>[];
    final suivi = generateur.suivre(module);
    suivi.addListener(() {
      if (suivi.value case GenerationEnCours(:final sujet, :final cartesRedigees, :final etape)
          when etape == EtapeGeneration.redaction) {
        vus.add((sujet, cartesRedigees));
      }
    });
    final fin = generateur.lancerMots(module);
    for (var i = 0; i < 100 && !service.enAttente; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    for (final recu in ['{"precision": ""', '{"phrases": [{"phrase": "a"', '{"phrases": [{"phrase": "a", "r"']) {
      service.recevoir(recu);
    }
    service.repondre(reponseDe(dixPhrases));
    await fin;
    expect(vus.take(2), [('seem vs look', 0), ('seem vs look', 1)]);
  });

  test('US-56 CA-3 : une phrase sans trou unique ou en double est écartée, un trou long est admis', () {
    final lues = lireCartesSujet(
      reponseDe([
        phrase('I ____ (go) home.', 'went'),
        phrase('I ___ (go) home.', 'went'),
        phrase('I go home.', 'went'),
        phrase('___ you ___ ?', 'Did'),
        phrase('He ___ (run).', ' '),
      ]),
      sujet: Mot(id: 1, mot: 's', ajoute: DateTime(2026), sujet: true),
    );
    expect([for (final c in lues.cartes) c.phrase], ['I ___ (go) home.']);
    expect(lues.ecartees, 4);
  });

  test('US-56 CA-3 : une autre réponse admise compte juste', () async {
    expect(reponseJuste('Has lived', 'has lived', langue: 'es', autres: ['lived']), isTrue);
    expect(reponseJuste('lived', 'has lived', langue: 'es', autres: ['lived']), isTrue);
    expect(reponseJuste('live', 'has lived', langue: 'es', autres: ['lived']), isFalse);
    expect(reponseJuste('', 'has lived', langue: 'es', autres: ['']), isFalse);

    await mots.ajouter(module, 'present perfect', sujet: true);
    await generer(reponseDe(dixPhrases));
    final ligne = (await cartes()).firstWhere((c) => c['reponse'] == 'has lived');
    final c = (await seances.cartes([ligne['carte_id']! as int])).single;
    expect(c.autresReponses, ["'s lived"]);
    expect(c.sujet, 'present perfect');
    expect((c.saisie, c.ouverte, c.section), (true, false, null));
    expect(c.texteComplet, 'She has lived here since 2019.', reason: 'la voix ne lit pas la parenthèse');
    final v = await verification.carte(c.id);
    expect(v!.sujet, 'present perfect');
    expect(v.question, 'She ___ (live) here since 2019.', reason: 'une seule fois');
    expect(v.reponse, "has lived\nAussi admis : 's lived");
  });

  test('US-56 CA-4 : l’explication de chaque phrase est son éclaircissement', () async {
    await mots.ajouter(module, 'present perfect', sujet: true);
    await generer(reponseDe(dixPhrases));
    expect((await cartes()).last['eclaircissement'], 'Explication.');
  });

  test('US-56 CA-5 : la consigne demande des phrases mélangées, d’une seule réponse possible', () {
    expect(consigneSujetV14, contains('mélangées ; chacune n\'admet qu\'un des deux'));
  });

  test(
    'US-56 CA-9 : un sujet qui oppose deux mots : la consigne demande les deux au choix, la phrase jugée se lit',
    () async {
      expect(consigneSujetV14, contains('les parenthèses donnent toujours tous ces mots'));
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(
        reponseDe([
          {
            'phrase': 'It ___ (seem / look) to me that he is lying.',
            'reponse': 'seems',
            'autres_reponses': <String>[],
            'explication': '« to me that » : seem.',
          },
        ]),
      );
      await toutAccepter();
      final carte = (await seances.cartes([(await cartes()).single['carte_id']! as int])).single;
      expect(carte.phrase, 'It ___ (seem / look) to me that he is lying.');
      expect(carte.texteComplet, 'It seems to me that he is lying.');
    },
  );

  test('US-56 CA-6 : trois nouvelles par jour en plus des mots', () async {
    await mots.ajouter(module, 'present perfect', sujet: true);
    await generer(reponseDe(dixPhrases));
    await toutAccepter();
    final ids = [for (final c in await cartes()) c['carte_id']! as int];
    var serie = await seances.serieDuJour(coursId);
    expect([for (final c in serie.nouvelles) c.id], ids.take(3));

    // Une carte déjà commencée aujourd'hui compte dans les trois.
    final s = await seances.commencer(coursId, serie);
    final premiere = (await seances.cartes([ids.first])).single;
    await seances.repondreSaisie(seanceId: s, carte: premiere, saisie: 'x', juste: true, duree: Duration.zero);
    serie = await seances.serieDePlus(coursId);
    expect([for (final c in serie.nouvelles) c.id], ids.skip(1).take(2));
  });

  test('US-56 CA-7 : un sujet trop vague ne donne aucune carte, et dit quoi préciser', () async {
    await mots.ajouter(module, 'les verbes', sujet: true);
    await generer(reponseDe([], precision: 'Trop large : essayez « past simple ».'));
    expect(await cartes(), isEmpty);
    expect((await mots.lister(module)).single.enAttente, isTrue);
    expect(
      (generateur.suivre(module).value! as GenerationEchoueeEtat).message,
      '« les verbes » : Trop large : essayez « past simple ».\nRetirez ce sujet, puis ajoutez-en un plus précis.',
    );
  });

  test('US-56 CA-7 : une réponse illisible ou sans carte est un échec', () {
    final s = Mot(id: 1, mot: 's', ajoute: DateTime(2026), sujet: true);
    expect(() => lireCartesSujet('rien', sujet: s), throwsA(isA<GenerationEchouee>()));
    expect(() => lireCartesSujet(reponseDe([]), sujet: s), throwsA(isA<GenerationEchouee>()));
  });

  group('US-66 : varier les exercices d’un sujet qui oppose deux mots', () {
    test('US-66 CA-1 : un seul appel donne cinq phrases, trois QCM et deux traductions', () async {
      final s = await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(reponseOpposition());
      expect(service.appels.single.consigne, consigneSujetV14);
      final l = await cartes();
      final codes = [for (final c in l) c['code']]..sort();
      expect(
        codes,
        [...List.filled(5, 'phrase_a_completer'), ...List.filled(3, 'qcm'), ...List.filled(2, 'question_ouverte')]
          ..sort(),
      );
      expect({for (final c in l) c['ressource_id']}, {s.id});
      expect((generateur.suivre(module).value! as GenerationTerminee).annonce, '10 cartes générées');
    });

    test('US-66 CA-2 : un QCM demande la phrase correcte parmi trois, l’explication en éclaircissement', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(reponseOpposition());
      final ligne = (await cartes()).firstWhere((c) => c['reponse'] == 'They seem to be happy.');
      final c = (await seances.cartes([ligne['carte_id']! as int])).single;
      expect((c.qcm, c.question, c.sujet), (true, 'Quelle phrase est correcte ?', 'seem vs look'));
      expect(c.propositions.toSet(), {'They seem to be happy.', 'They seem be happy.', 'They seems to be happy.'});
      expect(ligne['eclaircissement'], 'Pourquoi.');
      expect(consigneSujetV14, contains('« propositions » : trois phrases courtes'));
    });

    test('US-66 CA-3 : une traduction est une question ouverte, notée par l’apprenant', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(reponseOpposition());
      final ligne = (await cartes()).firstWhere((c) => c['reponse'] == 'He looks tired.');
      final c = (await seances.cartes([ligne['carte_id']! as int])).single;
      expect((c.ouverte, c.qcm, c.saisie), (true, false, false));
      expect(c.question, 'Traduisez : Il a l’air fatigué.');
      expect(c.sujet, 'seem vs look');
      expect(ligne['eclaircissement'], 'Quel mot.');
    });

    test('US-66 CA-1 : la réponse dit d’abord le genre du sujet, qui décide des cartes', () {
      final proprietes = schemaCartesSujet['properties']! as Map<String, Object>;
      expect(proprietes.keys.first, 'genre');
      expect((proprietes['genre']! as Map)['enum'], ['mots', 'autre']);
      expect(consigneSujetV14, contains('« genre » le dit d\'abord'));
    });

    test('US-66 CA-4 : un sujet de temps garde ses dix phrases à compléter', () async {
      expect(
        consigneSujetV14,
        contains(
          '« autre » : tout autre sujet, dont un sujet de temps (« present perfect vs past simple ») : dix phrases',
        ),
      );
      await mots.ajouter(module, 'present perfect', sujet: true);
      await generer(reponseDe(dixPhrases, qcm: [], traductions: []));
      expect([for (final c in await cartes()) c['code']], List.filled(10, 'phrase_a_completer'));
    });

    test('US-66 CA-5 : QCM et traductions suivent les règles des phrases : trois nouvelles par jour', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(reponseOpposition());
      expect((await verification.cartes(module)).every((c) => c.decision == Decision.aVerifier), isTrue);
      await toutAccepter();
      expect((await seances.serieDuJour(coursId)).nouvelles, hasLength(3));
    });

    test('US-66 CA-6 : un QCM mal formé est écarté, et le bandeau le dit', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await generer(
        reponseDe(
          [phrase('It ___ (seem / look) that he is late.', 'seems')],
          qcm: [
            qcm(['A.', 'B.'], 'A.'),
            qcm(['A.', 'B.', 'C.'], 'D.'),
            qcm(['A.', 'a.', 'C.'], 'A.'),
            qcm(['A.', 'B.', 'C.'], 'B.'),
          ],
          traductions: [traduction('Il a l’air fatigué.', ' ')],
        ),
      );
      expect([for (final c in await cartes()) c['code']]..sort(), ['phrase_a_completer', 'qcm']);
      expect((generateur.suivre(module).value! as GenerationTerminee).annonce, '2 cartes générées, 4 écartées');
    });
  });

  group('US-89 : les sujets suivent les types de cartes cochés', () {
    Future<void> typesDuCours(List<String> codes) async {
      final depot = DepotCours(base);
      await depot.enregistrerReglages(coursId, (await depot.lire(coursId)).copie(typesChoisis: () => codes));
    }

    const sansChoisir = ['reconnaissance', 'definition', 'phrase_a_trous'];
    const sansRetrouver = ['reconnaissance', 'sens', 'phrase_a_trous'];

    test('US-89 CA-1 : la demande dit les exercices voulus d’après les types du cours', () async {
      for (final (codes, voulus, sujet) in [
        (null, 'QCM, traductions', 'seem vs look'),
        (sansChoisir, 'traductions', 'say vs tell'),
        (sansRetrouver, 'QCM', 'make vs do'),
        (['reconnaissance', 'phrase_a_trous'], 'aucun', 'for vs since'),
      ]) {
        module = (await DepotModules(base).creer(coursId: coursId, nom: 'Module $voulus')).id;
        await mots.ajouter(module, sujet, sujet: true);
        if (codes != null) await typesDuCours(codes);
        await generer(reponseOpposition());
        expect(service.appels.last.message, contains('Exercices voulus : $voulus\n'), reason: '$codes');
      }
    });

    test('US-89 CA-1 : un module réglé à part suit ses propres types, pas ceux du cours', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await mots.reglerTypes(module, sansChoisir);
      await generer(reponseOpposition());
      expect(service.appels.single.message, contains('Exercices voulus : traductions\n'));
    });

    test('US-89 CA-2 : un sujet garde toujours ses phrases à compléter', () {
      expect(consigneSujetV14, contains('les autres en phrases'));
      expect(consigneSujetV14, contains('dix sans aucun'));
    });

    test('US-89 CA-3 : les exercices écartés laissent leur place aux phrases : dix cartes', () {
      expect(consigneSujetV14, contains('cinq phrases avec les deux, sept sans les traductions, huit sans les QCM'));
      expect(consigneSujetV14, contains('un exercice qui n\'est pas voulu reste vide'));
    });

    test('US-89 CA-4 : une carte d’un type écarté n’est pas rangée, même renvoyée par le service', () async {
      await mots.ajouter(module, 'seem vs look', sujet: true);
      await typesDuCours(sansChoisir);
      await generer(reponseOpposition());
      final codes = [for (final c in await cartes()) c['code']];
      expect(codes, isNot(contains('qcm')));
      expect(codes, hasLength(7));
      expect((generateur.suivre(module).value! as GenerationTerminee).annonce, '7 cartes générées');
    });
  });
}
