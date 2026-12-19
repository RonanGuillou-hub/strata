// Schéma de la base Strata, version 1 : les 14 tables du dictionnaire des données (cahier des charges, partie 6).
// Le test T-04 CA-1 le compare à docs/donnees.json, exporté du dictionnaire : tout écart fait échouer les tests.
//
// Conventions (cahier, 6.2 ; DT-10, DT-11) :
// - clé primaire <table>_id ; un identifiant externe porte le nom de la clé qu'il désigne ;
// - dates-heures en texte ISO 8601, en temps universel, remplies par défaut par SQLite ;
//   seule seance.date_jour est une date locale (AAAA-MM-JJ) ;
// - booléens en entiers 0 ou 1, listes fixes contrôlées par CHECK.
//
// Les bornes du plafond viennent de configuration.dart. Si elles changeaient, une base existante garderait les
// anciennes : il faudrait aussi une mise à jour du schéma (base_strata.dart).

import '../configuration.dart';

/// Valeur par défaut d'une date-heure : maintenant, en temps universel, au format ISO 8601 (2026-11-23T14:05:09.123Z).
const maintenant = "(strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))";

String _booleen(String nom, {bool defaut = false}) =>
    '$nom INTEGER NOT NULL DEFAULT ${defaut ? 1 : 0} CHECK ($nom IN (0, 1))';

String _liste(String nom, List<String> valeurs, {String? defaut, bool obligatoire = true}) =>
    '$nom TEXT${obligatoire ? ' NOT NULL' : ''}${defaut != null ? " DEFAULT '$defaut'" : ''} '
    "CHECK ($nom IN (${valeurs.map((v) => "'$v'").join(', ')}))";

const _suivi =
    'date_creation TEXT NOT NULL DEFAULT $maintenant,\n'
    '  date_modification TEXT NOT NULL DEFAULT $maintenant';
const _creationSeule = 'date_creation TEXT NOT NULL DEFAULT $maintenant';
final _archivage = '${_booleen('archive')},\n  date_archivage TEXT';

const _etatsProgression = ['bloque', 'debloque', 'maitrise', 'a_consolider'];

