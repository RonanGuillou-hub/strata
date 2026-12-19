// Ce qu'une carte de mot fait entendre (US-52) : seulement ce qui est écrit dans la langue apprise, d'après la forme
// que la consigne « mot » donne à chaque type de carte (consignes.dart). Règle sans écran ni téléphone.

/// Le texte à lire avec la question, et celui à lire une fois la réponse montrée ; null : rien à lire.
typedef TexteAEcouter = ({String? question, String? reponse});

/// La traduction d'une phrase exemple, entre guillemets français.
final _traduction = RegExp(r'«[^»]*»');

/// « (formes) », au bout de la question d'un verbe irrégulier.
final _precision = RegExp(r'\s*\([^)]*\)\s*$');

/// Le début de la question d'une traduction d'un sujet de grammaire (US-66 CA-3), que Strata écrit lui-même.
const debutTraduction = 'Traduisez : ';

/// Une traduction d'un sujet de grammaire : une question ouverte dont la réponse est dans la langue apprise.
bool estTraduction(String type, String question) => type == 'question_ouverte' && question.startsWith(debutTraduction);

/// Ce qu'il faut faire de la carte, dit au-dessus de la question (retours d'usage du 19/12) ; null pour un QCM et une
/// dictée, qui le disent déjà. [langue] : le nom de la langue apprise, null s'il n'est pas connu.
String? consigneCarte(String type, String question, String? langue) {
  final enLangue = langue == null ? '' : ' en ${langue.toLowerCase()}';
  return switch (type) {
    'reconnaissance' => 'Que veut dire ce mot ?',
    'sens' => 'Comment le dit-on$enLangue ?',
    'definition' => 'Comment le dit-on$enLangue ? Donnez aussi sa définition.',
    'formes' => 'Donnez les formes de ce verbe.',
    'phrase_a_reconstruire' => 'Reconstruisez cette phrase$enLangue.',
    'phrase_a_trous' => 'Complétez la phrase avec le bon mot.',
    'phrase_a_completer' => 'Complétez la phrase.',
    'lecture' => 'Lisez cette phrase à voix haute.',
    _ when estTraduction(type, question) => 'Traduisez cette phrase$enLangue.',
    'question_ouverte' || 'regle' => 'Répondez de tête, puis révélez la réponse.',
    _ => null,
  };
}

/// La question telle que la séance la montre : sans « (définition) », « (formes) » ni « Traduisez : », que la consigne
/// dit déjà.
String questionAffichee(String type, String question) => switch (type) {
  'definition' || 'formes' => question.replaceFirst(_precision, '').trim(),
  _ when estTraduction(type, question) => question.substring(debutTraduction.length).trim(),
  _ => question,
};

/// Une carte écrite à la main, ou tirée d'un document, n'a rien à lire : on ne sait pas dans quelle langue elle est.
TexteAEcouter texteAEcouter({required String type, required String question, required String reponse}) {
  final lignes = [
    for (final l in reponse.replaceAll(_traduction, '').split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  String? lire(Iterable<String> textes) => textes.isEmpty ? null : textes.join('\n');
  return switch (type) {
    // La première ligne de la réponse est le sens, dans votre langue.
    'reconnaissance' => (question: question.trim(), reponse: lire(lignes.skip(1))),
    'formes' => (question: question.replaceFirst(_precision, '').trim(), reponse: lire(lignes)),
    'sens' || 'definition' => (question: null, reponse: lire(lignes)),
    // La réponse d'une traduction est tout entière dans la langue apprise.
    _ when estTraduction(type, question) => (question: null, reponse: reponse.trim()),
    _ => (question: null, reponse: null),
  };
}
