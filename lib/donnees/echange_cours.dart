// US-86 : le fichier d'échange, un fichier « .strata » qui porte un cours d'un Strata à l'autre. Du JSON en UTF-8 :
// le cours et ses réglages, ses modules dans l'ordre, leurs cartes acceptées et, pour un cours de langue, leurs mots.
// Ni la progression, ni les séances, ni la clé d'accès, ni le texte des ressources (CA-2) : une carte reçue n'ouvre
// pas sa section, et un module reçu ne se régénère pas.
import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import 'depot_modules.dart' show ajusterDeblocage;
import 'exercices_mot.dart';
import 'schema.dart' show maintenant, paliers;

/// La version du fichier d'échange : un Strata refuse un fichier d'une version plus récente que la sienne (CA-6).
const versionEchange = 1;
const _format = 'strata-cours';

/// Les réglages du cours qui voyagent avec lui ; pas le modèle, qui dépend de la clé de chacun.
const _reglagesCours = [
  'description',
  'origine',
  'langue',
  'langue_apprise',
  'langue_apprenant',
  'niveau',
  'seuil_deblocage',
  'plafond_cartes',
  'types_carte',
  'rythme_mots',
  'mots_par_jour',
  'alterner_types',
  'cartes_par_jour',
];

/// Un fichier refusé (CA-6) : abîmé, pas un cours Strata, ou d'une version plus récente ; rien n'est ajouté.
class EchangeRefuse implements Exception {
  const EchangeRefuse({this.plusRecent = false});
  final bool plusRecent;

  /// Ce qu'il faut faire, sous « Ce fichier ne peut pas être importé. »
  String get message => plusRecent
      ? 'Il vient d’une version plus récente de Strata. Mettez Strata à jour, puis rouvrez le fichier.'
      : 'Il est abîmé, ou ce n’est pas un cours Strata. Demandez à la personne de vous le renvoyer.';

  @override
  String toString() => message;
}

/// Un module du fichier, pour l'aperçu.
typedef ModuleRecu = ({String nom, int cartes});

/// Le cours d'un fichier lu et contrôlé, prêt à importer (CA-3).
class CoursRecu {
  const CoursRecu._({
    required this.nom,
    required this.nomFinal,
    required this.deLangue,
    required this.partage,
    required this.modules,
    required this._contenu,
  });

  /// Le nom du cours chez celui qui l'envoie.
  final String nom;

  /// Le nom qu'il prendra : « Python (2) » si « Python » est déjà pris (CA-5).
  final String nomFinal;
  final bool deLangue;

  /// Quand il a été partagé, heure du téléphone.
  final DateTime partage;
  final List<ModuleRecu> modules;
  final Map<String, Object?> _contenu;

  int get cartes => modules.fold(0, (n, m) => n + m.cartes);
}

/// Écrit le fichier d'échange du cours [coursId] (CA-1, CA-2).
Future<Uint8List> exporterCours(Database base, int coursId) async {
  final cours = (await base.query('cours', where: 'cours_id = ?', whereArgs: [coursId])).single;
  final modules = <Map<String, Object?>>[];
  for (final m in await base.query(
    'module',
    where: 'cours_id = ? AND archive = 0',
    whereArgs: [coursId],
    orderBy: 'rang',
  )) {
    final moduleId = m['module_id']! as int;
    final mots = await base.rawQuery(
      '''
      SELECT r.ressource_id, r.titre, r.contenu, t.code FROM ressource r JOIN type_ressource t USING (type_ressource_id)
      WHERE r.module_id = ? AND t.code IN ('mot', 'sujet') ORDER BY r.ressource_id''',
      [moduleId],
    );
    final rangDuMot = {for (final (i, r) in mots.indexed) r['ressource_id']! as int: i};
    // Les exercices d'un mot se fabriquent chez celui qui reçoit, d'après ses cartes (US-53).
    final cartes = await base.rawQuery(
      '''
      SELECT c.*, t.code FROM carte c JOIN type_carte t USING (type_carte_id)
      WHERE c.module_id = ? AND c.decision = 'acceptee' AND c.origine <> 'exercice' ORDER BY c.carte_id''',
      [moduleId],
    );
    if (cartes.isEmpty && mots.isEmpty) continue; // rien à réviser ni à générer
    modules.add({
      'nom': m['nom'],
      'types_carte': ?m['types_carte'],
      'contenu': ?m['contenu'],
      if (mots.isNotEmpty)
        'mots': [
          for (final r in mots) {'titre': r['titre'], 'contenu': r['contenu'], 'sujet': r['code'] == 'sujet'},
        ],
      'cartes': [
        for (final c in cartes)
          {
            'type': c['code'],
            'question': c['question'],
            'phrase': ?c['phrase'],
            'indice': ?c['indice'],
            'phrase_exemple': ?c['phrase_exemple'],
            'reponse': c['reponse'],
            if (c['propositions'] case final String p) 'propositions': jsonDecode(p),
            'palier': c['palier_corrige'] ?? c['palier'],
            'eclaircissement': c['eclaircissement'],
            'approfondissement': ?c['approfondissement'],
            if (c['autres_reponses'] case final String a) 'autres_reponses': jsonDecode(a),
            'mot': ?rangDuMot[c['ressource_id']],
          },
      ],
    });
  }
  final contenu = {
    'format': _format,
    'version': versionEchange,
    'partage': DateTime.now().toUtc().toIso8601String(),
    'cours': {
      'nom': cours['nom'],
      for (final r in _reglagesCours)
        if (cours[r] != null) r: cours[r],
    },
    'modules': modules,
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(contenu)));
}

