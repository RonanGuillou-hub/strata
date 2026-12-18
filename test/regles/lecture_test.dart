// US-65 : ce que le téléphone a compris d'une lecture, et les étoiles.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/lecture.dart';

void main() {
  const phrase = 'The farmer has forty sheep on the hill.';
  LectureComprise lire(String compris, {String attendue = phrase, String langue = 'en'}) =>
      comparerLecture(attendue, compris, langue: langue);
  List<String> manques(LectureComprise l) => [
    for (final m in l.attendue)
      if (m.differe) m.mot,
  ];

  test('US-65 CA-3 : d’une à cinq étoiles, selon la part des mots compris', () {
    expect(lire('the farmer has forty sheep on the hill').etoiles, 5);
    expect(lire('the farmer has forty sheep on the eel').etoiles, 4);
    expect(lire('the farmer has fourteen sheep on the eel').etoiles, 3);
    expect(lire('the farmer has a ship on it').etoiles, 2);
    expect(lire('hello').etoiles, 1);
  });

  test('US-65 CA-3 : ce que le téléphone écrit autrement n’est pas une faute', () {
    expect(lire('the Farmer has 40 sheep on the Hill').etoiles, 5);
    expect(lire('they will leave at 6:00', attendue: 'They’ll leave at six.').etoiles, 5);
    expect(lire("I don't like grey colors", attendue: 'I do not like gray colours!').etoiles, 5);
    expect(lire('I am 21', attendue: 'I’m twenty-one.').etoiles, 5);
    expect(lire('tengo 2 perros', attendue: 'Tengo dos perros.', langue: 'es').etoiles, 5);
    // « to », « too », « two » se prononcent pareil : le téléphone écrit souvent « 2 » (essai du 18/12).
    expect(lire('2 borrow', attendue: 'to borrow').etoiles, 5);
    expect(lire('two borrow', attendue: 'to borrow').etoiles, 5);
    expect(lire('me to', attendue: 'Me too!').etoiles, 5);
  });

  test('US-65 CA-4 : les mots non compris, dans la phrase et dans ce qui a été compris', () {
    final l = lire('the farmer has 14 sheep on the eel');
    expect(manques(l), ['forty', 'hill.']);
    expect(
      [
        for (final m in l.comprise)
          if (m.differe) m.mot,
      ],
      ['14', 'eel'],
    );
    expect((l.compris, l.total), (6, 8));
  });
}
