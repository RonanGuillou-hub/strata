// « N à réviser aujourd'hui » sur la ligne d'un module, et sur celle de son cours qui en fait la somme.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/ecrans/accueil.dart';

import '../aides/cours_revisable.dart';

void main() {
  sqfliteFfiInit();
  final midi = DateTime(2026, 12, 10, 12);
  late Database base;
  late DepotSeances seances;
  late int coursId, module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    seances = DepotSeances(base, horloge: () => midi);
    coursId = (await DepotCours(base).creer(nom: 'Anglais')).id;
    module = await creerModuleValide(base, coursId, 'Semaine 1');
  });
  tearDown(() => base.close());

  Future<int> compte() async {
    final cours = await DepotCours(base).lire(coursId);
    final modules = await DepotModules(base, horloge: () => midi).lister(coursId);
    expect(CoursDuJour(cours: cours, modules: modules).aReviser, modules.single.cartesDuJour);
    return modules.single.cartesDuJour;
  }

  Future<int> reviser({int? combien}) async {
    final serie = await seances.serieDuJour(coursId);
    final id = await seances.commencer(coursId, serie);
    for (final c in (await seances.cartes(serie.ids)).take(combien ?? serie.taille)) {
      await seances.repondreOuverte(seanceId: id, carte: c, etoiles: 3, duree: Duration.zero);
    }
    if (combien == null) await seances.terminer(id);
    return id;
  }

  test('US-30 CA-1 : la séance du jour faite, les cartes nouvelles ne sont plus à réviser aujourd’hui', () async {
    await reglerCartes(base, module, nouvelles: 25);
    expect(await compte(), 10);
    await reviser();
    expect((await seances.serieDePlus(coursId)).taille, 15, reason: 'proposées en plus sur l’accueil');
    expect(await compte(), 0);
  });

  test('US-30 CA-1 : la séance du jour faite, les cartes à revoir encore dues restent comptées', () async {
    await reglerCartes(base, module, echeances: List.filled(23, midi.subtract(const Duration(days: 1))));
    expect(await compte(), 20);
    await reviser();
    expect(await compte(), 3);
  });

  test('US-30 CA-1 : une séance en pause compte ce qu’il en reste', () async {
    await reglerCartes(base, module, nouvelles: 25);
    await reviser(combien: 4);
    expect(await compte(), 6);
  });
}
