// US-01 : créer un cours ; US-25 : le modifier ; côté données (DepotCours). Base en mémoire sur le PC (sqflite_common_ffi).
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';

import '../aides/cours_revisable.dart';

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

  test('US-71 CA-4 : les cours sont listés dans l’ordre de leur création, archivés compris', () async {
    for (final nom in ['statistiques', 'Python', 'Anglais']) {
      await depot.creer(nom: nom);
    }
    expect((await depot.lister()).map((c) => c.nom), ['statistiques', 'Python', 'Anglais']);
    for (final c in await depot.lister()) {
      await depot.archiver(c.id);
    }
    expect((await depot.listerArchives()).map((c) => c.nom), ['statistiques', 'Python', 'Anglais']);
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

  group('US-25 : modifier un cours', () {
    test('US-25 CA-6 : le nom, la description et l’origine sont enregistrés, sans espaces superflus', () async {
      final cours = await depot.creer(nom: 'Python', description: 'Bases', origine: 'Un livre');
      final modifie = await depot.modifier(cours.id, nom: ' Python avancé ', description: ' Objets ', origine: '  ');
      expect(modifie.nom, 'Python avancé');
      expect(modifie.description, 'Objets');
      expect(modifie.origine, isNull, reason: 'une origine vidée est enregistrée vide');
      expect((await depot.lister()).single.nom, 'Python avancé');
    });

    test('US-25 CA-4 : un nom vide ou pris par un autre cours est refusé, sans rien changer', () async {
      final python = await depot.creer(nom: 'Python');
      await depot.creer(nom: 'SQL');
      await expectLater(depot.modifier(python.id, nom: '   '), throwsA(isA<NomVide>()));
      await expectLater(depot.modifier(python.id, nom: ' sql '), throwsA(isA<NomDejaPris>()));
      expect((await depot.lire(python.id)).nom, 'Python');
    });

    test('US-25 CA-4 : garder son propre nom, ou n’en changer que les majuscules, est permis', () async {
      final python = await depot.creer(nom: 'python');
      expect((await depot.modifier(python.id, nom: 'python', description: 'Bases')).description, 'Bases');
      expect((await depot.modifier(python.id, nom: 'Python')).nom, 'Python');
    });

    test('US-25 CA-5 : un cours dont un module est validé reste modifiable', () async {
      final cours = await depot.creer(nom: 'Python');
      await creerModuleValide(base, cours.id, 'Bases');
      expect((await depot.modifier(cours.id, nom: 'Python 3')).nom, 'Python 3');
    });

    test('US-25 CA-2 : la fiche lit la date de création du cours', () async {
      final avant = DateTime.now().millisecondsSinceEpoch;
      final cours = await depot.creer(nom: 'Python');
      final apres = DateTime.now().millisecondsSinceEpoch;
      final lu = await depot.lire(cours.id);
      expect(lu.creation, isNotNull);
      expect(lu.creation!.millisecondsSinceEpoch, inInclusiveRange(avant, apres));
    });
  });
}
