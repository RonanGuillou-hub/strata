# Épic B. Vérifier les cartes

Cahier des charges, section 3.2. Exigences EF-06 à EF-13 et EF-29, règles RG-15 à RG-23 et RG-47. Écrans 4 (Vérification) et 9 (Cartes du module).

---

## US-07 Vérifier les cartes une par une
Épic B · Tranche 1 · Taille M
Exigences : EF-06, EF-07, EF-08, EF-11, EF-12, EF-29, ENF-01, ENF-03, ENF-05 · Règles : RG-02, RG-03, RG-15 à RG-19, RG-47, RG-48 · Écran : 4. Vérification · Dépend de : US-05

En tant qu'auteur, je veux examiner chaque carte générée et l'accepter ou la rejeter avec un motif, afin que seules des cartes justes entrent en révision.

**Critères d'acceptation**
1. Étant donné un module « généré », quand j'appuie sur « Vérifier les cartes », alors la première carte à vérifier s'affiche en entier (question, réponse et, pour un QCM, les choix proposés, son palier, écrit en toutes lettres, et son éclaircissement), avec, sur le même écran, la section de la ressource d'où elle vient.
2. Étant donné une carte affichée, quand j'appuie sur « Accepter », alors la décision est enregistrée aussitôt, la carte quitte l'écran du côté de la décision (à droite acceptée, à gauche rejetée), et la carte suivante apparaît à sa place, lue depuis le haut.
3. Étant donné une carte affichée, quand j'appuie sur « Rejeter », alors je dois choisir un motif parmi « fausse », « hors sujet », « en double » et « mal formulée ». La carte n'est rejetée qu'une fois le motif choisi.
4. Étant donné la vérification en cours, quand je regarde l'écran, alors l'avancement s'affiche (par exemple « 12 cartes vérifiées sur 28, dont 3 rejetées », sans la fin s'il n'y a pas de rejet) ; une fois toutes les cartes vérifiées, un feu d'artifice simple, joué une fois, annonce « Toutes les cartes sont vérifiées » avec le nombre de cartes acceptées et rejetées (une icône fixe le remplace si le téléphone réduit les animations).
5. Étant donné l'écran de vérification, quand je cherche à tout accepter d'un coup, à modifier une carte (hors palier) ou à la supprimer, alors aucune action ne le permet : une carte presque juste se rejette (RG-02, RG-03, RG-17).
6. Étant donné une vérification interrompue (je quitte l'écran ou l'application se ferme), quand je reprends, alors elle repart à la première carte non vérifiée, et les décisions déjà prises sont conservées.
7. Étant donné le téléphone sans connexion, quand je vérifie des cartes, alors tout fonctionne (ENF-01).
8. Étant donné une carte affichée, quand j'appuie sur son palier (en gras avec ▾, à droite du type, comme un réglage : règle des champs, 10 décembre 2026 ; le lecteur d'écran l'annonce « Palier, Intermédiaire »), alors un volet présente les trois paliers, le palier proposé marqué « Proposé » ; un appui sur un autre palier enregistre la correction à part et ferme le volet, le palier proposé est gardé, et la carte affiche le palier corrigé. Tant que le module n'est pas validé, je peux encore le changer (RG-47).
9. Étant donné une carte affichée, quand je regarde l'écran, alors « Accepter » et « Rejeter » sont fixés en bas, à portée du pouce ; « Rejeter » ouvre un volet avec les quatre motifs, et un seul appui sur un motif rejette la carte ; après chaque décision, un bandeau la rappelle (par exemple « Carte rejetée : hors sujet »).
10. Étant donné une carte affichée, quand je la balaie vers la droite au-delà d'un tiers de l'écran, alors elle est acceptée ; vers la gauche, le volet des motifs s'ouvre, et le fermer sans choisir ramène la carte. En deçà du seuil, la carte revient à sa place. Pendant le geste, la carte s'incline ; au-delà d'un centimètre de déplacement (pas avant, pour éviter les faux signes en faisant défiler), un gros signe apparaît au centre de l'écran, un pouce vert pour accepter, une croix rouge pour rejeter, d'abord pâle puis net quand lâcher la carte décide. Les boutons restent toujours disponibles ; « Accepter » porte le même pouce.
11. Étant donné la vérification ouverte par l'assistant de création (US-24), quand elle s'affiche, alors la jauge « Étape 4 sur 4 » reste en tête de l'écran ; ouverte depuis la fiche du module, elle n'a pas de jauge.
12. Étant donné une carte affichée, quand je regarde sous la carte, alors la ligne « Section d'origine » nomme la section et sa ressource ; quand je la touche, alors le texte de la section se déplie sur place, extraits de code compris, et l'écran défile pour l'amener en haut ; un second appui le replie. Pour un QCM, la bonne proposition est marquée par une icône et la mention « Bonne réponse », pas par la couleur seule.
13. Étant donné un module « généré », quand j'ouvre la liste des modules, alors sa ligne montre, sous le nom, le nombre de sections et le nombre de cartes, puis une étiquette orange pâle « N à vérifier », sans icône à droite ; une jauge ambre foncé (la teinte de la bande, plus foncée pour le contraste) en bas de la ligne montre l'avancement de la vérification commencée. Toutes les cartes vérifiées : « À valider » en gris, sans jauge (maquette de la ligne de module, version 18, cas 5 et 6).

