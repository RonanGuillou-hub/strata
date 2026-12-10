// US-52 : ce qu'une carte de mot fait entendre, dans la langue apprise seulement.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/ecoute.dart';

void main() {
  test('US-52 CA-1 : « reconnaissance » lit le mot, puis la phrase exemple, sans le sens ni la traduction', () {
    final e = texteAEcouter(
      type: 'reconnaissance',
      question: 'to wear',
      reponse: 'porter (un vêtement)\nShe wears a red hat.\n« Elle porte un chapeau rouge. »',
    );
    expect((e.question, e.reponse), ('to wear', 'She wears a red hat.'));
  });

  test('US-52 CA-2 : « sens » et « définition » n’ont que leur réponse à lire', () {
    final sens = texteAEcouter(type: 'sens', question: 'porter un vêtement', reponse: 'to wear');
    expect((sens.question, sens.reponse), (null, 'to wear'));
    final definition = texteAEcouter(
      type: 'definition',
      question: 'porter (définition)',
      reponse: 'to wear\nto have clothes on your body\n\nHe wears a tie. « Il porte une cravate. »',
    );
    expect((definition.question, definition.reponse), (null, 'to wear\nto have clothes on your body\nHe wears a tie.'));
  });

  test('US-52 CA-1 : « formes » lit le verbe sans « (formes) », puis ses formes et la phrase', () {
    final e = texteAEcouter(
      type: 'formes',
      question: 'to wear (formes)',
      reponse: 'wore, worn\nI wore it twice.\n« Je l’ai porté\ndeux fois. »',
    );
    expect((e.question, e.reponse), ('to wear', 'wore, worn\nI wore it twice.'));
  });

  test('US-52 CA-1 : rien à lire pour une autre carte, ni pour une réponse sans phrase exemple', () {
    for (final type in ['qcm', 'question_ouverte']) {
      final e = texteAEcouter(type: type, question: 'Que veut dire « thorough » ?', reponse: 'Minutieux');
      expect((e.question, e.reponse), (null, null), reason: type);
    }
    expect(texteAEcouter(type: 'reconnaissance', question: 'to wear', reponse: 'porter').reponse, isNull);
  });
}
