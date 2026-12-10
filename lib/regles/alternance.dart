// L'alternance des types de cartes (US-64) : règle pure. Un mot n'a qu'une carte par paire, et d'un mot au suivant
// l'autre, pour varier en faisant moins de cartes.

/// Les paires : choisir ou retrouver le mot, compléter une phrase ou l'écrire sous la dictée.
const pairesAlternees = [
  ['sens', 'definition'],
  ['phrase_a_trous', 'dictee'],
];

/// Les types du mot [motId] parmi les types [coches], s'ils alternent : un seul de chaque paire. Les deux paires ne
/// changent pas ensemble, pour que « Choisir » ne soit pas toujours avec la même forme d'exercice.
List<String> typesAlternes(List<String> coches, int motId) {
  final ecartes = <String>{
    for (final (i, paire) in pairesAlternees.indexed)
      if (paire.every(coches.contains)) paire[1 - _rang(i, motId)],
  };
  return [
    for (final c in coches)
      if (!ecartes.contains(c)) c,
  ];
}

int _rang(int paire, int motId) => paire == 0 ? motId % 2 : (motId + motId ~/ 2) % 2;
