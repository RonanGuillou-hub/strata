// US-17 : rétention, état de progression et déblocage des modules, lus et écrits dans la base. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;

import '../aides/cours_revisable.dart';

final maintenant = DateTime(2026, 11, 29, 8);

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
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  /// Les cartes du module, dans l'ordre : le QCM (poids 2), puis deux questions ouvertes (poids 1).
  Future<List<int>> cartesDe(int module) async => [
    for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
      l['carte_id']! as int,
  ];

  /// La carte est vue ; retenue durablement si [retenue] (prochaine révision dans 30 jours), sinon dans 3 jours.
  Future<void> memoriser(int carte, {bool retenue = true}) => base.update(
    'carte',
    {
      'etat_memorisation': 'revision',
      'date_revision': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      'date_echeance': maintenant.add(Duration(days: retenue ? 30 : 3)).toUtc().toIso8601String(),
      'stabilite': 30.0,
      'difficulte': 5.0,
    },
    where: 'carte_id = ?',
    whereArgs: [carte],
  );

  Future<String> etat(int module) async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_progression']! as String;

  Future<List<Map<String, Object?>>> journal() => base.query('changement_etat', orderBy: 'changement_etat_id');

  /// Une séance commence dans le cours : la progression prend le relais du déblocage de départ.
  Future<int> commencerSeance() async => seances.commencer(cours, await seances.serieDuJour(cours));

  Future<void> recalculer(int seance) => ajusterDeblocage(base, cours, seanceId: seance, quand: maintenant);

  test('US-17 CA-3 : la carte notée fait recalculer la rétention ; à 50 %, le suivant est débloqué (CA-4)', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final suivant = await creerModuleValide(base, cours, 'Linear regressions');
    final [qcm, ouverte, _] = await cartesDe(premier);
    await memoriser(qcm); // 2 sur 4 : 50 %
    final seance = await commencerSeance();
    expect(await etat(suivant), 'bloque', reason: 'rien ne change avant la carte notée');
    final carte = (await seances.cartes([ouverte])).single;
    // Même une carte ratée fait recalculer : la rétention reste à 50 %.
    await seances.repondreOuverte(seanceId: seance, carte: carte, etoiles: 1, duree: const Duration(seconds: 5));
    expect(await etat(suivant), 'debloque');
    final ligne = (await base.query('module', where: 'module_id = ?', whereArgs: [suivant])).single;
    expect(DateTime.parse(ligne['date_deblocage']! as String), maintenant.toUtc());
  });

  test('US-17 CA-8 : le déblocage va au journal, avec la séance pendant laquelle il a eu lieu', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final suivant = await creerModuleValide(base, cours, 'Linear regressions');
    await memoriser((await cartesDe(premier)).first);
    final seance = await commencerSeance();
    await recalculer(seance);
    final [ligne] = await journal();
    expect(
      [ligne['module_id'], ligne['seance_id'], ligne['ancien_etat'], ligne['nouvel_etat'], ligne['retention']],
      [suivant, seance, 'bloque', 'debloque', 0.0],
    );
    expect(DateTime.parse(ligne['date_creation']! as String), maintenant.toUtc());
  });

  test('US-17 CA-4 : sous 50 %, le suivant reste bloqué ; une fois débloqué, il le reste', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final suivant = await creerModuleValide(base, cours, 'Linear regressions');
    final [qcm, ouverte, _] = await cartesDe(premier);
    await memoriser(ouverte); // 1 sur 4 : 25 %
    await memoriser(qcm, retenue: false);
    final seance = await commencerSeance();
    await recalculer(seance);
    expect(await etat(suivant), 'bloque');
    expect(await journal(), isEmpty);
    await memoriser(qcm); // 3 sur 4
    await recalculer(seance);
    expect(await etat(suivant), 'debloque');
    await memoriser(qcm, retenue: false); // retombe à 25 %
    await recalculer(seance);
    expect(await etat(suivant), 'debloque', reason: 'le déblocage est définitif (RG-39)');
  });

  test('US-17 CA-5 : toutes les cartes vues et 80 % : le module devient maîtrisé, avec sa date', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final seance = await commencerSeance();
    for (final c in await cartesDe(premier)) {
      await memoriser(c);
    }
    await recalculer(seance);
    expect(await etat(premier), 'maitrise');
    final ligne = (await base.query('module', where: 'module_id = ?', whereArgs: [premier])).single;
    expect(DateTime.parse(ligne['date_premiere_maitrise']! as String), maintenant.toUtc());
    final [changement] = await journal();
    expect(
      [changement['ancien_etat'], changement['nouvel_etat'], changement['retention']],
      ['debloque', 'maitrise', 100.0],
    );
  });

  test('US-17 CA-5 : à 75 %, ou avec une carte jamais vue, le module n’est pas maîtrisé', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final [qcm, ouverte, derniere] = await cartesDe(premier);
    await memoriser(qcm);
    await memoriser(ouverte);
    final seance = await commencerSeance();
    await recalculer(seance); // 75 %, une carte jamais vue
    expect(await etat(premier), 'debloque');
    await memoriser(derniere, retenue: false); // toutes vues, 75 %
    await recalculer(seance);
    expect(await etat(premier), 'debloque');
  });

  test('US-17 CA-6 : maîtrisé, il passe à consolider sous 70 %, et redevient maîtrisé à 80 %', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final [qcm, ouverte, derniere] = await cartesDe(premier);
    final seance = await commencerSeance();
    for (final c in [qcm, ouverte, derniere]) {
      await memoriser(c);
    }
    await recalculer(seance);
    await memoriser(derniere, retenue: false); // 75 % : reste maîtrisé
    await recalculer(seance);
    expect(await etat(premier), 'maitrise');
    await memoriser(qcm, retenue: false); // 25 %
    await recalculer(seance);
    expect(await etat(premier), 'a_consolider');
    await memoriser(qcm); // 75 % : pas encore
    await recalculer(seance);
    expect(await etat(premier), 'a_consolider');
    await memoriser(derniere); // 100 %
    await recalculer(seance);
    expect(await etat(premier), 'maitrise');
    expect([for (final l in await journal()) l['nouvel_etat']], ['maitrise', 'a_consolider', 'maitrise']);
  });

  test('US-17 CA-7 : un module « sans carte » est sauté, le module qui le suit est débloqué', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final sansCarte = await creerModuleValide(base, cours, 'Linear regressions');
    final troisieme = await creerModuleValide(base, cours, 'Classification');
    await base.update(
      'carte',
      {'decision': 'rejetee', 'motif_rejet_id': 1},
      where: 'module_id = ?',
      whereArgs: [sansCarte],
    );
    await memoriser((await cartesDe(premier)).first);
    await recalculer(await commencerSeance());
    expect(await etat(sansCarte), 'bloque');
    expect(await etat(troisieme), 'debloque');
    expect((await retentionsDe(base, cours)).containsKey(sansCarte), isFalse, reason: 'pas de rétention');
  });

  test('US-17 CA-12 : un module validé derrière un module déjà à 50 % est débloqué aussitôt', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    await memoriser((await cartesDe(premier)).first);
    await recalculer(await commencerSeance());
    final nouveau = await creerModuleValide(base, cours, 'Linear regressions');
    expect(await etat(nouveau), 'debloque');
    final autre = await creerModuleValide(base, cours, 'Classification');
    expect(await etat(autre), 'bloque', reason: 'son précédent n’a aucune rétention');
  });

  test(
    'US-80 CA-3 : après une séance, un module en préparation est sauté ; le module validé qui suit est débloqué',
    () async {
      final premier = await creerModuleValide(base, cours, 'Preprocessing');
      await memoriser((await cartesDe(premier)).first);
      final seance = await commencerSeance();
      final enPreparation = await modules.creer(coursId: cours, nom: 'Linear regressions');
      final valide = await creerModuleValide(base, cours, 'Classification');
      await recalculer(seance);
      expect(await etat(enPreparation.id), 'bloque', reason: 'un module sans cartes n’ouvre rien');
      expect(await etat(valide), 'debloque');
    },
  );

  test('US-17 CA-12 : un module déplacé juste derrière un module déjà à 50 % est débloqué aussitôt', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    await memoriser((await cartesDe(premier)).first);
    final seance = await commencerSeance();
    final deuxieme = await creerModuleValide(base, cours, 'Linear regressions');
    final troisieme = await creerModuleValide(base, cours, 'Classification');
    await recalculer(seance);
    expect([await etat(deuxieme), await etat(troisieme)], ['debloque', 'bloque']);
    await modules.deplacer(deuxieme, 2); // US-80 : un module débloqué se déplace
    expect(await etat(troisieme), 'debloque');
    expect(await etat(deuxieme), 'debloque', reason: 'le déblocage est définitif (US-80 CA-2)');
  });
}
