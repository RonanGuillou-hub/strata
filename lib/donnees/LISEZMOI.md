# Couche données

Base SQLite du téléphone (DT-11), ouverte par le paquet `sqflite` (DT-15). Mise en place par T-04.
Cette couche n'appelle aucune autre couche.

| Fichier | Rôle |
|---|---|
| `schema.dart` | les 14 tables du dictionnaire des données (cahier des charges, partie 6), en SQL |
| `valeurs_depart.dart` | valeurs posées à la création : types de ressource, types de carte, motifs de rejet, ligne de paramètres |
| `consignes.dart` | consigne de génération 1.0 et règles des motifs de rejet, réglées par le prototype T-09 ; posées par la mise à jour version 2 |
| `base_strata.dart` | `ouvrirBase()` : crée la base ou la met à jour, active le contrôle des identifiants externes |

Règles :
- **Dates-heures** en texte ISO 8601, en temps universel (DT-10), remplies par défaut (`date_creation`, `date_modification`) ; l'application les affiche en heure locale. Seule `seance.date_jour` est une date locale (`AAAA-MM-JJ`) : c'est elle qui sert aux règles « par jour ».
- **Booléens** en entiers 0 ou 1 ; **listes fixes** en texte, contrôlées par `CHECK`.
- `date_modification` est mise à jour par l'application à chaque modification (DT-11).
- Valeurs fixes (plafond de cartes de départ et ses bornes, RG-44) : `lib/configuration.dart`, pas en dur dans le schéma.
- **Bases séparées** (T-04 CA-6) : « Strata dev », « Strata profil » et « Strata » ont chacune leur base ; les tests de bout en bout utilisent `strata_test.db` (`--dart-define=STRATA_BASE=strata_test.db`, posé par `scripts/tests-telephone.sh`). Voir le README, « Applications séparées sur le téléphone ».

**Faire évoluer le schéma sans perdre de données** : augmenter `versionSchema` dans `base_strata.dart` et ajouter dans `migrationsStrata` les instructions SQL qui font passer de la version précédente à la nouvelle (une base neuve passe par les mêmes étapes). Puis mettre à jour le dictionnaire du cahier des charges (`iFastLearn/outils/cdc_donnees.py`) et réexporter `docs/donnees.json` (`python outils/export_donnees.py ~/claude-code/strata/docs/donnees.json`, depuis iFastLearn) : le test T-04 CA-1 compare la base à ce fichier. Éprouver toute mise à jour du schéma dans « Strata dev », sur une base remplie, avant d'installer la nouvelle version de « Strata ».

**Voir la base** : `scripts/copier-base.sh [dev|test]` la copie de « Strata dev » vers `bases/`, à ouvrir dans VS Code avec l'extension SQLite Viewer.
