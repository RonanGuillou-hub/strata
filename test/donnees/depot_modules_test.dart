// US-02 : créer et ordonner les modules d'un cours, côté données (DepotModules). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules depot;
  late int python;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotModules(base);
    python = (await DepotCours(base).creer(nom: 'Python')).id;
  });
  tearDown(() => base.close());

  Future<List<String>> noms() async => [for (final m in await depot.lister(python)) m.nom];
  Future<Map<String, EtatProgression>> progression() async => {
    for (final m in await depot.lister(python)) m.nom: m.etatProgression,
  };

  /// Passe un module à un autre état de préparation, comme le feront la génération (US-05) et la validation (US-09).
  Future<void> marquer(String nom, String etat) =>
      base.update('module', {'etat_preparation': etat}, where: 'nom = ?', whereArgs: [nom]);

  Future<void> creer(List<String> liste) async {
    for (final nom in liste) {
      await depot.creer(coursId: python, nom: nom);
    }
  }

  test('US-02 CA-1 : un module créé s’ajoute à la fin de la liste, « en préparation »', () async {
    await creer(['Bases', 'Fonctions']);
    final module = await depot.creer(coursId: python, nom: '  Classes  ');
    expect(module.nom, 'Classes', reason: 'espaces superflus retirés');
    expect(await noms(), ['Bases', 'Fonctions', 'Classes']);
    expect((await depot.lister(python)).every((m) => m.etatPreparation == EtatPreparation.enPreparation), isTrue);
  });

  test('US-02 CA-1 : le nom est obligatoire et unique dans le cours, aux majuscules et aux espaces près', () async {
    await creer(['Bases']);
    for (final nom in ['Bases', ' bases ']) {
      await expectLater(
        depot.creer(coursId: python, nom: nom),
        throwsA(isA<NomDejaPris>()),
        reason: nom,
      );
    }
    await expectLater(depot.creer(coursId: python, nom: '  '), throwsA(isA<NomVide>()));
    // Le même nom reste possible dans un autre cours.
    final sql = (await DepotCours(base).creer(nom: 'SQL')).id;
    await depot.creer(coursId: sql, nom: 'Bases');
    expect(await noms(), ['Bases']);
  });

  test('US-02 CA-2 : le premier module est débloqué d’office, les suivants sont bloqués', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    expect(await progression(), {
      'Bases': EtatProgression.debloque,
      'Fonctions': EtatProgression.bloque,
      'Classes': EtatProgression.bloque,
    });
    final date = (await base.query('module', where: "nom = 'Bases'")).single['date_deblocage'];
    expect(date, isNotNull, reason: 'date de déblocage notée');
  });

  test('US-02 CA-2 : tant que le premier module est en préparation, le déblocage suit l’ordre', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    final classes = (await depot.lister(python)).last;
    await depot.deplacer(classes.id, 0);
    expect(await noms(), ['Classes', 'Bases', 'Fonctions']);
    expect(await progression(), {
      'Classes': EtatProgression.debloque,
      'Bases': EtatProgression.bloque,
      'Fonctions': EtatProgression.bloque,
    });
    final date = (await base.query('module', where: "nom = 'Bases'")).single['date_deblocage'];
    expect(date, isNull, reason: 'déblocage retiré au module redevenu bloqué');
  });

  test('US-02 CA-3 : un module en préparation se renomme et change de place', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    final fonctions = (await depot.lister(python))[1];
    await depot.renommer(fonctions.id, 'Les fonctions');
    await depot.deplacer(fonctions.id, 2);
    expect(await noms(), ['Bases', 'Classes', 'Les fonctions']);
    expect([for (final m in await depot.lister(python)) m.rang], [1, 2, 3], reason: 'rangs suivis, sans trou');
    await expectLater(depot.renommer(fonctions.id, 'bases'), throwsA(isA<NomDejaPris>()));
    await depot.renommer(fonctions.id, 'LES FONCTIONS');
    expect((await noms()).last, 'LES FONCTIONS', reason: 'changer la casse de son propre nom est permis');
  });

  test('US-02 CA-3 : un module en préparation ne passe pas avant un module généré ou validé', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await marquer('Bases', 'valide');
    await marquer('Fonctions', 'genere');
    final classes = (await depot.lister(python)).last;
    for (final place in [0, 1]) {
      await expectLater(depot.deplacer(classes.id, place), throwsA(isA<PlaceInterdite>()), reason: 'place $place');
    }
    expect(await noms(), ['Bases', 'Fonctions', 'Classes']);
  });

  test('US-02 CA-4 : un module généré ou validé ne se renomme ni ne se déplace', () async {
    await creer(['Bases', 'Fonctions']);
    await marquer('Bases', 'genere');
    await marquer('Fonctions', 'valide');
    for (final m in await depot.lister(python)) {
      expect(m.modifiable, isFalse, reason: m.nom);
      await expectLater(depot.renommer(m.id, 'Autre'), throwsA(isA<ModuleFige>()), reason: m.nom);
      await expectLater(depot.deplacer(m.id, 1), throwsA(isA<ModuleFige>()), reason: m.nom);
    }
  });

  test('US-02 CA-5 : aucune action ne supprime un module (RG-14)', () async {
    // Le dépôt n'offre ni suppression ni archivage (V2-04).
    await creer(['Bases']);
    final id = (await depot.lister(python)).single.id;
    expect(() => (depot as dynamic).supprimer(id), throwsNoSuchMethodError);
    expect(() => (depot as dynamic).archiver(id), throwsNoSuchMethodError);
    expect(await noms(), ['Bases']);
  });

  test(
    'US-02 CA-7 : chaque module donne son nombre de cartes : à vérifier s’il est généré, acceptées s’il est validé',
    () async {
      await creer(['Bases', 'Fonctions', 'Classes']);
      await marquer('Bases', 'valide');
      await marquer('Fonctions', 'genere');
      final modules = {for (final m in await depot.lister(python)) m.nom: m.id};
      final ressource = await base.insert('ressource', {
        'module_id': modules['Bases'],
        'type_ressource_id': 1,
        'titre': 'Cours',
        'contenu': 'texte',
      });
      final generation = await base.insert('generation', {
        'module_id': modules['Bases'],
        'consigne_id': 1,
        'service_ia': 'essai',
      });
      Future<void> carte(String module, String decision) => base.insert('carte', {
        'module_id': modules[module],
        'ressource_id': ressource,
        'generation_id': generation,
        'type_carte_id': 1,
        'question': 'q',
        'reponse': 'r',
        'palier': 'simple',
        'eclaircissement': 'e',
        'decision': decision,
        if (decision == 'rejetee') 'motif_rejet_id': 1,
      });
      for (final d in ['acceptee', 'acceptee', 'rejetee']) {
        await carte('Bases', d);
      }
      for (final d in ['a_verifier', 'a_verifier', 'acceptee']) {
        await carte('Fonctions', d);
      }
      final liste = {for (final m in await depot.lister(python)) m.nom: m};
      expect(liste['Bases']!.nbCartes, 2, reason: 'module validé : cartes acceptées');
      expect(liste['Fonctions']!.nbCartes, 2, reason: 'module généré : cartes à vérifier');
      expect(liste['Classes']!.nbCartes, 0);
    },
  );
}