/// Lit et contrôle un fichier reçu, sans rien ajouter (CA-3, CA-6) ; lève [EchangeRefuse].
Future<CoursRecu> lireEchange(Database base, Uint8List octets) async {
  final Map<String, Object?> contenu;
  try {
    contenu = jsonDecode(utf8.decode(octets)) as Map<String, Object?>;
  } catch (_) {
    throw const EchangeRefuse();
  }
  if (contenu['format'] != _format || contenu['version'] is! int) throw const EchangeRefuse();
  if ((contenu['version']! as int) > versionEchange) throw const EchangeRefuse(plusRecent: true);
  final types = {
    for (final t in await base.query('type_carte', columns: ['code'])) t['code']! as String,
  };
  try {
    final cours = contenu['cours']! as Map<String, Object?>;
    final nom = (cours['nom']! as String).trim();
    if (nom.isEmpty) throw const EchangeRefuse();
    final modules = <ModuleRecu>[];
    for (final m in (contenu['modules']! as List).cast<Map<String, Object?>>()) {
      final mots = ((m['mots'] as List?) ?? const []).cast<Map<String, Object?>>();
      for (final mot in mots) {
        if (mot['titre'] is! String || mot['contenu'] is! String || mot['sujet'] is! bool) throw const EchangeRefuse();
      }
      final cartes = (m['cartes']! as List).cast<Map<String, Object?>>();
      for (final c in cartes) {
        final bon =
            types.contains(c['type']) &&
            c['question'] is String &&
            c['reponse'] is String &&
            c['eclaircissement'] is String &&
            paliers.contains(c['palier']) &&
            (c['mot'] == null || (c['mot'] is int && (c['mot']! as int) < mots.length));
        if (!bon) throw const EchangeRefuse();
      }
      modules.add((nom: (m['nom']! as String).trim(), cartes: cartes.length));
    }
    return CoursRecu._(
      nom: nom,
      nomFinal: await _nomLibre(base, nom),
      deLangue: cours['langue_apprise'] != null,
      partage: DateTime.parse(contenu['partage']! as String).toLocal(),
      modules: modules,
      contenu: contenu,
    );
  } on EchangeRefuse {
    rethrow;
  } catch (_) {
    throw const EchangeRefuse();
  }
}

/// Le nom du cours, ou « nom (2) », « nom (3) »… s'il est déjà pris, archivés compris : rien n'est remplacé (CA-5).
Future<String> _nomLibre(DatabaseExecutor base, String nom) async {
  final pris = {
    for (final c in await base.query('cours', columns: ['nom'])) (c['nom']! as String).trim().toLowerCase(),
  };
  var candidat = nom;
  for (var n = 2; pris.contains(candidat.toLowerCase()); n++) {
    candidat = '$nom ($n)';
  }
  return candidat;
}

