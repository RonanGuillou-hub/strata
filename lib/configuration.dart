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
