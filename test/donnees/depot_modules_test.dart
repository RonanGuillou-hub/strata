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

  /// Valide les modules [noms] (sans cartes : ils comptent, comme un module validé qui en a), puis recalcule.
  Future<void> valider(List<String> noms) async {
    for (final nom in noms) {
      await marquer(nom, 'valide');
    }
    await ajusterDeblocage(base, python);
  }

  test('US-02 CA-2 : le premier module validé est débloqué d’office, les suivants sont bloqués', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await valider(['Bases', 'Fonctions', 'Classes']);
    expect(await progression(), {
      'Bases': EtatProgression.debloque,
      'Fonctions': EtatProgression.bloque,
      'Classes': EtatProgression.bloque,
    });
    final date = (await base.query('module', where: "nom = 'Bases'")).single['date_deblocage'];
    expect(date, isNotNull, reason: 'date de déblocage notée');
  });

  test('US-80 CA-3 : un module non validé est sauté ; le premier module validé est débloqué', () async {
    await creer(['Bases', 'Fonctions', 'Classes', 'Fichiers']);
    await marquer('Fonctions', 'genere');
    await valider(['Classes', 'Fichiers']);
    expect(await progression(), {
      'Bases': EtatProgression.bloque,
      'Fonctions': EtatProgression.bloque,
      'Classes': EtatProgression.debloque,
      'Fichiers': EtatProgression.bloque,
    }, reason: 'cas vu le 14/12 : un module en préparation en tête bloquait le module validé');
  });

  test('US-80 CA-1 : un module ni bloqué ni archivé se déplace à n’importe quelle place', () async {
    await creer(['Bases', 'Fonctions', 'Classes', 'Fichiers']);
    await valider(['Bases']);
    await marquer('Fonctions', 'genere');
    final liste = await depot.lister(python);
    await depot.deplacer(liste[3].id, 0); // en préparation, devant un module validé
    expect(await noms(), ['Fichiers', 'Bases', 'Fonctions', 'Classes']);
    await depot.deplacer(liste[1].id, 3); // généré
    expect(await noms(), ['Fichiers', 'Bases', 'Classes', 'Fonctions']);
    await depot.deplacer(liste[0].id, 2); // validé et débloqué
    expect(await noms(), ['Fichiers', 'Classes', 'Bases', 'Fonctions']);
    expect([for (final m in await depot.lister(python)) m.rang], [1, 2, 3, 4], reason: 'rangs suivis, sans trou');
  });

  test('US-80 CA-1 : un module validé et bloqué ne se déplace pas ; les autres passent devant lui', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await valider(['Bases', 'Fonctions']);
    final liste = await depot.lister(python);
    expect([for (final m in liste) m.deplacable], [true, false, true]);
    await expectLater(depot.deplacer(liste[1].id, 0), throwsA(isA<ModuleImmobile>()));
    await depot.deplacer(liste[2].id, 0);
    expect(await noms(), ['Classes', 'Bases', 'Fonctions']);
  });

  test('US-80 CA-2 : un module débloqué le reste quand un autre passe devant lui', () async {
    await creer(['Bases', 'Fonctions']);
    await valider(['Bases']);
    await valider(['Fonctions']);
    final fonctions = (await depot.lister(python)).last;
    expect(fonctions.etatProgression, EtatProgression.bloque);
    await depot.debloquerALaMain(fonctions.id);
    await base.update('module', {'choix_manuel': null}, where: 'nom = ?', whereArgs: ['Fonctions']);
    final bases = (await depot.lister(python)).first;
    await depot.deplacer(bases.id, 1);
    expect(await noms(), ['Fonctions', 'Bases']);
    expect(await progression(), {
      'Fonctions': EtatProgression.debloque,
      'Bases': EtatProgression.debloque,
    }, reason: 'on ne perd jamais l’accès à un module ouvert');
  });

  test('US-80 CA-4 : un module se renomme quel que soit son état ; un nom pris est refusé', () async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await valider(['Bases', 'Fonctions']);
    await marquer('Classes', 'genere');
    for (final m in await depot.lister(python)) {
      await depot.renommer(m.id, '${m.nom} (2)');
    }
    expect(await noms(), ['Bases (2)', 'Fonctions (2)', 'Classes (2)']);
    final classes = (await depot.lister(python)).last;
    await expectLater(depot.renommer(classes.id, 'bases (2)'), throwsA(isA<NomDejaPris>()));
    await depot.renommer(classes.id, 'CLASSES (2)');
    expect((await noms()).last, 'CLASSES (2)', reason: 'changer la casse de son propre nom est permis');
  });

  test('US-02 CA-5 : aucune action ne supprime un module (RG-14)', () async {
    // Le dépôt n'offre pas de suppression ; un module s'archive (US-32, RG-14 du cahier 0.35).
    await creer(['Bases']);
    final id = (await depot.lister(python)).single.id;
    expect(() => (depot as dynamic).supprimer(id), throwsNoSuchMethodError);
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
