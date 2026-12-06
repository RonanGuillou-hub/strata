// US-47 : bloquer ou débloquer un module à la main, lu et écrit dans la base. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;

import '../aides/cours_revisable.dart';

final maintenant = DateTime(2026, 12, 6, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotSeances seances;
  late DepotModules modules;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    modules = DepotModules(base, horloge: () => maintenant);
    cours = (await DepotCours(base).creer(nom: 'Certification')).id;
  });
  tearDown(() => base.close());

  Future<String> etat(int module) async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_progression']! as String;
  Future<List<Map<String, Object?>>> journal() => base.query('changement_etat', orderBy: 'changement_etat_id');
  Future<Module> lu(int module) async => (await modules.lister(cours)).firstWhere((m) => m.id == module);

  /// La carte est vue, à revoir hier : elle revient dans la série du jour.
  Future<void> vue(int carte) => base.update(
    'carte',
    {
      'etat_memorisation': 'revision',
      'date_revision': maintenant.subtract(const Duration(days: 4)).toUtc().toIso8601String(),
      'date_echeance': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      'stabilite': 3.0,
      'difficulte': 5.0,
    },
    where: 'carte_id = ?',
    whereArgs: [carte],
  );
  Future<List<int>> cartesDe(int module) async => [
    for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
      l['carte_id']! as int,
  ];

  /// Une séance a eu lieu dans le cours : la progression (et non plus le déblocage de départ) mène.
  Future<int> commencerSeance() async => seances.commencer(cours, await seances.serieDuJour(cours));

  group('Débloquer', () {
    test('US-47 CA-1 : un module bloqué par la règle est débloqué aussitôt, au journal comme fait à la main', () async {
      await creerModuleValide(base, cours, 'Module 1');
      final deuxieme = await creerModuleValide(base, cours, 'Module 2');
      expect(await etat(deuxieme), 'bloque');
      await modules.debloquerALaMain(deuxieme);
      expect(await etat(deuxieme), 'debloque');
      final ligne = (await journal()).single;
      expect(ligne['module_id'], deuxieme);
      expect(ligne['nouvel_etat'], 'debloque');
      expect(ligne['a_la_main'], 1);
      expect(ligne['seance_id'], isNull, reason: 'pas annoncé en fin de séance (CA-8)');
    });

    test(
      'US-47 CA-5 : un module débloqué à la main le reste quand la règle repasse, avant et après une séance',
      () async {
        await creerModuleValide(base, cours, 'Module 1');
        await creerModuleValide(base, cours, 'Module 2');
        final troisieme = await creerModuleValide(base, cours, 'Module 3');
        await modules.debloquerALaMain(troisieme);
        await ajusterDeblocage(base, cours);
        expect(await etat(troisieme), 'debloque');
        final seance = await commencerSeance();
        await ajusterDeblocage(base, cours, seanceId: seance, quand: maintenant);
        expect(await etat(troisieme), 'debloque');
      },
    );

    test('US-47 CA-1 : un module bloqué à la main se débloque aussi à la main', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      await modules.bloquerALaMain(premier);
      await modules.debloquerALaMain(premier);
      expect(await etat(premier), 'debloque');
      expect((await lu(premier)).bloqueALaMain, isFalse);
    });

    test('US-47 CA-1 : un module déjà débloqué, ou pas encore validé, ne se débloque pas à la main', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      expect(() => modules.debloquerALaMain(premier), throwsA(isA<ChoixManuelImpossible>()));
      final brouillon = (await modules.creer(coursId: cours, nom: 'En préparation')).id;
      expect(() => modules.debloquerALaMain(brouillon), throwsA(isA<ChoixManuelImpossible>()));
    });
  });

  group('Bloquer', () {
    test('US-47 CA-2 : un module débloqué est bloqué à la main, au journal comme fait à la main', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      await modules.bloquerALaMain(premier);
      expect(await etat(premier), 'bloque');
      expect((await lu(premier)).bloqueALaMain, isTrue);
      final ligne = (await journal()).single;
      expect((ligne['ancien_etat'], ligne['nouvel_etat'], ligne['a_la_main']), ('debloque', 'bloque', 1));
    });

    test('US-47 CA-2 : un module maîtrisé ou à consolider ne se bloque pas à la main', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      await base.update(
        'module',
        {'etat_progression': EtatProgression.maitrise.code},
        where: 'module_id = ?',
        whereArgs: [premier],
      );
      expect(() => modules.bloquerALaMain(premier), throwsA(isA<ChoixManuelImpossible>()));
    });

    test(
      'US-47 CA-4 : bloqué à la main, ses cartes nouvelles sortent de la série du jour, ses cartes à revoir restent',
      () async {
        final premier = await creerModuleValide(base, cours, 'Module 1');
        final [vueHier, ...nouvelles] = await cartesDe(premier);
        await vue(vueHier);
        await modules.bloquerALaMain(premier);
        final serie = await seances.serieDuJour(cours);
        expect([for (final c in serie.aRevoir) c.id], [vueHier]);
        expect(serie.nouvelles, isEmpty);
        expect(nouvelles, hasLength(2));
      },
    );

    test('US-47 CA-5 : bloqué à la main, la règle ne le débloque plus, même si le précédent dépasse 50 %', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      final deuxieme = await creerModuleValide(base, cours, 'Module 2');
      await modules.debloquerALaMain(deuxieme);
      await modules.bloquerALaMain(deuxieme);
      for (final c in await cartesDe(premier)) {
        await base.update(
          'carte',
          {
            'etat_memorisation': 'revision',
            'date_revision': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
            'date_echeance': maintenant.add(const Duration(days: 30)).toUtc().toIso8601String(),
            'stabilite': 30.0,
            'difficulte': 5.0,
          },
          where: 'carte_id = ?',
          whereArgs: [c],
        );
      }
      final seance = await commencerSeance();
      await ajusterDeblocage(base, cours, seanceId: seance, quand: maintenant);
      expect(await etat(deuxieme), 'bloque');
      await ajusterDeblocage(base, cours);
      expect(await etat(deuxieme), 'bloque');
    });

    test('US-47 CA-5 : bloqué à la main, il ne prend pas la place d’un module archivé', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      final deuxieme = await creerModuleValide(base, cours, 'Module 2');
      await modules.debloquerALaMain(deuxieme);
      await modules.bloquerALaMain(deuxieme);
      await commencerSeance();
      await modules.archiver(premier);
      expect(await etat(deuxieme), 'bloque');
    });
  });

  group('Annuler', () {
    test('US-47 CA-9 : « Annuler » remet le module dans son état d’avant et efface la ligne du journal', () async {
      await creerModuleValide(base, cours, 'Module 1');
      final deuxieme = await creerModuleValide(base, cours, 'Module 2');
      final avant = (await base.query('module', where: 'module_id = ?', whereArgs: [deuxieme])).single;
      final choix = await modules.debloquerALaMain(deuxieme);
      await modules.annulerChoix(choix);
      final apres = (await base.query('module', where: 'module_id = ?', whereArgs: [deuxieme])).single;
      for (final colonne in ['etat_progression', 'choix_manuel', 'date_deblocage']) {
        expect(apres[colonne], avant[colonne], reason: colonne);
      }
      expect(await journal(), isEmpty);
    });

    test('US-47 CA-9 : annuler un blocage rend le module débloqué, comme avant', () async {
      final premier = await creerModuleValide(base, cours, 'Module 1');
      await modules.annulerChoix(await modules.bloquerALaMain(premier));
      expect(await etat(premier), 'debloque');
      expect((await lu(premier)).bloqueALaMain, isFalse);
      expect(await journal(), isEmpty);
    });
  });

  test('US-47 CA-6 : la série du jour mêle à tour de rôle les cartes nouvelles des modules débloqués', () async {
    final premier = await creerModuleValide(base, cours, 'Module 1');
    final deuxieme = await creerModuleValide(base, cours, 'Module 2');
    await modules.debloquerALaMain(deuxieme);
    final serie = await seances.serieDuJour(cours);
    expect([for (final c in serie.nouvelles) c.moduleId], [premier, deuxieme, premier, deuxieme, premier, deuxieme]);
  });
}
