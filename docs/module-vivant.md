# Module vivant : recevoir des cartes au fil de l'eau (spike T-16)

**Relue et acceptée le 7 décembre 2026.** Ses stories sont au backlog (version 3.46) : T-17, US-46 réécrite, US-49 à US-52.

## 1. La question

Deux besoins se rejoignent :

- **US-46** : écrire soi-même une carte dans un module déjà validé.
- **Le lot « langue »** : saisir un mot anglais au fil des jours et recevoir des cartes de traduction.

Faut-il un **type de cours « langue »**, avec son propre formulaire, pour ne pas faire deux fois la fiche d'ajout de carte ?

Réponse courte : **non, pas un type de cours**. La base commune n'est pas un formulaire. C'est le fait qu'**un module validé puisse recevoir de nouvelles cartes**. Ces cartes peuvent venir d'une carte écrite à la main, d'un mot saisi, plus tard d'un texte partagé ou d'un fichier importé. Les formulaires diffèrent de toute façon :

- **Une carte écrite à la main** demande question, réponse, type, propositions et palier.
- **Un mot** demande un seul champ. Le service d'IA écrit ensuite les cartes.

**Lexique.**
- **Module vivant** : module validé qui continue de recevoir des cartes, une à une ou par petits lots, sans repasser « en préparation ».
- **Apport** : un ajout à un module vivant (une carte écrite, un mot, un texte), avec son origine.

## 2. Ce que le modèle actuel impose

| Point | Aujourd'hui | Gêne pour un module vivant |
|---|---|---|
| Ressources | Ajoutées seulement « en préparation » (RG-06, `ModuleFige`) | Un mot ne peut pas entrer dans un module validé |
| `carte.ressource_id`, `carte.generation_id` | Obligatoires | Une carte écrite à la main n'a ni ressource ni génération |
| `carte.section_id` | Déjà facultatif | Rien |
| `carte.decision` | à vérifier / acceptée / rejetée | Rien : une carte « à vérifier » n'entre pas dans la série |
| Rétention (RG-35) | Les cartes jamais vues comptent au dénominateur | Ajouter 40 cartes à un module maîtrisé (30 cartes, 90 %) le fait tomber à 38 %, donc « à consolider », alors que rien n'est oublié |
| Maîtrisé | Toutes les cartes vues et au moins 80 % | Un module qui grandit n'est jamais « fini » |
| Déblocage | À 50 % du précédent, définitif | Rien : un module débloqué le reste |
| Plafond | 30 cartes par module (5 à 100) | Un module de mots atteint vite le plafond |
| Quota | 10 cartes nouvelles par jour, prises à tour de rôle (US-47) | C'est le frein voulu : les mots saisis attendent leur tour |
| `cours.langue` | Langue du contenu, repérée à la génération | Ne dit pas la langue de l'apprenant |

## 3. Trois façons de faire

