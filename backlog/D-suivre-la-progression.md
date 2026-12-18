# Épic D. Suivre la progression

Cahier des charges, section 3.4. Exigences EF-21 à EF-24, règles RG-34 à RG-41. Écrans 1 (Accueil), 2 (Modules du cours), 6 (Fin de séance) et 7 (Progression).

---

## US-17 Voir l'état et la rétention de chaque module
Épic D · Tranche 1 · Taille L
Exigences : EF-21 · Règles : RG-23, RG-34 à RG-41 · Écran : 2. Modules du cours, 3. Module · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir l'état et la rétention de chaque module, afin de savoir ce que je retiens vraiment et ce qui se débloque.

**Critères d'acceptation**
1. Étant donné une carte dont la prochaine révision est prévue dans 21 jours ou plus, quand on calcule la rétention, alors elle compte comme retenue durablement (RG-34).
2. Étant donné 30 QCM et 40 questions ouvertes, dont 20 et 24 retenues durablement, quand on calcule la rétention du module, alors elle vaut 64 % : les QCM comptent double, et les cartes jamais vues comptent dans le total (RG-35).
3. Étant donné une carte révisée, quand sa note est enregistrée, alors la rétention de son module est recalculée (RG-36).
4. Étant donné un module débloqué qui atteint 50 % de rétention, quand la rétention est recalculée, alors le module suivant est débloqué, définitivement (RG-39).
5. Étant donné un module dont toutes les cartes ont été vues au moins une fois, quand sa rétention atteint 80 %, alors il devient maîtrisé (RG-37).
6. Étant donné un module maîtrisé, quand sa rétention passe sous 70 %, alors il devient « à consolider ». Il redevient maîtrisé quand il remonte à 80 %, pas avant (RG-38).
7. Étant donné un module « sans carte », quand la liste s'affiche, alors il n'a pas de rétention, et le module suivant est débloqué dès que lui-même l'est (RG-23).
8. Étant donné un changement d'état, quand il se produit, alors il est enregistré dans le journal des changements d'état, avec la séance pendant laquelle il a eu lieu.
9. Étant donné la liste des modules, quand elle s'affiche, alors chaque module montre son état de préparation, son état de progression et sa rétention.
10. Étant donné un module validé, quand j'ouvre sa fiche, alors un bloc « Progression », sous le nom, montre sa rétention en grand, « 38 % retenu », une jauge sans les repères des seuils, et une phrase : « 26 cartes retenues sur 42, 36 déjà vues » (US-63 CA-3).
11. Étant donné un module validé dont aucune carte n'a encore été révisée, quand j'ouvre sa fiche, alors le bloc « Progression » indique « Pas encore révisé », puis « Ce que vous retenez s'affichera après la première séance. », au lieu d'une rétention de 0 %.
12. Étant donné un module débloqué qui a déjà atteint 50 % de rétention, quand un module est ajouté ou déplacé juste après lui, alors ce module est débloqué aussitôt (RG-39).
13. Étant donné un module dont une carte a déjà été révisée, quand j'ouvre sa fiche, alors le bloc « Fiabilité des cartes » n'est plus affiché : la fiabilité sert à la vérification, et les ressources remontent sous la progression.

---

## US-28 Voir les cartes déjà vues dans la jauge de rétention
Épic D · Tranche 2 · Taille S
Exigences : EF-21 · Règles : RG-35 · Écran : 2. Modules du cours, 3. Module · Dépend de : US-17

En tant qu'apprenant, je veux voir dans la jauge de rétention les cartes que j'ai déjà vues, afin de voir mon travail avancer avant que les cartes soient retenues durablement.

**Critères d'acceptation**
1. Étant donné un module validé dont des cartes ont été vues, quand sa ligne s'affiche, alors la jauge montre, derrière le vert foncé des cartes retenues durablement, la part des cartes vues en vert pâle, pondérée comme la rétention (RG-35).
2. Étant donné la fiche du module, quand le bloc « Progression » s'affiche, alors la jauge montre les deux mêmes parts ; la phrase dessous les dit (US-17 CA-10), sans légende.
3. Étant donné des cartes vues mais pas retenues, quand la jauge se remplit de vert pâle, alors les seuils de 50 % et de 80 % restent comparés à la rétention seule : le vert pâle ne débloque ni ne maîtrise rien.
4. Étant donné le lecteur d'écran, quand il lit la jauge ou la réglette, alors il dit les deux parts (« Rétention 12 %, cartes vues 40 % »).
5. Étant donné les deux verts, quand ils sont côte à côte, alors ils se distinguent par un contraste d'au moins 3:1 ou par un filet, et la légende dit leur sens (la couleur ne porte pas seule le sens, ENF-05).

Remarque : idée de l'essai d'US-17 (29 novembre 2026) : les premières semaines, aucune carte n'atteint 21 jours et la jauge vide décourage. Retenue à la revue du sprint 3 pour le sprint 4. Maquette des cartes vues validée le 30 novembre 2026 (version 3, https://claude.ai/artifact/AVcqRyjA4whzebT1wZ61dY) : variante A, deux verts, vert pâle #B5E3C0 derrière le vert foncé (3,1:1, CA-5) ; légende sur la fiche seulement ; les étiquettes de ce qu'il reste à faire de la ligne sont en ambre plein, comme dans l'application ; la variante B (hachures) est écartée. Hérite d'US-17 la jauge, la réglette et le calcul (`Retention`), d'où la taille S ; à ajouter : le poids des cartes vues (CA-1, RG-35), que `Retention` ne compte qu'en nombre. Prête. Codage (30 novembre 2026) : `Retention.vu` (poids des cartes vues), `CouleursStrata.vertVues` ; légende avec une espace insécable avant « % ».

---

## US-29 Voir l'essentiel du cours en tête de la liste des modules
Épic D · Tranche 2 · Taille S
Exigences : EF-21 · Règles : RG-25, RG-37, RG-39 · Écran : 2. Modules du cours · Dépend de : US-18

En tant qu'apprenant, je veux voir en tête de la liste des modules ce qui m'attend dans le cours et où j'en suis, afin de retrouver le même repère que sur l'accueil.

