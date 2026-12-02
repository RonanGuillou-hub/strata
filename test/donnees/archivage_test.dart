// US-32 : archiver et réactiver un module ; US-36 : un cours ; côté données. Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';

import '../aides/cours_revisable.dart';

final maintenant = DateTime(2026, 11, 29, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late DepotCours depotCours;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base, horloge: () => maintenant);
    depotCours = DepotCours(base);
    cours = (await depotCours.creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  Future<List<String>> noms() async => [for (final m in await modules.lister(cours)) m.nom];
  Future<String> etat(int id) async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [id])).single['etat_progression']! as String;

  /// Une séance a eu lieu dans le cours : la progression prend le relais du déblocage de départ.
  Future<void> seanceFaite() =>
      base.insert('seance', {'cours_id': cours, 'date_jour': '2026-11-28', 'nb_cartes_prevues': 0});

  group('US-32 : archiver un module', () {
    test('US-32 CA-3 : un module archivé sort de la liste, de la série du jour et de la rétention du cours', () async {
      final a = await creerModuleValide(base, cours, 'Régression');
      final b = await creerModuleValide(base, cours, 'Classification');
      await modules.archiver(a);
      expect(await noms(), ['Classification']);
      final serie = await DepotSeances(base, horloge: () => maintenant).serieDuJour(cours);
      final duModule = await base.query('carte', columns: ['carte_id'], where: 'module_id = ?', whereArgs: [a]);
      expect(serie.ids.toSet().intersection({for (final l in duModule) l['carte_id']! as int}), isEmpty);
      expect((await retentionsDe(base, cours)).keys, isNot(contains(a)));
      expect([for (final m in await modules.listerArchives(cours)) m.id], [a]);
      expect(b, isNot(a));
      final ligne = (await base.query('module', where: 'module_id = ?', whereArgs: [a])).single;
      expect(ligne['archive'], 1);
      expect(ligne['date_archivage'], isNotNull);
    });

    test(
      'US-32 CA-4 : les cartes déjà dans la série de la séance en cours y restent, puis ne reviennent plus',
      () async {
        final a = await creerModuleValide(base, cours, 'Régression');
        final seances = DepotSeances(base, horloge: () => maintenant);
        final serie = await seances.serieDuJour(cours);
        await seances.commencer(cours, serie);
        await modules.archiver(a);
        final enCours = await seances.seanceDuJour(cours);
        expect(enCours!.serie, serie.ids, reason: 'la série enregistrée ne change pas');
        expect(enCours.restantes.ids.toSet(), serie.ids.toSet(), reason: 'ses cartes restent à réviser dans la séance');
        expect((await seances.serieDuJour(cours)).ids, isEmpty, reason: 'plus reprogrammées ensuite');
      },
    );

    test('US-32 CA-5 : après une séance, archiver un module non bloqué débloque le suivant, au journal', () async {
      final a = await creerModuleValide(base, cours, 'Régression');
      final b = await creerModuleValide(base, cours, 'Classification');
      final c = await creerModuleValide(base, cours, 'Arbres');
      await seanceFaite();
      expect([await etat(a), await etat(b), await etat(c)], ['debloque', 'bloque', 'bloque']);
      await modules.archiver(a);
      expect(await etat(b), 'debloque', reason: 'il prend la place du module archivé');
      expect(await etat(c), 'bloque');
      final journal = (await base.query('changement_etat')).single;
      expect([journal['module_id'], journal['ancien_etat'], journal['nouvel_etat']], [b, 'bloque', 'debloque']);
    });

    test('US-32 CA-5 : archiver un module bloqué ne débloque rien', () async {
      await creerModuleValide(base, cours, 'Régression');
      final b = await creerModuleValide(base, cours, 'Classification');
      final c = await creerModuleValide(base, cours, 'Arbres');
      await seanceFaite();
      await modules.archiver(b);
      expect(await etat(c), 'bloque');
      expect(await base.query('changement_etat'), isEmpty);
    });

    test('US-32 CA-7 : réactivé, le module reprend sa place, et le suivant reste débloqué', () async {
      final a = await creerModuleValide(base, cours, 'Régression');
      final b = await creerModuleValide(base, cours, 'Classification');
      await creerModuleValide(base, cours, 'Arbres');
      await seanceFaite();
      await modules.archiver(a);
      await modules.reactiver(a);
      expect(await noms(), ['Régression', 'Classification', 'Arbres']);
      expect(await etat(b), 'debloque', reason: 'on ne retire jamais un déblocage');
      expect(await modules.listerArchives(cours), isEmpty);
      final ligne = (await base.query('module', where: 'module_id = ?', whereArgs: [a])).single;
      expect([ligne['archive'], ligne['date_archivage']], [0, null]);
    });

    test('US-32 CA-7 : un module archivé garde sa place, même quand on déplace ou ajoute les autres', () async {
      final a = await modules.creer(coursId: cours, nom: 'A');
      final b = await modules.creer(coursId: cours, nom: 'B');
      await modules.creer(coursId: cours, nom: 'C');
      await modules.archiver(b.id);
      await modules.deplacer(a.id, 1);
      expect(await noms(), ['C', 'A']);
      await modules.creer(coursId: cours, nom: 'D');
      await modules.reactiver(b.id);
      expect(await noms(), ['C', 'B', 'A', 'D'], reason: 'B reprend sa place, entre les rangs de C et de A');
    });

    test('US-32 CA-8 : le nom d’un module archivé reste pris dans le cours, et le refus le dit', () async {
      final a = await modules.creer(coursId: cours, nom: 'Régression');
      await modules.archiver(a.id);
      await expectLater(
        modules.creer(coursId: cours, nom: 'régression '),
        throwsA(isA<NomDejaPris>().having((e) => e.archive, 'archivé', isTrue)),
      );
      final b = await modules.creer(coursId: cours, nom: 'Arbres');
      await expectLater(
        modules.renommer(b.id, 'Régression'),
        throwsA(isA<NomDejaPris>().having((e) => e.archive, 'archivé', isTrue)),
      );
    });
  });

  group('US-36 : archiver un cours', () {
    test('US-36 CA-2 : un cours archivé sort de la liste des cours ; ses séances restent dans le fil', () async {
      final python = await depotCours.creer(nom: 'Python');
      await base.insert('seance', {
        'cours_id': cours,
        'date_jour': '2026-11-28',
        'nb_cartes_prevues': 1,
        'nb_cartes_revisees': 1,
        'comptee': 1,
      });
      await depotCours.archiver(cours);
      expect([for (final c in await depotCours.lister()) c.nom], ['Python']);
      expect([for (final c in await depotCours.listerArchives()) c.nom], ['Machine learning']);
      final fil = await DepotSeances(base, horloge: () => maintenant).fil();
      expect([for (final s in fil) s.cours], ['Machine learning']);
      expect(python.id, isNot(cours));
    });

    test('US-36 CA-3 : réactivé, le cours revient avec ses modules, un module archivé à part le restant', () async {
      final a = await creerModuleValide(base, cours, 'Régression');
      await creerModuleValide(base, cours, 'Classification');
      await modules.archiver(a);
      await depotCours.archiver(cours);
      await depotCours.reactiver(cours);
      expect([for (final c in await depotCours.lister()) c.nom], ['Machine learning']);
      expect(await noms(), ['Classification']);
      expect([for (final m in await modules.listerArchives(cours)) m.nom], ['Régression']);
    });

    test('US-36 CA-4 : le nom d’un cours archivé reste pris, et le refus le dit', () async {
      await depotCours.archiver(cours);
      await expectLater(
        depotCours.creer(nom: 'machine learning'),
        throwsA(isA<NomDejaPris>().having((e) => e.archive, 'archivé', isTrue)),
      );
      final autre = await depotCours.creer(nom: 'Python');
      await expectLater(
        depotCours.modifier(autre.id, nom: 'Machine learning'),
        throwsA(isA<NomDejaPris>().having((e) => e.archive, 'archivé', isTrue)),
      );
      await expectLater(
        depotCours.creer(nom: 'Python'),
        throwsA(isA<NomDejaPris>().having((e) => e.archive, 'archivé', isFalse)),
      );
    });
  });
}