Remarque : sur un téléphone, la section ne peut pas être « à côté » de la carte (EF-06) : la maquette de l'écran Vérification, validée le 27 novembre 2026 (`docs/maquettes/ecran-verification.html`), retient la section repliée sous la carte (CA-12), plutôt qu'un onglet « Carte | Section ». Le balayage part du milieu de la carte, pour ne pas se confondre avec le geste de retour d'Android, qui part des bords ; un extrait de code passe à la ligne au lieu de défiler de côté. Balayage (CA-10) : essayé sur le téléphone derrière un réglage d'essai, puis retenu par l'utilisateur le 27 novembre 2026, avec un signe au centre plus lisible que le repère de la maquette. Le même essai a fait retirer l'icône de droite des lignes de module, sauf la génération en cours et l'échec (CA-13, US-03 CA-18), passer « Corriger » en icône seule (exception à la charte des boutons, CA-8), et corriger la lecture des formules d'un PDF (US-03, règle 7 du spike T-07).

---

## US-08 Annuler la dernière décision
Épic B · Tranche 1 · Taille S
Exigences : EF-09 · Règles : RG-20 · Écran : 4. Vérification · Dépend de : US-07

En tant qu'auteur, je veux annuler en un geste ma dernière décision, afin de corriger tout de suite une erreur de doigt.

**Critères d'acceptation**
1. Étant donné une décision qui vient d'être prise, quand j'appuie sur « Annuler » dans le bandeau qui la rappelle, ou sur « Annuler la dernière décision », alors la carte revient à l'écran, à vérifier, et l'avancement recule d'une carte.
2. Étant donné une carte rejetée puis remise à vérifier par l'annulation, quand je l'accepte, alors son motif de rejet est effacé.
3. Étant donné un module validé, quand j'ouvre l'écran, alors l'annulation n'est plus possible.

Remarque : avancée de la tranche 2 au sprint 2 (décision de l'utilisateur, 25 novembre 2026) : sans elle, une erreur de doigt ou un balayage involontaire ne se corrigerait pas avant US-09 (sprint 4), et deviendrait définitive à la validation. Précisions du 27 novembre 2026 (accord de l'utilisateur) : « Annuler la dernière décision » est une flèche dans la barre du haut (maquette de l'écran Vérification), grisée tant qu'aucune carte n'est décidée et présente aussi sur l'écran de fin ; répétée, l'annulation remonte d'une décision à chaque fois ; la dernière décision est lue dans la base, si bien qu'elle s'annule encore après avoir quitté l'écran ; la correction du palier est gardée.

---

## US-09 Voir toutes les cartes du module et changer une décision
Épic B · Tranche 2 · Taille M
Exigences : EF-10, EF-11 · Règles : RG-20 · Écrans : 9. Cartes du module, 3. Module · Dépend de : US-07

En tant qu'auteur, je veux voir toutes les cartes d'un module avec leur décision, afin de revenir sur un choix avant de valider.

**Critères d'acceptation**
1. Étant donné un module généré ou validé, quand j'ouvre la liste de ses cartes (« Cartes », dans la barre du bas de la fiche), alors chaque carte affiche, dans l'ordre de la génération, sa question en gras sur deux lignes, une ligne grise (type, palier, et l'échelon d'un mot) et, à droite, sa décision si elle n'est pas acceptée : rejetée avec son motif (rouge clair, texte marine : demande de l'utilisateur à l'essai du 1er décembre 2026) ou à vérifier (ambre plein). Une carte retenue durablement (RG-34) a un fond vert clair et une coche (carte allégée : demande de l'utilisateur, 10 décembre 2026).
2. Étant donné un module non validé, quand je touche une carte de la liste, alors elle s'ouvre comme à la vérification, avec sa décision actuelle en haut ; « Accepter » ou « Rejeter » (volet des motifs) change la décision, la notification le confirme, et l'on revient à la liste, les nombres et l'avancement mis à jour.
3. Étant donné un module non validé avec des cartes à vérifier, quand j'appuie sur « Vérifier » en bas de la liste, alors l'écran de vérification s'ouvre sur la première carte à vérifier.
4. Étant donné un module validé, quand j'ouvre la liste, alors une phrase dit que les décisions sont définitives ; une carte s'ouvre en lecture, sans « Accepter » ni « Rejeter ».
5. Étant donné la liste, quand elle s'affiche, alors des filtres en icônes avec leur nombre, de 48 dp de haut, montrent toutes les cartes (infini), celles à vérifier, les acceptées, les rejetées ; on ouvre sur « toutes » ; le lecteur d'écran dit le nom de chaque filtre (« À vérifier, 16 ») ; un trait léger sépare les filtres de la liste.
6. Étant donné le lecteur d'écran, quand il lit une carte de la liste, alors il la dit en une phrase (« QCM, intermédiaire, rejetée, en double : Pourquoi ne faut-il pas… »).

