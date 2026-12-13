// T-20 : la partie « langue » du jeu d'essai (tool/jeu_langue.dart), qui sert à essayer une story sur le téléphone.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/valeurs_depart.dart' show exercicesMot, typesDuMot;
import 'package:strata/theme/couleurs_strata.dart';

import '../../tool/jeu_langue.dart';

void main() {
  sqfliteFfiInit();
  final matin = DateTime(2026, 12, 14, 8);
  late Database base;

  setUp(() async => base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath));
  tearDown(() => base.close());

  Future<int> cours(String nom) async => (await DepotCours(base).lister()).firstWhere((c) => c.nom == nom).id;

  /// Les types des cartes de la séance d'essai, dans l'ordre, le [jour] donné.
  Future<List<String>> seance([DateTime? jour]) async {
    final depot = DepotSeances(base, horloge: () => jour ?? matin.add(const Duration(hours: 2)));
    final serie = await depot.serieDuJour(await cours(nomSeanceEssai));
    final types = {
      for (final l in await base.rawQuery('SELECT carte_id, code FROM carte JOIN type_carte USING (type_carte_id)'))
        l['carte_id']: l['code']! as String,
    };
    return [for (final id in serie.ids) types[id]!];
  }

  test(
    'T-20 CA-1 : un mot à chaque échelon, les exercices, un sujet, un mot à vérifier, types alternés ou non',
    () async {
      await ajouterLangue(base, maintenant: matin);
      Future<List<Map<String, Object?>>> lire(String nom) async => base.rawQuery(
        '''
      SELECT r.titre, t.code, c.decision, c.origine FROM ressource r JOIN module m ON m.module_id = r.module_id
        LEFT JOIN carte c ON c.ressource_id = r.ressource_id LEFT JOIN type_carte t USING (type_carte_id)
      WHERE m.cours_id = ?''',
        [await cours(nom)],
      );
      final essai = await lire(nomSeanceEssai);
      expect(await seance(), containsAll([for (final t in typesDuMot) t.code]));
      expect({for (final l in essai) l['code']}, contains('phrase_a_completer'));
      final trous = essai.where((l) => l['code'] == 'phrase_a_trous').length;
      expect(trous, 8, reason: 'sans alternance, chaque mot a tous ses exercices');

      final alternes = await lire(nomTypesAlternes);
      final exercices = [
        for (final l in alternes)
          if (l['origine'] == 'exercice') l['code'],
      ];
      expect(exercices, hasLength(6), reason: 'un seul exercice par mot');
      expect(exercices.toSet(), {
        for (final e in exercicesMot)
          if (e.code != 'lecture') e.code, // pas coché au départ
      });
      expect(
        {
          for (final l in alternes)
            if (l['decision'] == 'a_verifier') l['titre'],
        },
        {'stubborn'},
      );
      expect(
        [
          for (final l in alternes)
            if (l['code'] == null) l['titre'],
        ],
        ['to whisper'],
      );
    },
  );

  test('T-20 CA-2 : la séance d’essai a une carte de chaque type, et vient en tête des cours', () async {
    await ajouterLangue(base, maintenant: matin);
    expect(await seance(), typesDeLaSeance);
    expect((await DepotCours(base).lister()).first.nom, nomSeanceEssai);
    expect(await seance(matin.add(const Duration(days: 1))), typesDeLaSeance, reason: 'essayée le lendemain');
  });

  test('T-20 CA-3 : le chargement ne vise que « Strata dev »', () {
    final lignes = File('scripts/charger-jeu-essai.sh').readAsLinesSync().where((l) => !l.trimLeft().startsWith('#'));
    final identifiants = {for (final m in RegExp(r'fr\.strata\.strata(\.\w+)?').allMatches(lignes.join('\n'))) m[0]};
    expect(identifiants, {'fr.strata.strata.debug'});
    expect(lignes.join('\n'), isNot(contains('uninstall')));
  });

  test('T-20 CA-5 : « Strata dev » est violette, « Strata » reste marine', () {
    expect(CouleursStrata.marine, const Color(0xFF001749));
    expect(File('scripts/charger-jeu-essai.sh').readAsStringSync(), contains('STRATA_COULEURS_TEST=true'));
    String fond(String version) =>
        RegExp('ic_launcher_background">(#[^<]+)<')
            .firstMatch(File('android/app/src/$version/res/values/colors.xml').readAsStringSync())![1]!;
    expect((fond('main'), fond('debug')), ('#FFFFFF', '#7B1FA2'));
    for (final f in ['scripts/diffuser.sh', 'scripts/installer-telephone.sh']) {
      expect(File(f).readAsStringSync(), isNot(contains('STRATA_COULEURS_TEST')));
    }
  });

  test('T-20 CA-4 : les types demandés ouvrent la séance ; un type inconnu est refusé', () async {
    await expectLater(ajouterLangue(base, maintenant: matin, enTete: ['dicte']), throwsArgumentError);
    await ajouterLangue(base, maintenant: matin, enTete: ['dictee', 'qcm']);
    expect((await seance()).take(3), ['dictee', 'qcm', 'reconnaissance']);
    expect(await seance(), unorderedEquals(typesDeLaSeance));
  });
}
