// Un texte partagé par une autre application (US-55) : le mot à apprendre et la phrase d'où il vient. Règles pures.

final _adresse = RegExp(r'https?://\S+');
final _guillemets = RegExp(r'^["“”«»\s]+|["“”«»\s]+$');
final _bords = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);
final _fin = RegExp(r'[.!?…]["”»)]*$');

/// Le texte sans adresse web (un navigateur ajoute celle de la page), ni guillemets autour, ni retours à la ligne.
String nettoyerPartage(String texte) =>
    texte.replaceAll(_adresse, ' ').replaceAll(RegExp(r'\s+'), ' ').replaceAll(_guillemets, '');

/// Un mot ou une expression, plutôt qu'une phrase où choisir le mot : trois mots au plus, sans point final (CA-2).
bool estUnMot(String texte) => texte.isNotEmpty && texte.split(' ').length <= 3 && !_fin.hasMatch(texte);

final _oppose = RegExp(r'\S\s+(vs\.?|versus)\s+\S|^(the )?differences? between \S', caseSensitive: false);

/// Un sujet de grammaire plutôt qu'un mot (CA-6) : un texte court qui oppose deux formes (« seem vs look »).
bool estUnSujet(String texte) => texte.split(' ').length <= 10 && _oppose.hasMatch(texte);

/// Une suite de mots choisie dans un texte, du [debut] à la [fin] comprise.
typedef Choisis = ({int debut, int fin});

/// Toucher le mot [i] : il est choisi ; à côté de ceux qui le sont, il s'y ajoute ; au bord, il s'en retire.
Choisis? toucherMot(Choisis? c, int i) {
  if (c == null) return (debut: i, fin: i);
  if (c.debut == i && c.fin == i) return null;
  if (i == c.debut - 1) return (debut: i, fin: c.fin);
  if (i == c.fin + 1) return (debut: c.debut, fin: i);
  if (i == c.debut) return (debut: i + 1, fin: c.fin);
  if (i == c.fin) return (debut: c.debut, fin: i - 1);
  return (debut: i, fin: i);
}

/// L'expression choisie, sans la ponctuation autour.
String expression(List<String> mots, Choisis c) => mots.sublist(c.debut, c.fin + 1).join(' ').replaceAll(_bords, '');

/// La phrase qui contient le mot [i] : d'un point à l'autre.
String phraseAutour(List<String> mots, int i) {
  var (a, b) = (i, i);
  while (a > 0 && !_fin.hasMatch(mots[a - 1])) {
    a--;
  }
  while (b < mots.length - 1 && !_fin.hasMatch(mots[b])) {
    b++;
  }
  return mots.sublist(a, b + 1).join(' ');
}