Remarque : maquette de l'écran 9 validée le 1er décembre 2026 (version 2, variante A, https://claude.ai/artifact/B9TLj9GUsbgJYuqyckysoS) : la liste, puis la carte ouverte avec le composant de la vérification ; la variante B (carte dépliée dans la liste) est écartée ; filtres en icônes seulement (remarque de l'utilisateur). « Vérifier » remplace « Reprendre la vérification » (charte des boutons : un mot). Hérite de la carte, du volet des motifs, du crayon du palier et de la notification de la vérification (US-07, US-08). Prête. Codage (1er décembre 2026) : `DepotVerification.cartes` et `carte` (décision et motif), `accepter` et `rejeter` avec `changer` (RG-20) ; `EcranCartesDuModule` (`ecrans/cartes_du_module.dart`) ; `EcranCarteChoisie` dans la vérification, qui réutilise sa vue de carte (sans crayon en lecture) ; « Cartes » sur la fiche d'un module généré (à côté de « Vérifier ») ou validé ; logo de fond derrière la liste ; une étiquette de carte se coupe par des points de suspension plutôt que de déborder.

---

## US-10 Relire le récapitulatif et valider le module
Épic B · Tranche 1 · Taille M
Exigences : EF-13, ENF-03, ENF-05 · Règles : RG-20 à RG-23, RG-40 · Écran : 4. Vérification, 3. Module · Dépend de : US-07

En tant qu'auteur, je veux relire le récapitulatif de mes décisions puis valider le module, afin de faire entrer ses cartes acceptées en révision.

**Critères d'acceptation**
1. Étant donné toutes les cartes du module vérifiées, quand la dernière décision est prise, alors le récapitulatif s'affiche (par exemple « 28 cartes : 24 acceptées, 4 rejetées »), avec ce que fera la validation, et le bouton « Valider » fixé en bas (un mot, selon la charte des boutons ; maquette de l'écran Vérification, A10).
2. Étant donné des cartes encore à vérifier, quand je cherche à valider, alors la validation n'est pas possible.
3. Étant donné le récapitulatif, quand j'appuie sur « Valider le module », alors une fenêtre prévient que les décisions deviendront définitives ; quand je confirme, le module passe à « validé », ses cartes acceptées deviennent des cartes actives, et les décisions deviennent définitives.
4. Étant donné un module validé, quand on calcule la fiabilité des cartes (C2), alors elle vaut cartes acceptées ÷ cartes vérifiées (RG-22).
5. Étant donné un module dont toutes les cartes sont rejetées, quand je le valide, alors il porte la mention « sans carte » (sur sa ligne, sans cadenas ni coupe, et sur sa fiche) et ne bloque pas le module suivant (RG-23) : le déblocage passe au premier module qui n'est pas « sans carte » (US-02 CA-2).
6. Étant donné un module déjà débloqué mais pas encore validé, quand je le valide, alors ses cartes actives peuvent entrer dans les séances suivantes (RG-40).
7. Étant donné la validation confirmée, quand elle se termine, alors je reviens à la fiche du module, un bandeau annonce « Module validé : N cartes actives », et sa bande passe au vert.
8. Étant donné un module dont toutes les cartes sont vérifiées mais qui n'est pas validé, quand j'appuie sur « Vérifier », alors le récapitulatif s'affiche directement.
9. Étant donné un module validé, quand j'ouvre sa fiche, alors un bloc « Fiabilité des cartes » montre les cartes acceptées sur les cartes vérifiées, avec le pourcentage (par exemple « 24 sur 28 · 86 % », RG-22). Le bloc disparaît dès la première carte révisée (US-17 CA-13).
10. Étant donné un module « validé », quand j'ouvre la liste des modules, alors sa ligne montre, sous le nom (en gras, 19 px, aligné sur les autres lignes sans poignée), le nombre de sections et le nombre de cartes actives (pas de compteur à zéro), puis ce qu'il reste à faire : une étiquette rose pâle « N à réviser aujourd'hui », ou en gris « À jour » ou « Sans carte » ; rien pour un module bloqué. À droite, le cadenas (bloqué) ou la coupe (maîtrisé, avec des confettis ; à consolider), rien pour un module débloqué ; en bas, la jauge de rétention en vert foncé (la teinte de la bande), avec ses seuils de 50 et 80 % (maquette de la ligne de module, version 18, cas 7 à 13). « À réviser aujourd'hui » compte les cartes du module dans la série du jour avant la séance, ce qu'il en reste pendant une séance en pause, et, une fois la séance faite, les seules cartes à revoir encore dues (essai du 10 décembre 2026).