/// Ajoute le cours reçu, tout ou rien (CA-4, CA-6) : ses cartes sont prêtes à réviser, sans vérification ; un module
/// avec des cartes arrive validé et suit le déblocage du cours ; un module de mots sans carte reste en préparation.
/// Rend l'identifiant du cours.
Future<int> importerCours(Database base, CoursRecu recu) => base.transaction((txn) async {
  final contenu = recu._contenu;
  final cours = contenu['cours']! as Map<String, Object?>;
  final coursId = await txn.insert('cours', {
    'nom': await _nomLibre(txn, recu.nom),
    for (final r in _reglagesCours)
      if (cours[r] != null) r: cours[r],
  });
  final types = {
    for (final t in await txn.query('type_carte', columns: ['type_carte_id', 'code']))
      t['code']! as String: t['type_carte_id']! as int,
  };
  final typesRessource = {
    for (final t in await txn.query('type_ressource', columns: ['type_ressource_id', 'code']))
      t['code']! as String: t['type_ressource_id']! as int,
  };
  for (final (rang, m) in (contenu['modules']! as List).cast<Map<String, Object?>>().indexed) {
    final cartes = (m['cartes']! as List).cast<Map<String, Object?>>();
    final valide = cartes.isNotEmpty;
    final moduleId = await txn.insert('module', {
      'cours_id': coursId,
      'nom': (m['nom']! as String).trim(),
      'rang': rang + 1,
      'etat_preparation': valide ? 'valide' : 'en_preparation',
      'types_carte': ?m['types_carte'],
      'contenu': ?m['contenu'],
    });
    if (valide) await txn.rawUpdate('UPDATE module SET date_validation = $maintenant WHERE module_id = ?', [moduleId]);
    final mots = [
      for (final mot in ((m['mots'] as List?) ?? const []).cast<Map<String, Object?>>())
        await txn.insert('ressource', {
          'module_id': moduleId,
          'type_ressource_id': typesRessource[mot['sujet'] == true ? 'sujet' : 'mot'],
          'titre': mot['titre'],
          'contenu': mot['contenu'],
        }),
    ];
    for (final c in cartes) {
      final id = await txn.insert('carte', {
        'module_id': moduleId,
        'ressource_id': c['mot'] == null ? null : mots[c['mot']! as int],
        'origine': 'import',
        'type_carte_id': types[c['type']],
        'question': c['question'],
        'phrase': ?c['phrase'],
        'indice': ?c['indice'],
        'phrase_exemple': ?c['phrase_exemple'],
        'reponse': c['reponse'],
        if (c['propositions'] case final List<Object?> p) 'propositions': jsonEncode(p),
        'palier': c['palier'],
        'eclaircissement': c['eclaircissement'],
        'approfondissement': ?c['approfondissement'],
        if (c['autres_reponses'] case final List<Object?> a) 'autres_reponses': jsonEncode(a),
        'decision': 'acceptee',
      });
      await txn.rawUpdate('UPDATE carte SET date_decision = $maintenant WHERE carte_id = ?', [id]);
    }
  }
  await fabriquerExercices(txn, coursId: coursId);
  await ajusterDeblocage(txn, coursId);
  return coursId;
});

/// L'objet et le message d'un cours partagé (US-86 CA-1) : un courriel les reprend, une messagerie prend le message ;
/// l'apprenant peut les changer avant d'envoyer.
(String, String) messagePartage(String nomCours, String nomFichier, Uint8List octets) {
  final modules = (jsonDecode(utf8.decode(octets)) as Map<String, Object?>)['modules']! as List;
  final cartes = modules.fold<int>(0, (n, m) => n + ((m as Map)['cartes']! as List).length);
  final contenu = [
    modules.length == 1 ? '1 module' : '${modules.length} modules',
    cartes == 1 ? '1 carte prête à réviser' : '$cartes cartes prêtes à réviser',
  ].join(', ');
  return (
    'Cours Strata : $nomCours',
    'Je te partage mon cours « $nomCours » ($contenu).\n\n'
        'Pour l’ajouter à ton Strata :\n'
        '1. Enregistre le fichier joint « $nomFichier » dans ton téléphone (dans ta messagerie : « Télécharger » ou '
        '« Enregistrer »).\n'
        '2. Ouvre Strata, onglet Cours, touche « + » puis « Importer un cours ».\n'
        '3. Choisis le fichier, dans « Téléchargements ».',
  );
}
