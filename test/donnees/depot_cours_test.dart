// US-01 : créer un cours, côté données (DepotCours). Base en mémoire sur le PC (sqflite_common_ffi).
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
  });
  tearDown(() => base.close());

  test('US-01 CA-2 : un cours créé est enregistré et apparaît dans la liste des cours', () async {
    expect(await depot.lister(), isEmpty);
    final cours = await depot.creer(nom: '  Python  ');
    expect(cours.nom, 'Python', reason: 'espaces superflus retirés');
    expect((await depot.lister()).map((c) => c.nom), ['Python']);
    expect((await base.query('cours')).single['nom'], 'Python');
  });

  test('US-01 CA-2 : les cours sont listés par ordre alphabétique, sans tenir compte des majuscules', () async {
    for (final nom in ['statistiques', 'Python', 'Anglais']) {
      await depot.creer(nom: nom);
    }
    expect((await depot.lister()).map((c) => c.nom), ['Anglais', 'Python', 'statistiques']);
  });

  test('US-01 CA-3 : la description et l’origine sont enregistrées, ou laissées vides', () async {
    await depot.creer(nom: 'Python', description: ' Bases du langage ', origine: 'Un cours écrit');
    await depot.creer(nom: 'SQL', description: '   ', origine: '');
    final cours = {for (final c in await depot.lister()) c.nom: c};
    expect(cours['Python']!.description, 'Bases du langage');
    expect(cours['Python']!.origine, 'Un cours écrit');
    expect(cours['SQL']!.description, isNull);
    expect(cours['SQL']!.origine, isNull);
  });

  test('US-01 CA-4 : un nom déjà pris est refusé, sans tenir compte des majuscules ni des espaces', () async {
    await depot.creer(nom: 'Python');
    for (final nom in ['Python', 'python', ' PYTHON ']) {
      await expectLater(depot.creer(nom: nom), throwsA(isA<NomDejaPris>()), reason: nom);
    }
    expect(await depot.lister(), hasLength(1));
  });

  test('US-01 CA-5 : un nom vide ou fait d’espaces est refusé', () async {
    for (final nom in ['', '   ']) {
      await expectLater(depot.creer(nom: nom), throwsA(isA<NomVide>()), reason: '« $nom »');
    }
    expect(await depot.lister(), isEmpty);
  });
}
