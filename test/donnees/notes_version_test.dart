// US-42 : les nouveautés de la version installée, tirées des notes de diffusion (retours du 18/12).
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/notes_version.dart';

void main() {
  test('US-42 CA-1 : les nouveautés sont les lignes « - » des notes, sans le conseil d’installation', () {
    const notes = '''Strata 1.6.0 (11) : chercher dans les cartes, flammes.
- Chercher dans les cartes : la loupe de l'onglet Cours.
- Des flammes à chaque jour de révision.
- Installez-la par-dessus la version précédente, sans désinstaller Strata.
''';
    expect(nouveautes(notes), [
      'Chercher dans les cartes : la loupe de l\'onglet Cours.',
      'Des flammes à chaque jour de révision.',
    ]);
    expect(nouveautes(''), isEmpty);
  });

  test('US-42 CA-1 : les notes de la version sont dans l’application', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await lireNouveautes(), isNotEmpty);
  });
}
