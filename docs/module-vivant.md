# Module vivant : recevoir des cartes au fil de l'eau (spike T-16)

**Relue et acceptée le 7 décembre 2026.** Ses stories sont au backlog : T-17 et US-46 réécrite (version 3.46), puis le lot « langue » US-49 à US-57 après une seconde relecture (version 3.47, section 7).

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

Un module validé reçoit des apports. Le cours de langue n'est pas un type : c'est un cours ordinaire dont on a réglé, sur sa fiche, la **langue apprise** (l'anglais) et **votre langue** (le français, par défaut). Ces réglages, avec le **niveau** et les **types de cartes** choisis (section 7), décident seulement de deux choses :

- le bouton « Ajouter des mots » passe en premier ;
- la génération utilise la consigne « mot ».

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
| `consigne` | Nouvelle consigne « mot », versionnée comme les autres. |
| `generation` | Inchangée : une génération par lot de mots, rattachée au module. |

Les réglages du cours de langue (langue apprise, votre langue, niveau, types de cartes) viennent avec US-49 et US-57, et les nouveaux types de cartes avec US-53 et US-54 : chacun change le schéma dans sa story (section 7).

Un mot devient une ressource : titre = le mot, contenu = le mot et, s'il y en a, une précision (« bank : la rive »). Ainsi :

- la liste des ressources du module montre les mots ;
- V2-10 (modifier une ressource) et V2-07 (ressources typées) s'appliquent sans exception.

**Types de cartes.** Ils sont détaillés en section 7, qui remplace la première proposition (deux traductions, un QCM, une phrase à trous).

## 5. Stories proposées

| Story | Contenu | Taille | Sprint |
|---|---|---|---|
| **T-17** Ouvrir un module validé aux apports | Schéma 12 (`origine`, colonnes facultatives, `type_ressource.apport`, ressource `mot`), RG-06 assouplie, rétention d'un module qui grandit | M | 7 |
| **US-46** (réécrite) Écrire une carte à la main | Formulaire plein écran, sur T-17 | M | 7 |
| **US-49** Régler un cours de langue | Fiche du cours : langue apprise, votre langue, niveau | M | 8 |
| **US-50** Ajouter des mots à un module | Saisie d'un mot et d'une précision ; mots en attente ; refus d'un doublon ou au-delà du plafond | M | 8 |
| **US-51** Générer les cartes des mots | Consigne « mot » adaptée au niveau ; reconnaissance, sens en QCM, réponse floutée, formes d'un verbe irrégulier, faux amis ; cartes sœurs | L | 8 |
| **US-52** Écouter un mot | Synthèse vocale d'Android, dans la langue apprise | S | 8 |
| **US-53** Carte « réponse à saisir » | Phrase à trous à taper, puis dictée ; jugée par l'application, avec « Compter juste » | M | 8 |
| **US-57** Choisir les types de cartes d'un cours | Fiche du cours : cases à cocher, pour les générations suivantes | S | 8 |
| **US-54** Carte « phrase à reconstruire » | Étiquettes mélangées à remettre dans l'ordre ; jugée par l'application | L | 9 |
| **US-55** Partager vers Strata | Menu « Partager » d'Android : mot et phrase d'où il vient | M | 9 |
| **US-56** Ajouter un sujet de grammaire | Un sujet (« le past simple ») donne une carte « règle » et des exercices | M | 9 |

Ordre conseillé : T-17 et US-46 finissent le sprint 7. Le sprint 8 (13 points avec US-45) donne un cours de langue utilisable : régler, saisir, générer, écouter, taper la réponse, choisir ses cartes. Le sprint 9 ajoute ce qui demande le plus d'interface : les étiquettes, le partage et les sujets.

## 6. Décisions de la relecture (7 décembre 2026)

1. Les mots en attente se génèrent **à la demande**, par « Générer » : une seule demande pour le lot, et le coût reste maîtrisé.
2. Les cartes d'un mot sont **vérifiées** comme les autres, parce que le service d'IA peut se tromper de sens.
3. Un module maîtrisé qui reçoit des cartes **redevient débloqué**.
4. Chaque mot donne **quatre cartes** (remplacé par la section 7 : les cartes d'un mot dépendent des types choisis pour le cours). Le plafond d'un module reste réglable de 5 à 100 cartes, soit 25 mots au plus. L'assistant propose le plafond le plus haut pour un module d'un cours de langue.

## 7. Le lot « langue », seconde relecture (7 décembre 2026)

**Trois façons d'apporter.**

| Apport | Ce qu'il donne | Story |
|---|---|---|
| Un mot saisi, avec une précision facultative (« bank : la rive ») | Les cartes du mot | US-50 |
| Un mot partagé depuis une autre application, avec la phrase où il a été lu | Les cartes du mot ; la phrase à trous reprend la phrase lue | US-55 |
| Un sujet de grammaire (« le past simple ») | Une carte « règle » et quelques exercices des mêmes types | US-56 |

Un sujet n'a pas de texte source : le service d'IA écrit tout. La vérification des cartes compte d'autant plus.

**Les réglages du cours de langue** (fiche du cours, « Informations »).

| Réglage | Valeurs | Effet |
|---|---|---|
| Langue apprise | Anglais, espagnol, allemand, italien ; « Aucune » | Fait du cours un cours de langue ; langue des phrases et de la voix |
| Votre langue | Français par défaut ; les mêmes langues | Langue des traductions, des définitions et des éclaircissements. L'application reste en français. |
| Niveau | A1 à C2 (CECRL) | Longueur et difficulté des phrases générées ; vaut pour les générations suivantes |
| Types de cartes | Cases à cocher (tableau suivant) | Ce que la génération écrit pour chaque mot ; vaut pour les générations suivantes |

« Votre langue » plutôt que « langue d'origine » : le mot « origine » sert déjà à la section d'origine d'une carte et à `carte.origine` (T-17).

**Les types de cartes d'un mot.**

| Carte | Montre | Attend | Type | Jugée par | Story |
|---|---|---|---|---|---|
| Reconnaissance | Le mot dans la langue apprise | Son sens, réponse floutée | Question ouverte | L'apprenant | US-51 |
| Sens | Le mot dans votre langue | Le bon mot parmi quatre | QCM | L'application | US-51 |
| Définition | Le mot dans votre langue | Le deviner, puis révéler la définition et une phrase exemple dans la langue apprise | Question ouverte | L'apprenant | US-51 |
| Formes d'un verbe irrégulier | Le verbe (*go*) | Ses formes (*went, gone*), réponse floutée ; à saisir avec US-53 | Question ouverte, puis réponse à saisir | L'apprenant, puis l'application | US-51, US-53 |
| Phrase à trous | Le mot dans votre langue et une phrase dont il manque le mot | Le mot tapé à la bonne forme (temps, accord) | Réponse à saisir | L'application | US-53 |
| Dictée | Rien : Strata prononce le mot ou une courte phrase | Ce qu'on a entendu, tapé | Réponse à saisir | L'application | US-53 |
| Phrase à reconstruire | Le sens de la phrase dans votre langue et ses mots mélangés, en étiquettes | Les étiquettes touchées dans l'ordre | Phrase à reconstruire | L'application | US-54 |

Les faux amis (*actually* n'est pas « actuellement ») sont signalés dans l'éclaircissement : une ligne de la consigne, sans story.

**Deux types de cartes nouveaux**, de poids 2 comme le QCM, puisque l'application juge :

- **Réponse à saisir.** La réponse tapée est comparée à la bonne, sans tenir compte des majuscules, des espaces en trop ni de la ponctuation finale ; le service d'IA donne aussi les variantes admises (*don't*, *do not*). Une réponse refusée propose « Compter juste », car une langue admet plus de variantes qu'une liste.
- **Phrase à reconstruire.** Le service d'IA donne la phrase et les autres ordres admis (un adverbe change souvent de place). Une ou deux étiquettes pièges sont possibles, en option.

**Cartes sœurs.** Les cartes d'un même mot se trahissent l'une l'autre : le QCM du sens donne la réponse de la phrase à trous. Deux règles, dans US-51 :

1. Jamais deux cartes sœurs dans la même séance.
2. La reconnaissance d'abord : une carte de production (sens, définition, phrase à trous, phrase à reconstruire, dictée) n'entre dans la série qu'après une bonne réponse à la reconnaissance du mot.

**Le rythme.** Avec 10 cartes nouvelles par jour et cinq ou six cartes par mot, on apprend environ deux mots par jour. Les cartes sœurs étalent un mot sur plusieurs jours, ce qui est voulu. Si c'est trop lent à l'usage, un quota propre aux cours de langue sera à décider : on en jugera à l'essai, sans le prévoir maintenant.
