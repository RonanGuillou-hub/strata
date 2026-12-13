// Les exercices d'un mot (US-53, US-54) : règles pures, sans base ni écran. L'application les tire de la phrase
// exemple et de la traduction de cartes déjà vérifiées, sans service d'IA, et juge la réponse.

import 'dart:math';

/// La place du mot retiré d'une phrase.
const trou = '___';

typedef PhraseExemple = ({String phrase, String traduction});

/// Une phrase à trous, et le mot qui y manque, à la bonne forme.
typedef Exercice = ({String phrase, String reponse});

final _phraseEtTraduction = RegExp(r'([^\n«»]+?)\s*«\s*([^«»]+?)\s*»');
final _libelleExemple = RegExp(r'^\s*(?:[-–•]\s*)?(?:(?:Exemple|Example|Ex\.?)\s*:\s*)?', caseSensitive: false);

/// La phrase exemple d'une réponse et sa traduction, entre guillemets français (consigne « mot », consignes.dart) ;
/// null s'il n'y en a pas, ou si la phrase a moins de trois mots.
PhraseExemple? phraseExemple(String reponse) {
  final m = _phraseEtTraduction.allMatches(reponse).lastOrNull;
  if (m == null) return null;
  final phrase = m[1]!.replaceFirst(_libelleExemple, '').trim();
  return _mots(phrase).length < 3 ? null : (phrase: phrase, traduction: m[2]!.trim());
}

/// Ce qui précède un mot dans une liste de vocabulaire, sans en faire partie : « to wear », « der Hund ».
const _enTete = {
  'en': ['to', 'a', 'an', 'the'],
  'es': ['el', 'la', 'los', 'las', 'un', 'una'],
  'de': ['der', 'die', 'das', 'ein', 'eine', 'sich'],
  'it': ['il', 'lo', 'la', 'i', 'gli', 'le', 'un', 'uno', 'una'],
};