/// Instructions de création du schéma, version 1, dans l'ordre des dépendances.
final schemaV1 = <String>[
  '''CREATE TABLE cours (
  cours_id INTEGER PRIMARY KEY,
  nom TEXT NOT NULL UNIQUE,
  description TEXT,
  origine TEXT,
  langue TEXT,
  $_archivage,
  $_suivi
)''',
  '''CREATE TABLE module (
  module_id INTEGER PRIMARY KEY,
  cours_id INTEGER NOT NULL REFERENCES cours (cours_id),
  nom TEXT NOT NULL,
  rang INTEGER NOT NULL,
  ${_liste('etat_preparation', ['en_preparation', 'genere', 'valide'], defaut: 'en_preparation')},
  ${_liste('etat_progression', _etatsProgression, defaut: 'bloque')},
  date_validation TEXT,
  date_deblocage TEXT,
  date_premiere_maitrise TEXT,
  $_archivage,
  $_suivi,
  UNIQUE (cours_id, rang)
)''',
  '''CREATE TABLE type_ressource (
  type_ressource_id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  libelle TEXT NOT NULL,
  ${_booleen('structure')},
  $_archivage,
  $_suivi
)''',
  '''CREATE TABLE ressource (
  ressource_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  type_ressource_id INTEGER NOT NULL REFERENCES type_ressource (type_ressource_id),
  titre TEXT NOT NULL,
  nom_fichier TEXT,
  adresse TEXT,
  contenu TEXT NOT NULL,
  $_suivi
)''',
  // Une ressource retirée en préparation est effacée avec ses sections (EF-04).
  '''CREATE TABLE section (
  section_id INTEGER PRIMARY KEY,
  ressource_id INTEGER NOT NULL REFERENCES ressource (ressource_id) ON DELETE CASCADE,
  rang INTEGER NOT NULL,
  titre TEXT,
  contenu TEXT NOT NULL,
  $_creationSeule
)''',
  '''CREATE TABLE type_carte (
  type_carte_id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  libelle TEXT NOT NULL,
  ${_liste('juge_par', ['application', 'apprenant'])},
  poids INTEGER NOT NULL,
  $_archivage,
  $_suivi
)''',
  '''CREATE TABLE motif_rejet (
  motif_rejet_id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  libelle TEXT NOT NULL,
  definition TEXT NOT NULL,
  regle_consigne TEXT NOT NULL,
  $_archivage,
  $_suivi
)''',
  '''CREATE TABLE consigne (
  consigne_id INTEGER PRIMARY KEY,
  numero_version TEXT NOT NULL UNIQUE,
  contenu TEXT NOT NULL,
  $_archivage,
  $_suivi
)''',
  '''CREATE TABLE generation (
  generation_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  consigne_id INTEGER NOT NULL REFERENCES consigne (consigne_id),
  service_ia TEXT NOT NULL,
  date_debut TEXT NOT NULL DEFAULT $maintenant,
  date_fin TEXT,
  ${_liste('issue', ['en_cours', 'terminee', 'interrompue', 'echouee'], defaut: 'en_cours')},
  nb_cartes_produites INTEGER,
  nb_doublons_ecartes INTEGER,
  $_suivi
)''',
  // RG-18 : le motif est obligatoire pour une carte rejetée, et vide sinon.
  '''CREATE TABLE carte (
  carte_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  ressource_id INTEGER NOT NULL REFERENCES ressource (ressource_id),
  section_id INTEGER REFERENCES section (section_id),
  generation_id INTEGER NOT NULL REFERENCES generation (generation_id),
  type_carte_id INTEGER NOT NULL REFERENCES type_carte (type_carte_id),
  question TEXT NOT NULL,
  reponse TEXT NOT NULL,
  propositions TEXT,
  ${_liste('decision', ['a_verifier', 'acceptee', 'rejetee'], defaut: 'a_verifier')},
  motif_rejet_id INTEGER REFERENCES motif_rejet (motif_rejet_id),
  date_decision TEXT,
  ${_liste('etat_memorisation', ['nouvelle', 'apprentissage', 'revision', 'reapprentissage'], defaut: 'nouvelle')},
  date_echeance TEXT,
  date_revision TEXT,
  stabilite REAL,
  difficulte REAL,
  etape INTEGER,
  $_suivi,
  CHECK ((decision = 'rejetee') = (motif_rejet_id IS NOT NULL))
)''',
  '''CREATE TABLE seance (
  seance_id INTEGER PRIMARY KEY,
  cours_id INTEGER NOT NULL REFERENCES cours (cours_id),
  date_jour TEXT NOT NULL CHECK (date_jour GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  date_debut TEXT NOT NULL DEFAULT $maintenant,
  date_fin TEXT,
  nb_cartes_prevues INTEGER NOT NULL,
  nb_cartes_revisees INTEGER NOT NULL DEFAULT 0,
  ${_booleen('comptee')},
  $_suivi
)''',
  '''CREATE TABLE revision (
  revision_id INTEGER PRIMARY KEY,
  carte_id INTEGER NOT NULL REFERENCES carte (carte_id),
  seance_id INTEGER NOT NULL REFERENCES seance (seance_id),
  ${_liste('resultat', ['a_revoir', 'difficile', 'bien', 'facile'])},
  reponse_choisie TEXT,
  duree_secondes INTEGER NOT NULL,
  $_creationSeule
)''',
  '''CREATE TABLE changement_etat (
  changement_etat_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  seance_id INTEGER REFERENCES seance (seance_id),
  ${_liste('ancien_etat', _etatsProgression)},
  ${_liste('nouvel_etat', _etatsProgression)},
  retention REAL NOT NULL,
  $_creationSeule
)''',
  // Une seule ligne de paramètres (parametres_id = 1).
  '''CREATE TABLE parametres (
  parametres_id INTEGER PRIMARY KEY CHECK (parametres_id = 1),
  plafond_cartes INTEGER NOT NULL DEFAULT $plafondCartesDepart
    CHECK (plafond_cartes BETWEEN $plafondCartesMin AND $plafondCartesMax),
  ${_booleen('cle_verifiee')},
  $_suivi
)''',
];