**Critères d'acceptation**
1. Étant donné la liste des modules d'un cours, quand elle s'affiche, alors la barre du haut donne le nom du cours et, dessous, son nombre de modules et de cartes (« 6 modules · 124 cartes »).
2. Étant donné la liste, quand elle s'affiche, alors un bandeau marine, dans le prolongement de la barre, montre trois tuiles, les mêmes que sur l'accueil (US-18 CA-5) : les cartes à réviser aujourd'hui dans ce cours (pastille ambre), les modules débloqués sur le total, avec le cadenas ouvert (« 4/6 », un module maîtrisé ou à consolider compte comme débloqué), les modules maîtrisés.
3. Étant donné le bandeau, quand je le touche, alors il se réduit à 48 dp ou se déplie, et ce choix est gardé d'une ouverture à l'autre, le même que sur l'accueil (US-18 CA-6) ; quand on fait remonter la liste, il se réduit, et se déplie au retour en haut.
4. Étant donné le lecteur d'écran, quand il lit le bandeau, alors il dit chaque tuile en une phrase (« 17 cartes à réviser aujourd'hui », « 4 modules débloqués sur 6 », « 1 module maîtrisé »).
5. Étant donné un module validé mais bloqué, quand sa ligne s'affiche, alors elle est en retrait, à 60 % d'opacité, ses textes en marine pour garder le contraste exigé (ENF-05) ; un module « sans carte » ne l'est pas.
6. Étant donné la liste des modules, quand elle s'affiche, alors le logo de l'application (la toque) est en filigrane derrière la liste, en silhouette marine très légère, en bas à droite et débordant du bord comme sur la carte du jour, fixe pendant le défilement ; décoratif, il n'est pas lu et ne capte aucun appui.

Remarque : demande de l'utilisateur du 30 novembre 2026, à la maquette d'US-28 : aligner la liste des modules sur l'accueil (maquette des cartes vues, version 3, cas E-A, https://claude.ai/artifact/AVcqRyjA4whzebT1wZ61dY) ; la variante E-B (une ligne d'icônes) est écartée. Troisième tuile : les modules maîtrisés ; le prochain cap du cours reste une possibilité, à revoir à l'essai. Hérite du bandeau d'US-18 (tuiles, réduction, choix gardé), d'où la taille S. L'exigence (EF-21 étendue) et l'écran 2 sont complétés au cahier des charges 0.35 (revue du sprint 4). Prête ; au sprint 4. Codage (30 novembre 2026) : le bandeau de l'accueil devient un composant à tuiles (`TuileBandeau`), partagé ; CA-3 précisé, CA-5 et CA-6 ajoutés à l'essai (demandes de l'utilisateur : choix du bandeau gardé, modules bloqués en retrait à 60 %, textes en marine ; logo en filigrane, `FiligraneFond`) ; le choix du bandeau est le même réglage que sur l'accueil (`parametres.bandeau_reduit`), sans changement du schéma.

---

## US-30 Voir où j'en suis dans chaque cours, dans l'onglet Cours
Épic D · Tranche 2 · Taille M
Exigences : EF-32 · Règles : RG-25, RG-35, RG-37, RG-39, RG-55 · Écran : 1. Accueil (onglet Cours) · Dépend de : US-28, US-29

En tant qu'apprenant, je veux voir chaque cours comme je vois chaque module, afin de savoir d'un coup d'œil où j'en suis dans tous mes cours.

**Critères d'acceptation**
1. Étant donné l'onglet Cours, quand il s'affiche, alors chaque cours a la forme d'une ligne de module : bande à gauche (verte dès qu'un module du cours est validé, grise sinon), nom en gras, compteurs à icônes (modules, cartes), puis l'étiquette ambre « 17 à réviser aujourd'hui », ou « À jour » en gris, ou « En préparation » en gris pour un cours sans carte. Ce nombre, comme celui du bandeau (CA-4), est la somme de ceux de ses modules (US-10 CA-10) : une fois la séance du jour faite, seules les cartes à revoir encore dues comptent, les nouvelles de plus étant facultatives (US-43), sinon « À jour » (essai du 10 décembre 2026).
2. Étant donné un cours qui a des cartes actives, quand sa ligne s'affiche, alors une jauge en bas montre la rétention du cours en vert foncé et ses cartes vues en vert pâle (US-28), avec les repères de 50 % et 80 % ; la rétention d'un cours porte sur toutes les cartes actives de ses modules validés, pondérées comme pour un module (RG-35).
3. Étant donné un cours dont tous les modules validés sont maîtrisés, quand sa ligne s'affiche, alors elle porte la coupe à droite, comme un module maîtrisé.
4. Étant donné l'onglet Cours, quand il s'affiche, alors la barre dit le total des modules et des cartes (« 14 modules · 236 cartes »), et le bandeau à trois tuiles des autres écrans (US-18, US-29) montre les cartes à réviser aujourd'hui (tous cours), les modules débloqués sur le total (cadenas ouvert) et les modules maîtrisés ; le choix du bandeau réduit est le même réglage que sur l'accueil.
5. Étant donné le lecteur d'écran, quand il lit une ligne de cours, alors il la dit en une phrase (« Machine learning, 6 modules, 124 cartes, 17 à réviser aujourd'hui, rétention 38 %, cartes vues 61 % »).
6. Étant donné l'onglet Cours, quand il s'affiche, alors un bouton « + » flottant, en bas à droite au-dessus du menu, ajoute un cours, comme le « + » de la liste des modules ; plus de bouton « Ajouter » en fin de liste.
7. Étant donné l'onglet Cours, quand il s'affiche, alors le logo de l'application est en filigrane derrière la liste, comme sur la liste des modules (US-29 CA-6).

