# Spike T-09 : consigne de génération des cartes

23 et 24 novembre 2026, dans les deux jours prévus. Décisions visées : DT-07 (service d'IA), DT-08 (prototype jetable), DT-13 (doublons). Règles : RG-08 à RG-13. Critère de réussite : C2 (au moins 80 % de cartes acceptées).

Un **spike** est une investigation technique courte et limitée dans le temps ; son code est jetable et n'entre pas dans l'application.

## Question

Quelle consigne envoyer au service d'IA pour que l'auteur accepte presque toutes les cartes d'un module ? Quel seuil retenir pour écarter les doublons ?

## Réponse courte

**La consigne 1.0 atteint 99 % de cartes acceptées** (88 sur 89, cible 80 %), sur deux modules d'un cours écrit. Elle est en base depuis la mise à jour du schéma version 2 (`lib/donnees/consignes.dart`). Elle ajoute deux éléments demandés pendant le spike : le **palier** de chaque carte et un **éclaircissement** (« En savoir plus »), avec du code quand il aide. **Seuil des doublons : 0,6**, à confirmer, car aucun vrai doublon n'a été observé. **DT-07 est confirmé** : la même consigne fonctionne avec Mistral.

## Matériel

- Deux notebooks d'un cours écrit, déposés dans `strata/import/` (hors dépôt) : `02-What_is_preprocessing` (module 1) et `03-Preprocessing_with_sklearn` (module 2), découpés en sections selon les règles de T-07.
- Prototype Python : `strata/spikes/t09_consigne/` (`sections.py`, `generer.py`, `mesurer.py`, `consignes/v1.md` à `v4.md`). Les sorties, qui contiennent du texte de cours, sont ignorées par git.
- Vérification : un classeur Excel par tour (décision, motif, palier corrigé, paires proches), rempli par l'utilisateur dans un formulaire de la discussion, puis mesuré par `mesurer.py`.
- Services : Claude Opus 5.5 (`claude-opus-5-5`, effort élevé, sortie JSON imposée par un schéma) ; Mistral Large 4 (`mistral-large-latest`, même schéma, mode strict).

## Les tours

| Tour | Module | Consigne | Service | Cartes | Acceptées | Coût |
|---|---|---|---|---|---|---|
| 1 | 1 | v1 (cartes en anglais) | Claude | 31 | non vérifiées | 0,09 $ |
| 1 bis | 1 | v1-fr (+ cartes en français) | Claude | 30 | 29 (97 %) | 0,11 $ |
| 2 | 2 | v2 (+ règle « pourquoi », + palier) | Claude | 22 | 22 (100 %) | 0,18 $ |
| 3 | 2 | v3 (+ éclaircissement) | Claude | 20 | non vérifiées (remplacées par le tour 4) | 0,21 $ |
| 4 | 2 | v4 (+ code dans l'éclaircissement) | Claude | 21 | 21 (100 %) | 0,31 $ |
| 4 | 2 | v4 | Mistral | 16 | 16 (100 %) | ≈ 0,04 $ |

Coût total : 0,90 $ chez Anthropic, moins de 0,10 $ chez Mistral. Le tour 2 reçoit les leçons de la vérification du tour 1 (RG-09). Les tours 3 et 4 reçoivent les mêmes leçons : seule la consigne change, donc l'effet de chaque ajout se lit directement.

## Résultats par critère

| Critère | Résultat |
|---|---|
| CA-1 plafond, QCM et questions ouvertes | ✅ avec réserve. QCM et questions ouvertes mêlés à chaque tour (3 à 7 QCM). **Le plafond a été dépassé une fois** (31 cartes pour 30, tour 1) : l'application doit l'imposer elle-même (US-05). |
| CA-2 part de cartes acceptées | ✅ **88/89 = 99 %** sur quatre classeurs vérifiés (cible C2 : 80 % sur au moins 50 cartes). Seul rejet : « mal formulée », une réponse à un « pourquoi » qui reformulait la question sans expliquer « modalité ». Paliers : 59 proposés, aucun corrigé. |
| CA-3 seuil des doublons | ✅ avec réserve. 80 paires proches jugées, **aucun vrai doublon** ; la plus proche était à 0,57 (même tournure, sens différent). **Seuil retenu : 0,6** : il n'aurait écarté aucune bonne carte. Faute de vrai doublon observé, il reste à confirmer sur d'autres modules. |
| CA-4 consigne en base, résultats écrits | ✅ Consigne **1.0** (= v4 sans sa liste des motifs) posée par la mise à jour du schéma **version 2** ; règles des quatre motifs affinées ; définition de « fausse » élargie à l'éclaircissement. Tests `T-09 CA-4` ; ce document. |

## La consigne retenue (1.0)

Texte complet : `lib/donnees/consignes.dart` (`consigneV1`). Ses règles, dans l'ordre :
1. **But** : que l'auteur puisse accepter presque toutes les cartes ; chaque carte est rattachée à une section qui justifie sa réponse (RG-07).
2. **Une bonne carte** : elle porte sur une notion que le module enseigne vraiment, avec une question courte, compréhensible sans le cours sous les yeux, et une réponse exacte et brève ; elle ne répète pas une autre carte. Ajout de v2 : **la réponse à un « pourquoi » donne la raison** et définit une notion que l'apprenant peut ignorer.
3. **Deux types** : le QCM (quatre propositions, des leurres plausibles, la réponse reprise mot pour mot) et la question ouverte. La proportion entre les deux suit le contenu (RG-13).
4. **Palier** (ajout de v2) : simple (restituer), intermédiaire (distinguer, appliquer, choisir), expert (justifier, cas limite, relier). Il se juge sur l'effort demandé, sans répartition imposée.
5. **Éclaircissement** (v3) : deux à quatre phrases ouvertes par « En savoir plus » (raison, exemple ou confusion à éviter), tirées de la même section. Il ne rattrape pas une réponse imprécise. **Code** (v4) : un extrait de six lignes au plus et d'environ 40 caractères par ligne, seulement quand la notion porte sur ce que fait du code.
6. **Code du module** : il sert à comprendre, jamais à écrire du code ni à retenir une syntaxe.
7. **Nombre de cartes** : selon la densité du module, sans dépasser le plafond ; pas de carte pour une section qui n'enseigne rien.
8. **Langue** : cartes en français, termes techniques du cours gardés en anglais (décision de l'utilisateur du 23 novembre 2026).

**Ce que la génération (US-05) envoie** : la consigne en vigueur ; puis la liste des motifs de rejet (libellé et définition, table `motif_rejet`) ; puis les leçons des modules déjà vérifiés (cartes rejetées avec leur motif et la règle `regle_consigne`, exemples acceptés, paliers corrigés, RG-09) ; enfin le plafond et les sections du module. La liste des motifs vit dans sa table, pas dans la consigne, pour qu'un motif ajouté ou modifié n'oblige pas à changer de consigne.

## Claude ou Mistral (DT-07)

| | Claude Opus 5.5 | Mistral Large 4 |
|---|---|---|
| Cartes (module 2, v4) | 21 | 16 |
| Acceptées | 21 (100 %) | 16 (100 %) |
| Éclaircissements avec code | 7 | 0 |
| Anomalies automatiques | 0 | 1 QCM mal formé |
| Durée | 114 s | 88 s |
| Coût | 0,31 $ | ≈ 0,04 $ |

L'auteur juge les deux séries cohérentes et les accepte toutes. Mistral respecte moins bien la consigne : pas de code, des renvois au cours (« dans ce module »), deux cartes sur l'ordre des arguments d'une fonction (une syntaxe à retenir), et des éclaircissements qui ajoutent des notions absentes du cours (« surapprentissage »). Il explique en revanche mieux `drop="first"`, par la multicolinéarité. Ces écarts, vus et acceptés par l'auteur, sont notés dans le classeur.

**Recommandation** : garder Claude par défaut, et Mistral comme solution de repli environ 8 fois moins chère. La comparaison porte sur un seul module.

Pour utiliser Mistral, il faut une **formule payante activée** dans la console : sans elle, la clé n'a droit à aucune requête (limite de 0 par minute) et Mistral Large est refusé, même avec des crédits.

## Enseignements pour la suite

- **US-05 (génération)** :
  - **imposer le plafond dans le code** ;
  - **ajouter des contrôles automatiques** après la génération. La vérification humaine ne voit pas les écarts à la consigne, une machine les repère : QCM mal formé (déjà contrôlé), section inconnue, renvoi au cours (« dans ce module », « selon le cours »), éclaircissement trop long, code trop long ;
  - **ne garder que le texte** d'une réponse en plusieurs morceaux (Mistral Large 4 renvoie sa réflexion, puis le texte) ;
  - **retirer un libellé « En savoir plus : »** répété en tête de l'éclaircissement (Claude) ;
  - **réessayer après une limite de débit** (erreur 429).
- **Répétitions d'un module à l'autre** : le contrôle des doublons ne compare que les cartes d'un même module. Le module 2 reprend des notions du module 1, et l'auteur les accepte comme révision utile. FSRS les traitera comme des cartes indépendantes. À garder en tête pour US-05 et V2-14 (doublons par le sens).
- **Un éclaircissement ne corrige pas une ressource muette** : si le module ne donne pas la raison (par exemple la colinéarité derrière `drop="first"`), la carte reste vague, quelle que soit la consigne.
- **Coût** : de 0,10 à 0,30 $ par module avec Claude, selon les éclaircissements. Le code augmente de plus de moitié les jetons reçus (13 874 contre 8 826).

## Effets sur le backlog et le cahier des charges (0.24)

- **RG-08** : les cartes sont en français, et les termes techniques du cours restent en anglais (V2-16, le choix de la langue, reste en réserve).
- **Palier** : nouveau champ `carte.palier` (liste fixe : simple, intermediaire, expert), affiché à l'apprenant pendant la révision. « Difficulté » et « niveau » étaient déjà pris (FSRS, étoiles). Nouvelle réserve **V2-27** : « monter d'un palier pour un module ».
- **Éclaircissement** : nouveau champ `carte.eclaircissement`, montré par un bouton « En savoir plus » après la réponse, avec un bloc de code en police à espacement fixe. Il est vérifié avec la carte. RG-18 : la définition de « fausse » couvre l'éclaircissement. Un appel à l'IA pendant la révision irait en réserve v2.
- **DT-07** : confirmé, Claude par défaut et Mistral éprouvé. **DT-13** : seuil 0,6.
- **Lexique** : palier, éclaircissement.
- **US-05** et la story de révision : à compléter avec ces éléments. Les colonnes `carte.palier` et `carte.eclaircissement` arriveront avec US-05, par une mise à jour du schéma, une fois le cahier 0.24 fait.
