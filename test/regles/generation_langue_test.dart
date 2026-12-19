// US-97 : les cartes d'un cours écrit dans un cours de langue, de la demande au service d'IA jusqu'à la série du jour.
// Base en mémoire, service factice.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/echange_cours.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/regles/generation.dart';
import 'package:strata/regles/generation_langue.dart';
import 'package:strata/regles/repetition_espacee.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';
import '../aides/service_lot.dart';

Map<String, Object> carte(
  String type,
  String question,
  String reponse, {
  Object section = 1,
  String indice = '',
  List<String> propositions = const [],
  List<String> autres = const [],
  String phrase = '',
}) => {
  'section': section,
  'type': type,
  'palier': 'simple',
  'question': question,
  'indice': indice,
  'propositions': propositions,
  'reponse': reponse,
  'autres_reponses': autres,
  'explication': 'Règle de « $reponse ».',
  'phrase': phrase,
};

final trouNager = carte(
  'trou',
  'I enjoy ____ in the cold sea.',
  'swimming',
  indice: 'nager',
  autres: ['bathing', 'swimming'],
);
final qcmFumer = carte(
  'qcm',
  'Quelle phrase veut dire qu’il ne fume plus ?',
  'He stopped smoking.',
  propositions: ['He stopped smoking.', 'He stopped to smoke.', 'He stopped smoke.'],
  phrase: 'He stopped smoking two years ago.',
);
final traductionHate = carte(
  'traduction',
  'J’ai hâte de te voir demain.',
  'I look forward to seeing you tomorrow.',
  phrase: 'I look forward to seeing you tomorrow.',
);
final ouverteRemember = carte('question_ouverte', 'Remember doing ou remember to do ?', 'Le premier parle du passé.');

String reponseDe(List<Object> cartes) => jsonEncode({'cartes': cartes});

