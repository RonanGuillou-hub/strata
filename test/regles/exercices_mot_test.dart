// US-53 : fabriquer les exercices d'un mot et juger une réponse tapée. Règles pures.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/exercices_mot.dart';

void main() {
  test('US-53 CA-8 : la phrase exemple et sa traduction se lisent dans la réponse d’une carte', () {
    expect(phraseExemple('porter\nShe wears a hat.\n« Elle porte un chapeau. »'), (
      phrase: 'She wears a hat.',
      traduction: 'Elle porte un chapeau.',
    ));
    expect(phraseExemple('to wear\nto have on\nHe wears a tie. « Il porte une cravate. »')?.phrase, 'He wears a tie.');
    expect(phraseExemple('porter\nExemple : She wears a hat.\n« Elle porte un chapeau. »')?.phrase, 'She wears a hat.');
    expect(phraseExemple('porter'), isNull);
    expect(phraseExemple('porter\nOh no!\n« Oh non ! »'), isNull, reason: 'trop courte');
  });

  Exercice? trou(String mot, String phrase, {String langue = 'en', List<String> formes = const []}) =>
      trouer(phrase, mot, langue: langue, formes: formes);

  test('US-53 CA-9 : le mot est retiré de la phrase, sous une forme régulière ou irrégulière connue', () {
    expect(trou('to wear', 'She wears a hat.'), (phrase: 'She ___ a hat.', reponse: 'wears'));
    expect(trou('to try', 'He tried again today.')?.reponse, 'tried');
    expect(trou('to stop', 'They stopped the car.')?.reponse, 'stopped');
    expect(trou('to make', 'She is making a cake.')?.reponse, 'making');
    expect(trou('a bank', 'The banks are closed.')?.reponse, 'banks');
    expect(trou('to go', 'She went home early.', formes: ['went', 'gone'])?.reponse, 'went');
    expect(trou('to look forward to', 'I am looking forward to it.')?.reponse, 'looking forward to');
    expect(trou('whereas', 'Whereas he sings, she dances.')?.phrase, '___ he sings, she dances.');
    expect(trou('der Hund', 'Der Hund schläft hier.', langue: 'de')?.reponse, 'Hund');
  });

  test('US-53 CA-9 : pas de phrase à trous si le mot n’y est pas, ou s’y trouve deux fois', () {
    expect(trou('to go', 'She went home early.'), isNull);
    expect(trou('art', 'They started a party.'), isNull, reason: 'pas un morceau d’un autre mot');
    expect(trou('to run', 'Run, run as fast as you can.'), isNull, reason: 'l’autre donnerait la réponse');
  });

  test('US-53 CA-3 : majuscules, espaces, ponctuation et apostrophes ne comptent pas', () {
    bool juste(String saisie, String attendue, {String langue = 'en'}) =>
        reponseJuste(saisie, attendue, langue: langue);
    expect(juste('  she wears   a hat ', 'She wears a hat.'), isTrue);
    expect(juste('Well yes he is', 'Well, yes: he is!'), isTrue);
    expect(juste('l’amico', 'l\'amico', langue: 'it'), isTrue);
    expect(juste('I do not know', 'I don’t know.'), isTrue);
    expect(juste('I can\'t', 'I cannot'), isTrue);
    expect(juste('It is late', 'It’s late.'), isTrue);
    expect(juste('wear', 'wears'), isFalse);
    expect(juste('', 'wears'), isFalse);
    expect(juste('It has late', 'It is late'), isFalse);
  });

  test('US-53 CA-4 : les mots qui diffèrent sont repérés des deux côtés', () {
    final d = differences('She wear a read hat', 'She wears a red hat.');
    expect(
      [
        for (final m in d.saisie)
          if (m.differe) m.mot,
      ],
      ['wear', 'read'],
    );
    expect(
      [
        for (final m in d.attendue)
          if (m.differe) m.mot,
      ],
      ['wears', 'red'],
    );
    expect(d.attendue.last.mot, 'hat.', reason: 'la ponctuation est gardée, sans compter');
    final manque = differences('She a hat', 'She wears a hat.');
    expect(manque.saisie.any((m) => m.differe), isFalse);
    expect(
      [
        for (final m in manque.attendue)
          if (m.differe) m.mot,
      ],
      ['wears'],
    );
  });
}
