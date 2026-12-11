// L'alternance des types de cartes (US-64) : règle pure. Un mot n'a qu'une carte par groupe, et d'un mot au suivant
// une autre, pour varier en faisant moins de cartes.

/// Les groupes : choisir ou retrouver le mot ; compléter une phrase, la reconstruire l'écrire sous la dictée ou la
/// lire à voix haute.
const groupesAlternes = [
  ['sens', 'definition'],
  ['phrase_a_trous', 'phrase_a_reconstruire', 'dictee', 'lecture'],
];

/// Les types du mot [motId] parmi les types [coches], s'ils alternent : un seul de chaque groupe. Les deux groupes ne
/// changent pas ensemble, pour que « Choisir » ne soit pas toujours avec la même forme d'exercice.
List<String> typesAlternes(List<String> coches, int motId) {
  final ecartes = <String>{};
  for (final (i, groupe) in groupesAlternes.indexed) {
    final presents = groupe.where(coches.contains).toList();
    if (presents.length < 2) continue;
    final garde = presents[_rang(i, motId, presents.length)];
    ecartes.addAll(presents.where((t) => t != garde));
  }
  return [
    for (final c in coches)
      if (!ecartes.contains(c)) c,
  ];
}

int _rang(int groupe, int motId, int nb) => groupe == 0 || nb > 2 ? motId % nb : (motId + motId ~/ 2) % nb;