Remarque : demande de l'utilisateur du 30 novembre 2026, après US-28 et US-29 : reprendre la liste des cours pour qu'elle parle le même langage que la liste des modules. Maquette de l'onglet Cours validée le 30 novembre 2026 (version 2, variante A, https://claude.ai/artifact/KDQ59R3de46hXTGm2k4LBv) ; la variante B (carte actuelle et frise des modules) est écartée ; première tuile : les cartes à réviser aujourd'hui, comme partout (décision de l'utilisateur). Remplace le cas C1 de la maquette de l'accueil (résumé en mots). La rétention d'un cours est nouvelle : RG-55 et EF-32 au cahier des charges 0.35 (revue du sprint 4). Hérite de la ligne de module, de la jauge en deux verts (US-28) et du bandeau à tuiles (US-29) ; taille M pour la rétention du cours et la ligne adaptée. Prête ; au sprint 4. Codage (30 novembre 2026) : `Retention.somme` (rétention d'un cours) ; `LigneCours` à côté de `LigneModule` (mêmes étiquette, textes gris et jauge) ; tuiles et résumé partagés avec la liste des modules (`tuilesModules`, `resumeModulesCartes`) ; un cours sans module dit « Aucun module ». CA-6 ajouté à l'essai (demande de l'utilisateur) : le « + » flottant, icône seule comme sur la liste des modules, remplace « Ajouter » en fin de liste (cas C1 de la maquette de l'accueil).

---

## US-18 Voir les cartes du jour et le prochain cap sur l'accueil
Épic D · Tranche 2 · Taille M
Exigences : EF-22 · Règles : RG-25, RG-37, RG-39 · Écran : 1. Accueil · Dépend de : US-11, US-17

En tant qu'apprenant, je veux voir sur l'accueil, pour chaque cours, ce qui m'attend aujourd'hui et mon prochain cap, afin d'avoir envie de lancer la séance.

**Critères d'acceptation**
1. Étant donné un cours, quand l'accueil s'affiche, alors il indique les cartes du jour, en séparant les cartes à revoir et les cartes nouvelles (par exemple « 17 cartes : 9 à revoir, 8 nouvelles »).
2. Étant donné plusieurs modules débloqués, quand l'accueil s'affiche, alors il nomme le module le plus proche de son prochain cap, avec l'écart restant (par exemple « Module 3 : 72 %, encore 8 points pour le maîtriser »).
3. Étant donné un module dont le prochain cap est le déblocage du suivant, quand il est le plus proche, alors l'écart est donné par rapport à 50 %.
4. Étant donné une séance terminée, quand je reviens à l'accueil, alors les chiffres sont à jour.
5. Étant donné l'onglet Révisions, quand il s'affiche, alors un bandeau marine, dans le prolongement de la barre du haut, montre trois tuiles : les cartes à réviser aujourd'hui (tous cours), les séances des 7 derniers jours, et le prochain cap (CA-2), avec un anneau du chemin fait.
6. Étant donné le bandeau, quand j'appuie dessus, ou quand je remonte le fil des séances, alors il se réduit à une ligne de 48 dp (les trois chiffres et leurs icônes) ; un nouvel appui le déplie ; le choix fait par l'appui est gardé d'une ouverture à l'autre, et retrouvé en revenant à la carte du jour.

Remarque : CA-5 et CA-6 viennent de la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`) (cas A3 et A3 bis), avec le reste d'US-18 (sprint 5). Tant qu'il n'existe pas, le fil (US-26) commence sous la barre du haut. Le bandeau est annoncé comme un bouton (« Réduire le résumé » ou « Déplier le résumé ») ; réduit, chaque chiffre garde son libellé pour le lecteur d'écran. Codage (29 novembre 2026) : la rétention s'affiche arrondie vers le bas partout (49,5 % s'affiche 49 %), pour ne jamais montrer un seuil qui n'est pas atteint ; un module déjà à 50 % dont le suivant serait encore bloqué vise la maîtrise ; sans module révisable, la tuile du cap affiche « – » ; le choix de réduire le bandeau est gardé dans la table parametres (schéma de la base en version 6, champ bandeau_reduit) ; CA-1 hérité d'US-11 (carte du jour).

---

## US-26 Voir le fil de mes séances
Épic D · Tranche 2 · Taille M
Exigences : EF-31 · Règles : RG-32, RG-33 · Écran : 1. Accueil · Dépend de : US-15

En tant qu'apprenant, je veux voir mes séances passées en fil jusqu'à aujourd'hui, afin de voir le chemin parcouru.

**Critères d'acceptation**
1. Étant donné des séances passées, quand l'onglet Révisions s'affiche, alors elles forment un fil daté, de la plus ancienne en haut à la plus récente, cartes sur toute la largeur reliées par un axe central, sans coche (11 décembre 2026) ; la carte du jour termine le fil.
2. Étant donné l'onglet Révisions, quand il s'ouvre, alors il montre le bas du fil, sur la carte du jour ; on remonte pour voir les séances plus anciennes, chargées au fil du défilement.
3. Étant donné une séance passée, quand elle s'affiche, alors elle donne sa date, son cours et son score : cartes justes sur cartes révisées (« 16/18 justes »), avec une barre verte (justes) et ambre (fausses), et un trait à la moitié ; la carte est un peu transparente, en retrait de la carte du jour.
4. Étant donné deux séances le même jour sur le même cours, quand le fil s'affiche, alors elles ne forment qu'une carte (RG-33, DT-10).
5. Étant donné une séance terminée aujourd'hui, quand le fil s'affiche, alors elle reste dans la carte du jour, et rejoint le fil le lendemain. Si un autre cours reste à réviser, la carte du jour ne montre que lui : la séance terminée est aussitôt dans le fil (défaut corrigé le 11 décembre 2026).
6. Étant donné le lecteur d'écran, quand il lit une séance du fil, alors il la dit en une phrase (« jeudi 26 novembre, Machine learning, 16 justes sur 18 ») ; à l'ouverture, le focus va à la carte du jour.
7. Étant donné des séances passées, quand la carte du jour s'affiche, alors elle donne une durée estimée de la séance, d'après la durée moyenne par carte des séances passées (« environ 10 min »).

Remarque : besoin nouveau, exprimé par l'utilisateur le 27 novembre 2026, d'après la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`) (cas A3). Exigence EF-31 et écran 1 ajoutés au cahier des charges 0.34 (revue du sprint 3). Prévue au sprint 4 ; elle ne dépend pas du bandeau, qui vient avec US-18. Codage (29 novembre 2026) : la barre de chaque séance est celle de la séance (composant commun avec la carte du jour, US-15) ; d'abord un segment par carte, elle revient à l'essai (30 novembre 2026) aux justes puis aux fausses regroupées de la maquette, avec un trait à la moitié ; les séances passées sont à 75 % d'opacité, avec un gris plus foncé (#484848) pour garder le contraste exigé (ENF-05) ; seuls les jours passés entrent dans le fil, une séance sans carte révisée n'y entre pas ; la durée estimée vient de la durée moyenne d'une carte des jours passés, arrondie à la minute.

---

## US-31 Revoir les cartes d'une séance
Épic D · Tranche 2 · Taille M
Exigences : EF-33 · Règles : RG-30, RG-33 · Écran : 1. Accueil (fil des séances, carte du jour) · Dépend de : US-26, US-15, US-09

En tant qu'apprenant, je veux revoir les cartes d'une séance terminée, afin de relire celles que j'ai ratées sans les noter de nouveau.