void main() {
  sqfliteFfiInit();
  late Database base;
  late int coursId;
  late int module;
  late ServiceIaFactice service;
  late ServiceLotFactice lots;
  late Generateur generateur;
  late List<SectionDuModule> sections;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final cours = DepotCours(base);
    coursId = (await cours.reglerLangueApprise((await cours.creer(nom: 'Anglais')).id, 'en')).id;
    module = (await DepotModules(base).creer(coursId: coursId, nom: 'Verbes en -ing', documents: true)).id;
    await DepotRessources(base).ajouter(
      module,
      const RessourceLue(
        codeType: 'markdown',
        nomFichier: 'fiche.md',
        contenu: 'Texte',
        sections: [SectionLue(rang: 1, niveau: 1, titre: 'Verbs + -ing', contenu: 'enjoy, stop, look forward to')],
      ),
    );
    sections = await DepotGenerations(base).sections(module);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    lots = ServiceLotFactice();
    generateur = Generateur(base: base, service: service, depotCle: depotCle, lots: lots, fond: TacheDeFondFactice());
  });
  tearDown(() => base.close());

  Future<void> generer(List<Object> cartes) async {
    final fin = generateur.lancer(module);
    await pumpEventQueue();
    service.repondre(reponseDe(cartes));
    await fin;
  }

  Future<List<Map<String, Object?>>> cartes({String condition = '1 = 1'}) => base.rawQuery(
    'SELECT c.*, t.code FROM carte c JOIN type_carte t USING (type_carte_id) WHERE $condition ORDER BY c.carte_id',
  );

  Future<void> accepterTout() async {
    final verification = DepotVerification(base);
    for (final c in await cartes(condition: "c.decision = 'a_verifier'")) {
      await verification.accepter(c['carte_id']! as int);
    }
    await verification.valider(module);
  }

  List<String> voulus(String message) => RegExp(r'Types voulus : (.*)\.').firstMatch(message)![1]!.split(', ');

  test('US-97 CA-3 : la consigne « langue », les réglages du cours, l’effort des essais', () async {
    await generer([trouNager]);
    final appel = service.appels.single;
    expect(appel.consigne, consigneLangueV1);
    expect(service.efforts.single, 'medium');
    expect(
      appel.message,
      allOf(
        startsWith('Langue apprise : Anglais. Votre langue : Français. Niveau : B1.'),
        contains('Types voulus : trou, qcm, traduction, question_ouverte.'),
        contains('Plafond : 30 cartes au plus.'),
        contains('<section numero="1" titre="Verbs + -ing">'),
      ),
    );
  });

  test('US-97 CA-3 : chaque type de carte, l’indice à part et les réponses admises', () async {
    await generer([trouNager, qcmFumer, traductionHate, ouverteRemember]);
    final l = await cartes();
    expect([for (final c in l) c['code']], ['phrase_a_completer', 'qcm', 'question_ouverte', 'question_ouverte']);
    expect(l[0]['phrase'], 'I enjoy ___ in the cold sea.');
    expect((l[0]['indice'], l[0]['autres_reponses']), ('nager', '["bathing"]'));
    expect(l[0]['phrase_exemple'], 'I enjoy swimming in the cold sea.');
    expect(l[2]['question'], 'Traduisez : J’ai hâte de te voir demain.');
    expect(l[3]['phrase_exemple'], isNull, reason: 'pas de phrase, pas d’exercice');
    final aVerifier = (await DepotVerification(base).cartes(module)).first;
    expect(aVerifier.question, 'nager\nI enjoy ___ in the cold sea.');
  });

  test('US-97 CA-3 : « En différé » envoie la même demande, et ses cartes sont rangées', () async {
    await generateur.lancerEnDiffere(module);
    final demande = lots.envois.single.demandes.single;
    expect((demande.consigne, demande.effort), (consigneLangueV1, 'medium'));
    expect(demande.schema, schemaCartesLangue);
    lots.repondre('lot-1', ReponseIa(texte: reponseDe([trouNager, qcmFumer]), modele: 'claude-sonnet-5-5'));
    await generateur.verifierLots();
    expect([for (final c in await cartes()) c['code']], ['phrase_a_completer', 'qcm']);
  });

  test('US-97 CA-3 : les cartes mal formées sont écartées', () {
    final lues = lireCartesLangue(
      reponseDe([
        trouNager,
        carte('trou', 'She ___ at night.', 'avoids'), // sans indice
        carte('trou', 'She ___ at ___.', 'x', indice: 'éviter'),
        carte('trou', 'They avoid ___ at night.', 'driving', indice: 'conduire', section: 9),
        carte('qcm', 'Laquelle ?', 'a', propositions: ['a', 'b']),
        carte('qcm', 'Laquelle ?', 'd', propositions: ['a', 'b', 'c']),
        carte('traduction', 'Il part.', ''),
      ]),
      sections: sections,
      types: const ['phrase_a_completer', 'qcm', 'traduction', 'question_ouverte'],
      plafond: 30,
    );
    expect((lues.cartes.length, lues.ecartees), (1, 6));
    expect(
      () => lireCartesLangue('{', sections: sections, types: const ['qcm'], plafond: 30),
      throwsA(isA<GenerationEchouee>()),
    );
  });

  test('US-97 CA-3 : deux QCM à la même question sont gardés, la même carte deux fois non', () {
    Map<String, Object> laquelle(String bonne, String b, String c) =>
        carte('qcm', 'Quelle phrase est correcte ?', bonne, propositions: [bonne, b, c]);
    final lues = lireCartesLangue(
      reponseDe([
        laquelle('She avoids driving.', 'She avoids drive.', 'She avoids to drive.'),
        laquelle('They finished eating lunch.', 'They finished eat.', 'They finished to eat.'),
        laquelle('She avoids driving.', 'She avoid driving.', 'She avoiding drive.'),
      ]),
      sections: sections,
      types: const ['qcm'],
      plafond: 30,
    );
    expect((lues.cartes.length, lues.doublons), (2, 1));
  });

  test('US-97 CA-3 : les types du module partent au service ; un type décoché n’est pas gardé', () async {
    expect(await typesDuModuleDeDocuments(base, module), [
      'phrase_a_completer', 'qcm', 'traduction', 'question_ouverte', 'phrase_a_reconstruire', 'dictee', //
    ]);
    await DepotMots(base).reglerTypes(module, ['phrase_a_completer', 'traduction', 'dictee']);
    await generer([trouNager, qcmFumer, traductionHate]);
    expect(voulus(service.appels.single.message), ['trou', 'traduction']);
    expect([for (final c in await cartes()) c['code']], ['phrase_a_completer', 'question_ouverte']);
    expect((generateur.suivre(module).value! as GenerationTerminee).ecartees, 0);
  });

  test('US-97 CA-4 : dictée et phrase à reconstruire tirées des phrases, sans autre appel', () async {
    await generer([trouNager, qcmFumer, traductionHate, ouverteRemember]);
    expect(await cartes(condition: "c.origine = 'exercice'"), isEmpty, reason: 'pas avant la validation');
    await accepterTout();
    final exercices = await cartes(condition: "c.origine = 'exercice'");
    expect(
      {for (final e in exercices) (e['code'], e['reponse'])},
      {
        for (final p in [
          'I enjoy swimming in the cold sea.',
          'He stopped smoking two years ago.',
          'I look forward to seeing you tomorrow.',
        ])
          for (final t in ['dictee', 'phrase_a_reconstruire']) (t, p),
      },
    );
    final hate = exercices.firstWhere((e) => (e['reponse']! as String).startsWith('I look'));
    expect(hate['question'], 'J’ai hâte de te voir demain.', reason: 'la traduction, quand la carte la donne');
    expect(service.appels, hasLength(1));

    // « À voix haute », cochée ensuite, s'ajoute une seule fois.
    final types = await typesDuModuleDeDocuments(base, module);
    await DepotMots(base).reglerTypes(module, [...types, 'lecture']);
    await DepotMots(base).reglerTypes(module, [...types, 'lecture']);
    expect(await cartes(condition: "t.code = 'lecture'"), hasLength(3));
    expect(await cartes(condition: "c.origine = 'exercice'"), hasLength(9));
  });

  test('US-97 CA-4 : avec les types alternés, un seul exercice par carte, pas toujours le même', () async {
    final cours = DepotCours(base);
    await cours.enregistrerReglages(coursId, (await cours.lire(coursId)).copie(alternerTypes: true));
    await generer([trouNager, qcmFumer, traductionHate]);
    await accepterTout();
    final exercices = await cartes(condition: "c.origine = 'exercice'");
    expect(exercices, hasLength(3));
    expect({for (final e in exercices) e['code']}, hasLength(2));
  });

  test('US-97 CA-4 : un exercice attend que sa carte ait été vue, une carte par phrase et par jour', () async {
    await generer([trouNager]);
    await accepterTout();
    var jour = DateTime(2026, 12, 20, 9);
    final seances = DepotSeances(base, horloge: () => jour, fsrs: RepetitionEspacee(flou: false));
    Future<List<Object?>> codes() async => [
      for (final c in await seances.cartes((await seances.serieDuJour(coursId)).ids)) c.type,
    ];
    expect(await codes(), ['phrase_a_completer'], reason: 'la dictée donnerait la réponse');
    final id = (await cartes()).first['carte_id']! as int;
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'date_revision': jour.toUtc().toIso8601String(),
        'date_echeance': jour.add(const Duration(days: 9)).toUtc().toIso8601String(),
        'stabilite': 9.0,
        'difficulte': 5.0,
      },
      where: 'carte_id = ?',
      whereArgs: [id],
    );
    expect(await codes(), isEmpty, reason: 'vue aujourd’hui');
    jour = jour.add(const Duration(days: 1));
    expect(await codes(), [anyOf('dictee', 'phrase_a_reconstruire')]);
  });

  test('US-97 CA-6 : partagé, le module garde ses cartes, ses indices et ses exercices', () async {
    await generer([trouNager, traductionHate]);
    await accepterTout();
    final fichier = await exporterCours(base, coursId);
    final recu = await importerCours(base, await lireEchange(base, fichier));
    final m = (await DepotModules(base).lister(recu)).single;
    expect((m.documents, m.deMots), (true, false));
    final l = await cartes(condition: 'c.module_id = ${m.id}');
    expect(l.first['indice'], 'nager');
    expect([for (final c in l) c['code']], containsAll(['phrase_a_completer', 'dictee', 'phrase_a_reconstruire']));
    expect(l, hasLength(6));
  });
}
