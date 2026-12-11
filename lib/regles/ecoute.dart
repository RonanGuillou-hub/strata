// Ce qu'une carte de mot fait entendre (US-52) : seulement ce qui est écrit dans la langue apprise, d'après la forme
// que la consigne « mot » donne à chaque type de carte (consignes.dart). Règle sans écran ni téléphone.

/// Le texte à lire avec la question, et celui à lire une fois la réponse montrée ; null : rien à lire.
typedef TexteAEcouter = ({String? question, String? reponse});

/// La traduction d'une phrase exemple, entre guillemets français.
final _traduction = RegExp(r'«[^»]*»');

/// « (formes) », au bout de la question d'un verbe irrégulier.
final _precision = RegExp(r'\s*\([^)]*\)\s*$');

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
    _ => (question: null, reponse: null),
  };
}