/// Retire [mot] de [phrase] ; null si on ne l'y trouve pas, sous une forme régulière ou une des [formes] connues (verbe
/// irrégulier), ou s'il y est deux fois : le second donnerait la réponse (CA-9).
Exercice? trouer(String phrase, String mot, {required String langue, List<String> formes = const []}) {
  var parties = mot.replaceAll(RegExp(r'\([^)]*\)'), '').trim().split(RegExp(r'\s+'));
  if (parties.length > 1 && (_enTete[langue] ?? const []).contains(parties.first.toLowerCase())) {
    parties = parties.sublist(1);
  }
  if (parties.first.isEmpty) return null;
  // Une expression : son premier mot ou son dernier peut changer de forme (« looking forward to », « bus stops »).
  final motifs = <String>{
    for (final f in {..._formes(parties.first, langue), ...formes}) [f, ...parties.skip(1)].join(' '),
    if (parties.length > 1)
      for (final f in _formes(parties.last, langue)) [...parties.take(parties.length - 1), f].join(' '),
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  final re = RegExp(
    "(?<![\\p{L}\\p{N}'’-])(?:${motifs.map((m) => RegExp.escape(m).replaceAll(' ', r'\s+')).join('|')})(?![\\p{L}\\p{N}'’-])",
    unicode: true,
    caseSensitive: false,
  );
  final trouves = re.allMatches(phrase).toList();
  if (trouves.length != 1) return null;
  final t = trouves.single;
  return (phrase: phrase.replaceRange(t.start, t.end, trou), reponse: t[0]!);
}

Set<String> _formes(String mot, String langue) {
  if (langue != 'en') return {mot, '${mot}s', '${mot}es', '${mot}n', '${mot}en'};
  final consonneY = RegExp(r'[^aeiou]y$').hasMatch(mot);
  final radical = consonneY ? mot.substring(0, mot.length - 1) : mot;
  final sansE = mot.length > 2 && mot.endsWith('e') ? mot.substring(0, mot.length - 1) : null;
  // Consonne, voyelle, consonne : la dernière peut doubler (« stopped »).
  final double = RegExp(r'[^aeiou][aeiou][bdfgklmnprtvz]$').hasMatch(mot) ? mot + mot[mot.length - 1] : null;
  return {
    mot,
    '${mot}s',
    '${mot}es',
    '${mot}ed',
    '${mot}ing',
    if (mot.endsWith('e')) '${mot}d',
    if (consonneY) ...['${radical}ies', '${radical}ied'],
    if (sansE != null) '${sansE}ing',
    if (double != null) ...['${double}ed', '${double}ing'],
  };
}

List<String> _mots(String texte) => [
  for (final m in texte.trim().split(RegExp(r'\s+')))
    if (m.isNotEmpty) m,
];

/// Un texte réduit à ce qui compte pour juger (CA-3) : minuscules, une seule forme d'apostrophe, sans ponctuation.
String reduireTexte(String texte) => texte
    .toLowerCase()
    .replaceAll(RegExp('[’‘`´]'), "'")
    .replaceAll(RegExp(r"[^\p{L}\p{N}\s'-]", unicode: true), ' ')
    .replaceAll(RegExp(r"(?<![\p{L}\p{N}])['-]+|['-]+(?![\p{L}\p{N}])", unicode: true), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

/// Les façons d'écrire un texte : en anglais, avec ses contractions courantes développées.
Set<String> _variantes(String texte, String langue) {
  final base = reduireTexte(texte);
  if (langue != 'en') return {base};
  final developpe = base
      .replaceAll(RegExp(r"\bcan't\b"), 'can not')
      .replaceAll(RegExp(r'\bcannot\b'), 'can not')
      .replaceAll(RegExp(r"\bwon't\b"), 'will not')
      .replaceAll(RegExp(r"n't\b"), ' not')
      .replaceAll(RegExp(r"'m\b"), ' am')
      .replaceAll(RegExp(r"'re\b"), ' are')
      .replaceAll(RegExp(r"'ve\b"), ' have')
      .replaceAll(RegExp(r"'ll\b"), ' will');
  return {
    for (final s in ["'s", ' is', ' has'])
      for (final d in ["'d", ' would', ' had']) developpe.replaceAll(RegExp(r"'s\b"), s).replaceAll(RegExp(r"'d\b"), d),
  };
}

/// La réponse tapée est-elle juste (CA-3) ? [autres] : les autres réponses admises (US-56 CA-3).
bool reponseJuste(String saisie, String attendue, {required String langue, List<String> autres = const []}) {
  final tapee = _variantes(saisie, langue);
  return !tapee.contains('') && [attendue, ...autres].any((a) => tapee.intersection(_variantes(a, langue)).isNotEmpty);
}

typedef MotCompare = ({String mot, bool differe});

/// Les mots de chaque texte, ceux qui ne sont pas dans l'autre marqués (CA-4) : la plus longue suite commune reste.
({List<MotCompare> saisie, List<MotCompare> attendue}) differences(String saisie, String attendue) {
  final (a, b) = (_mots(saisie), _mots(attendue));
  final (ra, rb) = ([for (final m in a) reduireTexte(m)], [for (final m in b) reduireTexte(m)]);
  final l = [for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0)];
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      l[i][j] = ra[i] == rb[j] ? l[i + 1][j + 1] + 1 : (l[i + 1][j] > l[i][j + 1] ? l[i + 1][j] : l[i][j + 1]);
    }
  }
  final (dansA, dansB) = (<int>{}, <int>{});
  var (i, j) = (0, 0);
  while (i < a.length && j < b.length) {
    if (ra[i] == rb[j]) {
      dansA.add(i++);
      dansB.add(j++);
    } else if (l[i + 1][j] >= l[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return (
    saisie: [for (final (n, m) in a.indexed) (mot: m, differe: !dansA.contains(n))],
    attendue: [for (final (n, m) in b.indexed) (mot: m, differe: !dansB.contains(n))],
  );
}

/// Ce qui borde un mot sans en faire partie : la ponctuation.
final _bords = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);

/// Le « I » anglais et ses contractions gardent leur majuscule au début d'une phrase.
final _je = RegExp("^I(['’].*)?\$");

/// Les mots d'une phrase à reconstruire, dans l'ordre (US-54 CA-1) : sans la ponctuation ni la majuscule qui
/// trahiraient le début et la fin d'une phrase ; un nom propre, ou un nom allemand, garde la sienne.
List<String> etiquettes(String phrase) {
  final mots = <String>[];
  var debut = true;
  for (final brut in _mots(phrase)) {
    final mot = brut.replaceAll(_bords, '');
    if (mot.isNotEmpty) {
      mots.add(debut && !_je.hasMatch(mot) ? mot[0].toLowerCase() + mot.substring(1) : mot);
      debut = false;
    }
    if (RegExp(r'[.!?…]["”»)]*$').hasMatch(brut)) debut = true;
  }
  return mots;
}

/// Une phrase de quatre à douze mots, pas tous les mêmes, fait une phrase à reconstruire (US-54 CA-7).
bool reconstructible(String phrase) {
  final mots = etiquettes(phrase);
  return mots.length >= 4 && mots.length <= 12 && mots.toSet().length > 1;
}

/// Les étiquettes dans un ordre tiré au [hasard], jamais celui de la phrase.
List<String> etiquettesMelangees(String phrase, Random hasard) {
  final mots = etiquettes(phrase);
  final ordre = [...mots];
  if (mots.toSet().length < 2) return ordre;
  do {
    ordre.shuffle(hasard);
  } while (ordreJuste(ordre, phrase));
  return ordre;
}

/// Les étiquettes [placees] sont-elles dans l'ordre de la phrase (US-54 CA-3) ? Deux identiques se valent.
bool ordreJuste(List<String> placees, String phrase) => placees.join(' ') == etiquettes(phrase).join(' ');
