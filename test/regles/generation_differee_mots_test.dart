// US-87 : la génération en différé des cartes de mots et de sujets de grammaire, avec une base en mémoire, un faux
// service par lot et une fausse tâche de fond.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/service_lot.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/regles/generation_differee.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';
import '../aides/service_lot.dart';

/// Une reconnaissance et un sens pour chacun des [mots] (identifiants).
String cartesDe(Iterable<int> mots) => jsonEncode({
  'cartes': [
    for (final m in mots) ...[
      {
        'mot': m,
        'type': 'reconnaissance',
        'palier': 'simple',
        'question': 'mot $m',
        'reponse': 'sens $m',
        'propositions': <String>[],
        'eclaircissement': 'Usage.',
      },
      {
        'mot': m,
        'type': 'sens',
        'palier': 'simple',
        'question': 'sens $m',
        'reponse': 'a$m',
        'propositions': ['a$m', 'b', 'c', 'd'],
        'eclaircissement': 'Usage.',
      },
    ],
  ],
});

/// Dix phrases à compléter pour un sujet ; [precision] : le sujet est trop vague (US-56 CA-7).
String sujetDe({String precision = ''}) => jsonEncode({
  'precision': precision,
  'phrases': [
    if (precision.isEmpty)
      for (var i = 1; i <= 10; i++)
        {
          'phrase': 'They ___ (be) here for $i days.',
          'reponse': 'have been',
          'autres_reponses': [],
          'explication': 'Ex.',
        },
  ],
});

ReponseIa reponse(String texte) =>
    ReponseIa(texte: texte, modele: 'claude-sonnet-5-5', jetonsEntree: 1000, jetonsSortie: 2000);

