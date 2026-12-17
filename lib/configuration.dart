// Configuration de Strata : les valeurs fixes de la première version, écrites une seule fois ici.
//
// Quoi va où :
// - règles fixes de la première version (plafonds, seuils, taille des séances) : ce fichier ;
// - ce qui évolue avec le code (version du schéma de la base) : à côté du code concerné (donnees/base_strata.dart) ;
// - ce qui dépend de l'environnement (nom du fichier de base, plus tard modèle et adresse du service d'IA) :
//   valeur passée à la construction par --dart-define, avec une valeur par défaut ;
// - ce que l'utilisateur règle (plafond choisi) : la table parametres de la base ; ce fichier n'en donne que la
//   valeur de départ et les bornes ;
// - secrets (clé d'accès au service d'IA) : jamais ici, coffre sécurisé d'Android (DT-12).
//
// Ce fichier n'importe rien : toutes les couches peuvent le lire.

/// Plafond de cartes par module au départ, et ses bornes (RG-44).
const plafondCartesDepart = 30;
const plafondCartesMin = 5;
const plafondCartesMax = 100;

/// Série du jour (RG-25) : 20 cartes au plus par séance, dont 10 cartes nouvelles au plus dans la première séance du
/// jour ; une séance de plus n'a que le plafond de 20 cartes (US-43, décision de l'utilisateur du 4/12/2026).
const cartesParSerie = 20;
const nouvellesParJour = 10;

/// Cours de langue (US-81, revenu sur US-58) : les cartes par jour, taille habituelle de la série du jour, et le
/// minimum de mots nouveaux par jour, gardé même quand les cartes à revoir sont nombreuses ; valeurs de départ et
/// bornes, à recaler à l'usage. La série prend toutes les cartes à revoir, 100 au plus, pour qu'un retour après une
/// absence reste faisable.
const cartesParJourDepart = 30;
const cartesParJourMin = 10;
const cartesParJourMax = 100;
const cartesParJourPas = 5;
const motsParJourDepart = 3;
const motsParJourMin = 1;
const motsParJourMax = 30;
const cartesParSerieLangue = 100;

/// Les cartes nouvelles d'un sujet de grammaire par jour et par cours, au plus (US-56 CA-6).
const grammaireParJour = 3;

/// Charge prévue d'un cours de langue (US-81 CA-6), un ordre de grandeur à recaler à l'essai : un mot nouveau par jour
/// donne environ 10 cartes à réviser par jour au bout de deux mois, à 8 secondes la carte.
const revisionsParMotNouveau = 10;
const secondesParRevision = 8;

/// Service d'IA (DT-07) : modèles appelés quand ni Paramètres ni le cours n'en choisissent un. Le cran « Équilibré »
/// depuis le 17/12/2026 (décision de l'utilisateur, pour le coût : deux fois moins cher que le prototype T-09, réglé sur
/// Opus et Large). Changeables à la construction (--dart-define), sans toucher au code de la génération.
const modeleClaude = String.fromEnvironment('STRATA_MODELE_CLAUDE', defaultValue: 'claude-sonnet-5-5');
const effortClaude = String.fromEnvironment('STRATA_EFFORT_CLAUDE', defaultValue: 'high');
const modeleMistral = String.fromEnvironment('STRATA_MODELE_MISTRAL', defaultValue: 'mistral-medium-latest');

/// Essai de l'écran de lancement (T-10 CA-5) : retard ajouté à l'ouverture de la base, en secondes, pour voir la
/// barre de progression, qui n'apparaît qu'après 1,5 s. Zéro par défaut : seule une construction d'essai le règle
/// (--dart-define=STRATA_LANCEMENT_LENT=4), jamais la version d'usage réel.
const lancementLent = int.fromEnvironment('STRATA_LANCEMENT_LENT');

/// Essai des rapports de plantage (T-13 CA-5) : un bouton « Planter » en bas de Paramètres provoque une erreur
/// imprévue. Faux par défaut : seule une construction d'essai le règle (--dart-define=STRATA_PLANTAGE_ESSAI=true),
/// jamais la version envoyée aux testeurs.
const plantageEssai = bool.fromEnvironment('STRATA_PLANTAGE_ESSAI');

/// L'adresse qui reçoit les signalements des testeurs (US-41 CA-5), fixée à la construction
/// (--dart-define=STRATA_ADRESSE_RETOUR=…, lue par scripts/diffuser.sh dans diffusion/adresse-retour.txt, hors de git),
/// jamais écrite dans le code. Vide : pas de « Signaler ».
const adresseRetour = String.fromEnvironment('STRATA_ADRESSE_RETOUR');

/// Progression d'un module (RG-37 à RG-39, fixes en première version, RG-41), en pour cent de rétention : 50 débloque
/// le module suivant, 80 donne la maîtrise, sous 70 un module maîtrisé est à consolider.
const seuilDeblocage = 50;
const seuilMaitrise = 80;
const seuilConsolidation = 70;

/// Doublons (RG-10, DT-13) : une carte dont la question partage au moins 60 % de ses mots avec une carte du cours est
/// écartée avant la vérification. Seuil réglé par T-09 (aucun vrai doublon parmi 80 paires proches, la plus proche à
/// 0,57), à confirmer à l'usage.
const seuilDoublon = 0.6;

/// Leçons des modules déjà vérifiés (RG-09, US-06) : au plus 30 cartes rejetées, 8 exemples acceptés et 20 paliers
/// corrigés, les plus récents, pour que le message envoyé au service d'IA ne grossisse pas sans fin.
const leconsRejetsMax = 30;
const leconsExemplesMax = 8;
const leconsPaliersMax = 20;

/// Critères de réussite (cahier des charges, partie 1.6 ; US-19) : C1, un module maîtrisé en 30 séances au plus ;
/// C2, au moins 80 % des cartes acceptées à la vérification, mesuré sur au moins 50 cartes.
const objectifSeances = 30;
const seuilFiabilite = 80;
const cartesPourFiabilite = 50;

/// Construction d'essai seulement (US-53) : `--dart-define=STRATA_ESSAI_EXERCICES=true` met les exercices d'un mot en
/// tête de son échelle, la phrase à trous d'abord, même si le mot a déjà été révisé dans la journée. Sinon il faut des
/// jours pour en voir un.
const essaiExercices = bool.fromEnvironment('STRATA_ESSAI_EXERCICES');

/// « Strata dev » seulement (T-20 CA-5) : `--dart-define=STRATA_COULEURS_TEST=true` remplace le marine par un violet et
/// montre la bande « Version de test » (CA-6), pour ne pas la confondre avec « Strata ».
const couleursDeTest = bool.fromEnvironment('STRATA_COULEURS_TEST');