/// Paliers d'une carte (RG-47) : l'effort qu'elle demande à l'apprenant.
const paliers = ['simple', 'intermediaire', 'expert'];

/// Mise à jour du schéma version 3 (US-05) : palier proposé, palier corrigé et éclaircissement de chaque carte
/// (cahier des charges 0.24, RG-47, RG-48).
///
/// SQLite n'ajoute pas une colonne obligatoire sans valeur par défaut : la table est refaite (procédure de SQLite,
/// « Making Other Kinds Of Table Schema Changes »). Aucune carte n'existe avant US-05, qui est la première à en
/// créer : la copie ne transporte rien, mais elle reste écrite pour qu'aucune donnée ne puisse se perdre.
/// Une carte qui n'aurait pas de palier ferait échouer la copie, donc toute la mise à jour (ENF-03).
final migrationCarteV3 = <String>[
  '''CREATE TABLE carte_v3 (
  carte_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  ressource_id INTEGER NOT NULL REFERENCES ressource (ressource_id),
  section_id INTEGER REFERENCES section (section_id),
  generation_id INTEGER NOT NULL REFERENCES generation (generation_id),
  type_carte_id INTEGER NOT NULL REFERENCES type_carte (type_carte_id),
  question TEXT NOT NULL,
  reponse TEXT NOT NULL,
  propositions TEXT,
  ${_liste('palier', paliers)},
  ${_liste('palier_corrige', paliers, obligatoire: false)},
  eclaircissement TEXT NOT NULL,
  ${_liste('decision', ['a_verifier', 'acceptee', 'rejetee'], defaut: 'a_verifier')},
  motif_rejet_id INTEGER REFERENCES motif_rejet (motif_rejet_id),
  date_decision TEXT,
  ${_liste('etat_memorisation', ['nouvelle', 'apprentissage', 'revision', 'reapprentissage'], defaut: 'nouvelle')},
  date_echeance TEXT,
  date_revision TEXT,
  stabilite REAL,
  difficulte REAL,
  etape INTEGER,
  $_suivi,
  CHECK ((decision = 'rejetee') = (motif_rejet_id IS NOT NULL))
)''',
  'INSERT INTO carte_v3 (carte_id, module_id, ressource_id, section_id, generation_id, type_carte_id, question, '
      'reponse, propositions, decision, motif_rejet_id, date_decision, etat_memorisation, date_echeance, '
      'date_revision, stabilite, difficulte, etape, date_creation, date_modification) '
      'SELECT carte_id, module_id, ressource_id, section_id, generation_id, type_carte_id, question, reponse, '
      'propositions, decision, motif_rejet_id, date_decision, etat_memorisation, date_echeance, date_revision, '
      'stabilite, difficulte, etape, date_creation, date_modification FROM carte',
  'DROP TABLE carte',
  'ALTER TABLE carte_v3 RENAME TO carte',
];

