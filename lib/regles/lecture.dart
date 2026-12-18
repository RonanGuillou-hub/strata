// La lecture à voix haute (US-65) : règle pure. Ce que le téléphone a compris, comparé à la phrase, donne les étoiles.
import 'exercices_mot.dart' show MotCompare, reduireTexte;

/// Étoiles à partir desquelles la carte est réussie, et essais au plus (US-65 CA-3).
const etoilesReussite = 4;
const essaisLecture = 3;

/// La phrase attendue et le texte compris, leurs mots sans pareil marqués ; les étoiles, de 1 à 5.
typedef LectureComprise = ({int etoiles, List<MotCompare> attendue, List<MotCompare> comprise, int compris, int total});

LectureComprise comparerLecture(String attendue, String comprise, {required String langue}) {
  final (a, b) = (_decouper(attendue, langue), _decouper(comprise, langue));
  final ra = [for (final m in a) ...m.formes];
  final rb = [for (final m in b) ...m.formes];
  final (dansA, dansB) = _communs(ra, rb);
  List<MotCompare> marquer(List<_Mot> mots, Set<int> communs) {
    var i = 0;
    return [
      for (final m in mots)
        (mot: m.mot, differe: ![for (var k = 0; k < m.formes.length; k++) communs.contains(i++)].every((c) => c)),
    ];
  }

  final mots = marquer(a, dansA);
  // Un signe seul (« – ») n'est pas un mot.
  final total = a.where((m) => m.formes.isNotEmpty).length;
  final justes = total - mots.where((m) => m.differe).length;
  final part = total == 0 ? 0 : justes / total;
  return (
    etoiles: part >= 1
        ? 5
        : part >= .8
        ? 4
        : part >= .6
        ? 3
        : part >= .4
        ? 2
        : 1,
    attendue: mots,
    comprise: marquer(b, dansB),
    compris: justes,
    total: total,
  );
}

typedef _Mot = ({String mot, List<String> formes});

List<_Mot> _decouper(String texte, String langue) => [
  for (final m in texte.trim().split(RegExp(r'\s+')))
    if (m.isNotEmpty) (mot: m, formes: _formes(m, langue)),
];

/// Les mots entendus d'un mot écrit : contractions développées, nombres en chiffres, orthographe américaine. Le
/// téléphone écrit à sa façon (« 40 » pour « forty », « color » pour « colour ») : ce n'est pas une faute.
List<String> _formes(String mot, String langue) {
  final nombres = _nombres[langue] ?? const {};
  var m = reduireTexte(mot);
  if (langue == 'en') {
    m = m
        .replaceAll(RegExp(r"\b(can't|cannot)\b"), 'can not')
        .replaceAll(RegExp(r"\bwon't\b"), 'will not')
        .replaceAll(RegExp(r"n't\b"), ' not')
        .replaceAll(RegExp(r"'m\b"), ' am')
        .replaceAll(RegExp(r"'re\b"), ' are')
        .replaceAll(RegExp(r"'ve\b"), ' have')
        .replaceAll(RegExp(r"'ll\b"), ' will')
        .replaceAll(RegExp(r"'s\b"), ' is')
        .replaceAllMapped(RegExp(r'(col|fav|neighb|behavi|hon|flav|lab|harb|hum|rum)our'), (x) => '${x[1]}or')
        .replaceAll(RegExp(r'\bgrey'), 'gray')
        .replaceAllMapped(RegExp(r'\b(cent|theat|met|lit)re\b'), (x) => '${x[1]}er');
  }
  // « to », « too » et « two » se prononcent pareil : le téléphone écrit l'un pour l'autre, souvent « 2 » (US-96).
  if (langue == 'en' && (m == 'to' || m == 'too')) return ['2'];
  if (nombres[m] case final n?) return ['$n'];
  return [
    for (final x in m.split(RegExp(r'[\s-]+')))
      if (x.isNotEmpty) '${nombres[x] ?? x}',
  ];
}

const _chiffres = {
  'en':
      'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen '
      'eighteen nineteen twenty thirty forty fifty sixty seventy eighty ninety',
  'es':
      'cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciséis diecisiete '
      'dieciocho diecinueve veinte treinta cuarenta cincuenta sesenta setenta ochenta noventa',
  'de':
      'null eins zwei drei vier fünf sechs sieben acht neun zehn elf zwölf dreizehn vierzehn fünfzehn sechzehn siebzehn '
      'achtzehn neunzehn zwanzig dreißig vierzig fünfzig sechzig siebzig achtzig neunzig',
  'it':
      'zero uno due tre quattro cinque sei sette otto nove dieci undici dodici tredici quattordici quindici sedici '
      'diciassette diciotto diciannove venti trenta quaranta cinquanta sessanta settanta ottanta novanta',
};

/// Les nombres écrits en lettres : jusqu'à vingt et les dizaines ; en anglais, « twenty-one » aussi.
final Map<String, Map<String, int>> _nombres = {
  for (final MapEntry(key: langue, value: liste) in _chiffres.entries)
    langue: {
      for (final (i, n) in liste.split(' ').indexed) n: i <= 20 ? i : (i - 18) * 10,
      if (langue == 'en')
        for (final (i, dizaine) in liste.split(' ').skip(20).indexed)
          for (final (u, unite) in liste.split(' ').take(10).indexed)
            if (u > 0) '$dizaine-$unite': (i + 2) * 10 + u,
    },
};

/// Les places de la plus longue suite commune, dans chaque liste.
(Set<int>, Set<int>) _communs(List<String> a, List<String> b) {
  final l = [for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0)];
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      l[i][j] = a[i] == b[j] ? l[i + 1][j + 1] + 1 : (l[i + 1][j] > l[i][j + 1] ? l[i + 1][j] : l[i][j + 1]);
    }
  }
  final (dansA, dansB) = (<int>{}, <int>{});
  var (i, j) = (0, 0);
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      dansA.add(i++);
      dansB.add(j++);
    } else if (l[i + 1][j] >= l[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return (dansA, dansB);
}
