// Remplit un module de cartes écrites à la main, pour n'y laisser que la place de [cartes] cartes : un module de mots
// prend 100 cartes au maximum, sans réglage (US-97 CA-9).
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/configuration.dart';

Future<void> laisserPlace(Database base, int moduleId, int cartes) async {
  final type = (await base.query('type_carte', where: "code = 'question_ouverte'")).single['type_carte_id'];
  final lot = base.batch();
  for (var i = cartes; i < plafondCartesMax; i++) {
    lot.insert('carte', {
      'module_id': moduleId,
      'origine': 'main',
      'type_carte_id': type,
      'question': 'Question $i',
      'reponse': 'Réponse $i',
      'palier': 'simple',
      'eclaircissement': '',
      'decision': 'acceptee',
    });
  }
  await lot.commit(noResult: true);
}
