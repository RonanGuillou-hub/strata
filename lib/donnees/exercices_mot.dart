// Fabrique les exercices des mots (US-53 CA-8, US-54 CA-7) : phrase à trous, phrase à reconstruire et dictée, tirées des cartes acceptées de chaque mot,
// sans service d'IA ni vérification.
import 'package:sqflite/sqflite.dart';

import '../regles/alternance.dart';
import '../regles/exercices_mot.dart';
import 'depot_modules.dart' show rouvrirApresApport;
import 'schema.dart' show maintenant;
import 'valeurs_depart.dart' show exercicesMot, typesDeDepart;
import 'ecoute.dart';
import 'voix.dart';

/// De quelles cartes du mot vient la phrase de chaque exercice, de préférence à une autre : les exercices d'un mot
/// prennent des phrases différentes quand elles existent.
const _sources = {
  'phrase_a_trous': ['definition', 'formes', 'reconnaissance'],
  'phrase_a_reconstruire': ['formes', 'definition', 'reconnaissance'],
  'dictee': ['reconnaissance', 'formes', 'definition'],
  'lecture': ['definition', 'formes', 'reconnaissance'],
};

/// Écarte d'une requête, sur `carte c JOIN module m`, les dictées des langues sans voix sur ce téléphone (US-53 CA-2), et
/// les lectures à voix haute de celles qu'il ne reconnaît pas, ou toutes sans micro (US-65 CA-7) : elles ne sont ni proposées, ni attendues pour maîtriser un module.
String get sansExerciceImpossible => [
  if (languesSansVoix.isNotEmpty) _sans('dictee', languesSansVoix),
  if (ecouteImpossible) _sans('lecture') else if (languesSansEcoute.isNotEmpty) _sans('lecture', languesSansEcoute),
].join(' ');

String _sans(String type, [Set<String>? langues]) {
  final deCesLangues = langues == null
      ? ''
      : " AND m.cours_id IN (SELECT cours_id FROM cours WHERE langue_apprise IN (${langues.map((l) => "'$l'").join(', ')}))";
  return "AND NOT (c.type_carte_id = (SELECT type_carte_id FROM type_carte WHERE code = '$type')$deCesLangues)";
}

/// Vérifie, au lancement, la voix de chaque langue apprise et la reconnaissance vocale ; sans attendre plus d'une seconde et demie.
Future<void> verifierVoix(Database base) async {
  final langues = await base.rawQuery(
    'SELECT DISTINCT langue_apprise AS l FROM cours WHERE langue_apprise IS NOT NULL',
  );
  await Future.wait([
    for (final l in langues) const Voix().disponible(l['l']! as String),
    if (langues.isNotEmpty) const Ecoute().disponible(),
  ]).timeout(const Duration(milliseconds: 1500), onTimeout: () => const []);
}

