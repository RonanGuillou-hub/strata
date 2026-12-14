// US-10 : valider le module (DepotVerification.valider), fiabilité des cartes, module « sans carte ».
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int coursId;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    coursId = (await DepotCours(base).creer(nom: 'Python')).id;
    module = await creerModuleGenere(base, coursId, 'Preprocessing');
  });
  tearDown(() => base.close());

  /// Décide toutes les cartes du module : les [rejets] premières rejetées, les autres acceptées.
  Future<void> toutDecider(int moduleId, {int rejets = 0}) async {
    for (var i = 0; (await depot.prochaine(moduleId)) != null; i++) {
      final id = (await depot.prochaine(moduleId))!.id;
      i < rejets ? await depot.rejeter(id, 'fausse') : await depot.accepter(id);
    }
  }

  Future<Module> lire(int id) async => (await DepotModules(base).lister(coursId)).firstWhere((m) => m.id == id);

  test('US-10 CA-2 : tant qu’une carte reste à vérifier, la validation est refusée', () async {
    await depot.accepter((await depot.prochaine(module))!.id);
    await expectLater(depot.valider(module), throwsA(isA<DecisionImpossible>()));
    expect((await lire(module)).etatPreparation, EtatPreparation.genere);
  });

  test('US-10 CA-3 : valider passe le module à « validé », ses cartes acceptées deviennent actives', () async {
    await toutDecider(module, rejets: 1);
    expect(await depot.valider(module), 2, reason: 'cartes actives');
    final l = (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single;
    expect(l['etat_preparation'], 'valide');
    expect(l['date_validation'], isNotNull);
    final m = await lire(module);
    expect((m.nbCartes, m.nbCartesGenerees), (2, 3));
  });

  test(
    'US-10 CA-3 : une fois le module validé, les décisions sont définitives et il ne se valide pas deux fois',
    () async {
      await toutDecider(module);
      await depot.valider(module);
      final carte = (await base.query('carte', where: 'module_id = ?', whereArgs: [module])).first['carte_id']! as int;
      await expectLater(depot.corrigerPalier(carte, 'expert'), throwsA(isA<DecisionImpossible>()));
      await expectLater(depot.valider(module), throwsA(isA<DecisionImpossible>()));
    },
  );

  test('US-10 CA-4 : la fiabilité vaut cartes acceptées ÷ cartes vérifiées', () async {
    await toutDecider(module, rejets: 1);
    expect((await lire(module)).fiabilite, isNull, reason: 'pas encore validé');
    await depot.valider(module);
    final f = (await lire(module)).fiabilite!;
    expect((f.acceptees, f.verifiees, f.pourcentage), (2, 3, 67));
    expect(f.texte, '2 sur 3 · 67 %');
  });

  test('US-10 CA-5 : un module validé sans carte ne bloque pas le module suivant', () async {
    final suivant = await creerModuleGenere(base, coursId, 'Suivant');
    expect((await lire(module)).etatProgression, EtatProgression.bloque, reason: 'pas encore validé (US-80 CA-3)');
    await toutDecider(module, rejets: 3);
    await depot.valider(module);
    final m = await lire(module);
    expect(m.sansCarte, isTrue);
    expect(m.etatProgression, EtatProgression.bloque);
    await toutDecider(suivant);
    await depot.valider(suivant);
    expect((await lire(suivant)).etatProgression, EtatProgression.debloque);
    expect((await lire(suivant)).sansCarte, isFalse);
  });

  test('US-10 CA-6 : les cartes actives d’un module validé sont repérables pour les séances (RG-40)', () async {
    await toutDecider(module, rejets: 1);
    await depot.valider(module);
    final actives = await base.rawQuery(
      "SELECT c.carte_id FROM carte c JOIN module m USING (module_id) "
      "WHERE m.etat_preparation = 'valide' AND c.decision = 'acceptee' AND m.cours_id = ?",
      [coursId],
    );
    expect(actives, hasLength(2));
  });
}
