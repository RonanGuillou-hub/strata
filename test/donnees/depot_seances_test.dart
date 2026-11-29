// US-11 : la série du jour d'un cours, lue dans la base (DepotSeances). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

final maintenant = DateTime(2026, 11, 29, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotSeances depot;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant);
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  Future<void> debloquer(int module) =>
      base.update('module', {'etat_progression': 'debloque'}, where: 'module_id = ?', whereArgs: [module]);

  test('US-11 CA-2 : 15 cartes à revoir et 20 nouvelles donnent 15 à revoir puis 5 nouvelles', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    final dates = [for (var i = 0; i < 15; i++) maintenant.subtract(Duration(days: 15 - i))];
    final revoir = await reglerCartes(base, m, nouvelles: 20, echeances: dates);
    final serie = await depot.serieDuJour(cours);
    expect([for (final c in serie.aRevoir) c.id], revoir, reason: 'de la plus en retard à la plus récente');
    expect(serie.nouvelles, hasLength(5));
    expect(serie.taille, 20);
  });

  test('US-11 CA-3 : 3 cartes à revoir et 30 nouvelles donnent 3 à revoir et 10 nouvelles', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    await reglerCartes(
      base,
      m,
      nouvelles: 30,
      echeances: [for (var i = 1; i <= 3; i++) maintenant.subtract(Duration(days: i))],
    );
    final serie = await depot.serieDuJour(cours);
    expect(serie.aRevoir, hasLength(3));
    expect(serie.nouvelles, hasLength(10));
  });

  test(
    'US-11 RG-25 : une carte due ce soir est déjà dans la série du matin ; une carte due demain n’y est pas',
    () async {
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      final [ceSoir, _] = await reglerCartes(
        base,
        m,
        echeances: [DateTime(2026, 11, 29, 18), DateTime(2026, 11, 30, 7)],
      );
      expect([for (final c in (await depot.serieDuJour(cours)).cartes) c.id], [ceSoir]);
    },
  );

  test('US-11 CA-1 : la série ne prend que les cartes actives des modules validés et débloqués du cours', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final bloque = await creerModuleValide(base, cours, 'Linear regressions');
    await creerModuleGenere(base, cours, 'Classification'); // généré : cartes encore à vérifier
    final autreCours = (await DepotCours(base).creer(nom: 'Python')).id;
    await creerModuleValide(base, autreCours, 'Pandas');
    await base.update(
      'carte',
      {'decision': 'rejetee', 'motif_rejet_id': 1},
      where: 'carte_id = (SELECT MIN(carte_id) FROM carte WHERE module_id = ?)',
      whereArgs: [premier],
    );
    final serie = await depot.serieDuJour(cours);
    expect(serie.parModule, {premier: 2}, reason: 'module bloqué, module généré, autre cours et carte rejetée exclus');
    await debloquer(bloque);
    expect((await depot.serieDuJour(cours)).parModule, {premier: 2, bloque: 3}, reason: 'dans l’ordre des modules');
  });

  test('US-11 CA-4 : une série composée ne change pas quand un module est débloqué ensuite (RG-26, RG-40)', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final second = await creerModuleValide(base, cours, 'Linear regressions');
    final serie = await depot.serieDuJour(cours);
    final avant = [for (final c in serie.cartes) c.id];
    await debloquer(second);
    expect([for (final c in serie.cartes) c.id], avant, reason: 'la série lancée reste la même');
    expect((await depot.serieDuJour(cours)).parModule.keys, containsAll([premier, second]), reason: 'le lendemain');
  });

  test('US-11 CA-6 : un cours à jour donne la date de la prochaine révision et son nombre de cartes', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    await reglerCartes(
      base,
      m,
      echeances: [DateTime(2026, 11, 30, 9), DateTime(2026, 11, 30, 20), DateTime(2026, 12, 2, 9)],
    );
    expect((await depot.serieDuJour(cours)).estVide, isTrue);
    expect(await depot.revisable(cours), isTrue);
    final prochaine = (await depot.prochaineRevision(cours))!;
    expect(prochaine.jour, DateTime(2026, 11, 30));
    expect(prochaine.nbCartes, 2);
  });

  test('US-11 CA-5 : un cours sans module validé et débloqué n’est pas révisable', () async {
    await creerModuleGenere(base, cours, 'Preprocessing');
    expect(await depot.revisable(cours), isFalse);
    expect((await depot.serieDuJour(cours)).estVide, isTrue);
    expect(await depot.prochaineRevision(cours), isNull);
  });

  test('US-11 CA-1 : les cartes de la série se lisent dans son ordre, avec leur question et leur type', () async {
    await creerModuleValide(base, cours, 'Preprocessing');
    final cartes = await depot.cartes(await depot.serieDuJour(cours));
    expect(
      [for (final c in cartes) (c.question, c.qcm)],
      [('À quel moment faut-il faire le train/test split ?', true), ('Question 2 ?', false), ('Question 3 ?', false)],
    );
  });

  test(
    'US-11 CA-13 : la ligne de module compte ses cartes de la série du jour, plafond partagé entre modules',
    () async {
      final premier = await creerModuleValide(base, cours, 'Preprocessing');
      final second = await creerModuleValide(base, cours, 'Linear regressions');
      await debloquer(second);
      await reglerCartes(base, premier, nouvelles: 8);
      await reglerCartes(base, second, nouvelles: 8, echeances: [maintenant.subtract(const Duration(days: 1))]);
      final modules = await DepotModules(base, horloge: () => maintenant).lister(cours);
      expect(
        [for (final m in modules) m.cartesDuJour],
        [8, 3],
        reason: '10 nouvelles au plus : 8 + 2, plus 1 à revoir',
      );
    },
  );
}