Remarque : maquette de la ligne de module version 15 (27 novembre 2026), après l'essai d'US-10 : l'utilisateur a jugé que l'information principale est ce qu'il reste à faire, et retenu la variante « chiffre et mot sous le nom », avec le nombre de sections ; version 16, le même jour : le total de cartes revient sous le nom, entre les sections et l'étiquette (remarque de l'utilisateur ; un rond à droite a été écarté, il se lirait comme un compteur de notifications).

---

## US-27 Présenter la vérification comme la séance
Épic B · Tranche 2 · Taille S
Exigences : EF-06 · Écran : 4. Vérification · Dépend de : US-07, US-12

En tant qu'auteur, je veux retrouver sur l'écran de vérification la même présentation que pendant une séance, afin de lire les cartes de la même façon d'un écran à l'autre.

**Critères d'acceptation**
1. Étant donné la vérification ouverte, quand je regarde le haut de l'écran, alors, sous la barre des écrans d'un module (flèche, maison, nom du module et du cours, « Annuler la dernière décision » en icône, US-08, US-25 CA-7, US-33), le bandeau marine de la séance s'affiche, arrondi en bas : « Carte 6 sur 21 » en grand (« sur 21 » en petit), et à droite « 4 acceptées · 1 rejetée » (rien avant la première décision) ; une fois tout vérifié, « 21 cartes vérifiées ».
2. Étant donné ce bandeau, quand je regarde sa barre, alors elle a la forme de la barre de la séance (US-15 CA-1) : un bloc vert pour les cartes acceptées (le vert des cartes justes), un bloc rouge clair pour les rejetées (celui de l'étiquette « Rejetée », US-09), le reste translucide ; sans trait de moitié. Le lecteur d'écran annonce « Carte 6 sur 21, 4 acceptées, 1 rejetée » à chaque décision ou annulation.
3. Étant donné une carte affichée, quand je la regarde, alors les étiquettes, la question, les propositions, la réponse, « En savoir plus » et la section d'origine sont les composants partagés avec la séance, aux mêmes tailles (déjà le cas depuis US-12 : la story le vérifie par ses tests).
4. Étant donné la vérification ouverte par l'assistant de création (US-24), quand elle s'affiche, alors la croix de l'assistant remplace la flèche et la maison, et la jauge « Étape 4 sur 4 » reste en tête, au-dessus du bandeau (US-07 CA-11).

Remarque : demandée par l'utilisateur le 29 novembre 2026, à la maquette de la séance : un même élément graphique a la même forme partout. Maquette de l'en-tête validée le 1er décembre 2026, variante A (comme la séance ; la variante B, barre d'avancement seule et « Annuler » dans le bandeau, est écartée) ; prête.

## US-46 Ajouter une carte à la main dans un module
Épic B · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 9. Cartes du module (et un formulaire nouveau) · Dépend de : US-09, US-07, T-17

En tant qu'apprenant, je veux écrire moi-même une carte dans un module, afin de garder une notion que la génération a manquée sans relancer une génération.

**Critères d'acceptation**
1. Étant donné la liste des cartes d'un module généré ou validé (écran 9), alors un « + » flottant ouvre le formulaire d'une carte nouvelle ; pour un module en préparation, il n'apparaît pas.
2. Étant donné le formulaire, alors je choisis le type (« Question ouverte » ou « QCM »), puis j'écris la question et la réponse ; pour un QCM, quatre propositions dont je coche la bonne. Le palier est proposé à « moyen » et se change comme à la vérification ; l'éclaircissement est facultatif.
3. Étant donné un champ obligatoire vide, ou un QCM sans bonne réponse cochée ou avec deux propositions identiques, alors « Enregistrer » reste inactif et le champ en cause dit pourquoi.
4. Étant donné « Enregistrer », alors la carte entre dans le module comme une carte acceptée (vérifiée d'office, puisque je l'ai écrite), en carte nouvelle, d'origine « main », sans ressource ni génération (T-17) ; la notification verte le dit, et la liste la montre en tête, « Ajoutée à la main » sur sa ligne grise. Un module maîtrisé redevient débloqué (T-17 CA-5).
5. Étant donné une carte ajoutée à la main, alors elle n'a pas de section d'origine : la ligne de contexte montre le module seul, et la rubrique de la section d'origine n'apparaît pas.
6. Étant donné un formulaire commencé, quand je quitte l'écran, alors « Abandonner la carte ? » le confirme, comme la fiche du module.
7. Étant donné le lecteur d'écran, alors chaque champ est annoncé avec son nom et, s'il manque, ce qui manque.

Remarque : version 2, hors cahier des charges (idée V2-36, demande de l'utilisateur du 2 décembre 2026, retenue après le sprint 6). Écart assumé avec la v1 : une carte n'est jamais modifiée à la vérification (RG-02, RG-03) ; ici, c'est l'apprenant qui l'écrit. Une carte ajoutée à la main ne se modifie pas non plus après coup. Données : la base des apports de T-17 (`carte.origine`, ressource et génération facultatives) ; `carte.section_id` est déjà facultatif. Réécrite le 7 décembre 2026 après T-16 : le formulaire ne sert qu'aux cartes écrites ; un mot a sa propre saisie (US-50). Pas de maquette (décision de l'utilisateur, 5 décembre 2026) : formulaire plein écran sur le modèle de la fiche du module (champs, barre « Enregistrer » en bas, confirmation d'abandon), question ouverte et QCM, enregistrement sans aperçu ; jugé à l'essai. Lexique : carte ajoutée à la main.

## US-85 Chercher dans les cartes
Épic B · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran nouveau « Recherche », ouvert de l'onglet Cours · Dépend de : US-09

En tant qu'apprenant, je veux chercher un mot dans toutes mes cartes, afin de retrouver une notion sans parcourir les modules.

**Critères d'acceptation**
1. Étant donné l'onglet Cours, alors une loupe ouvre la recherche.
2. Étant donné un mot cherché, alors la recherche porte sur la question, la réponse et l'éclaircissement de toutes les cartes acceptées, sans tenir compte des majuscules ni des accents.
3. Étant donné des résultats, alors ils sont groupés par cours, puis par module, avec leur nombre ; chaque carte montre sa question, le mot trouvé en gras et souligné ; quand le mot n'est que dans la réponse ou l'éclaircissement, un extrait autour du mot s'affiche sous la question, précédé de « Dans la réponse » ou « Dans l'éclaircissement ».
4. Étant donné un résultat touché, alors la carte s'ouvre en lecture (US-09).
5. Étant donné aucun résultat, alors l'application le dit.
6. Étant donné le lecteur d'écran, alors il lit chaque résultat avec son module.

Remarque : version 2, hors cahier des charges (idée V2-21). La recherche se fait dans la base, sur le téléphone : aucun effet sur le coût de l'IA. Maquette `docs/maquettes/us-85-chercher-dans-les-cartes.html` : variante A (groupée par cours et par module) avec l'extrait de la variante B, choix de l'utilisateur du 16 décembre 2026 ; ni recherches récentes ni filtres par cours ; les cartes rejetées ou à vérifier n'en sont pas. La recherche part dès deux lettres tapées ; les cours et modules archivés en sont aussi. Lexique : « extrait », le passage de la réponse ou de l'éclaircissement autour du mot trouvé.
