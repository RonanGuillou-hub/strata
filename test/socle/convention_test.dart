// Convention de nommage des tests : chaque test commence par la référence de ce qu'il couvre,
// pour qu'une recherche sur « US-12 CA-2 » trouve le ou les tests de ce critère (T-03 CA-2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Référence attendue en tête du nom : story (T-xx ou US-xx), puis critère ou exigence
/// (CA-x, DT-xx, ENF-xx, RG-xx), puis « : » et une description.
final referenceAttendue = RegExp(r'^(T|US)-\d{2} (CA-\d+|DT-\d{2}|ENF-\d{2}|RG-\d{2}) : \S');

/// Noms des tests déclarés par `test('…'` ou `testWidgets('…'` dans un fichier.
final declarationDeTest = RegExp(r"""\b(?:test|testWidgets)\(\s*'([^']*)'""");

Iterable<File> fichiersDeTests() => ['test', 'integration_test']
    .map(Directory.new)
    .where((dossier) => dossier.existsSync())
    .expand((dossier) => dossier.listSync(recursive: true))
    .whereType<File>()
    .where((fichier) => fichier.path.endsWith('_test.dart'));

void main() {
  test('T-03 CA-2 : chaque test porte la référence de la story et du critère qu’il couvre', () {
    final noms = <String>[];
    final fautifs = <String>[];
    for (final fichier in fichiersDeTests()) {
      final code = fichier
          .readAsLinesSync()
          .where((ligne) => !ligne.trimLeft().startsWith('//'))
          .join('\n');
      for (final declaration in declarationDeTest.allMatches(code)) {
        final nom = declaration.group(1)!;
        noms.add(nom);
        if (!referenceAttendue.hasMatch(nom)) fautifs.add('${fichier.path} : « $nom »');
      }
    }
    expect(noms, isNotEmpty, reason: 'aucun test trouvé');
    expect(fautifs, isEmpty, reason: 'tests sans référence en tête de nom (ex. « US-12 CA-2 : … »)');
  });
}
