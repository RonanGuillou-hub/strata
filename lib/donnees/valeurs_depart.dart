// Valeurs de départ des tables de référence et des paramètres (T-04 CA-3), posées à la création de la base.
// La table consigne est remplie par la mise à jour du schéma version 2 (T-09, consignes.dart).

import '../configuration.dart';

/// Types de ressource de la première version (RG-04) : tous deux découpés en sections (RG-07).
const typesRessource = [
  {'code': 'pdf', 'libelle': 'PDF', 'structure': 1},
  {'code': 'notebook', 'libelle': 'Notebook', 'structure': 1},
];

/// Types de carte de la première version (RG-01) ; poids : 2 si l'application juge, 1 sinon (RG-35).
const typesCarte = [
  {'code': 'qcm', 'libelle': 'QCM', 'juge_par': 'application', 'poids': 2},
  {'code': 'question_ouverte', 'libelle': 'Question ouverte', 'juge_par': 'apprenant', 'poids': 1},
];

/// Un type de carte d'un mot (US-51) : poids 2 si l'application juge (RG-35) ; l'échelon donne sa place dans
/// l'échelle du mot (US-59).
typedef TypeCarteMot = ({String code, String libelle, String jugePar, int poids, String formeReponse, int echelon});

/// Les types de carte d'un mot, posés par la mise à jour du schéma version 16 (US-51), dans l'ordre de l'échelle.
const List<TypeCarteMot> typesCarteMot = [
  (
    code: 'reconnaissance',
    libelle: 'Reconnaissance',
    jugePar: 'apprenant',
    poids: 1,
    formeReponse: 'ouverte',
    echelon: 1,
  ),
  (code: 'sens', libelle: 'Sens', jugePar: 'application', poids: 2, formeReponse: 'qcm', echelon: 2),
  (code: 'definition', libelle: 'Définition', jugePar: 'apprenant', poids: 1, formeReponse: 'ouverte', echelon: 3),
  (code: 'formes', libelle: 'Formes du verbe', jugePar: 'apprenant', poids: 1, formeReponse: 'ouverte', echelon: 4),
];

/// Les exercices d'un mot (US-53, US-54), à la suite de l'échelle : fabriqués par l'application, jamais demandés au service
/// d'IA. Posés par la mise à jour du schéma version 24 ; la phrase à reconstruire (US-54), par la version 30.
const List<TypeCarteMot> exercicesMot = [
  (
    code: 'phrase_a_trous',
    libelle: 'Phrase à trous',
    jugePar: 'application',
    poids: 2,
    formeReponse: 'saisie',
    echelon: 5,
  ),
  (
    code: 'phrase_a_reconstruire',
    libelle: 'Phrase à reconstruire',
    jugePar: 'application',
    poids: 2,
    formeReponse: 'ordre',
    echelon: 6,
  ),
  (code: 'dictee', libelle: 'Dictée', jugePar: 'application', poids: 2, formeReponse: 'saisie', echelon: 7),
  // Lire la phrase à voix haute (US-65), posée par la version 33.
  (code: 'lecture', libelle: 'À voix haute', jugePar: 'application', poids: 2, formeReponse: 'saisie', echelon: 8),
];

/// Les cartes d'un sujet de grammaire (US-56) : ses phrases à compléter, sans échelle. La règle n'est plus générée
/// depuis la version 27 ; son type reste pour les cartes déjà là. Posées par la
/// mise à jour du schéma version 26.
const List<({String code, String libelle, String jugePar, int poids, String formeReponse})> typesCarteSujet = [
  (code: 'regle', libelle: 'Règle', jugePar: 'apprenant', poids: 1, formeReponse: 'ouverte'),
  (code: 'phrase_a_completer', libelle: 'Phrase à compléter', jugePar: 'application', poids: 2, formeReponse: 'saisie'),
];

/// Tous les types de carte d'un mot, dans l'ordre de l'échelle.
const List<TypeCarteMot> typesDuMot = [...typesCarteMot, ...exercicesMot];

/// Les types de cartes d'un module de documents d'un cours de langue (US-97 CA-3), dans l'ordre du choix : ceux que le
/// service d'IA écrit, puis les exercices que l'application tire de leurs phrases (CA-4). Ce sont les cases du choix,
/// pas toujours des codes de `type_carte` : une traduction est une question ouverte.
const typesGeneresDocuments = ['phrase_a_completer', 'qcm', 'traduction', 'question_ouverte'];
const exercicesDocuments = ['phrase_a_reconstruire', 'dictee', 'lecture'];

/// Les types cochés d'un module de documents : les siens ([duModule]), sinon ceux du cours ([duCours]) pour les
/// exercices et la phrase à trous, que le cours règle aussi, et tous les autres.
List<String> typesDocuments({List<String>? duModule, required List<String> duCours}) => [
  for (final t in [...typesGeneresDocuments, ...exercicesDocuments])
    if (duModule != null
        ? duModule.contains(t)
        : switch (t) {
            'phrase_a_completer' => duCours.contains('phrase_a_trous'),
            _ when exercicesDocuments.contains(t) => duCours.contains(t),
            _ => true,
          })
      t,
];

/// Les types d'un cours qui n'en a pas choisi : tous, sauf la lecture à voix haute, que l’apprenant coche (US-65 CA-2).
final List<String> typesDeDepart = [
  for (final t in typesDuMot)
    if (t.code != 'lecture') t.code,
];

/// Motifs de rejet (RG-18), version 1 du schéma ; règles (RG-09) et définition de « fausse » affinées par T-09
/// (mise à jour version 2, consignes.dart).
const motifsRejet = [
  {
    'code': 'fausse',
    'libelle': 'Fausse',
    'definition': "La réponse est inexacte, ou la section d'où elle vient ne la justifie pas.",
    'regle_consigne': 'Chaque réponse doit être exacte et justifiée par le texte de la section citée.',
  },
  {
    'code': 'hors_sujet',
    'libelle': 'Hors sujet',
    'definition': 'La carte ne porte pas sur ce que le module enseigne.',
    'regle_consigne': 'Chaque carte doit porter sur une notion enseignée dans le module.',
  },
  {
    'code': 'en_double',
    'libelle': 'En double',
    'definition': 'Elle répète une autre carte.',
    'regle_consigne': 'Ne pas produire deux cartes qui demandent la même chose.',
  },
  {
    'code': 'mal_formulee',
    'libelle': 'Mal formulée',
    'definition': 'La question est confuse, trop longue, ou mêle plusieurs idées.',
    'regle_consigne': 'Chaque question doit être courte, claire et ne porter que sur une idée.',
  },
];

/// L'unique ligne de paramètres : plafond de départ (30 cartes par module, RG-44), clé d'accès non vérifiée.
const parametresDepart = {'parametres_id': 1, 'plafond_cartes': plafondCartesDepart, 'cle_verifiee': 0};
