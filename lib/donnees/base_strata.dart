// Ouverture de la base Strata (SQLite par le paquet sqflite, DT-11, DT-15).
//
// Faire évoluer le schéma sans perdre de données (T-04 CA-4) : augmenter [versionSchema] et ajouter à
// [migrationsStrata] les instructions qui font passer de la version précédente à la nouvelle. Une base neuve
// est créée en version 1, puis passe par toutes les mises à jour, comme une base existante.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'consignes.dart';
import 'exercices_mot.dart';
import 'schema.dart';
import 'valeurs_depart.dart';

/// Version actuelle du schéma de la base.
const versionSchema = 44;

/// Mises à jour du schéma : version visée → instructions SQL depuis la version précédente.
final migrationsStrata = <int, List<String>>{
  // T-09 CA-4 : première consigne, règles des motifs affinées, définition de « fausse » élargie à l'éclaircissement.
  2: [
    "INSERT INTO consigne (numero_version, contenu) VALUES ('1.0', ${_texteSql(consigneV1)})",
    for (final MapEntry(key: code, value: regle) in reglesMotifs.entries)
      'UPDATE motif_rejet SET regle_consigne = ${_texteSql(regle)}, date_modification = $maintenant '
          "WHERE code = '$code'",
    'UPDATE motif_rejet SET definition = ${_texteSql(definitionFausse)}, date_modification = $maintenant '
        "WHERE code = 'fausse'",
  ],
  // US-05 : palier proposé, palier corrigé et éclaircissement de chaque carte.
  3: migrationCarteV3,
  // Correction d'US-05 : modules figés en tête du cours, déblocage remis d'aplomb.
  4: migrationOrdreV4,
  // US-15 : la série de chaque séance, enregistrée au lancement, et sa durée.
  5: migrationSeanceV5,
  // US-18 : le bandeau de l'onglet Révisions, réduit ou déplié, au choix de l'apprenant.
  6: migrationParametresV6,
  // US-34 : la date de la dernière sauvegarde, pour la pastille de Paramètres.
  7: ['ALTER TABLE parametres ADD COLUMN date_sauvegarde TEXT'],
  // US-37 : le type de ressource Markdown (.md), découpé en sections d'après ses titres.
  8: ["INSERT OR IGNORE INTO type_ressource (code, libelle, structure) VALUES ('markdown', 'Markdown', 1)"],
  // US-35 : l'heure du rappel du matin, vide s'il est désactivé.
  9: ['ALTER TABLE parametres ADD COLUMN heure_rappel TEXT'],
  // US-39 : le modèle choisi pour chaque fournisseur, vide tant qu'on garde celui de la construction.
  10: ['ALTER TABLE parametres ADD COLUMN modele_claude TEXT', 'ALTER TABLE parametres ADD COLUMN modele_mistral TEXT'],
  // US-47 : un module bloqué ou débloqué à la main, et la marque « à la main » du journal.
  11: migrationChoixManuelV11,
  // T-17 : un module validé reçoit des apports (cartes écrites à la main, mots) ; jetons de chaque génération.
  12: migrationApportsV12,
  // US-48 : l'approfondissement d'une carte, demandé en séance au service d'IA ; vide tant qu'il n'y en a pas.
  13: ['ALTER TABLE carte ADD COLUMN approfondissement TEXT'],
  // US-49 : un cours de langue (langue apprise, votre langue, niveau) et la gamme du modèle de chaque cours ; vides
  // tant qu'on garde les valeurs par défaut. `cours.langue` reste la langue du contenu, repérée à la génération.
  14: [
    'ALTER TABLE cours ADD COLUMN langue_apprise TEXT',
    'ALTER TABLE cours ADD COLUMN langue_apprenant TEXT',
    'ALTER TABLE cours ADD COLUMN niveau TEXT',
    'ALTER TABLE cours ADD COLUMN modele TEXT',
  ],
  // US-61 : le seuil de déblocage et les cartes par module de chaque cours ; vides : selon le type du cours.
  15: ['ALTER TABLE cours ADD COLUMN seuil_deblocage INTEGER', 'ALTER TABLE cours ADD COLUMN plafond_cartes INTEGER'],
  // US-51 : les types de carte d'un mot, avec leur façon de répondre et leur échelon (échelle du mot, US-59) ; la
  // consigne « mot », à part de celle des modules.
  16: [
    "ALTER TABLE type_carte ADD COLUMN forme_reponse TEXT NOT NULL DEFAULT 'ouverte' "
        "CHECK (forme_reponse IN ('qcm', 'ouverte'))",
    'ALTER TABLE type_carte ADD COLUMN echelon INTEGER',
    "UPDATE type_carte SET forme_reponse = 'qcm' WHERE code = 'qcm'",
    for (final t in typesCarteMot)
      'INSERT OR IGNORE INTO type_carte (code, libelle, juge_par, poids, forme_reponse, echelon) VALUES '
          "('${t.code}', ${_texteSql(t.libelle)}, '${t.jugePar}', ${t.poids}, '${t.formeReponse}', ${t.echelon})",
    "ALTER TABLE consigne ADD COLUMN sujet TEXT NOT NULL DEFAULT 'module' CHECK (sujet IN ('module', 'mot'))",
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('mot 1.0', ${_texteSql(consigneMotV1)}, 'mot')",
  ],
  // Essai d'US-51 : consigne « mot » 1.1, l'éclaircissement devient une phrase exemple et sa traduction.
  17: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('mot 1.1', ${_texteSql(consigneMotV11)}, 'mot')",
  ],
  // Consigne « mot » 1.2 : phrases vivantes, réemploi des mots appris, mots qui vont avec, moyen de s'en souvenir.
  18: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('mot 1.2', ${_texteSql(consigneMotV12)}, 'mot')",
  ],
  // Consigne « mot » 1.3 : la phrase exemple et sa traduction dans la réponse, un « En savoir plus » plus large.
  19: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('mot 1.3', ${_texteSql(consigneMotV13)}, 'mot')",
  ],
  // US-57 : les types de carte choisis pour un cours de langue ; vide : tous.
  20: ['ALTER TABLE cours ADD COLUMN types_carte TEXT'],
  // US-59 : le rythme des mots, celui des Paramètres (vide : normal) et celui d'un cours (vide : celui des Paramètres).
  21: ['ALTER TABLE parametres ADD COLUMN rythme_mots TEXT', 'ALTER TABLE cours ADD COLUMN rythme_mots TEXT'],
  // US-62 : les types de carte choisis pour un module ; vide : ceux de son cours.
  22: ['ALTER TABLE module ADD COLUMN types_carte TEXT'],
  // US-58 : les mots nouveaux par jour d'un cours de langue ; vide : 10.
  23: ['ALTER TABLE cours ADD COLUMN mots_par_jour INTEGER'],
  // US-53 : les exercices d'un mot (phrase à trous, dictée). Ceux des mots déjà acceptés : voir [ouvrirBase].
  24: [
    ...migrationExercicesV24,
    for (final t in exercicesMot)
      'INSERT OR IGNORE INTO type_carte (code, libelle, juge_par, poids, forme_reponse, echelon) VALUES '
          "('${t.code}', ${_texteSql(t.libelle)}, '${t.jugePar}', ${t.poids}, '${t.formeReponse}', ${t.echelon})",
  ],
  // US-64 : alterner les types de cartes d'un mot à l'autre.
  25: ['ALTER TABLE cours ADD COLUMN alterner_types INTEGER NOT NULL DEFAULT 0 CHECK (alterner_types IN (0, 1))'],
  // US-56 : les sujets de grammaire, leurs types de carte, leur consigne, les autres réponses admises.
  26: [
    ...migrationSujetsV26,
    for (final t in typesCarteSujet)
      'INSERT OR IGNORE INTO type_carte (code, libelle, juge_par, poids, forme_reponse) VALUES '
          "('${t.code}', ${_texteSql(t.libelle)}, '${t.jugePar}', ${t.poids}, '${t.formeReponse}')",
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('sujet 1.0', ${_texteSql(consigneSujetV1)}, 'sujet')",
  ],
  // Essai d'US-56 : consigne « sujet » 1.1, sans la carte de règle.
  27: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('sujet 1.1', ${_texteSql(consigneSujetV11)}, 'sujet')",
  ],
  // US-55 : consigne « mot » 1.4, la phrase d'un mot partagé.
  28: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('mot 1.4', ${_texteSql(consigneMotV14)}, 'mot')",
  ],
  // US-56 CA-9 : consigne « sujet » 1.2, les sujets qui opposent deux mots.
  29: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('sujet 1.2', ${_texteSql(consigneSujetV12)}, 'sujet')",
  ],
  // US-54 : la phrase à reconstruire. Celles des mots déjà acceptés : voir [ouvrirBase].
  30: [
    for (final t in exercicesMot)
      'INSERT OR IGNORE INTO type_carte (code, libelle, juge_par, poids, forme_reponse, echelon) VALUES '
          "('${t.code}', ${_texteSql(t.libelle)}, '${t.jugePar}', ${t.poids}, '${t.formeReponse}', ${t.echelon})",
  ],
  // US-68 : l'explication d'une réponse fausse, gardée avec la révision ; vide tant qu'elle n'est pas demandée.
  31: ['ALTER TABLE revision ADD COLUMN explication TEXT'],
  // US-69 : la voix de chaque langue et leur vitesse ; vides : celles d'Android.
  32: ['ALTER TABLE parametres ADD COLUMN voix TEXT', 'ALTER TABLE parametres ADD COLUMN vitesse_voix TEXT'],
  // US-65 : la lecture à voix haute.
  33: [
    for (final t in exercicesMot)
      'INSERT OR IGNORE INTO type_carte (code, libelle, juge_par, poids, forme_reponse, echelon) VALUES '
          "('${t.code}', ${_texteSql(t.libelle)}, '${t.jugePar}', ${t.poids}, '${t.formeReponse}', ${t.echelon})",
  ],
  // US-66 : consigne « sujet » 1.3, QCM et traductions pour un sujet qui oppose des mots.
  34: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('sujet 1.3', ${_texteSql(consigneSujetV13)}, 'sujet')",
  ],
  // US-78 : chaque appel au service d'IA et ses jetons, pour le coût du mois ; les générations déjà faites recopiées.
  35: migrationAppelsV35,
  // US-81 : les cartes par jour d'un cours de langue ; mots_par_jour devient le minimum de mots nouveaux. Les cours de
  // langue existants passent à 30 cartes et 3 mots, une seule fois (colonne encore vide).
  36: [
    'ALTER TABLE cours ADD COLUMN cartes_par_jour INTEGER',
    'UPDATE cours SET cartes_par_jour = 30, mots_par_jour = 3 '
        'WHERE cartes_par_jour IS NULL AND langue_apprise IS NOT NULL',
  ],
  // US-84 : la génération en différé ; le lot envoyé au fournisseur, l'appel compté à moitié prix, le dernier choix.
  37: [
    'ALTER TABLE generation ADD COLUMN lot_id TEXT',
    'ALTER TABLE appel_ia ADD COLUMN par_lot INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE parametres ADD COLUMN generation_differee INTEGER NOT NULL DEFAULT 0',
  ],
  // US-89 : consigne « sujet » 1.4, les QCM et les traductions seulement s'ils sont voulus.
  38: [
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('sujet 1.4', ${_texteSql(consigneSujetV14)}, 'sujet')",
  ],
  // US-86 : une carte peut venir d'un cours reçu d'un autre Strata.
  39: migrationImportV39,
  // US-91 : le thème choisi, « Comme le téléphone » au départ.
  40: [
    "ALTER TABLE parametres ADD COLUMN theme TEXT NOT NULL DEFAULT 'telephone' "
        "CHECK (theme IN ('telephone', 'clair', 'sombre'))",
  ],
  // US-82 : une ressource faite de photos transcrites.
  41: ["INSERT OR IGNORE INTO type_ressource (code, libelle, structure) VALUES ('photos', 'Photos', 1)"],
  // US-95 : l'heure du rappel du soir, 20 h au départ (vide : désactivé).
  42: ["ALTER TABLE parametres ADD COLUMN heure_rappel_soir TEXT DEFAULT '20:00'"],
  // US-97 : ce que contient un module d'un cours de langue, des mots ou des documents (vide : selon le type du cours).
  43: ["ALTER TABLE module ADD COLUMN contenu TEXT CHECK (contenu IN ('mots', 'documents'))"],
  // US-97 : la consigne « langue », l'indice et la phrase d'exemple d'une carte.
  44: [
    ...migrationLangueV44,
    "INSERT OR IGNORE INTO consigne (numero_version, contenu, sujet) VALUES ('langue 1.0', ${_texteSql(consigneLangueV1)}, 'langue')",
  ],
};