/// Mise à jour du schéma version 4 (décision du 27/11/2026, correction d'US-05) : dans chaque cours, les modules
/// figés (générés ou validés) passent en tête, dans leur ordre, devant les modules en préparation ; les modules
/// archivés restent à la fin. Puis, dans les cours sans séance, le premier module est débloqué et les autres
/// bloqués (US-02 CA-2). Aucune table ne change : seuls les rangs et le déblocage sont remis d'aplomb.
final migrationOrdreV4 = <String>[
  '''CREATE TEMP TABLE ordre_v4 AS
  SELECT module_id, ROW_NUMBER() OVER (
    PARTITION BY cours_id ORDER BY archive, etat_preparation = 'en_preparation', rang
  ) AS nouveau_rang, rang AS ancien_rang
  FROM module''',
  // Rangs uniques dans un cours : on passe par des rangs négatifs pour éviter les collisions.
  'UPDATE module SET rang = -rang',
  '''UPDATE module SET
    rang = (SELECT nouveau_rang FROM ordre_v4 o WHERE o.module_id = module.module_id),
    date_modification = CASE
      WHEN (SELECT nouveau_rang <> ancien_rang FROM ordre_v4 o WHERE o.module_id = module.module_id) THEN $maintenant
      ELSE date_modification END''',
  'DROP TABLE ordre_v4',
  '''UPDATE module SET
    etat_progression = CASE WHEN rang = 1 THEN 'debloque' ELSE 'bloque' END,
    date_deblocage = CASE WHEN rang = 1 THEN COALESCE(date_deblocage, $maintenant) ELSE NULL END,
    date_modification = $maintenant
  WHERE archive = 0 AND cours_id NOT IN (SELECT cours_id FROM seance)
    AND etat_progression <> CASE WHEN rang = 1 THEN 'debloque' ELSE 'bloque' END''',
];

/// Mise à jour du schéma version 5 (US-15, 29/11/2026) : chaque séance garde sa série, enregistrée au lancement
/// (identifiants des cartes, en JSON, dans l'ordre), pour que « Reprendre » continue la même séance sans la
/// recomposer (RG-26) ; et sa durée, à sa fin (RG-32). Les séances déjà enregistrées n'ont ni l'une ni l'autre.
const migrationSeanceV5 = <String>[
  'ALTER TABLE seance ADD COLUMN serie TEXT',
  'ALTER TABLE seance ADD COLUMN duree_secondes INTEGER',
];

/// Mise à jour du schéma version 6 (US-18, 29/11/2026) : le choix de l'apprenant de réduire le bandeau de l'onglet
/// Révisions, gardé d'une ouverture à l'autre (US-18 CA-6). Déplié au départ.
final migrationParametresV6 = <String>['ALTER TABLE parametres ADD COLUMN ${_booleen('bandeau_reduit')}'];

/// Mise à jour du schéma version 11 (US-47) : le choix de l'apprenant sur le déblocage d'un module, vide tant que la
/// règle mène (« bloque » : la règle ne le débloque plus ; « debloque » : il le reste) ; et, au journal des
/// changements d'état, ceux faits à la main, qui ne s'annoncent pas en fin de séance.
final migrationChoixManuelV11 = <String>[
  "ALTER TABLE module ADD COLUMN choix_manuel TEXT CHECK (choix_manuel IN ('bloque', 'debloque'))",
  'ALTER TABLE changement_etat ADD COLUMN ${_booleen('a_la_main')}',
];

