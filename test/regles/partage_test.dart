// US-55 : le texte partagé par une autre application, règles pures.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/partage.dart';

void main() {
  test('US-55 CA-2 : le texte est débarrassé de l’adresse de la page et des guillemets', () {
    expect(nettoyerPartage('"She wandered\n home."\n https://a.example/x#:~:text=She'), 'She wandered home.');
    expect(nettoyerPartage(' “wander” '), 'wander');
    expect(nettoyerPartage('https://a.example'), '');
  });

  test('US-55 CA-2 : un texte court est le mot ; une phrase, même courte, non', () {
    expect(estUnMot('look forward to'), isTrue);
    expect(estUnMot('She left.'), isFalse);
    expect(estUnMot('She left the house'), isFalse);
    expect(estUnMot(''), isFalse);
  });

  test('US-55 CA-6 : un texte qui oppose deux formes est un sujet de grammaire ; un mot ou une phrase, non', () {
    for (final t in [
      'seem vs look',
      'Seem VS. look',
      'present perfect versus past simple',
      'difference between say and tell',
    ]) {
      expect(estUnSujet(t), isTrue, reason: t);
    }
    for (final t in [
      '',
      'lawyer',
      'trick or treat',
      'She left.',
      'vs',
      'The match was Lyon vs Paris and nobody came to see it at all',
    ]) {
      expect(estUnSujet(t), isFalse, reason: t);
    }
  });

  test('US-55 CA-2 : toucher un mot le choisit, le voisin s’y ajoute, un mot choisi au bord se retire', () {
    var c = toucherMot(null, 3);
    expect(c, (debut: 3, fin: 3));
    c = toucherMot(c, 4);
    c = toucherMot(c, 2);
    expect(c, (debut: 2, fin: 4));
    expect(toucherMot(c, 4), (debut: 2, fin: 3));
    expect(toucherMot(c, 2), (debut: 3, fin: 4));
    expect(toucherMot(c, 8), (debut: 8, fin: 8));
    expect(toucherMot((debut: 3, fin: 3), 3), isNull);
  });

  test('US-55 CA-2 : l’expression perd la ponctuation autour, garde celle du milieu', () {
    final mots = '“Don’t give up, Anna!”'.split(' ');
    expect(expression(mots, (debut: 0, fin: 2)), 'Don’t give up');
    expect(expression(mots, (debut: 3, fin: 3)), 'Anna');
  });

  test('US-55 CA-3 : la phrase gardée est celle du mot choisi, pas tout le texte', () {
    final mots = 'It was late. She wandered home. Nobody came.'.split(' ');
    expect(phraseAutour(mots, 4), 'She wandered home.');
    expect(phraseAutour(mots, 0), 'It was late.');
    expect(phraseAutour(mots, 7), 'Nobody came.');
  });

  test('US-76 CA-3 : la phrase d’où vient un mot sélectionné dans une carte, et le mot sans ponctuation', () {
    const texte = '« Wander » : errer. She wandered home, alone.\nAutre ligne : nothing here.';
    expect(phraseDeLaSelection(texte, 'wandered'), 'She wandered home, alone.');
    expect(phraseDeLaSelection(texte, 'nothing here'), 'Autre ligne : nothing here.');
    expect(phraseDeLaSelection(texte, 'absent'), isNull);
    expect(motSelectionne(' home, '), 'home');
    expect(motSelectionne('« to wander »'), 'to wander');
  });
}
