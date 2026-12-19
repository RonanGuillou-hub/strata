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

  test('US-66 CA-8 : une traduction de grammaire fait entendre toute sa réponse, et elle seule', () {
    final e = texteAEcouter(
      type: 'question_ouverte',
      question: 'Traduisez : Il est parti en vacances.',
      reponse: 'He went on holiday.',
    );
    expect((e.question, e.reponse), (null, 'He went on holiday.'));
    final autre = texteAEcouter(type: 'question_ouverte', question: 'Pourquoi ?', reponse: 'Parce que.');
    expect((autre.question, autre.reponse), (null, null), reason: 'une autre question ouverte : langue inconnue');
  });

  test('US-59 CA-6 : chaque type de carte a sa consigne, avec la langue apprise', () {
    expect(consigneCarte('reconnaissance', 'q', 'Anglais'), 'Que veut dire ce mot ?');
    expect(consigneCarte('sens', 'q', 'Anglais'), 'Comment le dit-on en anglais ?');
    expect(consigneCarte('definition', 'q', 'Espagnol'), 'Donnez le mot et sa définition.');
    expect(consigneCarte('formes', 'q', null), 'Donnez les formes de ce verbe.');
    expect(consigneCarte('sens', 'q', null), 'Comment le dit-on ?');
    expect(consigneCarte('phrase_a_reconstruire', 'q', 'Anglais'), 'Remettez les mots dans l’ordre.');
    expect(consigneCarte('phrase_a_trous', 'q', 'Anglais'), 'Retrouvez le mot qui manque.');
    expect(consigneCarte('phrase_a_completer', 'q', 'Anglais'), 'Appliquez la règle.');
    expect(
      consigneCarte('phrase_a_completer', 'q', 'Anglais', indice: true),
      'Complétez, à la bonne forme.',
      reason: 'US-97 : le sens de ce qui manque est donné',
    );
    expect(consigneCarte('lecture', 'q', 'Anglais'), 'Lisez cette phrase à voix haute.');
    expect(consigneCarte('question_ouverte', 'Traduisez : Oui.', 'Anglais'), 'Traduisez cette phrase en anglais.');
    expect(consigneCarte('question_ouverte', 'Pourquoi ?', null), 'Répondez de tête.');
    expect((consigneCarte('qcm', 'q', null), consigneCarte('dictee', 'q', null)), (null, null));
    expect(questionAffichee('question_ouverte', 'Traduisez : Oui.'), 'Oui.');
    expect(questionAffichee('definition', 'porter (définition)'), 'porter');
    expect(questionAffichee('formes', 'to go (formes)'), 'to go');
    expect(questionAffichee('reconnaissance', 'to wear (clothes)'), 'to wear (clothes)');
  });
}
