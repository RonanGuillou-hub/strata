// US-58 : le rythme d'un cours de langue, côté série du jour et charge prévue. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/regles/charge_prevue.dart';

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

  Future<void> reglerMots(int n) async =>
      cours.enregistrerReglages(coursId, (await cours.lire(coursId)).copie(motsChoisis: n));

  /// Un mot et ses deux cartes acceptées ; rend leurs identifiants, dans l'ordre de l'échelle.
  Future<List<int>> mot(String texte) async {
    final m = await DepotMots(base).ajouter(module, texte);
    final depot = DepotGenerations(base);
    final g = await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot');
    await depot.terminer(
      g,
      serviceIa: 'claude-sonnet-5-5',
      cartes: [
        for (final type in ['reconnaissance', 'sens'])
          CarteGeneree(
            motId: m.id,
            type: type,
            question: '$texte $type ?',
            reponse: 'r',
            palier: 'simple',
            propositions: null,
            eclaircissement: 'e',
          ),
      ],
    );
    final ids = [
      for (final l in await base.query('carte', where: 'ressource_id = ?', whereArgs: [m.id], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
    for (final id in ids) {
      await DepotVerification(base).accepter(id);
    }
    return ids;
  }

  Future<void> viderAutres() => base.delete('carte', where: 'module_id = ?', whereArgs: [module]);

  List<DateTime> echues(int n) => List.filled(n, midi.subtract(const Duration(days: 1)));

  test('US-58 CA-1 : 10 mots nouveaux par jour au départ, le choix est enregistré', () async {
    expect((await cours.lire(coursId)).motsParJour, 10);
    await reglerMots(4);
    expect((await cours.lire(coursId)).motsParJour, 4);
  });

  test('US-58 CA-2 : au plus ce nombre de mots, une carte par mot', () async {
    await viderAutres();
    final mots = [for (var i = 0; i < 4; i++) await mot('mot$i')];
    await reglerMots(3);
    expect((await seances.serieDuJour(coursId)).ids, [for (final m in mots.take(3)) m.first]);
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
    await reglerMots(2);
    expect((await seances.serieDuJour(coursId)).ids, [commence.last, nouveaux[0].first, nouveaux[1].first]);
  });

  test('US-58 CA-3 : la série prend toutes les cartes à revoir, puis les nouvelles', () async {
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(45));
    final s = await seances.serieDuJour(coursId);
    expect((s.aRevoir.length, s.nouvelles.length), (45, 10));
  });

  test('US-58 CA-3 : 100 cartes au plus ; une séance de plus prend ce qui reste à revoir', () async {
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(130));
    final s = await seances.serieDuJour(coursId);
    expect((s.aRevoir.length, s.nouvelles.length), (100, 0));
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

  test('US-58 CA-4 : la charge prévue, et quand elle déborde de la série', () {
    expect(const ChargePrevue(3).duree, 'moins de 5 min');
    expect(const ChargePrevue(10).duree, 'environ 15 min');
    expect(const ChargePrevue(30).duree, 'environ 40 min');
    expect(const ChargePrevue(10).deborde, isFalse);
    expect(const ChargePrevue(11).deborde, isTrue);
  });

  test('US-58 CA-6 : un cours de ressources garde ses 20 cartes, dont 10 nouvelles', () async {
    await cours.reglerLangueApprise(coursId, null);
    await reglerMots(30);
    await reglerCartes(base, module, nouvelles: 25, echeances: echues(45));
    expect((await seances.serieDuJour(coursId)).taille, 20);
    await reglerCartes(base, module, nouvelles: 25);
    expect((await seances.serieDuJour(coursId)).taille, 10);
  });
}