void main() {
  sqfliteFfiInit();
  late Database base;
  late ServiceIaFactice service;
  late ServiceLotFactice lots;
  late TacheDeFondFactice fond;
  late DepotCle depotCle;
  late Generateur generateur;
  late DepotMots mots;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    lots = ServiceLotFactice();
    fond = TacheDeFondFactice();
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle, lots: lots, fond: fond);
    final depot = DepotCours(base);
    final cours = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    await depot.reglerNiveau(cours, 'B1');
    module = (await DepotModules(base).creer(coursId: cours, nom: 'Semaine 1')).id;
    mots = DepotMots(base);
  });
  tearDown(() => base.close());

  /// Ajoute [n] mots, puis les sujets ; rend les mots puis les sujets, dans l'ordre d'ajout.
  Future<List<Mot>> remplir(int n, {List<String> sujets = const []}) async => [
    for (var i = 1; i <= n; i++) await mots.ajouter(module, 'word $i'),
    for (final s in sujets) await mots.ajouter(module, s, sujet: true),
  ];

  Future<int> nbCartes() async => (await base.query('carte', where: 'module_id = ?', whereArgs: [module])).length;
  Future<List<String>> enAttente() async => [
    for (final m in await mots.lister(module))
      if (m.enAttente) m.mot,
  ];

  /// La demande du lot dont le message contient [texte].
  DemandeLot demande(String texte) => lots.envois.single.demandes.singleWhere((d) => d.message.contains(texte));

  test('US-87 CA-2 : toutes les demandes de la génération partent dans un seul lot, sans appel direct', () async {
    await remplir(22, sujets: ['present perfect']);
    await generateur.lancerMotsEnDiffere(module);
    expect(service.appels, isEmpty, reason: 'pas d’appel direct');
    final envoi = lots.envois.single;
    expect(envoi.demandes, hasLength(3), reason: 'deux paquets de mots (20 + 2), un sujet');
    expect(envoi.demandes.map((d) => d.id).toSet(), hasLength(3), reason: 'un identifiant par demande');
    expect(demande('word 1').message, contains('word 20'));
    expect(demande('word 21').message, contains('word 22'));
    expect(demande('present perfect').effort, 'medium', reason: 'l’effort de la génération directe (US-66)');
    expect(generateur.suivre(module).value, isA<GenerationEnAttente>());
    expect(fond.actif, isTrue, reason: 'la tâche de fond suit le lot');
    expect((await DepotGenerations(base).lotDuModule(module))?.lotId, 'lot-1');
  });

  test('US-87 CA-3 : le lot reçu, les cartes de chaque mot et de chaque sujet sont rangées, puis annoncées', () async {
    final liste = await remplir(3, sujets: ['present perfect']);
    await generateur.lancerMotsEnDiffere(module);
    lots.recevoir('lot-1', {
      demande('word 1').id: reponse(cartesDe(liste.take(3).map((m) => m.id))),
      demande('present perfect').id: reponse(sujetDe()),
    });
    await generateur.verifierLots();
    expect(await nbCartes(), 16, reason: '2 cartes par mot, 10 pour le sujet');
    expect(await enAttente(), isEmpty, reason: 'mots et sujet servis');
    final fin = generateur.suivre(module).value as GenerationTerminee;
    expect(fin.cartes, 16);
    expect(fond.annonces, ['Semaine 1']);
    expect(fond.actif, isFalse, reason: 'plus aucun lot à suivre');
    final appels = await base.query('appel_ia', where: 'par_lot = 1');
    expect(appels, hasLength(2), reason: 'chaque demande comptée à moitié prix');
  });

  test('US-87 CA-3 : la tâche de fond range les cartes des mots sans l’application', () async {
    final liste = await remplir(2);
    await generateur.lancerMotsEnDiffere(module);
    lots.recevoir('lot-1', {demande('word 1').id: reponse(cartesDe(liste.map((m) => m.id)))});
    await SuiviLots(base: base, service: lots, depotCle: depotCle, fond: fond).verifier();
    expect(await nbCartes(), 4);
    expect(fond.annonces, ['Semaine 1']);
  });

  test('US-87 CA-3 : un sujet trop vague est signalé dans le bandeau de fin, avec les cartes reçues', () async {
    final liste = await remplir(1, sujets: ['grammar']);
    await generateur.lancerMotsEnDiffere(module);
    lots.recevoir('lot-1', {
      demande('word 1').id: reponse(cartesDe([liste.first.id])),
      demande('grammar').id: reponse(sujetDe(precision: 'Quel temps, quelle règle ?')),
    });
    await generateur.verifierLots();
    expect(await nbCartes(), 2);
    final fin = generateur.suivre(module).value as GenerationEchoueeEtat;
    expect(fin.message, contains('2 cartes générées'));
    expect(fin.message, contains('« grammar » : Quel temps, quelle règle ?'));
    expect(await enAttente(), ['grammar']);
  });

  test('US-87 CA-4 : une demande échouée laisse ses mots en attente ; les cartes reçues sont gardées', () async {
    final liste = await remplir(22, sujets: ['present perfect']);
    await generateur.lancerMotsEnDiffere(module);
    lots.recevoir(
      'lot-1',
      {demande('word 1').id: reponse(cartesDe(liste.take(20).map((m) => m.id)))},
      echecs: {demande('word 21').id: 'overloaded', demande('present perfect').id: 'overloaded'},
    );
    await generateur.verifierLots();
    expect(await nbCartes(), 40);
    expect(await enAttente(), unorderedEquals(['word 21', 'word 22', 'present perfect']));
    final fin = generateur.suivre(module).value as GenerationTerminee;
    expect(fin.motsEnAttente, 2);
    expect(fond.annonces, ['Semaine 1']);
  });

  test('US-87 CA-4 : toutes les demandes échouées, le module reste en préparation, à relancer', () async {
    await remplir(2);
    await generateur.lancerMotsEnDiffere(module);
    lots.recevoir('lot-1', {}, echecs: {demande('word 1').id: 'overloaded'});
    await generateur.verifierLots();
    expect(await nbCartes(), 0);
    expect(generateur.suivre(module).value, isA<GenerationEchoueeEtat>());
    expect(fond.annonces, isEmpty);
  });

  test('US-87 CA-5 : un mot ajouté pendant l’attente attend la génération suivante', () async {
    final liste = await remplir(2);
    await generateur.lancerMotsEnDiffere(module);
    await mots.ajouter(module, 'late word');
    lots.recevoir('lot-1', {demande('word 1').id: reponse(cartesDe(liste.map((m) => m.id)))});
    await generateur.verifierLots();
    expect(await enAttente(), ['late word']);
    expect((generateur.suivre(module).value as GenerationTerminee).motsEnAttente, 1);
  });

  test('US-87 CA-5 : « Annuler » arrête le lot et toutes ses demandes ; les mots restent en attente', () async {
    await remplir(22, sujets: ['present perfect']);
    await generateur.lancerMotsEnDiffere(module);
    await generateur.annulerDiffere(module);
    expect(lots.annulations, ['lot-1']);
    expect(await DepotGenerations(base).lotsEnAttente(), isEmpty, reason: 'les trois demandes abandonnées');
    expect(await enAttente(), hasLength(23));
    expect(generateur.suivre(module).value, isA<GenerationArreteeEtat>());
  });

  test('US-87 CA-2 : un envoi refusé ne laisse aucune génération en cours', () async {
    await remplir(2);
    lots.erreur = const ServiceIndisponible();
    await generateur.lancerMotsEnDiffere(module);
    expect(generateur.suivre(module).value, isA<GenerationEchoueeEtat>());
    final enCours = await base.query('generation', where: "issue = 'en_cours'");
    expect(enCours, isEmpty);
  });
}
