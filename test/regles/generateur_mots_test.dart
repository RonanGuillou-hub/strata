// US-51 : génération des cartes des mots en attente (Generateur.lancerMots), avec une base en mémoire et un faux
// service d'IA.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/generateur.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/service_ia.dart';

/// Une réponse qui donne une reconnaissance et un sens à chacun des [mots] (identifiants).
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

void main() {
  sqfliteFfiInit();
  late Database base;
  late ServiceIaFactice service;
  late Generateur generateur;
  late DepotMots mots;
  late int coursId;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
    final depot = DepotCours(base);
    coursId = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    await depot.reglerNiveau(coursId, 'A2');
    module = (await DepotModules(base).creer(coursId: coursId, nom: 'Semaine 1')).id;
    mots = DepotMots(base);
  });
  tearDown(() => base.close());

  Future<void> jusquAuService() async {
    for (var i = 0; i < 100 && !service.enAttente; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<String> etat(int id) async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [id])).single['etat_preparation']! as String;

  Future<List<Map<String, Object?>>> cartes(int id) => base.rawQuery(
    'SELECT c.*, t.code FROM carte c JOIN type_carte t USING (type_carte_id) WHERE module_id = ? ORDER BY carte_id',
    [id],
  );

  test('US-51 CA-1 : une demande avec la consigne « mot », les réglages du cours et les mots en attente', () async {
    final bank = await mots.ajouter(module, 'bank', sens: 'la rive');
    final go = await mots.ajouter(module, 'go');
    final fin = generateur.lancerMots(module);
    await jusquAuService();
    final appel = service.appels.single;
    expect(appel.consigne, startsWith(consigneMotV13), reason: 'la dernière version');
    expect(appel.message, contains('Niveau : A2'));
    expect(appel.message.indexOf('bank : la rive'), lessThan(appel.message.indexOf('>go<')), reason: 'anciens d’abord');
    service.repondre(cartesDe([bank.id, go.id]));
    await fin;
    final lignes = await cartes(module);
    expect(
      [for (final c in lignes) (c['ressource_id'], c['code'], c['decision'])],
      [
        (bank.id, 'reconnaissance', 'a_verifier'),
        (bank.id, 'sens', 'a_verifier'),
        (go.id, 'reconnaissance', 'a_verifier'),
        (go.id, 'sens', 'a_verifier'),
      ],
    );
    expect(await etat(module), 'genere', reason: 'premier lot : le module passe par la vérification habituelle');
    expect((await mots.lister(module)).where((m) => m.enAttente), isEmpty);
    final g = (await base.rawQuery(
      'SELECT c.sujet FROM generation g JOIN consigne c USING (consigne_id) WHERE g.module_id = ?',
      [module],
    )).single;
    expect(g['sujet'], 'mot');
    expect((generateur.suivre(module).value! as GenerationTerminee).annonce, '4 cartes générées');
  });

  test('US-51 CA-1 : le message donne les mots déjà appris du cours, pour les réemployer (consigne 1.2)', () async {
    final valide = await creerModuleValide(base, coursId, 'Semaine 0');
    final bank = await mots.ajouter(valide, 'bank');
    final seek = await mots.ajouter(valide, 'seek');
    var fin = generateur.lancerMots(valide);
    await jusquAuService();
    service.repondre(cartesDe([bank.id, seek.id]));
    await fin;
    await base.rawUpdate(
      "UPDATE carte SET decision = 'acceptee' WHERE ressource_id = ? AND type_carte_id IN "
      "(SELECT type_carte_id FROM type_carte WHERE code = 'reconnaissance')",
      [bank.id],
    );
    await mots.ajouter(module, 'wear');
    fin = generateur.lancerMots(module);
    await jusquAuService();
    final message = service.appels.last.message;
    expect(message, contains('<mots_appris>bank</mots_appris>'), reason: 'seek n’a aucune carte acceptée');
    service.repondre(cartesDe([]));
    await fin.catchError((_) {});
  });

  test('US-62 CA-3 : la génération ne garde que les types choisis pour le module', () async {
    final bank = await mots.ajouter(module, 'bank');
    await mots.reglerTypes(module, ['sens']);
    final fin = generateur.lancerMots(module);
    await jusquAuService();
    service.repondre(cartesDe([bank.id]));
    await fin;
    expect([for (final c in await cartes(module)) c['code']], ['sens']);
  });

  test('US-51 CA-4 : un module validé le reste ; ses nouvelles cartes arrivent « à vérifier »', () async {
    final valide = await creerModuleValide(base, coursId, 'Semaine 0');
    final bank = await mots.ajouter(valide, 'bank');
    final fin = generateur.lancerMots(valide);
    await jusquAuService();
    service.repondre(cartesDe([bank.id]));
    await fin;
    expect(await etat(valide), 'valide');
    final nouvelles = (await cartes(valide)).where((c) => c['ressource_id'] == bank.id);
    expect(nouvelles.map((c) => c['decision']), ['a_verifier', 'a_verifier']);
  });

  test('US-51 CA-5 : une génération qui échoue laisse les mots en attente et le dit', () async {
    await mots.ajouter(module, 'bank');
    final fin = generateur.lancerMots(module);
    await jusquAuService();
    service.echouer(const SansConnexion());
    await fin;
    expect(generateur.suivre(module).value, isA<GenerationEchoueeEtat>());
    expect((await mots.lister(module)).single.enAttente, isTrue);
    expect(await etat(module), 'en_preparation');
  });

  test('US-51 CA-5 : un mot sans carte gardée reste en attente, et l’annonce le dit', () async {
    final bank = await mots.ajouter(module, 'bank');
    await mots.ajouter(module, 'go');
    final fin = generateur.lancerMots(module);
    await jusquAuService();
    service.repondre(cartesDe([bank.id]));
    await fin;
    expect(
      (generateur.suivre(module).value! as GenerationTerminee).annonce,
      '2 cartes générées, 1 mot reste en attente',
    );
    expect(
      [
        for (final m in await mots.lister(module))
          if (m.enAttente) m.mot,
      ],
      ['go'],
    );
  });

  test('US-51 CA-1 : au-delà de 20 mots, une deuxième demande à la suite', () async {
    await DepotCours(base)
        .enregistrerReglages(coursId, (await DepotCours(base).lire(coursId)).copie(plafondChoisi: () => 100));
    final ajoutes = [for (var i = 1; i <= 21; i++) await mots.ajouter(module, 'mot$i')];
    final fin = generateur.lancerMots(module);
    await jusquAuService();
    service.repondre(cartesDe(ajoutes.take(20).map((m) => m.id)));
    for (var i = 0; i < 100 && service.appels.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await jusquAuService();
    expect(service.appels, hasLength(2));
    expect(service.appels.last.message, contains('mot21'));
    expect(service.appels.last.message, isNot(contains('>mot1<')));
    service.repondre(cartesDe([ajoutes.last.id]));
    await fin;
    expect((await mots.lister(module)).where((m) => m.enAttente), isEmpty);
    expect(await DepotParametres(base).plafondCartes(), isPositive);
  });
}
