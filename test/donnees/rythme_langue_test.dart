// US-58, revue par US-81 : le rythme d'un cours de langue, côté série du jour (cartes par jour, minimum de mots
// nouveaux, ordre des ajouts) et mise à jour du schéma. Base en mémoire, ou en fichier pour la mise à jour.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/cours_revisable.dart';

void main() {
  sqfliteFfiInit();
  final midi = DateTime(2026, 12, 10, 12);
  late Database base;
  late DepotCours cours;
  late DepotSeances seances;
  late int coursId, module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = DepotCours(base);
    seances = DepotSeances(base, horloge: () => midi);
    coursId = (await cours.reglerLangueApprise((await cours.creer(nom: 'Anglais')).id, 'en')).id;
    module = await creerModuleValide(base, coursId, 'Semaine 1');
  });
  tearDown(() => base.close());

  Future<void> reglerMots(int n, {int cartes = 30}) async =>
      cours.enregistrerReglages(coursId, (await cours.lire(coursId)).copie(motsChoisis: n, cartesChoisies: cartes));

  /// Des mots ajoutés ensemble, leurs cartes d'une même génération, acceptées ; rend, pour chaque mot, les
  /// identifiants de ses deux cartes, dans l'ordre de l'échelle.
  Future<List<List<int>>> lot(List<String> textes) async {
    final mots = [for (final texte in textes) await DepotMots(base).ajouter(module, texte)];
    final depot = DepotGenerations(base);
    final g = await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot');
    await depot.terminer(
      g,
      serviceIa: 'claude-sonnet-5-5',
      cartes: [
        for (final m in mots)
          for (final type in ['reconnaissance', 'sens'])
            CarteGeneree(
              motId: m.id,
              type: type,
              question: '${m.id} $type ?',
              reponse: 'r',
              palier: 'simple',
              propositions: null,
              eclaircissement: 'e',
            ),
      ],
    );
    final rendus = <List<int>>[];
    for (final m in mots) {
      final ids = [
        for (final l in await base.query('carte', where: 'ressource_id = ?', whereArgs: [m.id], orderBy: 'carte_id'))
          l['carte_id']! as int,
      ];
      for (final id in ids) {
        await DepotVerification(base).accepter(id);
      }
      rendus.add(ids);
    }
    return rendus;
  }

  /// Un mot seul, ajouté après les précédents.
  Future<List<int>> mot(String texte) async => (await lot([texte])).single;

  Future<void> viderAutres() => base.delete('carte', where: 'module_id = ?', whereArgs: [module]);

  List<DateTime> echues(int n) => List.filled(n, midi.subtract(const Duration(days: 1)));

  test('US-81 CA-1 : 30 cartes par jour et 3 mots nouveaux au moins au départ, les choix sont enregistrés', () async {
    final depart = await cours.lire(coursId);
    expect((depart.cartesParJour, depart.motsParJour), (30, 3));
    await reglerMots(4, cartes: 45);
    final choix = await cours.lire(coursId);
    expect((choix.cartesParJour, choix.motsParJour), (45, 4));
  });

  test('US-81 CA-2 : des mots nouveaux jusqu’aux cartes par jour, une carte par mot', () async {
    await viderAutres();
    final mots = await lot([for (var i = 0; i < 12; i++) 'mot$i']);
    await reglerMots(1, cartes: 10);
    expect((await seances.serieDuJour(coursId)).ids, [for (final m in mots.take(10)) m.first]);
  });

  test('US-81 CA-4 : les mots ajoutés le plus récemment d’abord, chaque ajout dans son ordre', () async {
    await viderAutres();
    final anciens = await lot(['a', 'b', 'c']);
    final seul = await mot('d');
    final recents = await lot(['e', 'f']);
    await reglerMots(1, cartes: 10);
    expect((await seances.serieDuJour(coursId)).ids, [
      for (final m in [...recents, seul, ...anciens]) m.first,
    ]);
  });

  test('US-58 CA-2 : la carte suivante d’un mot commencé vient avant et ne compte pas', () async {
    await viderAutres();
    final commence = await mot('bank');
    final nouveaux = [for (var i = 0; i < 3; i++) await mot('mot$i')];
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'date_revision': midi.subtract(const Duration(days: 8)).toUtc().toIso8601String(),
        'date_echeance': midi.add(const Duration(days: 12)).toUtc().toIso8601String(),
        'stabilite': 20.0,
        'difficulte': 5.0,
      },
      where: 'carte_id = ?',
      whereArgs: [commence.first],
    );
    await reglerMots(1, cartes: 10);
    expect((await seances.serieDuJour(coursId)).ids, [commence.last, for (final m in nouveaux.reversed) m.first]);
  });

  test('US-81 CA-3 : la série prend toutes les cartes à revoir, puis le minimum de mots nouveaux', () async {
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(45));
    final s = await seances.serieDuJour(coursId);
    expect((s.aRevoir.length, s.nouvelles.length), (45, 3));
  });

  test('US-81 CA-3 : 100 cartes à revoir au plus ; une séance de plus prend ce qui reste à revoir', () async {
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(130));
    final s = await seances.serieDuJour(coursId);
    expect((s.aRevoir.length, s.nouvelles.length), (100, 3));
    final id = await seances.commencer(coursId, s);
    for (final c in await seances.cartes(s.ids)) {
      await seances.repondreOuverte(seanceId: id, carte: c, etoiles: 3, duree: Duration.zero);
    }
    await seances.terminer(id);
    final plus = await seances.serieDePlus(coursId);
    expect((plus.aRevoir.length, plus.nouvelles.length), (30, 0));
  });

  test('US-58 CA-3 : sans carte à revoir, une séance de plus compte 20 cartes nouvelles', () async {
    await reglerCartes(base, module, nouvelles: 25);
    expect((await seances.serieDePlus(coursId)).taille, 20);
  });

  test('US-58 CA-6 : un cours de ressources garde ses 20 cartes, dont 10 nouvelles', () async {
    await cours.reglerLangueApprise(coursId, null);
    await reglerMots(30);
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(45));
    expect((await seances.serieDuJour(coursId)).taille, 20);
    await reglerCartes(base, module, nouvelles: 25);
    expect((await seances.serieDuJour(coursId)).taille, 10);
  });

  test('US-81 CA-7 : la mise à jour donne 30 cartes par jour et 3 mots au moins aux seuls cours de langue', () async {
    final dossier = await Directory.systemTemp.createTemp('strata_cartes_par_jour');
    addTearDown(() => dossier.delete(recursive: true));
    final chemin = p.join(dossier.path, 'strata.db');
    final ancienne = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin, version: 35);
    final langue = await ancienne.insert('cours', {'nom': 'Anglais', 'langue_apprise': 'en', 'mots_par_jour': 10});
    final autre = await ancienne.insert('cours', {'nom': 'Python'});
    await ancienne.close();
    final remise = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    final depot = DepotCours(remise);
    final l = await depot.lire(langue);
    expect((l.cartesChoisies, l.motsChoisis), (30, 3));
    final a = await depot.lire(autre);
    expect((a.cartesChoisies, a.motsChoisis), (null, null));
    await remise.close();
  });
}
