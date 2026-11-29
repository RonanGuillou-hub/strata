// US-03 et US-04 : enregistrer et retirer les ressources d'un module avec leurs sections (DepotRessources). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';

RessourceLue lue(String nom, {String type = 'pdf', int sections = 2}) => RessourceLue(
  codeType: type,
  nomFichier: nom,
  contenu: 'Texte de $nom',
  sections: [
    for (var i = 1; i <= sections; i++) SectionLue(rang: i, niveau: 1, titre: 'Section $i', contenu: 'Contenu $i'),
  ],
);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotRessources depot;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotRessources(base);
    final cours = await DepotCours(base).creer(nom: 'Python');
    module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Preprocessing')).id;
  });
  tearDown(() => base.close());

  test('US-03 CA-3 : une ressource lue est enregistrée avec ses sections, son titre est le nom du fichier', () async {
    final r = await depot.ajouter(module, lue('Preprocessing with sklearn.pdf', sections: 12));
    expect(r.titre, 'Preprocessing with sklearn.pdf');
    expect(r.codeType, 'pdf');
    expect(r.nbSections, 12);
    final sections = await base.query('section', where: 'ressource_id = ?', whereArgs: [r.id], orderBy: 'rang');
    expect([for (final s in sections) s['titre']], [for (var i = 1; i <= 12; i++) 'Section $i']);
    final ligne = (await base.query('ressource', where: 'ressource_id = ?', whereArgs: [r.id])).single;
    expect(ligne['nom_fichier'], 'Preprocessing with sklearn.pdf');
    expect(ligne['contenu'], 'Texte de Preprocessing with sklearn.pdf');
  });

  test(
    'US-03 CA-10 : les ressources d’un module se listent dans l’ordre d’ajout, avec leur type et leurs sections',
    () async {
      await depot.ajouter(module, lue('03-Preprocessing.ipynb', type: 'notebook', sections: 11));
      await depot.ajouter(module, lue('Preprocessing.pdf', sections: 12));
      final liste = await depot.lister(module);
      expect(
        [for (final r in liste) (r.titre, r.codeType, r.libelleType, r.nbSections)],
        [('03-Preprocessing.ipynb', 'notebook', 'Notebook', 11), ('Preprocessing.pdf', 'pdf', 'PDF', 12)],
      );
    },
  );

  test('US-03 CA-8 : un fichier déjà présent dans le module est refusé (RG-52)', () async {
    await depot.ajouter(module, lue('cours.pdf'));
    await expectLater(depot.ajouter(module, lue('cours.pdf')), throwsA(isA<DejaDansLeModule>()));
    await expectLater(
      depot.ajouter(module, lue('COURS.PDF')),
      throwsA(isA<DejaDansLeModule>()),
      reason: 'casse ignorée',
    );
    expect(await depot.lister(module), hasLength(1));
  });

  test('US-03 CA-8 : le même fichier peut servir à un autre module', () async {
    final cours = await DepotCours(base).creer(nom: 'Autre');
    final autre = (await DepotModules(base).creer(coursId: cours.id, nom: 'Autre module')).id;
    await depot.ajouter(module, lue('cours.pdf'));
    await depot.ajouter(autre, lue('cours.pdf'));
    expect(await depot.lister(autre), hasLength(1));
  });

  test('US-03 CA-8 : le refus est vérifié avant la lecture, d’après le nom du fichier', () async {
    await depot.ajouter(module, lue('cours.pdf'));
    expect(await depot.dejaPresent(module, 'Cours.pdf'), isTrue);
    expect(await depot.dejaPresent(module, 'autre.pdf'), isFalse);
  });

  test('US-03 CA-11 : un module généré ou validé n’accepte plus de ressource (RG-06)', () async {
    for (final etat in ['genere', 'valide']) {
      await base.update('module', {'etat_preparation': etat}, where: 'module_id = ?', whereArgs: [module]);
      await expectLater(depot.ajouter(module, lue('cours-$etat.pdf')), throwsA(isA<ModuleFige>()), reason: etat);
    }
    expect(await depot.lister(module), isEmpty);
  });

  test('US-04 CA-1 : une ressource retirée disparaît avec ses sections et ne sert plus à la génération', () async {
    final notebook = await depot.ajouter(module, lue('03-Preprocessing.ipynb', type: 'notebook', sections: 3));
    final pdf = await depot.ajouter(module, lue('Preprocessing.pdf', sections: 2));
    await depot.retirer(module, notebook.id);
    expect([for (final r in await depot.lister(module)) r.titre], ['Preprocessing.pdf']);
    expect(await base.query('section', where: 'ressource_id = ?', whereArgs: [notebook.id]), isEmpty);
    final aGenerer = await DepotGenerations(base).sections(module);
    expect(aGenerer, hasLength(2), reason: 'seules les sections du PDF restent');
    expect(await base.query('section', where: 'ressource_id = ?', whereArgs: [pdf.id]), hasLength(2));
  });

  test('US-04 CA-2 : une ressource d’un module généré ou validé ne se retire pas (RG-06)', () async {
    final r = await depot.ajouter(module, lue('cours.pdf'));
    for (final etat in ['genere', 'valide']) {
      await base.update('module', {'etat_preparation': etat}, where: 'module_id = ?', whereArgs: [module]);
      await expectLater(depot.retirer(module, r.id), throwsA(isA<ModuleFige>()), reason: etat);
    }
    expect(await depot.lister(module), hasLength(1));
  });
}