/// Mise à jour du schéma version 12 (T-17, 7/12/2026) : un module validé reçoit des apports (`docs/module-vivant.md`).
/// Une carte écrite à la main n'a ni ressource ni génération : la table des cartes est refaite, ces deux colonnes
/// devenues facultatives, et la colonne `origine` dit d'où vient chaque carte ; les cartes existantes, toutes
/// générées, sont recopiées à l'identique. Les identifiants externes ne sont pas contrôlés pendant la mise à jour
/// (procédure de SQLite pour refaire une table) ; ils sont vérifiés à sa fin ([ouvrirBase]). Puis le type de
/// ressource « mot », accepté en apport, et les jetons de chaque génération, pour en mesurer le coût.
final migrationApportsV12 = <String>[
  '''CREATE TABLE carte_v12 (
  carte_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  ressource_id INTEGER REFERENCES ressource (ressource_id),
  section_id INTEGER REFERENCES section (section_id),
  generation_id INTEGER REFERENCES generation (generation_id),
  ${_liste('origine', ['generation', 'main'], defaut: 'generation')},
  type_carte_id INTEGER NOT NULL REFERENCES type_carte (type_carte_id),
  question TEXT NOT NULL,
  reponse TEXT NOT NULL,
  propositions TEXT,
  ${_liste('palier', paliers)},
  ${_liste('palier_corrige', paliers, obligatoire: false)},
  eclaircissement TEXT NOT NULL,
  ${_liste('decision', ['a_verifier', 'acceptee', 'rejetee'], defaut: 'a_verifier')},
  motif_rejet_id INTEGER REFERENCES motif_rejet (motif_rejet_id),
  date_decision TEXT,
  ${_liste('etat_memorisation', ['nouvelle', 'apprentissage', 'revision', 'reapprentissage'], defaut: 'nouvelle')},
  date_echeance TEXT,
  date_revision TEXT,
  stabilite REAL,
  difficulte REAL,
  etape INTEGER,
  $_suivi,
  CHECK ((decision = 'rejetee') = (motif_rejet_id IS NOT NULL)),
  CHECK ((origine = 'generation') = (ressource_id IS NOT NULL)),
  CHECK ((origine = 'generation') = (generation_id IS NOT NULL))
)''',
  'INSERT INTO carte_v12 (carte_id, module_id, ressource_id, section_id, generation_id, origine, type_carte_id, '
      'question, reponse, propositions, palier, palier_corrige, eclaircissement, decision, motif_rejet_id, '
      'date_decision, etat_memorisation, date_echeance, date_revision, stabilite, difficulte, etape, date_creation, '
      'date_modification) '
      "SELECT carte_id, module_id, ressource_id, section_id, generation_id, 'generation', type_carte_id, question, "
      'reponse, propositions, palier, palier_corrige, eclaircissement, decision, motif_rejet_id, date_decision, '
      'etat_memorisation, date_echeance, date_revision, stabilite, difficulte, etape, date_creation, '
      'date_modification FROM carte',
  'DROP TABLE carte',
  'ALTER TABLE carte_v12 RENAME TO carte',
  'ALTER TABLE type_ressource ADD COLUMN ${_booleen('apport')}',
  "INSERT OR IGNORE INTO type_ressource (code, libelle, structure, apport) VALUES ('mot', 'Mot', 0, 1)",
  'ALTER TABLE generation ADD COLUMN jetons_entree INTEGER',
  'ALTER TABLE generation ADD COLUMN jetons_sortie INTEGER',
];

const _colonnesCarteV23 =
    'carte_id, module_id, ressource_id, section_id, generation_id, origine, type_carte_id, question, reponse, '
    'propositions, palier, palier_corrige, eclaircissement, approfondissement, decision, motif_rejet_id, '
    'date_decision, etat_memorisation, date_echeance, date_revision, stabilite, difficulte, etape, date_creation, '
    'date_modification';

const _colonnesTypeCarteV23 =
    'type_carte_id, code, libelle, juge_par, poids, forme_reponse, echelon, archive, date_archivage, date_creation, '
    'date_modification';

/// Mise à jour du schéma version 26 (US-56) : les sujets de grammaire. La table consigne est refaite pour accepter la
/// consigne « sujet » (SQLite ne change pas une contrainte), toutes ses lignes recopiées. « langue »
/// (US-97) y est admise pour une base redescendue, qui en a déjà une.
final migrationSujetsV26 = <String>[
  '''CREATE TABLE consigne_v26 (
  consigne_id INTEGER PRIMARY KEY,
  numero_version TEXT NOT NULL UNIQUE,
  contenu TEXT NOT NULL,
  ${_liste('sujet', ['module', 'mot', 'sujet', 'langue'], defaut: 'module')},
  $_archivage,
  $_suivi
)''',
  'INSERT INTO consigne_v26 ($_colonnesConsigne) SELECT $_colonnesConsigne FROM consigne',
  'DROP TABLE consigne',
  'ALTER TABLE consigne_v26 RENAME TO consigne',
  "INSERT OR IGNORE INTO type_ressource (code, libelle, structure, apport) VALUES ('sujet', 'Sujet de grammaire', 0, 1)",
  'ALTER TABLE carte ADD COLUMN autres_reponses TEXT',
];