**Critères d'acceptation**
1. Étant donné une séance du fil, quand je touche l'œil, à droite du score (icône seule, sans cercle, 48 dp d'appui), ou la carte elle-même, alors l'écran de la séance revue s'ouvre ; étant donné la carte du jour terminée, « Revoir » (œil, contour blanc, en bas à droite) l'ouvre aussi. Le lecteur d'écran dit « Revoir la séance du jeudi 26 novembre ».
2. Étant donné l'écran de la séance revue, quand il s'ouvre, alors la barre donne la date (« Séance du jeudi 26 novembre ») et le cours en sous-titre, avec la flèche de retour et la maison ; dessous, le bandeau de la séance (cartes révisées, justes et fausses, barre et trait de la moitié), les filtres de l'écran 9 (toutes, fausses, justes, avec leur nombre ; « Toutes » à l'ouverture), puis les cartes dans l'ordre de la séance.
3. Étant donné une carte de la liste, quand elle s'affiche, alors elle montre son rang, sa question en gras sur deux lignes, son verdict à droite (« Juste » sur vert pâle, « Fausse » sur ambre pâle bordé d'ambre, avec leur icône), une ligne grise (type, palier), puis « Votre réponse : … » pour un QCM ou « Votre niveau : … » pour une question ouverte.
4. Étant donné une carte de la liste, quand je la touche, alors elle s'affiche comme dans la séance après la réponse (ligne de contexte, propositions avec « Votre réponse » et « Bonne réponse », ou réponse nette et la ligne du niveau choisi ; « En savoir plus » ; section d'origine repliée), avec son verdict en haut à droite et « Carte 4 sur 18 » dans le bandeau ; rien à noter.
5. Étant donné une carte ouverte, quand j'appuie sur « Précédente » ou « Suivante », alors la carte d'avant ou d'après s'affiche, dans le filtre choisi (« Fausse 1 sur 2 » avec le filtre « Fausses ») ; « Précédente » est grisée sur la première, « Suivante » sur la dernière ; le retour ramène à la liste.
6. Étant donné une séance sans carte fausse, quand je choisis le filtre « Fausses », alors la liste dit « Aucune carte fausse dans cette séance » ; étant donné une séance interrompue et jamais reprise, alors seules ses cartes révisées sont montrées.
7. Étant donné une séance revue, quand je reviens, alors ni les notes ni les prochaines révisions n'ont changé, et la séance ne compte pas une deuxième fois (RG-33).