/// Une instruction qui ajoute une colonne : la table, puis la colonne.
final _ajoutDeColonne = RegExp(r'^ALTER TABLE (\w+) ADD COLUMN (\w+)', caseSensitive: false);

/// Refus d'ouvrir une base venue d'une version plus récente de l'application (T-04 CA-4) : rien n'y est changé.
class BasePlusRecente implements Exception {
  const BasePlusRecente(this.base, this.application);
  final int base;
  final int application;
  @override
  String toString() => 'Base en version $base, application en version $application : mettez Strata à jour.';
}

/// Texte SQL entre apostrophes, les apostrophes droites du texte doublées.
String _texteSql(String texte) => "'${texte.replaceAll("'", "''")}'";

/// Nom du fichier de la base, dans le dossier des bases de l'application. Les tests de bout en bout en prennent un
/// autre, passé à la construction (`--dart-define=STRATA_BASE=strata_test.db`, T-04 CA-6).
const nomFichierBase = String.fromEnvironment('STRATA_BASE', defaultValue: 'strata.db');

/// Ouvre la base, en la créant ou en la mettant à jour si besoin.
///
/// [fabrique] et [chemin] servent aux tests (base sur le PC) ; [version] et [migrations] permettent d'éprouver
/// une mise à jour du schéma.
/// [connexionAPart] : une connexion à soi, pour la tâche de fond.
Future<Database> ouvrirBase({
  DatabaseFactory? fabrique,
  String? chemin,
  int version = versionSchema,
  Map<int, List<String>>? migrations,
  bool connexionAPart = false,
}) async {
  final etapes = migrations ?? migrationsStrata;
  final f = fabrique ?? databaseFactory;
  final fichier = chemin ?? p.join(await f.getDatabasesPath(), nomFichierBase);

  Future<void> migrer(Database base, int depuis, int vers) async {
    for (var v = depuis + 1; v <= vers; v++) {
      for (final instruction in etapes[v] ?? const <String>[]) {
        // Une colonne déjà là n'est pas rajoutée : une version plus ancienne de l'application (avant le refus
        // ci-dessous) a pu redescendre le numéro de la base sans retirer ses colonnes (Galaxy, 6/12/2026).
        if (_ajoutDeColonne.firstMatch(instruction) case final m?) {
          final colonnes = await base.rawQuery('PRAGMA table_info(${m[1]})');
          if (colonnes.any((c) => c['name'] == m[2])) continue;
        }
        await base.execute(instruction);
      }
    }
    // Les identifiants externes ne sont pas contrôlés pendant la mise à jour (une table refaite, version 12) : une
    // référence cassée annule toute la mise à jour (ENF-03).
    final casses = await base.rawQuery('PRAGMA foreign_key_check');
    if (casses.isNotEmpty) throw StateError('Mise à jour du schéma : références cassées ($casses).');
  }

  return f.openDatabase(
    fichier,
    options: OpenDatabaseOptions(
      version: version,
      // La tâche de fond (US-84) ouvre sa propre connexion : la fermer ne ferme pas celle de l'application, que sqflite
      // partagerait sinon entre les deux.
      singleInstance: !connexionAPart,
      // SQLite ne contrôle les identifiants externes que si on le lui demande, à chaque ouverture : après la création
      // ou la mise à jour, car refaire une table demande de les laisser de côté, et la consigne est sans effet dans
      // une transaction (procédure de SQLite, « Making Other Kinds Of Table Schema Changes »).
      onConfigure: (base) => base.execute('PRAGMA foreign_keys = OFF'),
      onOpen: (base) => base.execute('PRAGMA foreign_keys = ON'),
      // sqflite exécute onCreate et onUpgrade dans une transaction : une interruption n'en laisse rien (ENF-03).
      onCreate: (base, v) async {
        for (final instruction in schemaV1) {
          await base.execute(instruction);
        }
        await _poserValeursDepart(base);
        await migrer(base, 1, v);
      },
      onUpgrade: (base, ancienne, nouvelle) async {
        await migrer(base, ancienne, nouvelle);
        // Les exercices des mots déjà acceptés, une seule fois : ceux de la version 24 (US-53 CA-10), la phrase à
        // reconstruire de la version 30 (US-54 CA-7).
        if (ancienne < 30 && nouvelle >= 30) await fabriquerExercices(base);
      },
      // Une base d'une version plus récente de l'application : refusée, intacte ; sinon sqflite noterait la version
      // plus ancienne et la mise à jour suivante rejouerait des étapes déjà faites (T-04 CA-4).
      onDowngrade: (base, ancienne, nouvelle) => throw BasePlusRecente(ancienne, nouvelle),
    ),
  );
}

Future<void> _poserValeursDepart(Database base) async {
  for (final t in typesRessource) {
    await base.insert('type_ressource', t);
  }
  for (final t in typesCarte) {
    await base.insert('type_carte', t);
  }
  for (final m in motifsRejet) {
    await base.insert('motif_rejet', m);
  }
  await base.insert('parametres', parametresDepart);
}
