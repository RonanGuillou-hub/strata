// Chercher un mot dans toutes les cartes acceptées (US-85) : dans la question, la réponse et l'éclaircissement, sans
// tenir compte des majuscules ni des accents. Tout se fait sur le téléphone, dans la base : aucun appel au service d'IA.
// Les résultats sont groupés par cours, puis par module, dans l'ordre de l'onglet Cours (CA-3).
import 'package:sqflite/sqflite.dart';

/// Où le mot a été trouvé, dans cet ordre de préférence.
enum ChampTrouve { question, reponse, eclaircissement }

/// Une carte trouvée : sa question, et un extrait de la réponse ou de l'éclaircissement quand le mot n'est que là.
class CarteTrouvee {
  const CarteTrouvee({
    required this.id,
    required this.type,
    required this.qcm,
    required this.palier,
    required this.question,
    required this.champ,
    this.extrait,
    this.deDocument = false,
  });
  final int id;

  /// Tirée d'un module de documents d'un cours de langue (US-97).
  final bool deDocument;

  /// Le code du type de carte (`type_carte.code`).
  final String type;
  final bool qcm;
  final String palier;
  final String question;
  final ChampTrouve champ;
  final String? extrait;
}

class ModuleTrouve {
  const ModuleTrouve({required this.id, required this.nom, required this.cartes});
  final int id;
  final String nom;
  final List<CarteTrouvee> cartes;
}

class CoursTrouve {
  const CoursTrouve({required this.id, required this.nom, required this.langue, required this.modules});
  final int id;
  final String nom;

  /// Un cours de langue (icône de la traduction) plutôt qu'un cours de ressources (livre ouvert), comme dans
  /// l'onglet Cours (US-90).
  final bool langue;
  final List<ModuleTrouve> modules;
  int get nbCartes => modules.fold(0, (n, m) => n + m.cartes.length);
}

/// Le moins de lettres qu'il faut taper pour lancer la recherche.
const lettresMinimum = 2;

/// [texte] en minuscules, sans accents, l'apostrophe typographique ramenée à la droite. Chaque caractère donne un
/// seul caractère : une position dans le texte transformé est la même que dans le texte d'origine.
String sansAccents(String texte) {
  final b = StringBuffer();
  for (final u in texte.toLowerCase().split('')) {
    b.write(_sansAccent[u] ?? u);
  }
  return b.toString();
}

const _avecAccents = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ’‘';
const _sansAccents = "aaaaaaceeeeiiiinooooouuuuyy''";
final _sansAccent = {for (var i = 0; i < _avecAccents.length; i++) _avecAccents[i]: _sansAccents[i]};

/// Les positions (début, fin) de chaque occurrence de [mot] dans [texte], sans tenir compte des majuscules ni des
/// accents : pour mettre le mot trouvé en gras.
List<(int, int)> occurrences(String texte, String mot) {
  final cherche = sansAccents(mot.trim());
  if (cherche.isEmpty) return const [];
  final t = sansAccents(texte);
  final r = <(int, int)>[];
  for (var i = t.indexOf(cherche); i >= 0; i = t.indexOf(cherche, i + cherche.length)) {
    r.add((i, i + cherche.length));
  }
  return r;
}

/// Le texte d'une réponse ou d'un éclaircissement sur une ligne : sans les balises des blocs de code ni les retours
/// à la ligne.
String _surUneLigne(String texte) =>
    texte.split('\n').where((l) => !l.trimLeft().startsWith('```')).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Le passage de [texte] autour de la première occurrence de [mot] : quelques mots avant, un peu plus après, coupé
/// aux espaces, « … » là où il est coupé.
String extraitAutour(String texte, String mot, {int avant = 40, int apres = 60}) {
  final t = _surUneLigne(texte);
  final o = occurrences(t, mot);
  if (o.isEmpty) return t;
  final (debut, fin) = o.first;
  var de = debut - avant;
  var a = fin + apres;
  if (de <= 0) {
    de = 0;
  } else {
    final espace = t.indexOf(' ', de);
    de = espace < 0 || espace >= debut ? de : espace + 1;
  }
  if (a >= t.length) {
    a = t.length;
  } else {
    final espace = t.lastIndexOf(' ', a);
    a = espace <= fin ? a : espace;
  }
  return '${de > 0 ? '… ' : ''}${t.substring(de, a)}${a < t.length ? ' …' : ''}';
}

class DepotRecherche {
  DepotRecherche(this._base);
  final Database _base;

  /// Les cartes acceptées, lues une fois par écran de recherche : on cherche ensuite à chaque lettre tapée.
  Future<List<Map<String, Object?>>>? _cartes;

  Future<List<Map<String, Object?>>> _lire() => _base.rawQuery('''
    SELECT c.carte_id, t.code AS type, t.forme_reponse, COALESCE(c.palier_corrige, c.palier) AS palier,
           c.question, c.phrase, c.reponse, c.eclaircissement,
           m.module_id, m.nom AS module, m.contenu, co.cours_id, co.nom AS cours, co.langue_apprise
    FROM carte c
      JOIN type_carte t USING (type_carte_id)
      JOIN module m ON m.module_id = c.module_id
      JOIN cours co ON co.cours_id = m.cours_id
    WHERE c.decision = 'acceptee'
    ORDER BY co.archive, substr(co.date_creation, 1, 10), co.cours_id, m.archive, m.rang, c.carte_id''');

  /// Les cartes acceptées où se trouve [texte], groupées par cours puis par module ; rien avant [lettresMinimum]
  /// lettres.
  Future<List<CoursTrouve>> chercher(String texte) async {
    final mot = texte.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (mot.length < lettresMinimum) return const [];
    final cherche = sansAccents(mot);
    final cours = <CoursTrouve>[];
    for (final l in await (_cartes ??= _lire())) {
      final question = {l['question']! as String, ?l['phrase'] as String?}.join('\n');
      final reponse = l['reponse']! as String;
      final eclaircissement = l['eclaircissement'] as String? ?? '';
      final champ = sansAccents(question).contains(cherche)
          ? ChampTrouve.question
          : sansAccents(reponse).contains(cherche)
          ? ChampTrouve.reponse
          : sansAccents(eclaircissement).contains(cherche)
          ? ChampTrouve.eclaircissement
          : null;
      if (champ == null) continue;
      final coursId = l['cours_id']! as int;
      if (cours.isEmpty || cours.last.id != coursId) {
        cours.add(
          CoursTrouve(id: coursId, nom: l['cours']! as String, langue: l['langue_apprise'] != null, modules: []),
        );
      }
      final modules = cours.last.modules;
      final moduleId = l['module_id']! as int;
      if (modules.isEmpty || modules.last.id != moduleId) {
        modules.add(ModuleTrouve(id: moduleId, nom: l['module']! as String, cartes: []));
      }
      modules.last.cartes.add(
        CarteTrouvee(
          id: l['carte_id']! as int,
          type: l['type']! as String,
          deDocument: l['contenu'] == 'documents',
          qcm: l['forme_reponse'] == 'qcm',
          palier: l['palier']! as String,
          question: question,
          champ: champ,
          extrait: switch (champ) {
            ChampTrouve.question => null,
            ChampTrouve.reponse => extraitAutour(reponse, mot),
            ChampTrouve.eclaircissement => extraitAutour(eclaircissement, mot),
          },
        ),
      );
    }
    return cours;
  }
}
