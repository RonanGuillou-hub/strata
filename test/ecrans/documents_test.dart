// US-98 : l'application dit « document », jamais « ressource » ; le code et la base gardent leurs noms.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('US-98 CA-1 : aucun texte de l’application ne dit « ressource »', () {
    final mot = RegExp(
      r"'[^']*\b(une|la|les|des|de|vos|ses|cette|aucune|quelles|\d) ressources?\b[^']*'",
      caseSensitive: false,
    );
    final trouves = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && !f.path.endsWith('consignes.dart'))
          for (final l in f.readAsLinesSync())
            if (!l.trimLeft().startsWith('//') && mot.hasMatch(l)) '${f.path} : ${l.trim()}',
    ];
    expect(trouves, isEmpty);
  });
}
