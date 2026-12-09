// US-46 : une carte écrite à la main, enregistrée dans la base (T-17 : sans ressource, génération ni section).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
  });
  tearDown(() => base.close());

  Future<Map<String, Object?>> ligne(int id) async =>
      (await base.query('carte', where: 'carte_id = ?', whereArgs: [id])).single;

  test('US-46 CA-4 : une question ouverte entre acceptée, nouvelle, d’origine « main », sans ressource', () async {
    final module = await creerModuleValide(base, cours, 'Semaine 1');
    final id = await depot.ajouterALaMain(
      module,
      qcm: false,
      question: '  Que veut dire « thorough » ?  ',
      reponse: 'Minutieux',
      eclaircissement: 'A thorough check.',
    );
    final c = await ligne(id);
    expect(
      (c['origine'], c['decision'], c['etat_memorisation'], c['ressource_id'], c['generation_id'], c['section_id']),
      ('main', 'acceptee', 'nouvelle', null, null, null),
    );
    expect(
      (c['question'], c['palier'], c['eclaircissement']),
      ('Que veut dire « thorough » ?', 'intermediaire', 'A thorough check.'),
    );
    expect(c['date_decision'], isNotNull);
  });

  test('US-46 CA-2 : un QCM garde ses quatre propositions, dont la bonne, et le palier choisi', () async {
    final module = await creerModuleGenere(base, cours, 'Semaine 1');
    final id = await depot.ajouterALaMain(
      module,
      qcm: true,
      question: '« thorough » veut dire…',
      reponse: 'Minutieux',
      propositions: const ['Rapide', 'Minutieux', 'Bruyant', 'Fatigué'],
      palier: 'expert',
    );
    final c = await ligne(id);
    expect(jsonDecode(c['propositions']! as String), ['Rapide', 'Minutieux', 'Bruyant', 'Fatigué']);
    expect((c['reponse'], c['palier']), ('Minutieux', 'expert'));
  });

  test('US-46 CA-1 : un module en préparation refuse une carte écrite à la main', () async {
    final brouillon = (await DepotModules(base).creer(coursId: cours, nom: 'Brouillon')).id;
    await expectLater(
      depot.ajouterALaMain(brouillon, qcm: false, question: 'Q ?', reponse: 'R'),
      throwsA(isA<DecisionImpossible>()),
    );
  });

  test('US-46 CA-3 : une carte incomplète est refusée, rien n’est enregistré', () async {
    final module = await creerModuleValide(base, cours, 'Semaine 1');
    final avant = (await base.query('carte')).length;
    for (final essai in <Future<int> Function()>[
      () => depot.ajouterALaMain(module, qcm: false, question: ' ', reponse: 'R'),
      () => depot.ajouterALaMain(module, qcm: false, question: 'Q ?', reponse: ''),
      () => depot.ajouterALaMain(
        module,
        qcm: true,
        question: 'Q ?',
        reponse: 'A',
        propositions: const ['A', 'a', 'B', 'C'],
      ),
      () => depot.ajouterALaMain(
        module,
        qcm: true,
        question: 'Q ?',
        reponse: 'D',
        propositions: const ['A', 'B', 'C', 'E'],
      ),
    ]) {
      await expectLater(essai(), throwsA(isA<DecisionImpossible>()));
    }
    expect(await base.query('carte'), hasLength(avant));
  });

  test('US-46 CA-4 : en tête de la liste, la plus récente d’abord, marquée « à la main »', () async {
    final module = await creerModuleGenere(base, cours, 'Semaine 1');
    final premiere = await depot.ajouterALaMain(module, qcm: false, question: 'Première ?', reponse: 'R');
    final seconde = await depot.ajouterALaMain(module, qcm: false, question: 'Seconde ?', reponse: 'R');
    final cartes = await depot.cartes(module);
    expect([for (final c in cartes.take(2)) c.id], [seconde, premiere]);
    expect([for (final c in cartes) c.aLaMain], [true, true, false, false, false]);
    expect(cartes.first.section, isNull);
  });

  test('US-46 CA-4 : dans un module maîtrisé, la carte le fait redevenir débloqué (T-17 CA-5)', () async {
    final module = await creerModuleValide(base, cours, 'Semaine 1');
    await base.update('carte', {'etat_memorisation': 'revision', 'stabilite': 30.0, 'difficulte': 5.0});
    await base.update('module', {'etat_progression': 'maitrise'}, where: 'module_id = ?', whereArgs: [module]);
    await depot.ajouterALaMain(module, qcm: false, question: 'Q ?', reponse: 'R');
    final m = (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single;
    expect(m['etat_progression'], 'debloque');
  });

  test('US-46 CA-5 : en séance, la carte n’a pas de section d’origine', () async {
    final module = await creerModuleValide(base, cours, 'Semaine 1');
    final id = await depot.ajouterALaMain(module, qcm: false, question: 'Q ?', reponse: 'R');
    final [carte] = await DepotSeances(base).cartes([id]);
    expect(carte.module, 'Semaine 1');
    expect(carte.section, isNull);
  });
}