**(a) Un type de cours « langue ».** Le cours porte un type. Ses modules acceptent des mots, et ses écrans changent (saisie d'un mot à la place de « + Ressource »).

**(b) Un type de module « ouvert ».** Un module ouvert n'a pas de préparation. Il est créé vide et validé d'office, et chaque apport y entre directement.

**(c) Un module validé qui accepte des apports.** Tout module validé peut recevoir une carte écrite (US-46) ou une ressource courte, par exemple un mot. La ressource est générée seule, et ses cartes arrivent « à vérifier » comme aujourd'hui.

| Critère | (a) Cours « langue » | (b) Module « ouvert » | (c) Module validé + apports |
|---|---|---|---|
| États et étiquettes | Inchangés, mais écrans à deux variantes | Nouvel état de préparation ou exception partout | Inchangés : « validé » et la pastille « N à vérifier » existent déjà (US-07 CA-13) |
| Vérification des cartes | À refaire pour le cours | À inventer : carte par carte | Celle d'aujourd'hui, sur les seules cartes nouvelles |
| Déblocage | Inchangé | Inchangé | Inchangé |
| Rétention | Même défaut, à corriger | Même défaut, à corriger | Même défaut, à corriger (voir 4) |
| Quota de cartes nouvelles | Inchangé | Inchangé | Inchangé |
| Sauvegarde | Une colonne de plus | Une colonne de plus | Rien de spécial : mêmes tables |
| Sert à US-46 | Non (un cours de certification aussi veut une carte à la main) | En partie | Oui |
| Sert à « Partager vers Strata », import CSV (V2-37), V2-10 | Non | En partie | Oui |
| Coût | Élevé : chaque écran teste le type | Moyen | Faible : on lève RG-06 pour certains types de ressources |

## 4. Recommandation : (c), plus une propriété « langue apprise » sur le cours

Un module validé reçoit des apports. Le cours de langue n'est pas un type : c'est un cours ordinaire dont on a indiqué la **langue apprise**. Ce réglage fait seulement deux choses :

- il met le bouton « Ajouter un mot » en premier ;
- il choisit la consigne « mot » pour la génération.

**Règles nouvelles ou changées :**

1. **RG-06 assouplie.** Un module validé accepte une ressource d'un type « court » : mot, puis texte partagé. Un fichier (PDF, notebook, Markdown) reste réservé à la préparation.
2. **Génération d'un apport.** Les mots saisis attendent dans le module (« 3 mots en attente »). « Générer » les envoie en une seule demande au service d'IA, et non une demande par mot. Les cartes arrivent « à vérifier ». Rien n'entre dans la série avant la vérification.
3. **Carte écrite à la main (US-46).** Elle est acceptée d'office, sans ressource ni génération, et marquée « Ajoutée à la main ».
4. **Rétention d'un module qui grandit.**
   - « À consolider » se juge sur les cartes déjà vues. Une carte nouvelle n'est pas de l'oubli.
   - Un module maîtrisé qui reçoit des cartes repasse « débloqué » : une ligne au journal, sans feu d'artifice ni médaillon.
   - La jauge de rétention reste calculée sur toutes les cartes, comme aujourd'hui (US-28).
5. **Plafond.** Un apport qui dépasserait le plafond du module est refusé, avec la proposition « Créer le module suivant ».

   Pour un cours de langue, un module vaut un thème ou un lot de mots (« Semaine 1 », « Cuisine »). Il n'existe pas de module sans fin. Cela garde du sens au déblocage et à la maîtrise.

**Schéma de la base (version 12).**

| Table | Changement |
|---|---|
| `carte` | `ressource_id` et `generation_id` deviennent facultatifs ; nouvelle colonne `origine` (`generation`, `main`) obligatoire, `generation` par défaut. SQLite ne sait pas rendre une colonne facultative : la table est recopiée. |
| `type_ressource` | Nouvelle ligne `mot` (`structure` faux) ; nouvelle colonne `apport` (booléen : accepté dans un module validé). |
| `cours` | Nouvelle colonne `langue_apprise` (code de langue, facultatif). `cours.langue` reste la langue du contenu. |
| `consigne` | Nouvelle consigne « mot », versionnée comme les autres. |
| `generation` | Inchangée : une génération par lot de mots, rattachée au module. |

Un mot devient une ressource : titre = le mot, contenu = le mot et, s'il y en a, une précision (« bank : la rive »). Ainsi :

- la liste des ressources du module montre les mots ;
- V2-10 (modifier une ressource) et V2-07 (ressources typées) s'appliquent sans exception.

**Types de cartes.** Pour commencer, rien de nouveau :

| Carte | Type |
|---|---|
| Traduction dans les deux sens | Question ouverte |
| Sens du mot | QCM |
| Phrase à trous | QCM ou question ouverte |

Viendront plus tard, chacun dans sa story : la phrase à reconstruire (nouveau type, jugé par l'application), le bouton « Écouter » (synthèse vocale d'Android), la prononciation.

## 5. Stories proposées

| Story | Contenu | Taille |
|---|---|---|
| **T-17** Base des apports | Schéma 12 (`origine`, colonnes facultatives, `type_ressource.apport`), RG-06 assouplie, règle de rétention d'un module qui grandit (« à consolider » sur les cartes vues, maîtrisé → débloqué) | M |
| **US-46** (réécrite) Écrire une carte à la main | Formulaire plein écran, sur T-17 ; critères actuels gardés, CA-4 dit `origine = main` | M |
| **US-49** Indiquer la langue apprise d'un cours | Ligne « Langue apprise » dans « Informations » de la fiche du cours ; le « + » de l'écran 9 propose « Ajouter un mot » en premier | S |
| **US-50** Ajouter des mots à un module | Saisie d'un mot (et d'une précision facultative) depuis la liste des modules ou la fiche du module ; liste « mots en attente » ; refus d'un mot déjà présent ou au-delà du plafond | M |
| **US-51** Générer les cartes des mots en attente | Consigne « mot », une demande pour le lot, cartes « à vérifier », pastille sur la ligne, vérification habituelle ; essai réel avec l'IA | M |
| **US-52** Écouter un mot (si le temps le permet) | Bouton « Écouter » sur les cartes d'un cours de langue, synthèse vocale d'Android, hors ligne | S |

Ordre conseillé : T-17, puis US-46, au sprint 7 (15 points avec T-17). US-49 à US-51 forment le lot « langue » minimal, 5 points (6 avec US-52), au sprint 8 avec US-45.

## 6. Décisions de la relecture (7 décembre 2026)

1. Les mots en attente se génèrent **à la demande**, par « Générer » : une seule demande pour le lot, et le coût reste maîtrisé.
2. Les cartes d'un mot sont **vérifiées** comme les autres, parce que le service d'IA peut se tromper de sens.
3. Un module maîtrisé qui reçoit des cartes **redevient débloqué**.
4. Chaque mot donne **quatre cartes** : deux traductions, un QCM du sens et une phrase à trous. Le plafond d'un module reste réglable de 5 à 100 cartes, soit 25 mots au plus. L'assistant propose le plafond le plus haut pour un module d'un cours de langue.