Remarque : idée V2-35 du cahier des charges 0.34 (demande de l'utilisateur du 29 novembre 2026), remontée au sprint 5 par l'utilisateur à l'essai du 1er décembre 2026 ; EF-33 au cahier des charges 0.35. Lecture seule : les réponses sont lues dans `revision` et `seance.serie`, sans donnée nouvelle. Maquette validée le 2 décembre 2026 (version 2, variante A, https://claude.ai/artifact/B9SUvvqCUhfXxGsZkUByrD) : la liste puis la carte ; la variante B (séance rejouée carte par carte, sans liste) est écartée. Œil sur les séances du fil au lieu d'un chevron (demande de l'utilisateur) : icône seule, faute de place, exception à la charte comme le crayon « Corriger » ; sans le cercle de la maquette, jugé trop chargé à l'essai du 2 décembre 2026 (remarque de l'utilisateur, CA-1). Pas de date de retour sur la carte revue (elle a pu changer depuis). Hérite des filtres et des lignes de l'écran 9 (US-09), de la carte et du bandeau de la séance (US-12, US-13, US-15, US-27) : seules la ligne « Votre réponse » et la lecture des réponses sont nouvelles, d'où la taille M gardée. Prête. Essai : le fil de la vraie base a 10 séances, dont des fausses.
---

## US-19 Voir la progression de chaque cours
Épic D · Tranche 2 · Taille M
Exigences : EF-23 · Règles : RG-22, RG-33, RG-55 · Critères de réussite : C1, C2 · Écrans : 7. Progression, 10. Fiche du cours · Dépend de : US-17, US-25, US-30

En tant qu'apprenant, je veux voir, pour chaque cours, si je progresse vraiment et ce que j'en retiens, afin de rester motivé.

**Critères d'acceptation**
1. Étant donné l'accueil, quand il s'affiche, alors le menu en pilule a un troisième onglet, « Progression » ; il montre une carte par cours non archivé, dans l'ordre de l'onglet Cours, avec son critère de progression réelle et ses indicateurs. Sans cours, l'onglet invite à en créer un, comme l'onglet Révisions.
2. Étant donné un cours, quand sa carte s'affiche, alors C1, la progression réelle, donne le nombre de modules maîtrisés et les séances comptées sur 30 (« 1 module maîtrisé · 12 séances sur 30 », RG-33), avec la jauge des séances ; son état dit « Atteint : 1 module maîtrisé en 12 séances » si un module a été maîtrisé pour la première fois dans les 30 premières séances du cours, « En cours : il reste 18 séances » sinon, « Non atteint : 30 séances sans module maîtrisé » après 30 séances, et « Pas encore de séance » avant la première.
3. Étant donné un cours, quand sa carte s'affiche, alors, sous C1, trois tuiles, celles du bandeau, donnent ses indicateurs : la rétention du cours (RG-55), avec l'anneau pour icône (« 64 % », « – » tant qu'aucun module n'est révisé) ; les cartes vues sur les cartes actives du cours (« 98/120 ») ; la part de réponses justes sur ses cartes ces 7 derniers jours (« 82 % », « – » et une coche grise sans réponse).
4. Étant donné C1, quand je touche son « ? », alors un volet dit ce qu'il mesure et son objectif (cahier des charges, partie 1.6), avec « Compris ».
5. Étant donné le lecteur d'écran, quand il lit la carte, alors il dit C1 en une phrase (« Progression réelle, 1 module maîtrisé, 12 séances sur 30, atteint »), puis chaque indicateur (« Rétention 64 % », « 98 cartes vues sur 120 », « 82 % de réponses justes ces 7 derniers jours ») ; l'état est en mots, pas par la couleur seule.
6. Étant donné le téléphone sans connexion, quand j'ouvre l'onglet, alors il s'affiche (ENF-01).
7. Étant donné l'onglet Progression, quand il s'affiche, alors il commence par le bandeau des autres onglets (même réglage, réduit ou déplié), à quatre tuiles : cours maîtrisés sur le total (tous leurs modules validés maîtrisés), modules maîtrisés sur les modules validés, cartes révisées ces 7 derniers jours, et part de réponses justes ces 7 derniers jours (« – » sans réponse).
8. Étant donné la carte d'un cours, quand elle s'affiche, alors elle est en dégradé bleu ardoise, avec le logo en filigrane en bas à droite ; le nom du cours en blanc, sur une ligne basse (18 points), précédé de la toque ambre et suivi de la coupe ambre si le cours est maîtrisé ; C1 sans étiquette, le « ? » à droite de son chiffre ; l'état sans fond, en blanc, avec son icône de couleur (vert atteint, bleu clair en cours, orange clair non atteint, gris en attente) ; les jauges vertes sur une piste translucide.
9. Étant donné l'onglet Progression, quand il s'affiche, alors le logo de l'application est en filigrane sur le fond, en bas à droite, comme sur l'onglet Révisions (US-29 CA-6).
10. Étant donné la fiche d'un cours (écran 10) dont des cartes ont été vérifiées, quand elle s'affiche, alors le bloc « Informations » dit la fiabilité des cartes (C2, RG-22) sur une ligne, « Gardées à la vérification » : « 59 sur 64 · 92 % » ; avant 50 cartes vérifiées, « 34 sur 50 à vérifier » (US-63).

Remarque : recentrée au lancement du sprint 5 (1er décembre 2026) : l'état, la rétention et les cartes vues des modules sont déjà dans la liste des modules (US-17, US-28, US-29) ; la story ne garde que les critères de réussite C1 et C2 par cours. Maquette validée le 2 décembre 2026 (version 2, variante A, https://claude.ai/artifact/2V5KT8Jf1Wn2Ln1TB6Ma98) : un onglet Progression, prévu par le cahier des charges (écran 7) ; la variante B (un bloc dans la fiche du cours) est écartée. Orange pâle pour un objectif manqué, comme « à consolider » : ni rouge (pas une erreur) ni ambre plein (rien à faire maintenant). C1 se compte depuis la première séance du cours ; atteint, il le reste. Hérite des étiquettes d'état et des jauges (US-17, US-28) et de la carte de cours (US-30). Prête. CA-7 et CA-8 ajoutés à l'essai du 2 décembre 2026 (remarques de l'utilisateur : des indicateurs en tête de l'onglet, dont « ce qui motive » : la part de réponses justes sur 7 jours est ma proposition ; le titre du cours mis en valeur, la rétention visible). Maquette de l'onglet, version 5, validée le 3 décembre 2026 (variante A, https://claude.ai/artifact/PRE588WvsmR1pD6xCrgSQP ; la carte vient de la version 4, variante A, https://claude.ai/artifact/RkMQuuU19Y8rhQxuPPxv8E) : remarques de l'utilisateur, la fiabilité des cartes ne lui sert pas quand il révise, d'où des indicateurs du cours à sa place, et la fiabilité dans la fiche du cours, où le critère C2 reste mesuré ; titre, CA-1, CA-3, CA-5 et CA-8 réécrits, CA-9 et CA-10 ajoutés ; l'anneau de l'en-tête est retiré (la rétention est dans les tuiles) ; la variante B (jauge en deux verts) est écartée. À l'essai du 3 décembre 2026 (remarque de l'utilisateur) : plus d'étiquette « Progression réelle », le « ? » passe à droite du chiffre, titre du cours moins haut (CA-2, CA-8). La taille M est gardée : tuiles, jauges et section de fiabilité sont reprises d'autres écrans.
---

## US-20 Être prévenu des changements d'état des modules
Épic D · Tranche 2 · Taille S
Exigences : EF-24 · Règles : RG-37 à RG-39 · Écrans : 5. Séance, 1. Accueil · Dépend de : US-17

En tant qu'apprenant, je veux être prévenu quand un module est débloqué, devient maîtrisé ou passe « à consolider », afin de voir mes progrès au moment où ils arrivent.

**Critères d'acceptation**
1. Étant donné une carte révisée qui fait débloquer le module suivant, quand la rétention est recalculée, alors la notification du verdict prend une deuxième ligne, sous un filet, avec le cadenas ouvert et « Logistic regression débloqué » : un seul message à la fois.
2. Étant donné un module qui devient maîtrisé, ou qui passe « à consolider », quand la rétention est recalculée, alors la deuxième ligne de la notification l'annonce, avec la coupe (« Linear regressions maîtrisé », notification verte ; « Preprocessing à consolider », notification ambre). Plusieurs changements sur une même carte : une ligne chacun.
3. Étant donné un message affiché, quand je continue la séance, alors il ne m'interrompt pas : il disparaît seul après 6 secondes (4 sans changement) ou d'un glissement.
4. Étant donné un module débloqué ou maîtrisé, quand la notification l'annonce, alors le feu d'artifice de la vérification (US-07 CA-4) éclate une fois par-dessus la carte, puis s'éteint tout à fait ; il ne capte aucun appui et le lecteur d'écran ne le lit pas ; jamais pour « à consolider » ; pas de feu si le téléphone demande de réduire les animations.
5. Étant donné le lecteur d'écran, quand la notification porte un changement, alors il le lit dans la même annonce que le verdict (« Juste, elle reviendra dans 3 jours. Logistic regression débloqué. »).
6. Étant donné le bandeau de l'onglet Révisions (US-18), quand il montre le prochain cap, alors l'anneau porte l'icône de l'état visé : la coupe pour un cap à 80 % (« maîtrisé »), le cadenas ouvert pour un cap à 50 % (« débloque le suivant »), au lieu du drapeau.
7. Étant donné un module débloqué ou maîtrisé, quand le feu d'artifice éclate, alors un médaillon apparaît juste sous le feu, sans en cacher les gerbes : l'icône de l'état en grand (cadenas ouvert, coupe), le nom du module et l'état (« Régression logistique », « débloqué ») ; il dure le temps du feu, puis descend vers la notification en s'effaçant, où la deuxième ligne reste à lire. Il ne capte aucun appui ; le lecteur d'écran n'en dit rien de plus (CA-5) ; si le téléphone demande de réduire les animations, ni feu ni médaillon.

Les messages sont internes à l'application ; il n'y a pas de notification du téléphone.

Remarque : maquette des changements d'état validée le 30 novembre 2026 (version 3, variante A, https://claude.ai/artifact/PEtWTSeVpZLLLBs7orWnwc, cas SA1 à SA3) ; la variante B (annonce à part en haut, avec l'étiquette d'état) est écartée : deux messages en même temps. Feu d'artifice, coupe et cadenas dans l'anneau : demandes de l'utilisateur. Hérite de la notification commune (`ecrans/notification.dart`), du feu d'artifice d'US-07 (`FeuArtifice`, à sortir de l'écran de vérification et à faire s'éteindre tout à fait) et du journal des changements d'état d'US-17 : la taille S est gardée. Prête. Codage (30 novembre 2026) : le verdict porte les changements écrits au journal par la carte notée (`Verdict.changements`) ; `signaler` prend des lignes de complément ; `FeuArtifice` passe dans `ecrans/feu_artifice.dart`, avec un mode éphémère ; essai sur le téléphone à faire à la prochaine séance. CA-7 ajouté à l'essai du 1er décembre 2026 (remarque de l'utilisateur : le feu attire le regard, mais on ne pense pas à lire la notification en bas) ; codé sans maquette, à sa demande.

## US-47 Bloquer ou débloquer un module à la main
Épic D · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 2. Modules du cours, Cours (ligne de cours) · Dépend de : US-17, US-20, US-32

En tant qu'apprenant, je veux débloquer un module sans attendre la règle, ou rebloquer un module débloqué trop tôt, afin de réviser les modules dans l'ordre qui me convient.

**Critères d'acceptation**
1. Étant donné un module validé et bloqué (par la règle ou à la main), alors son volet (« ⋮ » sur sa ligne) propose, entre « Modifier » et « Archiver », « Débloquer » (cadenas ouvert), expliqué : « Ses cartes nouvelles entrent dans la série du jour, à tour de rôle avec celles des autres modules. »
2. Étant donné un module débloqué, pas encore maîtrisé, alors son volet propose à la même place « Bloquer » (cadenas), expliqué : « Ses cartes nouvelles ne sont plus proposées ; les cartes déjà vues continuent de revenir. »
3. Étant donné « Débloquer » ou « Bloquer », quand j'appuie, alors le changement est fait aussitôt, sans fenêtre de confirmation (l'explication du volet le dit avant) ; la notification dit « Module débloqué » ou « Module bloqué », avec « Annuler ».
4. Étant donné un module bloqué à la main, alors aucune de ses cartes nouvelles n'entre dans la série du jour, mais ses cartes à revoir y restent (la mémoire déjà acquise n'est pas perdue).
5. Étant donné un module bloqué à la main, alors la règle de déblocage ne le débloque plus d'elle-même ; un module débloqué à la main le reste, comme un module débloqué par la règle ; le module suivant se débloque selon la règle habituelle.
6. Étant donné la série du jour de n'importe quel cours, alors ses cartes nouvelles sont prises à tour de rôle entre les modules débloqués, dans l'ordre des modules (une du premier, une du deuxième…), et non plus tout le premier module avant le suivant ; leur nombre par série ne change pas.
7. Étant donné un module bloqué à la main, alors sa ligne montre le cadenas, comme un module bloqué, et le lecteur d'écran dit « bloqué à la main » ; un module débloqué à la main se montre comme un module débloqué.
8. Étant donné un blocage ou un déblocage à la main, alors il est inscrit dans le journal des changements d'état (`changement_etat`) comme fait à la main, et n'est annoncé ni en fin de séance ni par le feu d'artifice (US-20).
9. Étant donné « Annuler », alors le module revient à son état d'avant, et la ligne du journal est effacée.
10. Étant donné une ligne de module ou de cours qui a un menu « ⋮ », alors l'icône d'état (cadenas, coupe, erreur de génération, génération en cours) est à gauche du « ⋮ », centrée sur la même hauteur, et non plus dessous.

Remarque : version 2, hors cahier des charges (idée V2-20, retenue après le sprint 6, 4 décembre 2026 ; élargie le 6 décembre 2026 au déblocage à la main, demande de l'utilisateur, qui l'a placé dans le volet du module avec « Archiver » et a demandé CA-10). Taille L et non M : le déblocage à la main, la répartition à tour de rôle (qui change la série de tous les cours dès qu'un deuxième module est débloqué), l'indicateur « bloqué à la main » que la règle respecte, le journal. Données : un champ du module et une marque « à la main » dans le journal, mise à jour du schéma (version 11). Petite adaptation du volet et des lignes : pas de maquette ; la maquette figée de la ligne de module (version 18) place l'icône d'état sous le « ⋮ » : à reprendre en fin de sprint. Comment essayer : sur le Galaxy, débloquer le module 2 de la certification, vérifier que la série du lendemain mêle ses cartes nouvelles à celles du module 1, puis le rebloquer et vérifier que seules ses cartes à revoir reviennent.

## US-61 Régler le déblocage et la taille des modules d'un cours
Épic D · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 10. Fiche du cours, 1. Accueil, 2. Modules du cours · Dépend de : US-49, US-17, US-47

En tant qu'apprenant, je veux régler pour chaque cours quand le module suivant se débloque et combien de cartes un module peut recevoir, afin d'accélérer un cours que je connais déjà et de laisser les mots d'un cours de langue arriver sans attendre.

**Critères d'acceptation**
1. Étant donné la fiche du cours, alors un bloc « Apprentissage » montre la ligne « Passer au module suivant », avec sa valeur en gras et ▾ ; le volet propose « Dès les cartes acceptées », « À 30 % retenu », « À 50 % retenu » et « À 70 % retenu », chacun expliqué en une ligne ; le choix est enregistré aussitôt, avec « Annuler » dans la notification (règle des champs).
2. Étant donné un cours « Ressources », alors le seuil est de 50 % par défaut, comme avant ; un cours « Langue », « Dès les cartes acceptées » ; choisir le type « Langue » (US-49) change aussi ce seuil, tant qu'il n'a pas été choisi à la main.
3. Étant donné un seuil baissé, alors les modules qui y ont droit sont débloqués aussitôt, et le changement d'état est enregistré ; un seuil monté ne rebloque pas un module déjà débloqué.
4. Étant donné le seuil d'un cours, alors tout ce qui disait 50 % le suit : le déblocage à la fin d'une séance (US-17), le prochain cap de l'accueil, l'anneau du prochain cap, le médaillon et la notification (US-20) ; « Dès les cartes acceptées » n'affiche pas de cap de déblocage.
5. Étant donné le bloc « Création des cartes », alors la ligne « Cartes au plus par module » se règle par « − » et « + » sur la ligne, de 5 à 100 par pas de 5, enregistrée à chaque appui ; par défaut, la valeur de Paramètres pour un cours « Ressources », 100 pour un cours « Langue ».
6. Étant donné une génération (US-05, US-51) ou un mot ajouté (US-50 CA-6), alors ils prennent le nombre de cartes par module du cours, et plus celui de Paramètres ; les modules déjà générés gardent leurs cartes.
7. Étant donné le lecteur d'écran, alors les lignes se lisent avec leur valeur (« Passer au module suivant, À 50 % »), et les boutons « 5 de moins » et « 5 de plus ».

Remarque : version 2, hors cahier des charges ; demande de l'utilisateur, 9 décembre 2026, après l'essai d'US-50 : un module d'un cours de langue ne prenait que 10 mots (plafond de 30 cartes, 3 par mot), et les mots du module suivant seraient restés bloqués jusqu'à 50 % de rétention. Le seuil devient un réglage de chaque cours, qui sert aussi à accélérer un cours de ressources ; le déblocage à la main (US-47) reste pour un module isolé. Plafond de Paramètres (US-22) gardé comme valeur de départ des cours « Ressources ». Pas de maquette : mêmes lignes, volets et « − N + » que la section « Langue » (US-49) et la règle des champs. Données : `cours.seuil_deblocage` (0, 30, 50, 70 ; vide : selon le type), `cours.plafond_cartes` (vide : selon le type), mise à jour du schéma. Codage (9 décembre 2026) : la ligne dit « À 50 % » ou « Dès ses cartes », le volet le texte entier ; un nombre est enregistré à chaque appui, sans notification ; avant toute séance, un module d'un cours « dès ses cartes » s'ouvre si le précédent est débloqué et a des cartes acceptées ; « Annuler » d'un seuil baissé ne rebloque pas ; à 70 %, la réglette de la fiche du module n'a qu'une légende (« 70 % déblocage · 80 % maîtrise »). Schéma 15. Pour essayer CA-3 : un cours dont un module est à 35 %, seuil passé de 50 % à 30 %. Lexique : seuil de déblocage.

## US-71 Reconnaître mes cours d'un coup d'œil
Épic D · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil (onglet Cours) · Dépend de : US-30, US-36

En tant qu'apprenant, je veux que chaque cours soit une carte colorée avec sa barre de progression, afin de le distinguer d'un module et de voir aussitôt ce qu'il y a à faire.

**Critères d'acceptation**
1. Étant donné l'onglet Cours, alors chaque cours est une carte bleu pétrole, de la forme des cartes de l'onglet Progression : la toque, le nom, la coupe s'il est maîtrisé, « ⋮ » ; puis « 3 modules · 124 cartes ».
2. Étant donné un cours, alors sa carte dit ce qu'il reste à faire : l'étiquette ambre « 17 à réviser aujourd'hui », sinon « À jour », « En préparation » ou « Aucun module ».
3. Étant donné un cours avec des cartes actives, alors une barre montre sa rétention et, plus pâle, la part des cartes déjà vues, avec le pourcentage de rétention ; sans les seuils, qui valent pour un module.
4. Étant donné plusieurs cours, alors ils sont classés dans l'ordre de leur création, le plus ancien d'abord, sur tous les écrans qui les listent ; les cours archivés aussi.
5. Étant donné le lecteur d'écran, alors la carte se lit en une phrase (US-30 CA-5), et « ⋮ » se lit à part.
6. Étant donné un cours archivé, alors sa carte est en gris bleu, au texte lisible.
7. Étant donné la liste des modules d'un cours, alors les modules sont des lignes d'un bord à l'autre de l'écran, sans contour, sans coins arrondis et sans espace entre elles, séparées par un trait ; la bande de couleur est au bord gauche ; ouvrir, déplacer et « ⋮ » marchent comme avant.

Remarque : version 2, hors cahier des charges (idée de l'utilisateur, 11 décembre 2026, ajoutée au sprint 10). Remplace la forme d'US-30 (CA-1 à CA-3) et l'ordre alphabétique d'US-01 CA-2. Rôle de chaque onglet : Cours dit quoi faire maintenant, Progression où j'en suis. Maquette : https://claude.ai/artifact/PTqm51NhrMz1aSMXbWTuSP, variante A ; liste des modules à plat (CA-7) : https://claude.ai/artifact/1zAkcxyWp4cdDeDS3J8AYq, variante A. Aucun coût d'IA.

## US-88 Voir l'heure et le temps passé d'une séance passée
Épic D · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 1. Accueil, 5. Séance (séance revue) · Dépend de : US-26, US-31

En tant qu'apprenant, je veux voir à quelle heure j'ai révisé et combien de temps, afin de savoir quand je travaille le mieux et ce que me coûte une séance.

**Critères d'acceptation**
1. Étant donné une séance passée dans le fil, alors son en-tête donne, après le jour, l'heure de son début (« MAR. 15 DÉC. · 18 h 42 »).
2. Étant donné une séance passée, alors le temps passé (« 12 min ») s'affiche près du score : la somme des temps de réponse de ses cartes, sans les pauses.
3. Étant donné deux séances du même jour sur le même cours, réunies dans le fil (US-26 CA-4), alors l'heure est celle de la première et le temps passé, leur somme.
4. Étant donné une séance revue (US-31), alors son en-tête donne aussi l'heure et le temps passé.
5. Étant donné le lecteur d'écran, alors il dit l'heure et le temps passé avec le reste de la séance (US-26 CA-6).

Remarque : version 2, hors cahier des charges (remarque de l'utilisateur, 16 décembre 2026). Tout est déjà enregistré (début de la séance, temps de chaque réponse) : pas d'évolution du schéma de la base, pas d'écran nouveau, donc pas de maquette. Moins d'une minute s'écrit « moins d'1 min ». Aucun coût d'IA.

## US-90 Distinguer d'un coup d'œil un cours de langue et un cours de ressources
Épic D · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil (onglet Cours) · Dépend de : US-71, US-49

En tant qu'apprenant qui suit des cours de langue et des cours tirés de ressources, je veux les distinguer dans l'onglet Cours, afin de savoir sans les ouvrir lequel est lequel.

**Critères d'acceptation**
1. Étant donné un cours dans l'onglet Cours, alors sa carte porte une icône de sa sorte : la traduction (文A) pour un cours de langue, le livre ouvert pour un cours de ressources ; la toque n'y est plus.
2. Étant donné un cours, alors sa ligne commence par ce qui le définit : la langue apprise et le niveau pour un cours de langue (« Anglais B1 · 3 modules · 132 cartes »), le nombre de ses ressources pour un cours de ressources (« 2 ressources · 3 modules · 90 cartes », « Aucune ressource » sans ressource) ; les mots et les sujets de grammaire n'en sont pas.
3. Étant donné un cours archivé, alors il garde la même distinction.
4. Étant donné le lecteur d'écran, alors il dit la langue et le niveau, ou le nombre de ressources, avec le reste de la carte (US-71 CA-5).
5. Étant donné l'étiquette des cartes à réviser (« 12 à réviser aujourd'hui ») ou l'état du cours (« À jour »), alors elle reste calée à droite, même quand la ligne est trop longue pour les deux : c'est la ligne qui passe à la ligne.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur, 16 décembre 2026 ; CA-1, CA-2 et CA-5 complétés à l'essai du même jour : le cours de ressources se distingue aussi, et l'étiquette repassait à gauche en revenant à la ligne). Une icône seule ne dirait pas quelle langue : d'où la langue en tête de ligne. Écran existant, pas de maquette. Aucun coût d'IA.

## US-92 Gagner des flammes en révisant chaque jour
Épic D · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil (barre du haut, carte du jour à faire et terminée, séance de plus) · Dépend de : US-15, US-16, US-18, US-26, US-43

En tant qu'apprenant, je veux gagner des flammes qui comptent mon effort et ma régularité, afin d'avoir envie de réviser tous les jours, sans interruption.

**Critères d'acceptation**
1. Étant donné une séance, terminée ou interrompue, alors elle rapporte la somme des paliers de ses cartes révisées (simple 1, intermédiaire 2, expert 3), justes ou fausses, multipliée selon les jours de suite, ce jour compris : ×1 jusqu'au 6e jour, ×2 du 7e au 29e, ×3 dès le 30e ; une séance de plus le même jour rapporte au même multiplicateur ; une séance interrompue rapporte ses cartes faites, au multiplicateur du jour.
2. Étant donné les jours de suite, alors ce sont les jours (heure du téléphone, coupure à minuit) avec au moins une séance terminée.
3. Étant donné un jour sans séance terminée, alors la suite est interrompue et la flamme repart de 0 ; un seul jour manqué sur 7 jours glissants (jour de grâce) n'interrompt pas la suite, sans compter comme un jour de suite, et c'est dit.
4. Étant donné l'accueil, alors la barre du haut montre seulement la flamme et son nombre, sur les trois onglets, toujours à la même place (la loupe de l'onglet Cours à sa gauche), sur fond rouge clair quand la flamme est à 0, avec un « ! » ambre à côté du nombre tant que le jour de grâce est pris (7 jours glissants) ; le bandeau ne change pas.
5. Étant donné une séance à faire (série du jour ou séance de plus), alors sa carte montre ce qu'elle rapportera une fois terminée, dans son coin haut droit (flamme « +72 »), de la même allure que la séance terminée (sans fond, petit, pas en gras : demande du 18/12), sans le calcul ; chaque séance de l'historique montre aussi les flammes qu'elle a rapportées, sous l'œil, au-dessus de sa barre, et son temps passé à côté de l'heure.
6. Étant donné une séance terminée, alors la carte du jour montre seulement le gain dans son coin haut droit (flamme « +72 », sans fond, petit, pas en gras ; la séance à faire a la même allure depuis le 18/12), sans la ligne « Séance terminée », que le vert de la carte rend inutile (dite au lecteur d'écran) ; le nouveau total se lit en haut.
7. Étant donné le lendemain d'un jour de grâce ou d'une suite interrompue, alors à l'ouverture une bulle blanche sous la flamme du haut le dit pendant quelques secondes, avec une icône de flamme et un titre (« Jour de grâce utilisé : hier sans séance, votre suite continue. Prochain oubli : retour à 0. », « Flamme repartie de 0 : deux jours sans séance. Révisez aujourd'hui pour la rallumer. »), en rouge pour la suite interrompue.
8. Étant donné la flamme touchée, alors un volet donne le total, les jours de suite, la règle en trois lignes, le multiplicateur d'aujourd'hui, les jours qui restent avant le suivant et le record de flammes.
9. Étant donné la première ouverture après la mise à jour, alors la flamme compte la suite en cours d'après les séances déjà faites.
10. Étant donné la flamme, alors rien ne pousse à réviser plus que la série du jour (RG-25).
11. Étant donné le lecteur d'écran, alors il lit la flamme (« 648 flammes, 12 jours de suite, séance du jour à faire »).

Remarque : version 2, hors cahier des charges (idée V2-33, règles définies avec l'utilisateur le 16 décembre 2026 : une seule notion, la flamme, qui tient compte de l'effort, le palier de chaque carte, et de la régularité, les jours de suite ; elle repart de 0 quand la suite est interrompue). Maquette `docs/maquettes/us-92-flammes.html`, version 2 : la flamme dans la barre du haut, réduite à son nombre (choix de l'utilisateur) ; pour le reste, la variante A (l'enjeu et le gain dans la carte du jour). Le poids d'un type de carte (RG-35) n'est pas retenu : il dit si l'application juge la réponse, pas l'effort. Le multiplicateur par paliers (×1, ×2 dès 7 jours, ×3 dès 30) remplace la multiplication par les jours, jugée trop rapide par l'utilisateur (16 740 flammes en 30 jours, contre 1 980) ; la règle et son calcul ne sont expliqués que dans le volet. Le palier d'une carte de mot est donné à la génération d'après la rareté du mot, celui d'un exercice reprend celui de sa carte : pas de biais entre cours de langue et de ressources. Le gain annoncé (CA-5) se calcule sur les cartes de la séance, dont les paliers sont connus d'avance. Tout se calcule à partir des séances et des révisions enregistrées : pas d'évolution du schéma, aucun coût d'IA. Le rappel du soir est une autre story, à décider. Lexique : « flamme », le total gagné en révisant depuis le début de la suite en cours ; « jours de suite », ce qui fixe le multiplicateur des flammes (« suite » et non « série », réservé à la série du jour) ; « record », la plus grande flamme atteinte.

## US-93 Voir les flammes gagnées à la fin d'une séance
Épic D · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil (flamme de la barre du haut) · Dépend de : US-92

En tant qu'apprenant, je veux voir mes flammes augmenter quand je termine une séance, afin de sentir que mon effort compte et d'avoir envie de revenir demain.

**Critères d'acceptation**
1. Étant donné une séance terminée ou interrompue qui rapporte des flammes, quand je reviens à l'accueil, alors la flamme du haut grossit puis reprend sa taille, son nombre monte de l'ancien total au nouveau, et un « +12 » ambre part du bouton « Révisions » du menu du bas et vole jusqu'à elle, puis le nombre compte, comme un ajout dans un compteur (demandes du 18 décembre 2026 : discret, taille 15, pas en gras ; d'abord parti de la carte de la séance, souvent hors de l'écran au retour) ; le tout part une demi-seconde après le retour et dure deux secondes et demie (essai du 17 décembre 2026 : 1,2 seconde passait inaperçue).
2. Étant donné une séance qui ne rapporte rien (aucune carte révisée), alors rien ne s'anime.
3. Étant donné que le multiplicateur change ce jour-là (×2 au 7e jour de suite, ×3 au 30e), alors l'animation est suivie de la bulle sous la flamme (US-92 CA-7), qui le dit (« 7 jours de suite : vos flammes comptent double »).
4. Étant donné qu'Android demande de supprimer les animations, alors le nombre change sans animation.
5. Étant donné le lecteur d'écran, alors il annonce le gain et le total (« 12 flammes gagnées, 59 au total »).

Remarque : version 2, hors cahier des charges (demande de l'utilisateur du 17 décembre 2026 : le gain doit être plus visible). L'animation se joue sur le compteur de l'accueil plutôt que sur l'écran de fin de séance : c'est là que vit le nombre, on voit le lien entre la séance et le total. Pas d'écran nouveau ; maquette animée courte (une page HTML) à valider avant le code. Aucun coût d'IA, pas d'évolution du schéma. Maquette validée le 17 décembre 2026 (`docs/maquettes/us-93-flammes-gagnees.html`) : variante B « avec éclat », choisie par l'utilisateur (halo ambre autour de la pastille et huit étincelles, en plus de la flamme qui grossit, du nombre qui compte et du « +72 » qui monte), 1,2 seconde. Réalisé le 17/12 : l'animation part quand le total monte au rechargement de l'accueil (retour de séance ou retour sur l'application).
