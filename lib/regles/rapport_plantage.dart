// Ce qu'un rapport de plantage emporte (T-13 CA-2) : le type de l'erreur et un message nettoyé, jamais le contenu des
// cours (ressources, sections, cartes, réponses), une clé d'accès ou une adresse. Règle pure, sans Firebase.

/// Longueur maximale du message envoyé.
const longueurMessageRapport = 200;

final _entreGuillemets = RegExp(
  r'"[^"]*"|«[^»]*»|“[^”]*”|‘[^’]*’'
  "|'[^']*'",
);
final _valeurs = RegExp(r'\[[^\]]*\]');
final _adresse = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');
final _cle = RegExp(r'sk-ant-[\w-]+|mstrl_\w+|[A-Za-z0-9_\-+/=]{32,}');

/// Le message d'une erreur, prêt à partir : sur une ligne ; sans les textes entre guillemets (une question, une
/// réponse, une requête SQL), ni les valeurs entre crochets (les `args` d'une requête), ni ce qui ressemble à une clé
/// ou à une adresse ; [longueurMessageRapport] caractères au plus.
String nettoyerMessage(String brut) {
  var m = brut.replaceAll(RegExp(r'\s+'), ' ').trim();
  m = m.replaceAll(_entreGuillemets, '«…»');
  m = m.replaceAll(_valeurs, '[…]');
  m = m.replaceAll(_adresse, '[adresse]');
  m = m.replaceAll(_cle, '[clé]');
  return m.length <= longueurMessageRapport ? m : m.substring(0, longueurMessageRapport);
}

/// L'erreur telle que le rapport la transmet : son type et son message nettoyé.
class PlantageStrata implements Exception {
  const PlantageStrata(this.type, this.message);
  final String type;
  final String message;

  @override
  String toString() => '$type: $message';
}

/// Le rapport d'une [erreur] : son type, et son message nettoyé (sans répéter le type en tête).
PlantageStrata rapportDe(Object erreur) {
  final type = erreur.runtimeType.toString();
  var texte = erreur.toString();
  if (texte.startsWith('$type: ')) texte = texte.substring(type.length + 2);
  return PlantageStrata(type, nettoyerMessage(texte));
}