/// Mise à jour du schéma version 44 (US-97) : la consigne « langue » (un cours écrit dans un cours de langue), la table
/// consigne refaite pour l'accepter comme en version 26 ; l'indice d'une phrase à compléter et la phrase d'exemple
/// d'une carte, dont l'application tire la dictée, la phrase à reconstruire et la lecture.
final migrationLangueV44 = <String>[
  '''CREATE TABLE consigne_v44 (
  consigne_id INTEGER PRIMARY KEY,
  numero_version TEXT NOT NULL UNIQUE,
  contenu TEXT NOT NULL,
  ${_liste('sujet', ['module', 'mot', 'sujet', 'langue'], defaut: 'module')},
  $_archivage,
  $_suivi
)''',
  'INSERT INTO consigne_v44 ($_colonnesConsigne) SELECT $_colonnesConsigne FROM consigne',
  'DROP TABLE consigne',
  'ALTER TABLE consigne_v44 RENAME TO consigne',
  'ALTER TABLE carte ADD COLUMN indice TEXT',
  'ALTER TABLE carte ADD COLUMN phrase_exemple TEXT',
];

const _colonnesConsigne =
    'consigne_id, numero_version, contenu, sujet, archive, date_archivage, date_creation, date_modification';

/// Mise à jour du schéma version 24 (US-53) : les exercices d'un mot, cartes d'origine « exercice » fabriquées par
/// l'application (une ressource, pas de génération), avec la phrase à compléter ; deux façons de répondre de plus
/// (« saisie » : réponse tapée ; « ordre » : phrase à reconstruire, US-54). SQLite ne change pas une contrainte : les
/// deux tables sont refaites, toutes leurs lignes recopiées.
final migrationExercicesV24 = <String>[
  '''CREATE TABLE type_carte_v24 (
  type_carte_id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  libelle TEXT NOT NULL,
  ${_liste('juge_par', ['application', 'apprenant'])},
  poids INTEGER NOT NULL,
  ${_liste('forme_reponse', ['qcm', 'ouverte', 'saisie', 'ordre'], defaut: 'ouverte')},
  echelon INTEGER,
  $_archivage,
  $_suivi
)''',
  'INSERT INTO type_carte_v24 ($_colonnesTypeCarteV23) SELECT $_colonnesTypeCarteV23 FROM type_carte',
  'DROP TABLE type_carte',
  'ALTER TABLE type_carte_v24 RENAME TO type_carte',
  '''CREATE TABLE carte_v24 (
  carte_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  ressource_id INTEGER REFERENCES ressource (ressource_id),
  section_id INTEGER REFERENCES section (section_id),
  generation_id INTEGER REFERENCES generation (generation_id),
  ${_liste('origine', ['generation', 'main', 'exercice'], defaut: 'generation')},
  type_carte_id INTEGER NOT NULL REFERENCES type_carte (type_carte_id),
  question TEXT NOT NULL,
  phrase TEXT,
  reponse TEXT NOT NULL,
  propositions TEXT,
  ${_liste('palier', paliers)},
  ${_liste('palier_corrige', paliers, obligatoire: false)},
  eclaircissement TEXT NOT NULL,
  approfondissement TEXT,
  ${_liste('decision', ['a_verifier', 'acceptee', 'rejetee'], defaut: 'a_verifier')},
  motif_rejet_id INTEGER REFERENCES motif_rejet (motif_rejet_id),
  date_decision TEXT,
  ${_liste('etat_memorisation', ['nouvelle', 'apprentissage', 'revision', 'reapprentissage'], defaut: 'nouvelle')},
  date_echeance TEXT,
  date_revision TEXT,
  stabilite REAL,
  difficulte REAL,
  etape INTEGER,
  $_suivi,
  CHECK ((decision = 'rejetee') = (motif_rejet_id IS NOT NULL)),
  CHECK ((origine = 'main') = (ressource_id IS NULL)),
  CHECK ((origine = 'generation') = (generation_id IS NOT NULL))
)''',
  'INSERT INTO carte_v24 ($_colonnesCarteV23) SELECT $_colonnesCarteV23 FROM carte',
  'DROP TABLE carte',
  'ALTER TABLE carte_v24 RENAME TO carte',
];