/// Fabrique les exercices qui manquent aux mots des modules validés d'un cours de langue, du module [moduleId] ou du
/// cours [coursId] seulement s'ils sont donnés. Un mot attend que toutes ses cartes soient décidées ; un exercice déjà
/// fabriqué ne l'est pas de nouveau, et seuls les types cochés le sont (US-57, US-62). Rend le nombre d'exercices.
Future<int> fabriquerExercices(DatabaseExecutor base, {int? moduleId, int? coursId}) async {
  // Aucun mot : rien à faire (et une base d'avant les cours de langue, dans les tests, n'a pas les colonnes lues ici).
  final unMot = await base.rawQuery('''
    SELECT 1 FROM ressource r JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
    WHERE t.code = 'mot' LIMIT 1''');
  if (unMot.isEmpty) return 0;
  final mots = await base.rawQuery('''
    SELECT r.ressource_id, r.titre, r.module_id, co.langue_apprise, co.alterner_types, COALESCE(m.types_carte, co.types_carte) AS types
    FROM ressource r JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
      JOIN module m ON m.module_id = r.module_id JOIN cours co ON co.cours_id = m.cours_id
    WHERE t.code = 'mot' AND m.etat_preparation = 'valide' AND co.langue_apprise IS NOT NULL
      ${moduleId == null ? '' : 'AND m.module_id = $moduleId'} ${coursId == null ? '' : 'AND co.cours_id = $coursId'}
      AND NOT EXISTS (SELECT 1 FROM carte c WHERE c.ressource_id = r.ressource_id AND c.decision = 'a_verifier')''');
  if (mots.isEmpty) return 0;
  final idsTypes = {for (final t in await base.query('type_carte')) t['code']! as String: t['type_carte_id']! as int};
  final parMot = <Object?, List<Map<String, Object?>>>{};
  for (final c in await base.rawQuery('''
    SELECT c.*, t.code AS type FROM carte c JOIN type_carte t USING (type_carte_id)
      JOIN ressource r ON r.ressource_id = c.ressource_id
      JOIN type_ressource tr ON tr.type_ressource_id = r.type_ressource_id
    WHERE tr.code = 'mot' AND c.decision = 'acceptee' ''')) {
    (parMot[c['ressource_id']] ??= []).add(c);
  }
  var n = 0;
  final modules = <int>{};
  for (final mot in mots) {
    final cartes = {for (final c in parMot[mot['ressource_id']] ?? const []) c['type']! as String: c};
    final coches = (mot['types'] as String?)?.split(',');
    final formes = [
      for (final m in RegExp(
        r"[\p{L}'’-]+",
        unicode: true,
      ).allMatches((cartes['formes']?['reponse'] as String? ?? '').split('\n').first))
        m[0]!,
    ];
    final choisis = [
      for (final e in exercicesMot)
        if ((coches ?? typesDeDepart).contains(e.code)) e,
    ];
    // Un seul exercice si les types alternent : l'autre seulement si le premier est impossible (US-64 CA-3).
    final seul = mot['alterner_types'] == 1;
    if (seul) {
      if (exercicesMot.any((e) => cartes.containsKey(e.code))) continue;
      final prefere = typesAlternes([for (final e in choisis) e.code], mot['ressource_id']! as int);
      final muet = languesSansVoix.contains(mot['langue_apprise']);
      final sourd = ecouteImpossible || languesSansEcoute.contains(mot['langue_apprise']);
      int rang(String code) =>
          (muet && code == 'dictee') || (sourd && code == 'lecture') ? 2 : (prefere.contains(code) ? 0 : 1);
      choisis.sort((a, b) => rang(a.code) - rang(b.code));
    }
    var fabriques = 0;
    for (final e in choisis) {
      if (seul && fabriques > 0) break;
      if (cartes.containsKey(e.code)) continue;
      for (final type in _sources[e.code]!) {
        final source = cartes[type];
        final exemple = source == null ? null : phraseExemple(source['reponse']! as String);
        if (exemple == null) continue;
        Exercice? exercice;
        if (e.code == 'phrase_a_trous') {
          exercice = trouer(
            exemple.phrase,
            mot['titre']! as String,
            langue: mot['langue_apprise']! as String,
            formes: formes,
          );
          if (exercice == null) continue;
        }
        if (e.code == 'phrase_a_reconstruire' && !reconstructible(exemple.phrase)) continue;
        final id = await base.insert('carte', {
          'module_id': mot['module_id'],
          'ressource_id': mot['ressource_id'],
          'origine': 'exercice',
          'type_carte_id': idsTypes[e.code],
          'question': exemple.traduction,
          'phrase': exercice?.phrase,
          'reponse': exercice?.reponse ?? exemple.phrase,
          'palier': source!['palier_corrige'] ?? source['palier'],
          'eclaircissement': source['eclaircissement'],
          'decision': 'acceptee',
        });
        await base.rawUpdate('UPDATE carte SET date_decision = $maintenant WHERE carte_id = ?', [id]);
        n++;
        fabriques++;
        modules.add(mot['module_id']! as int);
        break;
      }
    }
  }
  // Un module maîtrisé qui reçoit des cartes jamais vues n'est plus « fini » (T-17 CA-5).
  for (final m in modules) {
    await rouvrirApresApport(base, m);
  }
  return n;
}
