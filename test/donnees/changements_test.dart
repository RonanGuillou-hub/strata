// US-20 et US-16 : les changements d'état des modules, annoncés avec le verdict d'une carte et repris au bilan de
// la séance (maquette des changements d'état, validée le 30/11/2026). Base en mémoire.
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
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  Future<List<int>> cartesDe(int module) async => [
    for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
      l['carte_id']! as int,
  ];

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

  Future<int> commencerSeance() async => seances.commencer(cours, await seances.serieDuJour(cours));
  Future<void> recalculer(int seance) => ajusterDeblocage(base, cours, seanceId: seance, quand: maintenant);
  List<(String, EtatProgression)> lu(List<ChangementEtat> c) => [for (final x in c) (x.module, x.etat)];

  test('US-20 CA-1 : le verdict de la carte qui débloque le module suivant porte ce changement', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    await creerModuleValide(base, cours, 'Linear regressions');
    final [qcm, ouverte, _] = await cartesDe(premier);
    await memoriser(qcm); // 2 sur 4 : 50 %
    final seance = await commencerSeance();
    final carte = (await seances.cartes([ouverte])).single;
    final verdict = await seances.repondreOuverte(
      seanceId: seance,
      carte: carte,
      etoiles: 3,
      duree: const Duration(seconds: 5),
    );
    expect(lu(verdict.changements), [('Linear regressions', EtatProgression.debloque)]);
    expect(verdict.changements.single.phrase, 'Linear regressions débloqué');
  });

  test('US-20 CA-2 : sans changement, le verdict n’en porte aucun ; les mots de chaque état', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final seance = await commencerSeance();
    final carte = (await seances.cartes([(await cartesDe(premier)).last])).single;
    final verdict = await seances.repondreOuverte(
      seanceId: seance,
      carte: carte,
      etoiles: 1,
      duree: const Duration(seconds: 5),
    );
    expect(verdict.changements, isEmpty);
    expect(
      [for (final e in EtatProgression.values) ChangementEtat(module: 'M', etat: e).progres],
      [false, true, true, false],
      reason: 'le feu salue débloqué et maîtrisé, jamais « à consolider » (US-20 CA-4)',
    );
    expect(
      const ChangementEtat(module: 'Linear regressions', etat: EtatProgression.maitrise).phrase,
      'Linear regressions maîtrisé',
    );
    expect(
      const ChangementEtat(module: 'Preprocessing', etat: EtatProgression.aConsolider).phrase,
      'Preprocessing à consolider',
    );
  });

  test('US-16 CA-2 : la séance du jour reprend ses changements, dans l’ordre d’arrivée', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    await creerModuleValide(base, cours, 'Linear regressions');
    final seance = await commencerSeance();
    final [qcm, ouverte, derniere] = await cartesDe(premier);
    await memoriser(qcm);
    await recalculer(seance); // Linear regressions débloqué
    await memoriser(ouverte);
    await memoriser(derniere);
    await recalculer(seance); // Preprocessing maîtrisé
    expect(lu((await seances.seanceDuJour(cours))!.changements), [
      ('Linear regressions', EtatProgression.debloque),
      ('Preprocessing', EtatProgression.maitrise),
    ]);
  });

  test(
    'US-16 CA-4 : seul l’état de fin de séance compte ; un module revenu à son état de départ n’a pas de ligne',
    () async {
      final premier = await creerModuleValide(base, cours, 'Preprocessing');
      final [qcm, ouverte, derniere] = await cartesDe(premier);
      final veille = await commencerSeance();
      for (final c in [qcm, ouverte, derniere]) {
        await memoriser(c);
      }
      await recalculer(veille); // maîtrisé, dans une autre séance
      final seance = await base.insert('seance', {
        'cours_id': cours,
        'date_jour': '2026-11-30',
        'nb_cartes_prevues': 0,
      });
      await memoriser(qcm, retenue: false);
      await recalculer(seance); // à consolider
      await memoriser(qcm);
      await memoriser(derniere);
      await recalculer(seance); // de nouveau maîtrisé
      expect(await seances.changementsDe(seance), isEmpty);
      await memoriser(qcm, retenue: false);
      await recalculer(seance); // à consolider, pour de bon
      expect(lu(await seances.changementsDe(seance)), [('Preprocessing', EtatProgression.aConsolider)]);
    },
  );

  test('US-16 CA-3 : une séance sans changement n’en a aucun', () async {
    await creerModuleValide(base, cours, 'Preprocessing');
    await commencerSeance();
    expect((await seances.seanceDuJour(cours))!.changements, isEmpty);
  });
}