/// Mise à jour du schéma version 35 (US-78) : chaque appel au service d'IA, génération ou appel court, avec le modèle
/// qui a répondu et ses jetons, pour dire le coût du mois. Les générations déjà faites y sont recopiées ; rejouée
/// sur une base redescendue (T-04 CA-4), elle ne change rien.
final migrationAppelsV35 = <String>[
  '''CREATE TABLE IF NOT EXISTS appel_ia (
  appel_ia_id INTEGER PRIMARY KEY,
  modele TEXT NOT NULL,
  jetons_entree INTEGER,
  jetons_sortie INTEGER,
  $_suivi
)''',
  'INSERT INTO appel_ia (modele, jetons_entree, jetons_sortie, date_creation, date_modification) '
      'SELECT service_ia, jetons_entree, jetons_sortie, COALESCE(date_fin, date_debut), COALESCE(date_fin, date_debut) '
      'FROM generation WHERE (jetons_entree IS NOT NULL OR jetons_sortie IS NOT NULL) '
      'AND NOT EXISTS (SELECT 1 FROM appel_ia)',
];

/// Mise à jour du schéma version 39 (US-86) : une carte peut venir d'un cours reçu d'un autre Strata, origine
/// « import ». Elle n'a pas de génération ; pas de ressource dans un cours de ressources (leur texte n'est pas
/// envoyé), son mot dans un cours de langue.
const _colonnesCarteV39 = '$_colonnesCarteV23, phrase, autres_reponses';
final migrationImportV39 = <String>[
  '''CREATE TABLE carte_v39 (
  carte_id INTEGER PRIMARY KEY,
  module_id INTEGER NOT NULL REFERENCES module (module_id),
  ressource_id INTEGER REFERENCES ressource (ressource_id),
  section_id INTEGER REFERENCES section (section_id),
  generation_id INTEGER REFERENCES generation (generation_id),
  ${_liste('origine', ['generation', 'main', 'exercice', 'import'], defaut: 'generation')},
  type_carte_id INTEGER NOT NULL REFERENCES type_carte (type_carte_id),
  question TEXT NOT NULL,
  phrase TEXT,
  reponse TEXT NOT NULL,
  propositions TEXT,
  ${_liste('palier', paliers)},
  ${_liste('palier_corrige', paliers, obligatoire: false)},
  eclaircissement TEXT NOT NULL,
  approfondissement TEXT,
  ${_liste('decision', ['a_verifier', 'acceptee', 'rejetee'], defaut: 'a_verifier')},
  motif_rejet_id INTEGER REFERENCES motif_rejet (motif_rejet_id),
  date_decision TEXT,
  ${_liste('etat_memorisation', ['nouvelle', 'apprentissage', 'revision', 'reapprentissage'], defaut: 'nouvelle')},
  date_echeance TEXT,
  date_revision TEXT,
  stabilite REAL,
  difficulte REAL,
  etape INTEGER,
  $_suivi,
  autres_reponses TEXT,
  CHECK ((decision = 'rejetee') = (motif_rejet_id IS NOT NULL)),
  CHECK (origine <> 'main' OR ressource_id IS NULL),
  CHECK (origine IN ('main', 'import') OR ressource_id IS NOT NULL),
  CHECK ((origine = 'generation') = (generation_id IS NOT NULL))
)''',
  'INSERT INTO carte_v39 ($_colonnesCarteV39) SELECT $_colonnesCarteV39 FROM carte',
  'DROP TABLE carte',
  'ALTER TABLE carte_v39 RENAME TO carte',
];
