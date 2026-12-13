// US-65 : le type de cartes « À voix haute », et sa fabrication.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/valeurs_depart.dart';

import '../../tool/jeu_langue.dart';

void main() {
  sqfliteFfiInit();

  test(
    'US-65 CA-2 : le type « À voix haute » n’est pas coché au départ ; coché, ses exercices se fabriquent',
    () async {
      final base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
      await ajouterLangue(base, maintenant: DateTime(2026, 12, 14, 8));
      final depot = DepotCours(base);
      final alternes = (await depot.lister()).firstWhere((c) => c.nom == nomTypesAlternes);
      expect(alternes.typesCarte, typesDeDepart);
      expect(typesDeDepart, isNot(contains('lecture')));
      expect(typesDuMot.last.code, 'lecture', reason: 'le dernier échelon');

      Future<int> lectures() async => (await base.rawQuery(
        "SELECT 1 FROM carte c JOIN type_carte t USING (type_carte_id) JOIN module m USING (module_id) "
        "WHERE t.code = 'lecture' AND m.cours_id = ?",
        [alternes.id],
      )).length;
      expect(await lectures(), 0);
      await depot.enregistrerReglages(
        alternes.id,
        alternes.copie(alternerTypes: false, typesChoisis: () => [...typesDeDepart, 'lecture']),
      );
      expect(await lectures(), 6, reason: 'un par mot accepté');
      await base.close();
    },
  );
}
