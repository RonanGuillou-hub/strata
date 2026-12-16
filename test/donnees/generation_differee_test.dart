// US-84 : la génération en différé, côté données (choix retenu, lot en attente, réception unique, annulation,
// coût à moitié prix, mise à jour du schéma 37). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_couts.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/service_ia.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotGenerations depot;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotGenerations(base);
    final cours = await DepotCours(base).creer(nom: 'Python');
    module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Preprocessing')).id;
    await DepotRessources(base).ajouter(
      module,
      const RessourceLue(
        codeType: 'pdf',
        nomFichier: 'cours.pdf',
        contenu: 'Texte',
        sections: [SectionLue(rang: 1, niveau: 1, titre: 'Titre', contenu: 'Contenu')],
      ),
    );
  });
  tearDown(() => base.close());

  CarteGeneree carte(SectionDuModule s) => CarteGeneree(
    section: s,
    type: 'question_ouverte',
    question: 'Pourquoi ?',
    reponse: 'Parce que.',
    propositions: null,
    palier: 'simple',
    eclaircissement: 'Ainsi.',
  );

  Future<int> nbCartes() async => (await base.query('carte', where: 'module_id = ?', whereArgs: [module])).length;

  test('US-84 CA-1 : le choix « En différé » est retenu, « Maintenant » au départ', () async {
    final parametres = DepotParametres(base);
    expect(await parametres.generationDifferee(), isFalse);
    await parametres.reglerGenerationDifferee(differee: true);
    expect(await parametres.generationDifferee(), isTrue);
    await parametres.reglerGenerationDifferee(differee: false);
    expect(await parametres.generationDifferee(), isFalse);
  });

  test('US-84 CA-2 : un lot envoyé reste en attente, même après le nettoyage du lancement', () async {
    final id = await depot.commencer(moduleId: module, serviceIa: 'claude', lotId: 'msgbatch_1');
    expect(await depot.nettoyerInterrompues(), 0);
    final lots = await depot.lotsEnAttente();
    expect(lots, hasLength(1));
    expect(lots.single.generationId, id);
    expect(lots.single.moduleId, module);
    expect(lots.single.nomModule, 'Preprocessing');
    expect(lots.single.lotId, 'msgbatch_1');
    expect(lots.single.fournisseur, 'claude');
    expect((await depot.lotDuModule(module))?.lotId, 'msgbatch_1');
  });

  test('US-84 CA-2 : une génération directe restée en cours est toujours nettoyée au lancement', () async {
    await depot.commencer(moduleId: module, serviceIa: 'claude');
    expect(await depot.nettoyerInterrompues(), 1);
    expect(await depot.lotsEnAttente(), isEmpty);
  });

  test('US-84 CA-2 : les cartes d’un lot ne sont rangées qu’une fois, même vérifié deux fois en même temps', () async {
    final id = await depot.commencer(moduleId: module, serviceIa: 'mistral', lotId: 'lot-1');
    final s = (await depot.sections(module)).single;
    expect(await depot.terminer(id, cartes: [carte(s)], serviceIa: 'mistral-large-latest'), isTrue);
    expect(await depot.terminer(id, cartes: [carte(s)], serviceIa: 'mistral-large-latest'), isFalse);
    expect(await nbCartes(), 1);
    expect(await depot.lotsEnAttente(), isEmpty);
    expect(await depot.lotDuModule(module), isNull);
  });

  test('US-84 CA-4 : « Annuler » arrête l’attente sans carte, le module reste en préparation', () async {
    final id = await depot.commencer(moduleId: module, serviceIa: 'claude', lotId: 'msgbatch_2');
    await depot.abandonner(id, IssueGeneration.interrompue);
    expect(await depot.lotDuModule(module), isNull);
    final m = (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single;
    expect(m['etat_preparation'], 'en_preparation');
  });

  test('US-84 CA-5 : une génération par lot compte à moitié prix dans le coût du mois', () async {
    final couts = DepotCouts(base);
    const reponse = ReponseIa(texte: '', modele: 'claude-sonnet-5-5', jetonsEntree: 1000000, jetonsSortie: 100000);
    await couts.noter(reponse);
    expect((await couts.duMois(DateTime.now())).dollars, closeTo(3.0, 1e-9));
    await couts.noter(reponse, parLot: true);
    expect((await couts.duMois(DateTime.now())).dollars, closeTo(4.5, 1e-9));
  });

  test('US-84 CA-2 : la mise à jour 37 garde les générations et les appels déjà notés', () async {
    await base.close();
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath, version: 36);
    final cours = await DepotCours(base).creer(nom: 'Ancien');
    final m = (await DepotModules(base).creer(coursId: cours.id, nom: 'M')).id;
    await base.insert('generation', {'module_id': m, 'consigne_id': 1, 'service_ia': 'claude', 'issue': 'terminee'});
    await base.insert('appel_ia', {'modele': 'claude-sonnet-5-5', 'jetons_entree': 10, 'jetons_sortie': 10});
    // Une base en mémoire ne se rouvre pas : la mise à jour est jouée sur la même connexion.
    for (final instruction in migrationsStrata[37]!) {
      await base.execute(instruction);
    }
    expect((await base.query('generation')).single['lot_id'], isNull);
    expect((await base.query('appel_ia')).single['par_lot'], 0);
    expect((await base.query('parametres')).single['generation_differee'], 0);
  });
}
