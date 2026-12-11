// US-64 : alterner les types de cartes d'un mot à l'autre. Règle pure.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/alternance.dart';

void main() {
  const tous = ['reconnaissance', 'sens', 'definition', 'formes', 'phrase_a_trous', 'dictee'];

  test('US-64 CA-2 : un mot a un seul type de chaque paire, l’autre au mot suivant', () {
    for (var mot = 1; mot <= 8; mot++) {
      final types = typesAlternes(tous, mot);
      expect(types, hasLength(4));
      expect(types, containsAll(['reconnaissance', 'formes']));
      expect(types.contains('sens'), isNot(types.contains('definition')));
      expect(types.contains('phrase_a_trous'), isNot(types.contains('dictee')));
      expect(types.contains('sens'), isNot(typesAlternes(tous, mot + 1).contains('sens')));
    }
    expect({for (var mot = 0; mot < 4; mot++) typesAlternes(tous, mot).join()}, hasLength(4));
    for (final t in ['sens', 'definition', 'phrase_a_trous', 'dictee']) {
      expect([for (var m = 0; m < 20; m++) typesAlternes(tous, m).contains(t)].where((x) => x), hasLength(10));
    }
  });

  test('US-64 CA-2 : un type décoché ne vient jamais ; seul de sa paire, il vaut pour tous les mots', () {
    for (var mot = 0; mot < 4; mot++) {
      expect(typesAlternes(['reconnaissance', 'sens', 'dictee'], mot), ['reconnaissance', 'sens', 'dictee']);
      expect(typesAlternes(['sens', 'definition'], mot), hasLength(1));
    }
  });

  test('US-54 CA-7 : avec la phrase à reconstruire, un mot n’a toujours qu’un exercice, à tour de rôle', () {
    const exercices = ['phrase_a_trous', 'phrase_a_reconstruire', 'dictee'];
    for (var mot = 0; mot < 30; mot++) {
      expect(typesAlternes([...tous, 'phrase_a_reconstruire'], mot).where(exercices.contains), hasLength(1));
    }
    for (final e in exercices) {
      for (final autre in ['sens', 'definition']) {
        expect(
          [
            for (var m = 0; m < 30; m++) typesAlternes([...tous, 'phrase_a_reconstruire'], m),
          ].where((t) => t.contains(e) && t.contains(autre)),
          hasLength(5),
          reason: 'chaque exercice avec Choisir comme avec Retrouver',
        );
      }
    }
  });
}
