// Fabrique les exercices des mots (US-53 CA-8, US-54 CA-7) : phrase à trous, phrase à reconstruire et dictée, tirées des
// cartes acceptées de chaque mot ; et ceux des cartes tirées d'un cours écrit (US-97 CA-4). Sans service d'IA ni
// vérification.
import 'package:sqflite/sqflite.dart';

import '../regles/alternance.dart';
import '../regles/ecoute.dart' show estTraduction, questionAffichee;
import '../regles/exercices_mot.dart';
import 'depot_modules.dart' show rouvrirApresApport;
import 'schema.dart' show maintenant;
import 'valeurs_depart.dart' show exercicesDocuments, exercicesMot, typesDeDepart, typesDocuments;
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

/// Fabrique les exercices qui manquent, ceux des mots et ceux des cartes tirées d'un cours écrit, dans les modules
/// validés du module [moduleId] ou du cours [coursId] seulement s'ils sont donnés. Rend leur nombre.
Future<int> fabriquerExercices(DatabaseExecutor base, {int? moduleId, int? coursId}) async =>
    await _exercicesDesMots(base, moduleId: moduleId, coursId: coursId) +
    await _exercicesDesDocuments(base, moduleId: moduleId, coursId: coursId);

/// Les exercices des cartes d'un module de documents d'un cours de langue (US-97 CA-4) : la dictée, la phrase à
/// reconstruire et la lecture de la phrase d'exemple de chaque carte acceptée, selon les types cochés. Un exercice déjà
/// là ne l'est pas de nouveau ; la même phrase sur deux cartes n'en donne qu'une fois.
Future<int> _exercicesDesDocuments(DatabaseExecutor base, {int? moduleId, int? coursId}) async {
  // Une base d'avant la version 44 (tests de mise à jour) n'a pas encore ces cartes.
  final colonnes = await base.rawQuery('PRAGMA table_info(carte)');
  if (!colonnes.any((c) => c['name'] == 'phrase_exemple')) return 0;
  final cartes = await base.rawQuery('''
    SELECT c.*, t.code AS type, co.langue_apprise, co.alterner_types, m.types_carte AS types_module, co.types_carte AS types_cours
    FROM carte c JOIN type_carte t USING (type_carte_id)
      JOIN module m ON m.module_id = c.module_id JOIN cours co ON co.cours_id = m.cours_id
    WHERE c.phrase_exemple IS NOT NULL AND c.decision = 'acceptee' AND m.etat_preparation = 'valide'
      AND m.contenu = 'documents' AND co.langue_apprise IS NOT NULL
      ${moduleId == null ? '' : 'AND m.module_id = $moduleId'} ${coursId == null ? '' : 'AND co.cours_id = $coursId'}
    ORDER BY c.carte_id''');
  if (cartes.isEmpty) return 0;
  final idsTypes = {for (final t in await base.query('type_carte')) t['code']! as String: t['type_carte_id']! as int};
  final deja = <Object?, Set<String>>{};
  for (final l in await base.rawQuery('''
    SELECT c.module_id, c.reponse, t.code FROM carte c JOIN type_carte t USING (type_carte_id)
    WHERE t.code IN (${exercicesDocuments.map((c) => "'$c'").join(', ')})''')) {
    (deja[(l['module_id'], l['reponse'])] ??= {}).add(l['code']! as String);
  }
  var n = 0;
  final modules = <int>{};
  for (final (rang, carte) in cartes.indexed) {
    final phrase = carte['phrase_exemple']! as String;
    final presents = deja[(carte['module_id'], phrase)] ??= {};
    var choisis = [
      for (final t in typesDocuments(
        duModule: (carte['types_module'] as String?)?.split(','),
        duCours: (carte['types_cours'] as String?)?.split(',') ?? typesDeDepart,
      ))
        if (exercicesDocuments.contains(t) && (t != 'phrase_a_reconstruire' || reconstructible(phrase))) t,
    ];
    if (carte['alterner_types'] == 1) {
      if (presents.isNotEmpty || choisis.isEmpty) continue;
      choisis = [_parPreference(choisis, rang, carte['langue_apprise']! as String).first];
    }
    final question = carte['question']! as String;
    // La traduction, quand la carte la donne ; sinon la phrase elle-même, que la séance ne montre pas deux fois.
    final traduction = estTraduction(carte['type']! as String, question) && carte['reponse'] == phrase
        ? questionAffichee('question_ouverte', question)
        : phrase;
    for (final code in choisis) {
      if (!presents.add(code)) continue;
      final id = await base.insert('carte', {
        'module_id': carte['module_id'],
        'ressource_id': carte['ressource_id'],
        'section_id': carte['section_id'],
        // Une carte reçue d'un autre Strata n'a pas son document (US-86) : son exercice est rangé comme elle.
        'origine': carte['ressource_id'] == null ? 'import' : 'exercice',
        'type_carte_id': idsTypes[code],
        'question': traduction,
        'reponse': phrase,
        'palier': carte['palier_corrige'] ?? carte['palier'],
        'eclaircissement': carte['eclaircissement'],
        'decision': 'acceptee',
      });
      await base.rawUpdate('UPDATE carte SET date_decision = $maintenant WHERE carte_id = ?', [id]);
      n++;
      modules.add(carte['module_id']! as int);
    }
  }
  for (final m in modules) {
    await rouvrirApresApport(base, m);
  }
  return n;
}

/// Les exercices [codes] dans l'ordre à essayer quand les types alternent : celui du rang [n] d'abord, ceux que ce
/// téléphone ne peut pas faire, faute de voix ou de micro, en dernier.
List<String> _parPreference(List<String> codes, int n, String langue) {
  final prefere = typesAlternes(codes, n);
  final muet = languesSansVoix.contains(langue);
  final sourd = ecouteImpossible || languesSansEcoute.contains(langue);
  int rang(String code) =>
      (muet && code == 'dictee') || (sourd && code == 'lecture') ? 2 : (prefere.contains(code) ? 0 : 1);
  return [...codes]..sort((a, b) => rang(a) - rang(b));
}

/// Fabrique les exercices qui manquent aux mots des modules validés d'un cours de langue, du module [moduleId] ou du
/// cours [coursId] seulement s'ils sont donnés. Un mot attend que toutes ses cartes soient décidées ; un exercice déjà
/// fabriqué ne l'est pas de nouveau, et seuls les types cochés le sont (US-57, US-62). Rend le nombre d'exercices.
Future<int> _exercicesDesMots(DatabaseExecutor base, {int? moduleId, int? coursId}) async {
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
      final ordre = _parPreference(
        [for (final e in choisis) e.code],
        mot['ressource_id']! as int,
        mot['langue_apprise']! as String,
      );
      choisis.sort((a, b) => ordre.indexOf(a.code) - ordre.indexOf(b.code));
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
