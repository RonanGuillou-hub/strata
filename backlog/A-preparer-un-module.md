# Épic A. Préparer un module

Cahier des charges, section 3.1. Exigences EF-01 à EF-05, règles RG-04 à RG-14, RG-47 et RG-48. Écrans 1 (Accueil), 2 (Modules du cours) et 3 (Module).

---

## US-01 Créer un cours
Épic A · Tranche 1 · Taille S
Exigences : EF-01 · Écrans : 1. Accueil, 10. Fiche du cours · Dépend de : T-04

En tant qu'auteur, je veux créer un cours en lui donnant un nom, afin d'y ranger les modules que j'étudie.

**Critères d'acceptation**
1. Étant donné le premier lancement, quand l'accueil s'affiche, alors il invite à créer un premier cours.
2. Étant donné l'accueil, quand j'appuie sur « + » et que je saisis un nom, alors le cours est créé et apparaît sur l'accueil.
3. Étant donné la création d'un cours, quand je remplis aussi la description et l'origine, alors elles sont enregistrées. Quand je les laisse vides, le cours est créé quand même.
4. Étant donné un cours déjà nommé « Python », quand j'en crée un autre avec le même nom, alors l'application refuse et explique pourquoi.
5. Étant donné un nom vide, quand je valide, alors le cours n'est pas créé.

Remarque : depuis US-38 (sprint 5), le cours se crée sur sa fiche (écran 10), la même que pour le modifier ; l'écran « Nouveau cours » n'existe plus (cahier des charges 0.36, EF-01).

---

## US-02 Créer et ordonner les modules d'un cours
Épic A · Tranche 1 · Taille M
Exigences : EF-02 · Règles : RG-05, RG-14, RG-49, RG-50 · Écran : 2. Modules du cours · Dépend de : US-01

En tant qu'auteur, je veux créer les modules de mon cours dans l'ordre où je les étudie, afin que chacun se débloque après le précédent.

**Critères d'acceptation**
1. Étant donné un cours, quand je crée un module, alors il s'ajoute à la fin de la liste, à l'état « en préparation ». Son nom est obligatoire et unique dans le cours, sans tenir compte des majuscules ni des espaces ; un nom déjà pris est refusé, avec l'explication.
2. Étant donné un cours où aucune séance n'a encore eu lieu, quel que soit l'état de préparation de ses modules, alors le premier module de la liste est débloqué et les suivants sont bloqués, y compris après un changement d'ordre ou la remontée d'un module généré (US-05 CA-12) ; l'écran ne montre cet état que pour un module validé. Ensuite, le déblocage suit la progression (US-15). (Réécrit le 27 novembre 2026 : auparavant, seulement tant que le premier module était « en préparation ».)
3. Étant donné un module « en préparation », quand je le renomme depuis sa fiche ou que je le glisse à une autre place, alors la modification est enregistrée. Il ne peut pas passer avant un module « généré » ou « validé ». Pendant le glissement, la ligne du module, en marine transparente, suit le doigt, et une ligne marine montre où elle tombera ; cette ligne n'apparaît qu'aux places permises.
4. Étant donné un module « généré » ou « validé », quand j'ouvre la liste, alors il n'a pas de poignée de déplacement, et sa fiche ne permet pas de le renommer.
5. Étant donné un module, quand je cherche à le supprimer, alors aucune action ne le permet (RG-14).
6. Étant donné l'accueil, quand je touche un cours, alors la liste de ses modules s'ouvre ; quand je touche un module, alors sa fiche s'ouvre.
7. Étant donné la liste des modules, quand elle s'affiche, alors chaque ligne montre : à gauche, une bande de couleur selon l'état de préparation (gris en préparation, ambre généré, vert validé) ; puis la poignée de déplacement si le module est en préparation, sinon l'icône de sa progression (cadenas : bloqué ; rien pour débloqué, le lecteur d'écran l'annonce (essai d'US-10, 27 novembre 2026 : les flèches circulaires faisaient penser à « actualiser » ; l'étiquette « Débloqué » de la fiche prend un cadenas ouvert) ; trophée vert : maîtrisé ; trophée orange : à consolider) ; le nom et, s'il y en a, le nombre de cartes (« 18 cartes à vérifier » pour un module généré). Pas de flèche d'ouverture : toute la ligne s'ouvre au toucher (maquette de la ligne de module, version 13). Le bouton « + », sans texte, ajoute un module.

Maquette validée par l'utilisateur le 24 novembre 2026 (version 5), après quatre tours : pas de numéro d'ordre ni de texte sur le bouton « + », pas de mode « Réorganiser » ni de menu sur la ligne (renommer se fait dans la fiche), pas de geste de glissement latéral (archiver : V2-04 ; générer reste un bouton de l'écran « Module »). Le 25 novembre, après l'essai sur le téléphone, le glisser-déposer standard (trou peu visible, fond blanc sous la carte) a été remplacé par la carte marine transparente et la ligne de dépôt.

Remarque : depuis US-03 (backlog 2.4), la ligne d'un module en préparation suit la maquette de la ligne de module (US-03 CA-18), qui remplace pour cet état la description de CA-7 ; les autres états y viendront avec les stories qui les créent (génération, vérification, séance). Depuis US-03 (backlog 2.3), on renomme un module dans le champ de sa fiche, puis « Enregistrer » (US-03 CA-15 à CA-17). Depuis US-24 (backlog 2.2), le « + » de la liste des modules ouvre l'assistant de création, dont l'étape 1 demande le nom : il remplace la fenêtre « Nouveau module » ; les règles du nom (CA-1, RG-49) ne changent pas.

---

## US-03 Ajouter une ressource à un module
Épic A · Tranche 1 · Taille L
Exigences : EF-02, EF-03, EF-04, ENF-04, ENF-05 · Règles : RG-04 à RG-07, RG-49, RG-52 · Décisions : DT-05, DT-06 · Écran : 3. Module · Dépend de : US-02, T-06, T-07

En tant qu'auteur, je veux ajouter à un module un PDF ou un notebook choisi dans mon espace de stockage en ligne, afin que les cartes soient générées à partir de mes cours.

**Critères d'acceptation**
1. Étant donné un module « en préparation », quand j'appuie sur « Ajouter », dans l'encart des ressources, alors le sélecteur de fichiers d'Android s'ouvre directement, sans filtre ni choix du type, et OneDrive y figure (DT-05).
2. Étant donné un fichier choisi, quand l'application le reçoit, alors elle reconnaît son type à son extension, sans tenir compte des majuscules : `.pdf` pour un PDF, `.ipynb` pour un notebook, parmi les types non archivés (RG-04).
3. Étant donné un PDF contenant du texte, quand je le choisis, alors l'application montre qu'elle lit le fichier, puis la ressource apparaît dans la liste du module, avec le nom du fichier pour titre, et un bandeau annonce « Ressource ajoutée : N sections » ; les sections suivent les titres du document (DT-06).
4. Étant donné un notebook, quand je le choisis, alors la ressource est ajoutée de la même façon ; ses sections suivent les lignes de titre (`#`) de ses cellules Markdown, et les sorties des cellules sont ignorées.
5. Étant donné un document où aucun titre n'est repéré, quand je l'ajoute, alors il forme une seule section, qui porte le nom du fichier (RG-07).
6. Étant donné un fichier d'une autre extension, quand je le choisis, alors l'ajout est refusé et le message indique les formats acceptés.
7. Étant donné un PDF sans texte exploitable (scanné, ou imprimé sous forme d'image), quand je le choisis, alors l'ajout est refusé ; le message dit pourquoi et conseille le notebook, ou un PDF enregistré depuis la page web.
8. Étant donné un fichier déjà présent dans le module (même nom de fichier), quand je le choisis, alors l'ajout est refusé avec le message « Ce fichier est déjà dans ce module » (RG-52).
9. Étant donné que je ferme le sélecteur sans rien choisir, alors le module reste inchangé, sans message.
10. Étant donné un module, quand je l'ouvre, alors je vois la liste de ses ressources, avec leur titre et leur type, et un bloc « Informations » en lecture seule : état de préparation et état de progression en étiquettes d'état (fond pâle, coins presque carrés, pour ne pas ressembler à des boutons ; pastille de la couleur de la bande pour la préparation, icône de la liste pour la progression), dates qui existent (création, déblocage, validation, première maîtrise) et nombre de cartes (EF-04).
11. Étant donné un module « généré » ou « validé », quand je l'ouvre, alors « Ajouter » n'apparaît pas (RG-06).
12. Étant donné un PDF d'une dizaine de pages, quand je l'ajoute sur le Galaxy A55, alors sa lecture prend moins de 5 secondes (ENF-04) ; le temps mesuré est noté dans le classeur des sprints.
13. Étant donné un fichier refusé (CA-6 à CA-8), quand le refus s'affiche, alors il prend place dans la liste des ressources, sous la dernière, au format d'une ressource, en rouge clair, avec son explication ; une croix l'efface.
14. Étant donné la fiche du module, quand elle s'affiche, alors ses actions sont dans une barre fixée en bas de l'écran, sur une seule ligne, qui change selon ce qu'on fait : tant que rien n'est modifié, l'action du moment (« Générer » dès que le module a une ressource, US-05 ; « Vérifier » ensuite, US-07), et pas de barre s'il n'y en a aucune ; dès qu'un champ du module change, « Annuler » (à contour), qui remet les valeurs d'origine, et « Enregistrer » (plein). « Ajouter » est dans l'encart des ressources, à droite et plein, sous la liste comme dans l'encart vide.
15. Étant donné un module « en préparation », quand j'ouvre sa fiche, alors son nom est un champ directement modifiable, comme dans un formulaire ; pour un module en cours de génération, généré ou validé, il s'affiche en simple texte, sans cadre de saisie (RG-05).
16. Étant donné un nom modifié, quand j'appuie sur « Enregistrer » ou sur la touche du clavier, alors il est enregistré, avec les règles d'US-02 (obligatoire, unique dans le cours, RG-49 ; une erreur s'écrit sous le champ) ; un bandeau le confirme et la barre revient à l'action du moment. Les ressources, elles, sont enregistrées dès leur ajout : « Annuler » ne les retire pas.
17. Étant donné un nom modifié et non enregistré, quand je quitte la fiche (flèche ou retour d'Android), alors une fenêtre demande « Abandonner les modifications ? » : « Continuer » revient à la fiche, « Abandonner » la quitte sans enregistrer.
18. Étant donné un module « en préparation », quand j'ouvre la liste des modules, alors sa ligne montre : à gauche, une bande gris moyen (`#8C8C8C`) ; la poignée de déplacement ; le nom, et dessous le nombre de ressources (icône de document) et le nombre de sections (icône de sommaire) ; rien à droite, ni icône (retirée après l'essai d'US-07, le 27 novembre 2026 : elle n'apprenait rien) ni flèche d'ouverture. Sans ressource, le compteur des ressources est en rouge, avec une icône d'ajout de fichier. Le lecteur d'écran annonce « En préparation, N ressources, N sections » (maquette de la ligne de module, version 13).

Remarque : le fichier est lu et découpé au moment de l'ajout (T-06, T-07), le texte et les sections sont enregistrés dans les tables `ressource` et `section` ; règles de découpage dans `docs/spikes/T-07-pdf.md`. La liste des ressources (ancien US-04 CA-1) est montrée dès cette story, pour que l'auteur voie le résultat de l'ajout (grille d'ergonomie, point 3). La reconnaissance du texte d'un PDF scanné ou d'une image reste pour plus tard (V2-09). Après l'essai sur le téléphone (26 novembre 2026), on ne choisit plus le type avant d'ouvrir le sélecteur (CA-1, CA-2 : décision de l'utilisateur ; le volet aux boutons ronds par type reviendra en v2 pour les ressources qui ne sont pas des fichiers : lien, texte saisi, mot), et la fiche devient un formulaire classique (CA-14 à CA-17) : plus de crayon, réservé aux Paramètres ; « Ajouter » dans l'encart des ressources ; barre qui change selon ce qu'on fait (choix de l'utilisateur).

---

## US-04 Retirer une ressource d'un module
Épic A · Tranche 2 · Taille S
Exigences : EF-04 · Règles : RG-05, RG-06 · Écran : 3. Module · Dépend de : US-03

En tant qu'auteur, je veux retirer une ressource d'un module, afin de corriger une erreur avant la génération.

**Critères d'acceptation**
1. Étant donné un module « en préparation », quand j'appuie sur la poubelle d'une ressource, alors elle disparaît de la liste, avec ses sections, et n'est pas utilisée pour la génération.
2. Étant donné un module « généré » ou « validé », quand je l'ouvre, alors la poubelle n'apparaît pas.
3. Étant donné la poubelle touchée, quand la fenêtre « Retirer cette ressource ? » s'affiche, alors elle nomme la ressource et ses sections ; « Retirer » la retire, et un bandeau le confirme (« Ressource retirée : nom ») ; « Annuler » ne change rien.

Remarque : la liste des ressources est montrée dès US-03 (CA-10) ; l'ancien critère 1 d'US-04 y est passé (backlog 2.0). Le retrait se fait par une poubelle sans libellé au bout de la ligne, étiquetée « Retirer » pour les lecteurs d'écran (maquette de l'écran Module, 25 novembre 2026). CA-3 ajouté le 29 novembre 2026, à l'essai de la story : une confirmation avant de retirer.

---

## US-05 Générer les cartes d'un module
Épic A · Tranche 1 · Taille L
Exigences : EF-05, EF-26, ENF-04, ENF-05, ENF-07 · Règles : RG-01, RG-06 à RG-08, RG-11 à RG-13, RG-45, RG-47, RG-48, RG-53, RG-54 · Décisions : DT-07 · Écran : 3. Module, 2. Modules du cours · Dépend de : US-03, US-21, US-22, T-09

En tant qu'auteur, je veux lancer la génération des cartes d'un module, afin d'obtenir des cartes à vérifier sans les écrire moi-même.

**Critères d'acceptation**
1. Étant donné un module « en préparation » avec au moins une ressource et une clé d'accès enregistrée, quand je lance la génération, alors l'application montre l'étape en cours (préparation des sections, rédaction des cartes, contrôles) pendant toute la génération, avec le nombre de cartes déjà rédigées (« Rédaction des cartes… 12 », décision du 26 novembre 2026) et le bouton « Arrêter » (ENF-04).
2. Étant donné une génération réussie, quand elle se termine, alors le module passe à « généré », ses cartes sont prêtes à vérifier, le bouton « Vérifier les cartes » apparaît, et un bandeau annonce le nombre de cartes générées et celui des cartes écartées par les contrôles (par exemple « 28 cartes générées, 2 écartées »).
3. Étant donné les cartes générées, quand on les examine, alors chacune a un type (QCM ou question ouverte, RG-01), est rattachée à la section d'où elle vient, rédigée en français avec les termes techniques du cours dans leur langue, porte un palier proposé et un éclaircissement, et est liée à la génération qui l'a produite, avec le modèle utilisé (RG-07, RG-08, RG-11, RG-47, RG-48).
4. Étant donné le plafond réglé dans les paramètres (30 au départ, US-22), quand le service produit davantage de cartes, alors l'application ne garde que les premières, jusqu'au plafond (RG-12) : le plafond est imposé par le code, pas seulement demandé dans la consigne. Un plafond changé après coup ne touche pas les modules déjà générés, qui gardent leurs cartes (RG-45 ; critère venu d'US-22).
5. Étant donné un module sans ressource, quand je l'ouvre, alors la génération ne peut pas être lancée.
6. Étant donné une absence de connexion, un service indisponible, ou une clé absente ou refusée, quand je lance la génération, alors un message clair l'explique, et le module reste « en préparation ». Sans clé, le message renvoie vers les paramètres.
7. Étant donné une génération interrompue (application fermée), quand je rouvre le module, alors les cartes déjà produites sont effacées, et le module est « en préparation », prêt à relancer.
8. Étant donné une carte générée qui échoue à un contrôle automatique (QCM sans quatre propositions ou dont la réponse n'est pas l'une d'elles, section inconnue), quand la génération se termine, alors elle est écartée avant la vérification. Si toutes les cartes sont écartées, la génération échoue avec un message qui l'explique, et le module reste « en préparation ».
9. Étant donné un module prêt à générer, quand j'appuie sur « Générer » dans la fiche du module, alors une fenêtre prévient : « Après la génération, les ressources de ce module ne pourront plus changer » ; la fenêtre rappelle aussi le nombre de ressources et de sections, le plafond et la durée (« une à deux minutes », mesurée par T-09) ; « Générer » lance la génération, « Annuler » ne change rien, et le voile couvre tout l'écran (RG-06). Dans l'assistant de création, c'est l'étape 2 qui porte cet avertissement, sans fenêtre (US-24).
10. Étant donné une génération en cours, quand j'appuie sur « Arrêter », alors elle s'interrompt, les cartes déjà produites sont effacées et le module reste « en préparation », prêt à relancer (RG-53).
11. Étant donné une génération en cours, quand je quitte l'écran du module ou l'assistant de création, alors elle continue : la ligne du module affiche « Génération en cours », et l'écran du module montre l'étape en cours quand j'y reviens.

12. Étant donné une génération réussie, quand le module passe à « généré », alors il remonte juste après le dernier module généré ou validé du cours, devant les modules en préparation : les modules figés restent groupés en tête, dans l'ordre où ils ont été générés, et le déblocage suit (US-02 CA-2, RG-54). Les cours existants sont remis dans cet ordre une fois, par la mise à jour du schéma version 4. (Ajouté le 27 novembre 2026, après l'essai d'US-07.)
Remarque : enseignements de T-09 (`docs/spikes/T-09-consigne.md`). Les colonnes `palier`, `palier_corrige` et `eclaircissement` de la table `carte` arrivent par une mise à jour du schéma (T-04 CA-4), puis `docs/donnees.json` est réexporté du cahier des charges 0.24. La génération envoie la consigne en vigueur, la liste des motifs de rejet, les leçons des modules vérifiés (US-06), le plafond et les sections. Une réponse du service en plusieurs morceaux (réflexion, puis texte) ne garde que le texte ; un libellé « En savoir plus : » répété en tête de l'éclaircissement est retiré ; après une limite de débit (erreur 429), l'application réessaie. La génération appelle le service du fournisseur de la clé enregistrée, Claude ou Mistral (US-21), par le point d'accès unique (DT-07). Les tests automatiques passent par un faux service ; avant de déclarer la story terminée, une génération réelle est essayée sur le téléphone avec la clé de l'utilisateur (environ 0,10 $). Le choix entre une attente qui occupe l'écran et une génération suivie depuis la liste des modules se fait sur les deux variantes de la maquette.

---

## US-06 Tenir compte des rejets passés et écarter les doublons
Épic A · Tranche 2 · Taille M
Exigences : EF-05 · Règles : RG-09, RG-10 · Décisions : DT-13 · Dépend de : US-05, US-10

En tant qu'auteur, je veux que la génération apprenne de mes rejets et écarte les cartes en double, afin d'avoir moins de cartes à rejeter au fil des modules.

**Critères d'acceptation**
1. Étant donné des cartes décidées dans les autres modules du cours, quand je génère un nouveau module, alors le message envoyé contient, entre le plafond et les sections, les leçons de leur vérification : le nombre de cartes acceptées et rejetées, la règle de chaque motif utilisé, les cartes rejetées avec leur motif, des exemples de cartes acceptées et les paliers corrigés, au plus 30 rejets, 8 exemples et 20 paliers, les plus récents. Sans carte décidée dans le cours, le message n'a pas de leçons.
2. Étant donné une carte générée dont la question est très proche d'une carte déjà présente dans le cours, quelle que soit sa décision, ou d'une carte du même lot, quand la génération se termine, alors cette carte est écartée avant la vérification et avant le plafond (part de mots communs d'au moins 0,6, réglée par T-09, DT-13). Si toutes les cartes sont des doublons, la génération échoue avec un message.
3. Étant donné des cartes écartées comme doublons, quand la génération se termine, alors leur nombre est enregistré dans la génération, elles n'apparaissent pas dans les cartes à vérifier, et le bandeau de fin le dit : « 26 cartes générées, 2 écartées comme doublons », ou « 26 cartes générées, 3 écartées, dont 2 doublons » s'il y a aussi des cartes écartées par les contrôles.

Remarque : cette story vient du même besoin que US-05 (EF-05), coupé en deux. La génération de base apporte déjà de la valeur ; l'apprentissage des rejets et le tri des doublons l'améliorent ensuite. Lancement du sprint 5 (1er décembre 2026), avis validé par l'utilisateur : CA-1 limité en nombre (le message ne doit pas grossir sans fin au fil des modules) ; CA-2 compare aussi aux cartes rejetées (une carte presque identique serait de nouveau rejetée) et au même lot ; CA-3 réécrit : une carte écartée n'est pas enregistrée (il faudrait un état de carte de plus, pour une information consultée nulle part), seul leur nombre l'est (`generation.nb_doublons_ecartes`, déjà au schéma). Aucune maquette : seul le bandeau de fin change de texte. Prête. Codage (1er décembre 2026) : `DepotGenerations.lecons` et `questionsDuCours`, `texteLecons` et `ressemblance` (`regles/generation.dart`, petits mots de T-09), seuil et limites dans `configuration.dart`. Essai, état rare : dans un cours qui a déjà des cartes décidées, un nouveau module avec la même ressource qu'un module déjà généré ; la plupart des cartes doivent être écartées comme doublons (une génération, environ 0,65 $).
---

## US-24 Être guidé pour préparer un nouveau module
Épic A · Tranche 1 · Taille S
Exigences : EF-02, EF-30, ENF-05 · Règles : RG-49 · Écran : 3. Module (assistant de création) · Dépend de : US-02, US-03, US-05, US-07

En tant qu'auteur, je veux être guidé pas à pas quand je prépare un nouveau module, afin d'aller de mes ressources à des cartes vérifiées sans me perdre.

**Critères d'acceptation**
1. Étant donné la liste des modules d'un cours, quand j'appuie sur « + », alors l'assistant de création s'ouvre à l'étape 1 « Nom du module », avec en tête une jauge « Étape 1 sur 4 », le curseur dans le champ du nom ; il remplace la fenêtre « Nouveau module » d'US-02.
2. Étant donné l'étape 2 « Ajout des ressources », quand je regarde l'écran, alors elle reprend l'encart des ressources de la fiche du module (US-03) : bouton « Ajouter », qui ouvre directement le sélecteur, ressources ajoutées et refus ; « Suivant » s'allume dès la première ressource.
3. Étant donné l'étape 3 « Génération des cartes », quand elle s'affiche, alors elle prévient que les ressources seront figées et récapitule les ressources, les sections, le plafond et la durée ; « Générer » lance la génération, « Retour » revient à l'étape 2 (US-05).
4. Étant donné une génération réussie, quand elle se termine, alors l'assistant passe à l'étape 4 « Vérification des cartes », qui annonce le nombre de cartes à vérifier ; « Commencer » ouvre la vérification (US-07), qui garde la jauge.
5. Étant donné la vérification terminée et le module validé (US-10), quand la validation se termine, alors l'assistant se ferme sur la fiche du module.
6. Étant donné une étape de l'assistant, quand j'appuie sur « Plus tard » ou sur la croix, alors l'assistant se ferme : à l'étape 1 sans rien créer (CA-10), sur la liste des modules à l'étape 2, sur la fiche du module ensuite ; une génération en cours continue.
7. Étant donné un module déjà créé, quand je l'ouvre plus tard, alors c'est la fiche du module qui s'ouvre, jamais l'assistant.
8. Étant donné l'assistant, quand j'appuie sur le retour d'Android, alors il revient à l'étape précédente, ou ferme l'assistant à l'étape 1.
9. Étant donné l'étape 1, quand je saisis un nom libre et appuie sur « Suivant » ou sur la touche du clavier, alors le module est créé à la fin du cours, « en préparation » (US-02 CA-1), et l'assistant passe à l'étape 2 ; un nom vide est refusé, un nom déjà pris dans le cours aussi, avec l'explication sous le champ (RG-49).
10. Étant donné l'étape 1, quand je ferme l'assistant (croix, « retour » d'Android) avant « Suivant », alors aucun module n'est créé.

Remarque : idée de l'utilisateur à la maquette de l'écran Module (25 novembre 2026) : la fiche sert à rouvrir et modifier un module, l'assistant à la première préparation. Le 26 novembre 2026, à sa demande, le nom du module devient l'étape 1 de l'assistant (quatre étapes) ; pas de description de module, qu'aucune fonction n'utiliserait. L'assistant reprend les composants de la fiche (lignes de ressource, refus, avancement de la génération, barre d'action fixée en bas) : un seul jeu à coder et à tester. Précisions du codage (27 novembre 2026, plan accepté par l'utilisateur) : revenu à l'étape 1 après la création, le champ montre le nom et « Suivant » le renomme s'il a changé, sans créer de second module ; pendant la génération et à l'étape 4, il n'y a plus d'étape précédente utile (ressources figées) : le retour d'Android mène à la fiche, comme la croix (CA-8) ; « Arrêter » revient à l'étape 2. Taille sous-estimée : plutôt M (partage de l'encart des ressources avec la fiche).

---

## US-25 Modifier un cours
Épic A · Tranche 2 · Taille S
Exigences : EF-01 · Écrans : 1. Accueil (onglet Cours), 10. Fiche du cours, 3. Module · Dépend de : US-01, US-03, US-30

En tant qu'auteur, je veux modifier le nom, la description et l'origine d'un cours, afin de corriger une faute ou de suivre un changement de programme.

**Critères d'acceptation**
1. Étant donné l'onglet Cours, quand j'appuie sur le bouton « ⋮ » en haut à droite d'une ligne de cours (48 dp, « Plus d'actions pour » et le nom du cours pour le lecteur d'écran), alors le volet du cours s'ouvre en bas, de la même forme que le volet des paliers (US-07 CA-8) : le nom du cours en titre, une croix, puis une ligne par action avec son explication, « Modifier » et « Archiver ». « Archiver » est grisé, marqué « Bientôt » et annoncé « désactivé » jusqu'à sa story. La croix, le retour d'Android ou un toucher sur le voile ferment le volet. Toucher la ligne elle-même ouvre toujours la liste des modules (US-30) ; pour un cours maîtrisé, la coupe descend en bas de la colonne de droite, sous le « ⋮ ».
2. Étant donné le volet du cours, quand j'appuie sur « Modifier », alors le volet se ferme et la fiche du cours s'ouvre, sans clavier : des blocs repliables (US-63 CA-2), dont « Nom et description » (nom, description et origine en champs directement modifiables) et « Informations », en lecture (modules dont validés, cartes actives, date de création). En bas, le bouton à contour, comme « Cartes » sur la fiche d'un module, dit le nombre de modules (« 6 modules ») et ouvre leur liste ; le retour ramène à la fiche. Pour un cours sans module, c'est « Ajouter module », plein (US-38).
3. Étant donné la fiche du cours, quand un champ change, alors la barre du bas devient « Annuler » et « Enregistrer », comme sur la fiche d'un module (US-03 CA-14) ; « Modules » revient une fois enregistré ou annulé. Quand je quitte la fiche avec un changement non enregistré (flèche ou retour d'Android), une fenêtre demande « Abandonner les modifications ? » (US-03 CA-17).
4. Étant donné un nom vidé, ou déjà pris par un autre cours, quand j'enregistre, alors l'application refuse, et l'erreur s'écrit sous le champ (règles d'US-01 CA-4 et CA-5).
5. Étant donné un cours dont des modules sont générés ou validés, quand j'ouvre sa fiche, alors le nom, la description et l'origine restent modifiables : un cours ne se fige pas.
6. Étant donné un cours modifié, quand j'enregistre, alors la notification « Cours enregistré » s'affiche, et le nouveau nom partout : fiche, onglet Cours, barre de la liste des modules, carte du jour et fil des séances.
7. Étant donné un écran d'un module (sa fiche, ses cartes, sa vérification), quand il s'ouvre, d'où que l'on vienne, alors le nom du cours s'affiche en sous-titre de la barre, sous le nom du module, comme celui de la liste des modules ; le lecteur d'écran lit « nom du module, cours » et le nom du cours. Sur la fiche du module, le bloc « Informations » commence par une ligne « Cours » : le nom du cours, et à droite un crayon seul de 48 dp (« Modifier le cours »), comme celui du palier, qui ouvre la fiche du cours (CA-2) ; au retour, la barre et la ligne portent le nom enregistré.

Remarque : besoin relevé par l'utilisateur pendant l'essai du sprint 2 (27 novembre 2026) ; EF-01 étendue à la modification au cahier des charges 0.34 (revue du sprint 3). Critères réécrits d'après la maquette validée le 1er décembre 2026 (version 5, variante A : « ⋮ » en haut à droite de la ligne ; l'appui long est écarté) ; prête. Taille S gardée : la fiche reprend le formulaire de la fiche du module (US-03 CA-14 à CA-17) et le volet, celui des paliers. Le même volet sur les lignes de module (« Modifier », « Archiver ») viendra avec US-32. CA-7 ajouté après l'installation (remarque de l'utilisateur du 1er décembre 2026 : la fiche d'un module ne rappelait pas son cours, surtout ouverte depuis la carte du jour) ; maquette du rappel du cours validée le même jour, variante B.
---

## US-32 Archiver un module
Épic A · Tranche 2 · Taille M
Exigences : EF-34 · Règles : RG-14, RG-39 · Écrans : 2. Modules du cours, 3. Module · Dépend de : US-17

En tant qu'apprenant, je veux archiver un module dont je n'ai plus besoin, afin qu'il sorte de mes séances et de ma progression sans perdre ce que j'y ai fait.

**Critères d'acceptation**
1. Étant donné la liste des modules, quand elle s'affiche, alors chaque ligne a « ⋮ » en haut à droite, comme la ligne d'un cours (US-25), l'icône d'état descendant en bas de la colonne ; « ⋮ » ouvre le volet du module : « Modifier » (sa fiche) et « Archiver ». Pas de « ⋮ » pendant la génération des cartes du module.
2. Étant donné le volet d'un module, quand je choisis « Archiver », alors une fenêtre demande « Archiver « Preprocessing » ? », dit ce que cela change (le module sort de la liste, des séances et de la progression ; ses cartes et leur mémoire sont gardées, on peut le réactiver) et propose « Annuler » ou « Archiver ».
3. Étant donné un module archivé, alors il n'est plus dans la liste ni dans son résumé (« 5 modules · 98 cartes »), ses cartes n'entrent plus dans la série du jour, et il ne compte plus dans la rétention du cours ni dans les tuiles ; la notification dit « Module archivé », avec « Annuler », qui le réactive aussitôt.
4. Étant donné une séance en cours, quand un de ses modules est archivé, alors les cartes déjà dans la série restent dans la séance, puis ne sont plus reprogrammées.
5. Étant donné un module archivé qui n'était pas bloqué, quand il est archivé, alors le module suivant, s'il était bloqué, est débloqué (journal des changements d'état) ; un module bloqué archivé ne débloque rien.
6. Étant donné la liste des modules, quand elle s'affiche, alors elle commence par les filtres des cartes du module (écran 9) : « Tous » (infini), « Actifs », « Archivés », chacun avec son nombre, puis un trait sous lequel la liste défile ; « Actifs » à l'ouverture. « Archivés » montre les modules archivés, en retrait (60 %), avec « ⋮ », dont le volet propose « Réactiver » ; « Tous », les actifs puis les archivés. Sans module archivé, le filtre « Archivés » dit « Aucun module archivé ».
7. Étant donné un module archivé, quand je le réactive, alors il reprend sa place dans le cours avec ses cartes et leur mémoire, la notification dit « Module réactivé », et le module que son archivage avait débloqué le reste.
8. Étant donné un module archivé, quand je crée ou renomme un module du même nom dans le cours, alors l'application refuse : « Un module archivé porte déjà ce nom : réactivez-le. » (RG-49).

Remarque : idée V2-04 du cahier des charges (archiver un module ou un cours, règles déjà écrites), remontée au sprint 5 par l'utilisateur à l'essai du 1er décembre 2026. Remplace RG-14 (« un module ne se supprime pas ») pour l'archivage seulement : la suppression reste impossible ; RG-14 réécrite et EF-34 ajoutée au cahier des charges 0.35 (revue du sprint 4) ; V2-04 ne garde que l'archivage d'un cours. Le schéma a déjà les champs `archive` et `date_archivage` (cahier 0.14). Pas encore prête : maquette d'abord (bouton de la fiche, fenêtre de confirmation, accès aux modules archivés pour les réactiver). Critères réécrits le 2 décembre 2026, sans maquette (décision de l'utilisateur : modification graphique mineure) : « ⋮ » et volet de la ligne de cours (US-25), fenêtre de confirmation, notification avec « Annuler », lignes en retrait comme les modules bloqués (US-29 CA-5). À l'essai du 2 décembre 2026, la ligne repliée « 2 modules archivés » est remplacée par les filtres « Tous », « Actifs », « Archivés » de l'écran 9 (remarque de l'utilisateur, CA-6 ; US-36 CA-3 de même). Les rangs restent uniques dans un cours, archivés compris : un module archivé garde son rang, que les modules actifs contournent, d'où « reprend sa place » sans donnée nouvelle. Prête. Lancement du sprint 5 (1er décembre 2026), décisions de l'utilisateur : l'archivage reste celui de RG-14 (un module avec ses cartes s'archive), pas réservé aux modules sans carte ; base de la maquette pour la réactivation : « Annuler » dans la notification juste après l'archivage, puis une ligne repliée « N modules archivés » en bas de la liste, qui montre les modules archivés en retrait, dont le volet « ⋮ » propose « Réactiver ». À écrire dans les critères : le nom d'un module archivé reste pris dans le cours (RG-49, le refus invite à le réactiver) ; réactiver un module ne rebloque pas celui que son archivage avait débloqué (comme US-17 CA-12).

---

## US-36 Archiver un cours
Épic A · Tranche 2 · Taille S
Exigences : EF-34 · Règles : RG-14 · Écrans : 1. Accueil (onglet Cours), 10. Fiche du cours · Dépend de : US-32, US-25

En tant qu'apprenant, je veux archiver un cours terminé ou abandonné, afin qu'il sorte de mes séances et de l'onglet Cours sans perdre ce que j'y ai fait.

**Critères d'acceptation**
1. Étant donné le volet d'un cours (« ⋮ » de l'onglet Cours), quand je choisis « Archiver » (qui n'est plus grisé), alors une fenêtre demande « Archiver « Machine learning » ? », dit ce que cela change (le cours sort de l'onglet Cours, des séances et de la carte du jour ; ses modules, ses cartes et ses séances passées sont gardés, on peut le réactiver) et propose « Annuler » ou « Archiver ».
2. Étant donné un cours archivé, alors il n'est plus dans l'onglet Cours, ni dans la carte du jour, ni dans les tuiles ; ses cartes n'entrent plus dans aucune série ; ses séances passées restent dans le fil des séances, où on peut les revoir (US-31). La notification dit « Cours archivé », avec « Annuler ».
3. Étant donné l'onglet Cours, quand il s'affiche, alors il commence, sous le bandeau, par les filtres « Tous », « Actifs » (à l'ouverture) et « Archivés », comme la liste des modules (US-32 CA-6) ; « Archivés » montre les cours archivés, en retrait (60 %), avec « ⋮ », dont le volet propose « Réactiver ». Tous les cours archivés, l'onglet Cours reste, pour les réactiver. Réactivé, le cours revient avec ses modules dans l'état où il les avait laissés (un module archivé à part reste archivé), et la notification dit « Cours réactivé ».
4. Étant donné un cours archivé, quand je crée ou renomme un cours du même nom, alors l'application refuse : « Un cours archivé porte déjà ce nom : réactivez-le. ».

Remarque : idée V2-04 du cahier des charges, remontée au sprint 5 par l'utilisateur au lancement (1er décembre 2026) : un cours s'archive comme un module (RG-14). Hérite d'US-32 (fenêtre de confirmation, « Annuler » dans la notification, filtres des archivés, « Réactiver » dans le volet) et du volet du cours d'US-25, d'où la taille S. Exigence (EF-34) et RG-14 complétées au cahier des charges 0.36. Critères réécrits le 2 décembre 2026, sans maquette (décision de l'utilisateur), sur le modèle d'US-32. Prête.

---

## US-37 Ajouter une ressource Markdown
Épic A · Tranche 2 · Taille S
Exigences : EF-03 · Règles : RG-04, RG-07 · Décisions : DT-05, DT-06 · Écran : 3. Module · Dépend de : US-03

En tant qu'auteur, je veux ajouter à un module un fichier Markdown (.md), en plus d'un PDF ou d'un notebook, afin de générer des cartes à partir de mes notes ou d'un cours écrit en Markdown.

**Critères d'acceptation**
1. Étant donné un module « en préparation », quand je choisis un fichier « .md » (ou « .markdown »), sans tenir compte des majuscules, alors il est reconnu comme une ressource « Markdown » et ajouté comme un notebook : il apparaît dans la liste, avec son icône et « Markdown · N sections ».
2. Étant donné un fichier Markdown, quand il est lu, alors ses sections suivent ses lignes de titre (« # » à « ###### ») ; le texte avant le premier titre forme une section qui porte le nom du fichier ; un « # » dans un bloc de code (entre deux lignes « ``` ») n'est pas un titre.
3. Étant donné un fichier Markdown sans titre, quand je l'ajoute, alors il forme une seule section, qui porte le nom du fichier (RG-07) ; vide, il est refusé, avec l'explication.
4. Étant donné un fichier d'une autre extension, quand je le choisis, alors le refus cite les trois formats acceptés : « PDF, notebook (.ipynb) ou Markdown (.md) ».

Remarque : demandée par l'utilisateur le 2 décembre 2026, à la maquette d'US-34, pour la version 1 ; ajoutée au sprint 5. Hérite du découpage des cellules Markdown du notebook (US-03 CA-4), d'où la taille S. Un nouveau type de ressource (table `type_ressource`), donc une version du schéma de plus. Sans maquette : seuls l'icône et le libellé du type sont nouveaux. EF-03 et RG-04 complétées au cahier des charges 0.36. Prête.

---

## US-38 Créer un cours sur sa fiche
Épic A · Tranche 2 · Taille M
Exigences : EF-01 · Écrans : 1. Accueil (onglet Cours), 10. Fiche du cours, 3. Module (assistant) · Dépend de : US-01, US-24, US-25

En tant qu'auteur, je veux créer un cours sur la même fiche que celle qui le modifie, puis enchaîner sur son premier module, afin de préparer un cours d'un seul élan, sans changer de formulaire.

**Critères d'acceptation**
1. Étant donné l'onglet Cours (« + ») ou l'accueil sans cours (« Créer »), quand je demande un nouveau cours, alors la fiche du cours s'ouvre vide, titrée « Nouveau cours », le curseur dans « Nom du cours » et le clavier ouvert ; elle demande le nom, la description, le type et la langue, le reste étant dans « Autres réglages », replié, et l'origine se remplit ensuite (US-63 CA-6) ; en bas, « Annuler » et « Enregistrer », « Enregistrer » grisé tant que le nom est vide ; la touche du clavier passe au champ suivant, puis enregistre sur la description (ENF-05).
2. Étant donné un nom vide ou déjà pris, quand j'enregistre, alors l'application refuse et l'erreur s'écrit sous le champ, comme dans « Modifier » (US-01 CA-4 et CA-5, US-25 CA-4, US-36 pour un cours archivé).
3. Étant donné un nouveau cours enregistré, quand la notification « Cours créé » s'affiche, alors la fiche reste ouverte, titrée du nom du cours, avec le bloc « Informations » (créé le, aucun module, aucune carte) : c'est désormais la fiche de modification (US-25).
4. Étant donné un cours sans module, quand sa fiche s'affiche (après la création, ou par « Modifier »), alors un encart bleu pâle « Premier module », sous « Informations », dit « Ce cours n'a pas encore de module. Ajoutez-en un pour y mettre vos ressources et générer les cartes. », avec une flèche vers le bas, sans bouton à lui ; le bouton du bas devient « Ajouter module », plein, et ouvre l'assistant d'ajout de module (US-24).
5. Étant donné l'assistant ouvert depuis la fiche, quand il se ferme, alors je reviens sur la fiche du cours, à jour (« Modules : 1, aucun validé ») ; s'il s'est fermé sur la fiche du module (génération lancée, module validé, US-24 CA-5 et CA-6), elle s'ouvre d'abord, comme depuis la liste des modules, et son retour ramène à la fiche du cours.
6. Étant donné un cours qui a des modules, quand sa fiche s'affiche, alors l'encart n'y est pas et le bouton du bas, à contour, dit le nombre de modules (« 1 module », « 6 modules ») et ouvre la liste des modules ; il remplace « Modules » d'US-25 CA-2.
7. Étant donné un nouveau cours pas encore enregistré, quand je quitte (« Annuler », flèche, maison ou retour d'Android), alors la fiche se ferme sans question si rien n'est saisi, et demande « Abandonner les modifications ? » sinon (US-25 CA-3).
8. Étant donné l'application, quand on crée un cours, alors l'ancien écran « Nouveau cours » (bouton « Créer » sous les champs) n'existe plus.

Remarque : demandée par l'utilisateur le 3 décembre 2026 : « Nouveau cours » et « Modifier » étaient deux formulaires différents, contraire à la règle « même élément, même forme » ; ajoutée au sprint 5 sur sa décision (17 points). Hérite de la fiche du cours (US-25) et de l'assistant (US-24). Maquette validée le 3 décembre 2026 (version 2, « A guidée », https://claude.ai/artifact/Mwz4zoGRCxkCAzaEJF5rzp) : la fiche et le bouton unique en bas de la variante A, l'explication de la variante B (un encart « Premier module » avec un bouton « Ajouter ») ; remarques de l'utilisateur : encart sous « Informations », bouton « Ajouter module » en deux mots (« Ajouter » seul ne disait pas quoi), puis le nombre de modules sur le bouton (« 1 module »). Critères réécrits d'après la maquette ; prête. Reporté à la revue du sprint 5 : US-01 (remarque) et US-25 CA-2 (le bouton dit le nombre de modules).


## US-40 Être guidé au premier lancement
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil, assistant d'ajout de module · Dépend de : US-01, US-21, US-24, US-38

En tant que nouvel utilisateur, je veux voir le chemin jusqu'à ma première séance, et saisir ma clé d'accès au moment où elle sert, afin de commencer seul, sans explication de vive voix.

**Critères d'acceptation**
1. Étant donné l'accueil sans cours, quand il s'affiche, alors il montre, sous la toque, le nom et la devise (T-10 CA-6), le chemin en quatre lignes numérotées, d'une ligne chacune : « Créez un cours et un module. », « Ajoutez-y vos ressources. », « Strata en tire des cartes. », « Vérifiez-les, puis révisez. » ; sur un écran trop court, le bloc remonte pour que « Créer » reste visible ; puis « Créer » (bouton plein), qui ouvre la fiche d'un nouveau cours (US-38). Elles remplacent la phrase d'invitation d'US-01 CA-1.
2. Étant donné l'étape 3 de l'assistant (génération) sans clé d'accès enregistrée, quand elle s'affiche, alors un cadre « Clé d'accès » dit qu'il en faut une pour générer les cartes, avec « Saisir » (icône de clé, contour) qui ouvre Paramètres ; « Générer » reste grisé.
3. Étant donné la clé enregistrée dans Paramètres, quand je reviens à l'assistant, alors le cadre disparaît et « Générer » devient actif : l'assistant reste à l'étape 3.
4. Étant donné le lecteur d'écran, alors chaque ligne du chemin se lit avec son numéro (« 1 sur 4, Créez un cours et un module. »).

Remarque : version 2, hors cahier des charges ; préparation de la diffusion à des testeurs (4 décembre 2026). Réduite le 4 décembre 2026, à la demande de l'utilisateur, de L à M : la maquette d'un guide en six étapes, qui suivait l'état de l'application à la place de la carte du jour, est abandonnée, car la fiche du cours (US-38), l'assistant (US-24) et la carte du jour en attente (US-11) guident déjà jusqu'à la première séance ; seule la clé d'accès manquait sur ce chemin (une génération sans clé échouait). « Saisir » ouvre Paramètres plutôt que d'en recopier le cadre : vérification, refus et aide de la clé restent à un seul endroit. Petite adaptation : pas de maquette, jugée à l'essai.

## US-49 Régler un cours de langue
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 10. Fiche du cours · Dépend de : US-25, US-38, T-17

En tant qu'apprenant d'une langue, je veux dire dès la création qu'un cours est un cours de langue, puis quelle langue j'apprends, depuis quelle langue et à quel niveau, afin que Strata me propose d'y ajouter des mots et écrive des cartes à ma mesure.

**Critères d'acceptation**
1. Étant donné la fiche du cours, « Nouveau cours » compris, alors la ligne « Type » est dans la section « Type de cours », sous les champs à taper (essai d'US-61 : entre le nom et la description, une ligne verrouillée se lisait mal), « Ressources » par défaut, avec sa valeur en gras et ▾ ; un appui ouvre le volet : « Ressources » (« Vos documents deviennent des cartes. ») et « Langue » (« Vos mots deviennent des cartes. »).
2. Étant donné un cours qui a déjà un module, alors le type ne change plus : il n'est que dans « Informations » (US-63 CA-2) (les modules d'un cours de langue reçoivent des mots, ceux d'un cours « Ressources » des fichiers).
3. Étant donné le type « Langue », alors un bloc « Langue » montre « Langue apprise » (anglais par défaut ; anglais, espagnol, allemand, italien), « Votre langue » (français par défaut ; mêmes choix sauf la langue apprise) et « Niveau » (B1 par défaut, de A1 à C2), chacune avec son volet ; un cours « Ressources » n'a pas cette section.
4. Étant donné le volet « Niveau », alors chaque niveau est dit en quelques mots sous son code (« B1 », « Se débrouiller dans la vie courante ») ; dans tous ces volets, la valeur actuelle est sur fond bleu pâle avec une coche à droite, sans bouton d'option.
5. Étant donné un cours, de tout type, alors un bloc « Création des cartes » montre la ligne « Intelligence artificielle » : « Comme dans Paramètres » par défaut, ou une gamme (meilleure qualité, équilibré, économique), nommée par le modèle du service de la clé (US-39) ; la génération des modules du cours s'en sert. Pour un cours de langue, le volet conseille l'équilibré (« Suffit pour des mots »).
6. Étant donné un choix dans un de ces volets, alors il est enregistré aussitôt (règle des champs) : le volet se ferme, la ligne montre la nouvelle valeur, et la notification verte le dit (« Niveau : B2, pour les prochaines cartes. ») avec « Annuler » ; les cartes déjà écrites restent telles quelles. Sur « Nouveau cours », les choix sont gardés et enregistrés avec le cours.
7. Étant donné un cours de langue, alors l'assistant d'ajout de module (US-24) ouvre, à l'étape 2, l'écran « Mots » (US-50) à la place des fichiers, et ses modules prennent 100 cartes par défaut (US-61).
8. Étant donné le lecteur d'écran, alors chaque ligne se lit avec sa valeur (« Langue apprise, Anglais »), et la valeur actuelle d'un volet est annoncée « sélectionnée ».

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026, `docs/module-vivant.md` section 7). Type de cours ajouté le 9 décembre 2026, à l'essai d'US-49 (décision de l'utilisateur, qui revoit celle de T-16) : sans type, la fiche d'un cours ordinaire montrait une section « Langue » qui ne le concernait pas, et rien ne demandait à la création si c'était un cours de langue. Pas de colonne de plus : un cours est de type « Langue » s'il a une langue apprise. Le modèle est gardé comme une gamme et non comme un modèle précis : il reste juste si l'on passe de Claude à Mistral. L'application reste en français ; « Votre langue » est celle des traductions, définitions et éclaircissements. Modèle par cours (7 décembre 2026, estimation du coût : Opus ≈ 9 $, Sonnet ≈ 4,5 $, Haiku ≈ 0,25 $ par mois pour 10 mots par jour) : le choix d'US-39 reste celui par défaut. Maquette d'US-50 validée le 9 décembre 2026 (version 4, https://claude.ai/artifact/439xaNJi9NJxvoCCMNTds3) : écrans E2, E3, R1 et R2 ; règle des champs (README, grille d'ergonomie, point 7). CA-7 se code avec US-50, qui crée l'écran « Mots ». Données : `cours.langue_apprise`, `cours.langue_apprenant`, `cours.niveau`, `cours.modele`, schéma 14 ; `cours.langue` reste la langue du contenu repérée à la génération. Lexique : type de cours, langue apprise, votre langue, niveau (CECRL).

## US-50 Ajouter des mots à un module
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 3. Module, 10. Fiche du cours (volet) et un écran nouveau « Mots » · Dépend de : US-49, T-17

En tant qu'apprenant d'une langue, je veux saisir mes mots du jour dans un module, afin qu'ils deviennent des cartes sans préparer de fichier.

**Critères d'acceptation**
1. Étant donné un module d'un cours de langue, alors son volet (« ⋮ » de sa ligne) commence par « Ajouter des mots », qui ouvre l'écran « Mots » de ce module (essai d'US-51). Le volet du cours n'a pas ce choix : on choisit soi-même le module qui reçoit les mots (retours du 18/12 ; il ouvrait le premier module du cours qui avait encore la place d'un mot, et en créait un au besoin).
2. Étant donné un module d'un cours de langue, en préparation ou validé, alors sa fiche montre l'encart « Mots » à la place de « Ressources » : les trois derniers mots, ceux en attente d'abord, chacun avec son nombre de cartes en gris (« 3 cartes prévues », selon les types cochés, pour un mot en attente ; US-63 CA-5), et une pastille ambre à droite du titre dit les mots en attente, puis « et N autres » avec le bouton à contour « Tous », qui ouvre l'écran « Mots » sans les champs (tous les mots, groupés par jour d'ajout ; essai d'US-51) ; « Ajouter », qui ouvre l'écran « Mots », est dans la barre du bas, toujours visible, entre « Cartes » et l'action du moment (« Générer » ou « Vérifier »), sauf si les cartes du module attendent leur première vérification (demande du 10 décembre 2026) ; le bloc « Informations » dit le nombre de mots sous « Cartes » (« 12, dont 3 en attente ») ; l'étape 2 de l'assistant ouvre aussi l'écran « Mots » (US-49 CA-7). Un module d'un cours « Ressources » n'a ni encart ni ligne « Mots ».
3. Étant donné l'écran « Mots », alors le curseur est dans « Mot ou expression en anglais » (la langue apprise), clavier ouvert, et « Sens voulu (facultatif) » est dessous ; la touche du clavier passe au sens voulu, puis ajoute ; « Ajouter » fait de même. Le mot ajouté est enregistré, monte en tête d'« Aujourd'hui » en vert pâle avec « Ajouté » pendant 3 secondes, et les champs se vident, curseur au mot.
4. Étant donné les mots du module, alors ils sont groupés par jour d'ajout, du plus récent au plus ancien, avec leur nombre dans l'en-tête du jour (« 10 mots en attente », puis « 10 mots · 27 cartes ») ; sans mot aujourd'hui, une ligne le dit. Un mot en attente a une poubelle, qui le retire après confirmation, comme une ressource (US-04) ; un mot qui a ses cartes montre leur nombre ; la puce est la même que sur la fiche du module.
5. Étant donné un mot déjà présent dans le cours avec le même sens voulu, alors il est refusé (un module archivé ne compte pas : son mot peut revenir, retours du 18/12) ; avec un autre sens voulu, c'est une entrée à part (*to gather : rassembler* et *to gather : comprendre*, essai d'US-51) ; refusé, et le champ dit où il est (« Déjà dans le cours, module Semaine 1. »), comme RG-52 pour un fichier.
6. Étant donné un module dont le plafond ne laisse plus la place des cartes d'un mot (selon les types choisis, US-57), alors une alerte remplace « Ajouter » : « Continuer dans Semaine 3 » si le module suivant du cours a de la place, sinon « Créer Semaine 3 » (le nom du module avec le numéro suivant, ou « 2 » ajouté à un nom sans numéro) ; l'appui y met le mot tapé, et la saisie continue dans ce module.
7. Étant donné le clavier fermé et au moins un mot en attente, alors « Générer », seul bouton plein, est dans la barre du bas et ouvre la confirmation d'US-51 ; sans mot en attente, pas de bouton.
8. Étant donné le retour d'Android, alors il ferme le clavier, puis l'écran ; un mot tapé et pas encore ajouté fait demander « Abandonner ce mot ? ».
9. Étant donné le lecteur d'écran, alors chaque champ est annoncé avec son nom et, s'il est refusé, pourquoi ; un ajout est annoncé (« bank, ajouté, 3 mots en attente »).
10. Étant donné la liste des modules d'un cours de langue, alors la ligne d'un module compte ses mots à la place de ses ressources et de ses sections (ses sujets de grammaire s'il n'a pas de mot) ; le lecteur d'écran dit les deux.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026). Maquette validée le 9 décembre 2026 (version 4, https://claude.ai/artifact/439xaNJi9NJxvoCCMNTds3, écrans E1, E4, M1 à M7, F1, F2) ; décisions de l'utilisateur : écran « Mots » dédié, pas de bouton sur la carte du jour, « Générer » sur cet écran, sens voulu dans un second champ toujours visible, mots groupés par jour d'ajout. Le sens voulu dit lequel des sens du mot on apprend (« la rive, pas la banque ») ; la traduction, c'est le service d'IA qui l'écrit. Un mot est une ressource de type « mot » : titre = le mot, contenu = le mot et son sens voulu ; il entre dans un module validé grâce à T-17 CA-3. La saisie marche sans connexion. Correction automatique du clavier coupée sur le mot. Taille L et non M (9 décembre 2026) : écran nouveau, encart de la fiche, volet du cours, module courant et création du module suivant. Pas de génération ici (US-51) : CA-7 se code avec US-51, et d'ici là le « Générer » par sections de la fiche est retiré pour un cours de langue. Place d'un mot : 3 cartes (reconnaissance, sens, définition, `cartesParMot`), remplacées par les types cochés avec US-57 ; le plafond est celui de Paramètres, le même pour tous les modules (30 cartes : 10 mots), jusqu'à US-61 (cartes par module du cours, 100 pour un cours de langue). Essai du 9 décembre 2026 (remarques de l'utilisateur) : « Ajouter » plein au lieu de « Mots » dans l'encart, nombre de mots sous « Cartes », champs de l'écran « Mots » de la même forme que ceux des fiches (et ceux de la carte écrite à la main, US-46, unifiés du même coup). Pour essayer CA-6 : un module au plafond de 5. Lexique : sens voulu, module courant.

## US-51 Générer les cartes des mots en attente
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 3. Module · Dépend de : US-50, US-05, US-07

En tant qu'apprenant d'une langue, je veux que Strata écrive les cartes de mes mots en attente, à mon niveau, afin de les réviser sans les écrire moi-même.

**Critères d'acceptation**
1. Étant donné des mots en attente, alors « Générer » (écran « Mots », fiche du module, assistant) les envoie au service d'IA par lots de 20, les plus anciens d'abord, avec la consigne « mot », la langue apprise, votre langue, le niveau et au plus 30 mots déjà appris du cours (réemployés dans les phrases exemples) ; la confirmation dit le nombre de mots, de cartes attendues et la durée ; la fiche du module remonte en haut pour suivre la génération.
2. Étant donné un mot, alors il donne, parmi les types choisis pour le cours (US-57) : une reconnaissance (le mot, son sens en réponse floutée), un sens (le mot dans votre langue, QCM de quatre mots plausibles du même domaine) et une définition (le mot dans votre langue, puis définition floutée) ; un verbe irrégulier donne en plus ses formes (*go* : *went, gone*), en réponse floutée. Chaque réponse se termine par une phrase exemple, une petite scène vivante, et sa traduction entre guillemets ; celle du QCM ouvre « En savoir plus », la réponse devant rester la proposition juste. « En savoir plus » élargit : autres sens, nuance ou confusion, mots qui vont avec, moyen de s'en souvenir. La carte d'un mot n'a pas de section d'origine, et la ligne au-dessus de la question ne montre que le module : le mot y donnait la réponse (retours du 10 décembre 2026).
3. Étant donné un faux ami (*actually*), alors l'éclaircissement le signale.
4. Étant donné la génération terminée, alors les cartes arrivent « à vérifier », même dans un module validé ; la ligne du module montre la pastille « N à vérifier » (US-07 CA-13), et aucune n'entre dans la série du jour avant d'être acceptée ; un module validé le reste, sans repasser par « Valider » : la vérification s'y termine par « Terminer ».
5. Étant donné une génération qui échoue, alors les mots restent en attente et le message rouge le dit, avec « Réessayer ».
6. Étant donné un essai réel avec le service d'IA, alors vingt mots anglais, dont trois verbes irréguliers et un faux ami, donnent des cartes justes à deux niveaux (A2 et B2), relues avec l'utilisateur ; l'essai se fait avec Sonnet 5.5 ; le coût d'un mot est relevé (T-17 CA-7) et comparé à l'estimation ; un lot de trois mots avec Opus 5.5 vérifie seulement que sa réponse se lit et relève son coût.
7. Étant donné la liste des cartes du module (écran 9), alors les cartes d'un même mot se suivent, la reconnaissance d'abord.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026 : génération à la demande, cartes vérifiées, types et échelle du mot de la section 7 de `docs/module-vivant.md`). Coût : une demande par lot de mots, avec le modèle choisi (US-39). Consigne « mot » versionnée dans la table `consigne`. Toutes les cartes d'un mot sont générées et vérifiées en une fois : même coût, moins de demandes ; l'ordre dans lequel elles se révisent (échelle du mot) est l'affaire d'US-59, découpée de cette story le 9 décembre 2026 (préparation du sprint 8). La phrase à trous, la dictée et la phrase à reconstruire s'ajoutent à cette génération avec US-53 et US-54. Pas de maquette : les écrans de génération et de vérification existent. Réalisation (9 décembre 2026, décision de l'utilisateur) : reconnaissance, sens, définition et formes sont des types de carte (table `type_carte`, avec leur forme de réponse, ouverte ou QCM, et leur échelon) ; la carte d'un mot a pour ressource le mot, sans section ; schéma 16 à 19 (consignes « mot » 1.0 à 1.3). Essai réel (9 décembre 2026, Sonnet 5.5, niveau B1, 8 mots dont *actually* et *to wear*) : cartes justes, toutes acceptées ; à la demande de l'utilisateur, la phrase exemple et sa traduction passent dans la réponse (consigne 1.1 puis 1.3) et « En savoir plus » s'élargit, en restant créatif (phrases vivantes, mots appris réemployés, 1.2) ; coût mesuré : environ 2 000 jetons écrits par mot avec la 1.3 (1 200 avec la 1.0, 1 500 estimés), soit de l'ordre de 6 $ par mois pour 10 mots par jour avec Sonnet. Reste du CA-6 non fait : le niveau A2 et le lot avec Opus 5.5, à faire à l'usage. Lexique : reconnaissance.

## US-55 Partager un mot vers Strata
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : une feuille nouvelle · Dépend de : US-50

En tant qu'apprenant d'une langue, je veux envoyer à Strata un mot lu dans une autre application, avec sa phrase, afin de l'apprendre dans le contexte où je l'ai rencontré.

**Critères d'acceptation**
1. Étant donné un texte sélectionné dans une autre application (navigateur, liseuse, messagerie), alors « Partager » propose Strata.
2. Étant donné un texte partagé, alors Strata ouvre une feuille « Ajouter un mot » : le mot à apprendre (le texte s'il est court ; sinon je le touche dans la phrase), la phrase d'où il vient, le cours de langue et le module (les derniers utilisés, à changer).
3. Étant donné « Ajouter », alors le mot entre en attente dans le module, comme une saisie (US-50), avec sa phrase ; la génération reprend cette phrase comme exemple d'une des cartes, d'où l'application tire les exercices (US-53).
4. Étant donné aucun cours de langue, alors la feuille le dit et propose d'en régler un (US-49).
5. Étant donné le lecteur d'écran, alors chaque champ est annoncé avec son nom.
6. Étant donné un texte partagé, alors je choisis « Mot » ou « Grammaire », comme à la saisie (US-56) ; « Mot » par défaut, « Grammaire » si le texte oppose deux formes (« seem vs look »), reconnu par l'application, sans appel à l'IA.

Remarque : version 2, hors cahier des charges (idée « Partager vers Strata », T-16, 7 décembre 2026). Android : filtre d'intention `ACTION_SEND` de type texte. La phrase est gardée dans le contenu de la ressource « mot » (deuxième ligne). Maquette validée le 10 décembre 2026 (variante A), terminée le même jour : « Strata » aussi dans le menu de sélection d'Android (`PROCESS_TEXT`) ; après « Ajouter », retour à l'application d'origine ; un module plein ou à vérifier n'est pas proposé. Consigne « mot » 1.4 (schéma 28). Coût de l'IA : quelques dizaines de jetons par génération, aucun appel de plus.

## US-56 Travailler un sujet de grammaire
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 3. Module, 6. Séance · Dépend de : US-51, US-53

En tant qu'apprenant d'une langue, je veux donner un sujet (« present perfect ou past simple »), afin d'apprendre à employer les temps par des exercices.

**Critères d'acceptation**
1. Étant donné un module d'un cours de langue, alors je peux y ajouter un sujet de grammaire, écrit en une ligne, à côté des mots.
2. Étant donné « Générer », alors un sujet donne dix cartes, en un seul appel : dix phrases à compléter, au niveau du cours.
3. Étant donné une phrase à compléter, alors elle montre le verbe à l'infinitif entre parenthèses (« She ___ (live) here since 2019. ») et un seul trou ; je tape la réponse, jugée comme en US-53 (CA-3 à CA-5), avec les autres réponses admises données par la génération.
4. Étant donné la réponse jugée, alors l'explication du choix s'affiche, en une ou deux lignes (« *since* + date : present perfect »).
5. Étant donné un sujet qui oppose deux temps, alors les phrases mélangent les deux, et chacune n'admet qu'un des deux.
6. Étant donné les cartes d'un sujet, alors elles n'ont pas d'échelle : toutes sont disponibles dès leur acceptation ; en cartes nouvelles, au plus trois par jour et par cours, en plus des nouveaux mots (US-58), dans la limite de la série.
7. Étant donné un sujet trop vague (« la grammaire ») ou hors de la langue apprise, alors la génération le dit et propose de le préciser, sans carte.
8. Étant donné un essai réel avec le service utilisé, alors trois sujets de temps donnent des réponses justes, relues avec l'utilisateur ; le coût d'un sujet est relevé.
9. Étant donné un sujet qui oppose des mots (« seem vs look »), alors chaque phrase donne tous ces mots entre parenthèses, sans souffler la réponse (« It ___ (seem / look) to me that he is lying. »), et n'en admet qu'un.
10. Étant donné une génération en cours (mots, sujets ou ressources), alors la fiche montre le temps écoulé ; pour un sujet, elle dit lequel (« « seem vs look » : l’IA réfléchit… », puis « 4 cartes sur 10 »). À la fin, le bandeau dit le temps pris (« 12 cartes générées en 3 min 10 s »).

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026). Réécrite le 10 décembre 2026 à la préparation du sprint 9, besoin de l'utilisateur : travailler les temps. Pas d'échelle (quatre exercices débloqués un par un auraient pris des semaines), dix phrases plutôt que quatre pour retenir la règle et non les phrases. Un sujet est une ressource de type « sujet », sans texte source : le service d'IA écrit tout, la vérification compte d'autant plus. Consigne « sujet » versionnée, mise à jour du schéma. Coût de l'IA : un appel court par sujet, à la demande, jamais refait. Réalisation (10 décembre 2026) : un choix « Mot / Grammaire » en haut de l'écran d'ajout ; schémas 26 et 27, consignes « sujet » 1.0 puis 1.1. Essai réel avec Sonnet 5.5, niveau B1 : trois sujets justes, un sujet vague refusé ; effort de réflexion bas, aussi juste et trois fois moins cher (environ 1 100 jetons écrits au lieu de 3 000, la règle comprise). À l'essai de l'utilisateur, la carte « règle » est retirée : réciter une règle n'apprend pas à l'employer, et les explications suffisent ; le sujet s'affiche sur ses cartes ; essai bon le 10 décembre. CA-9 (11 décembre 2026) : consigne « sujet » 1.2, schéma 29 ; aucun appel de plus, une centaine de jetons d'entrée par sujet. Effort réduit transmis aussi à Mistral Large, qui réfléchissait au maximum (lent et cher). Lexique : sujet de grammaire, phrase à compléter.

## US-57 Choisir les types de cartes d'un cours de langue
Épic A · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 10. Fiche du cours · Dépend de : US-49

En tant qu'apprenant d'une langue, je veux choisir les cartes que Strata écrit pour chaque mot, afin de régler ma charge et de travailler ce qui me manque.

**Critères d'acceptation**
1. Étant donné un cours de langue, alors la fiche montre, dans le bloc « Création des cartes », la ligne « Types de cartes » (« 5 sur 7 ») et ▾ ; un appui ouvre un volet à cases, chaque case enregistrée aussitôt et la notification donnée à la fermeture du volet (règle des champs) : reconnaissance (« Comprendre »), sens (« Choisir »), définition (« Retrouver »), formes des verbes irréguliers (« Formes du verbe »), phrase à trous, dictée, phrase à reconstruire, chacune avec une ligne qui dit ce que fait l'apprenant.
2. Étant donné la liste, alors elle suit l'ordre de l'échelle du mot (US-59 CA-1), et aucun type n'est imposé, mais il en faut au moins un qui vaille pour tout mot (les formes du verbe ne suffisent pas) : la dernière case utile reste cochée et grisée, et le volet le dit.
3. Étant donné un type pas encore livré, alors il n'apparaît pas dans la liste.
4. Étant donné un choix changé, alors il vaut pour les générations suivantes (types demandés au service d'IA, cartes d'un autre type écartées, place d'un mot dans un module, cartes annoncées par « Générer »), et la liste dit combien de cartes un mot aura (« Un mot aura 2 cartes, 3 pour un verbe irrégulier. »).
5. Étant donné le lecteur d'écran, alors chaque case se lit avec son nom et son état.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026). Par défaut : tous les types livrés. Données : colonne `cours.types_carte` (codes cochés ; vide : tous), schéma 20, plutôt qu'une table de liaison : plus simple, et « Annuler » remet les réglages du cours comme les autres (9 décembre 2026). Livrés avec US-51 : reconnaissance, sens, définition, formes du verbe (4 types). Essai bon le 9 décembre 2026 ; retours du 10 décembre 2026 : plus de type imposé (la reconnaissance l'était) et noms plus parlants dans le volet, « Reconnaissance » et « Définition » n'étant pas compris. Ligne dessinée dans la maquette d'US-50 (version 4, E2) ; le volet à cases suit la règle des champs, sans autre maquette.

## US-62 Choisir les types de cartes d'un module de mots
Épic A · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 3. Fiche du module · Dépend de : US-57

En tant qu'apprenant d'une langue, je veux choisir les types de cartes d'un module, afin qu'un module de verbes irréguliers ou de mots à reconnaître n'ait que les cartes utiles.

**Critères d'acceptation**
1. Étant donné un module d'un cours de langue qui peut recevoir des mots, alors le bloc « Réglages du module » de sa fiche montre la ligne « Types de cartes », « Ceux du cours » au départ, et ▾ ; un appui ouvre le volet à cases d'US-57 (mêmes noms, au moins un type), chaque case enregistrée aussitôt, la notification avec « Annuler » donnée à la fermeture.
2. Étant donné des cases différentes de celles du cours, alors la ligne dit leur nombre (« 2 sur 4 ») et le module garde son choix, même si le cours change ; des cases remises comme celles du cours font de nouveau suivre le cours.
3. Étant donné le choix d'un module, alors il vaut pour ses prochaines générations, la place d'un mot dans le module et les cartes prévues affichées ; les cartes déjà générées ne changent pas.
4. Étant donné un module d'un cours « Ressources », ou dont les cartes attendent leur vérification, alors la ligne n'apparaît pas.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 10 décembre 2026, ajoutée au sprint 8 après US-59. Le choix du cours (US-57) reste la valeur de départ. Données : `module.types_carte`, schéma 22. Coût de l'IA : moins de types, moins de cartes écrites, donc moins cher. Pas de maquette : petite adaptation. Essai bon le 10 décembre 2026.

## US-63 Alléger les fiches et les Paramètres
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 2. Paramètres, 3. Fiche du module, 10. Fiche du cours · Dépend de : US-61, US-62

En tant qu'apprenant peu habitué à la technique, je veux des fiches qui ne montrent que l'essentiel, afin de trouver ce qui m'est utile sans me perdre dans les réglages.

**Critères d'acceptation**
1. Étant donné la fiche d'un module, alors elle montre dans l'ordre la progression, ce qu'il y a à faire des cartes, puis les mots ou les ressources, dans des blocs ouverts à l'arrivée qui se replient aussi ; le nom et les types de cartes (« Réglages du module ») et les « Informations » sont des blocs repliés en bas. Un appui déplie ou replie un bloc ; replié, il a un résumé sur une ligne, le même principe sur toutes les fiches et dans les Paramètres : un bloc de réglages dit ce qu'on y règle, jamais les valeurs ; un bloc de suivi donne son chiffre (« 38 % retenu », « 12 mots ») ; déplié, il n'a pas de résumé ; un bloc déplié le reste quand il sort de l'écran.
2. Étant donné la fiche d'un cours, alors tous ses blocs se replient : « Apprentissage », ouvert à l'arrivée, puis « Langue » (ouvert tant que le cours n'a pas de module), « Nom et description », « Création des cartes » et « Informations », repliés. Le type d'un cours qui a un module ne change plus : il n'est que dans « Informations ».
3. Étant donné un module révisé, alors la progression montre le pourcentage « retenu », une jauge sans les repères des seuils, et une phrase : « 26 cartes retenues sur 42, 36 déjà vues ».
4. Étant donné les Paramètres, alors ils montrent « Apprentissage » (rappel du matin, rythme des mots), « Mes données » avec sa pastille verte « Sauvegardées le 10/12 » (ambre si la sauvegarde est à faire), visible même replié, tous deux repliés à l'arrivée (retours du 18/12 : on vient pour un seul réglage ; « Apprentissage » s'ouvre si un rappel demande d'agir : notifications refusées, heure pile à autoriser), puis « Création des cartes » (pastille ambre si la clé est refusée ou non vérifiée) et « À propos » repliés ; tous se replient. Sans clé, « Création des cartes » passe en tête, ouvert, avec la pastille « Clé à ajouter ». Une version à installer se dit tout en haut.
5. Étant donné une chose à faire dans un module (mots en attente, cartes à vérifier), alors une pastille ambre à droite du titre le dit ; les lignes des mots disent « 3 cartes prévues » en gris.
6. Étant donné un nouveau cours, alors sa fiche demande le nom, la description, le type et la langue ; le reste est dans « Autres réglages », replié, et l'origine se remplit ensuite.
7. Étant donné les cartes d'un module de mots (écran 9), alors celles d'un même mot sont ensemble dans un cadre : le mot en tête avec ce qui en est retenu (« 1 sur 3 retenue »), puis ses cartes reliées par un fil, de la première marche à la dernière, une rejetée à la fin. Le rond d'une carte porte son numéro, marine plein pour celle qu'on révise en ce moment, ou une coche verte si elle est retenue ; un cadre tout retenu est tout vert. Le filtre choisi ne garde que ses cartes.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 10 décembre 2026 (« ergonomie des fiches », variante A de la maquette), ajoutée au sprint 8. Change des mots et des places décrits par d'autres stories, qui restent vraies pour le reste : US-17 CA-10 et CA-11, US-19 CA-10, US-22 (le plafond se règle par « − » et « + » de 5), US-25, US-28 CA-2, US-34 CA-1, US-35 CA-1 à CA-3, US-38 CA-1, US-39, US-42, US-44 CA-6, US-49, US-50 CA-2, US-57, US-59, US-61, US-62 CA-1. Aucun effet sur le coût de l'IA. Essai bon le 10 décembre 2026.

## US-64 Alterner les types de cartes d'un mot à l'autre
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 3. Fiche du module, 10. Fiche du cours · Dépend de : US-53, US-57, US-62

En tant qu'apprenant d'une langue, je veux que mes mots n'aient pas tous tous les types de cartes cochés, afin d'avoir moins de cartes à vérifier, à réviser et à payer tout en variant les exercices.

**Critères d'acceptation**
1. Étant donné le volet « Types de cartes » d'un cours de langue (US-57), alors il porte, sous les cases, le réglage oui / non « Alterner les types d'un mot à l'autre », sur non au départ, enregistré aussitôt (règle des champs) ; le réglage du cours vaut pour tous ses modules, même ceux qui ont leurs propres types (US-62).
2. Étant donné l'alternance, alors un mot a, parmi les types cochés seulement, au plus : Comprendre ; une carte parmi Choisir et Retrouver ; un exercice parmi la phrase à trous, la phrase à reconstruire (US-54) et la dictée. Les types alternent d'un mot au suivant, sans hasard ; s'il n'y en a qu'un de coché dans un groupe, tous les mots l'ont. Formes du verbe, si elle est cochée, s'ajoute pour un verbe irrégulier.
3. Étant donné un exercice impossible pour un mot (mot introuvable dans sa phrase, pas de voix pour la dictée), alors l'application en fabrique un autre, s'il est coché ; un mot sans phrase exemple n'a pas d'exercice.
4. Étant donné l'alternance, alors la consigne ne demande au service d'IA que les cartes retenues pour chaque mot ; les cartes prévues, la place d'un mot dans le module et la phrase sous les cases en tiennent compte.
5. Étant donné le réglage changé, alors il vaut pour les prochains mots ; les cartes déjà générées ou fabriquées ne changent pas. Le réglage désactivé, les mots déjà acceptés reçoivent l'exercice qui leur manque, sans coût (US-53 CA-8).

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 10 décembre 2026 pendant l'essai d'US-53, ajoutée au sprint 9 après elle. Alternance plutôt que tirage au sort : un mot n'aurait eu que « Choisir », ou pas d'exercice, et le hasard répartit mal peu de mots. Coût de l'IA : tous types cochés, deux cartes écrites par mot au lieu de trois. Données : un réglage de plus sur `cours` (schéma 25). Pas de maquette : petite adaptation. Faite : les deux paires ne changent pas ensemble d'un mot à l'autre ; explication du réglage précisée à l'essai. Essai bon le 10 décembre 2026.

## US-66 Varier les exercices d'un sujet de grammaire
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 3. Module, 6. Séance · Dépend de : US-56

En tant qu'apprenant d'une langue, je veux des exercices variés sur un sujet qui oppose deux mots (« seem vs look »), afin de sentir la nuance entre les deux plutôt que de seulement compléter des phrases.

**Critères d'acceptation**
1. Étant donné un sujet qui oppose des mots, quand ses cartes sont générées, alors il donne dix cartes en un seul appel : cinq phrases à compléter (US-56 CA-9), trois QCM et deux traductions à écrire.
2. Étant donné un QCM du sujet, alors il demande quelle phrase est correcte, parmi trois phrases proches ; une seule l'est, et l'explication dit pourquoi les autres ne vont pas.
3. Étant donné une traduction, alors elle montre une phrase dans ma langue ; je dis ou j'écris la mienne, je vois une réponse possible et je me note, car plusieurs réponses sont souvent justes (question ouverte).
4. Étant donné un sujet de temps ou un autre sujet de grammaire, alors il garde dix phrases à compléter (US-56 CA-2).
5. Étant donné ces cartes, alors elles suivent les mêmes règles que les phrases à compléter : vérifiées avant d'être révisées, sans échelle, trois nouvelles par jour et par cours au plus (US-56 CA-6), le sujet affiché sur la carte.
6. Étant donné une carte mal formée (QCM sans trois propositions différentes ou sans bonne réponse parmi elles, traduction vide), alors elle est écartée, et le bandeau de fin le dit (US-05 CA-8).
7. Étant donné un essai réel avec Sonnet 5.5, alors trois sujets (« seem vs look », « say vs tell », « for vs since ») donnent des cartes justes, relues avec l'utilisateur ; le coût d'un sujet est relevé et comparé à celui d'US-56.

8. Étant donné une traduction en séance, alors son étiquette dit « Traduction », et sa réponse, dans la langue apprise, a son haut-parleur et son micro (US-52, US-96) ; elle se reconnaît à « Traduisez : », sans changer les cartes déjà faites (retour des utilisateurs clés du 19/12).
Remarque : version 2, hors cahier des charges (demande de l'utilisateur, 11 décembre 2026, pour le sprint 10 : les phrases à compléter seules sont trop pauvres quand il faut choisir entre deux mots). La carte « règle », retirée à l'essai d'US-56, ne revient pas. QCM et question ouverte existent déjà : pas d'écran nouveau, pas de maquette. Consigne « sujet » nouvelle version, mise à jour du schéma. Coût de l'IA : toujours un seul appel par sujet, une réponse un peu plus longue (les quatre phrases de chaque QCM) ; à mesurer (CA-7). À essayer aussi avec Mistral, que l'utilisateur emploie. Avant de coder : essayer la consigne sur un sujet, car avec deux mots, trois phrases fausses mais crédibles sont difficiles à écrire ; si elles sont artificielles, passer à trois propositions (CA-2 et CA-6 à ajuster). Essais du 13 décembre 2026 (« seem vs look », B1, Sonnet 5.5, effort bas, un appel, environ 0,017 $ : 2 400 jetons lus, 1 200 écrits) : avec quatre propositions, une fausse sur trois était artificielle, d'où trois propositions ; deux phrases admettaient les deux mots, d'où l'autre mot admis quand il convient, au même temps, et l'explication de la nuance. Il reste parfois une fausse proposition contestable (« look to be »), que la vérification écarte. Consigne « sujet » 1.3, schéma 34. Une traduction est une question ouverte, « Traduisez : … ». À l'effort bas, « say vs tell » et « for vs since » rendaient dix phrases sans QCM, même avec la règle en tête : la réponse dit d'abord son « genre » (« mots » ou « autre »), et les sujets passent à l'effort moyen. Essai à l'effort moyen : « say vs tell » 0,030 $, « for vs since » 0,025 $, tous deux 5 phrases, 3 QCM et 2 traductions justes ; « present perfect vs past simple » 0,014 $, dix phrases. **Effet sur le coût** : environ 0,025 $ par sujet de mots opposés au lieu de 0,015 $ (US-56) ; un sujet de temps ne change presque pas.

## US-67 Continuer une génération hors de l'écran
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 3. Module · Dépend de : US-05, US-51

En tant qu'apprenant, je veux changer d'application pendant que mes cartes se créent, afin de ne pas attendre devant Strata plusieurs minutes.

**Critères d'acceptation**
1. Étant donné une génération en cours, quand je passe à une autre application ou que j'éteins l'écran, alors elle continue jusqu'à sa fin.
2. Étant donné Strata hors de l'écran, alors une notification discrète, sans son, dit « Strata crée vos cartes… » ; la toucher ouvre Strata.
3. Étant donné la génération finie, échouée ou arrêtée, alors la notification disparaît.
4. Étant donné une génération coupée malgré tout pendant que Strata n'était plus à l'écran, alors le message le dit et propose de la relancer, au lieu d'accuser la connexion à internet.
5. Étant donné la notification, alors une barre y montre l'avancement : elle défile sans valeur tant que l'IA réfléchit, puis suit les cartes rédigées (« 4 cartes sur 10 ») ; pour des ressources, dont le nombre de cartes n'est pas connu d'avance, elle dit seulement « 4 cartes ».

Remarque : version 2, hors cahier des charges (défaut signalé par l'utilisateur le 11 décembre 2026 : « Pas de connexion à internet » en changeant d'application). Android ferme les connexions d'une application qui quitte l'écran, sauf si elle lui déclare un travail en cours : service au premier plan de type `dataSync`, six heures par jour au plus. Retirer Strata des applications récentes perd la génération (US-05 CA-7). « Approfondir » n'est pas couvert : réponse courte, pendant une séance. Pas de relance automatique : l'appel coupé a pu être facturé. Aucun effet sur le coût de l'IA, sinon moins d'appels perdus. Pour essayer : lancer une génération avec Mistral Large, passer deux minutes dans une autre application, puis recommencer écran éteint. Lexique : service au premier plan.

## US-58 Régler le rythme d'un cours de langue
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 10. Fiche du cours · Dépend de : US-49, US-59

En tant qu'apprenant d'une langue, je veux régler combien de mots j'apprends par jour et voir le temps que cela me demandera, afin de tenir mon rythme sans me laisser déborder.

**Critères d'acceptation**
1. Étant donné un cours de langue, alors le bloc « Apprentissage » de sa fiche commence par la ligne « Nouveaux mots à réviser par jour » (aide : « Parmi ceux que vous avez ajoutés. »), 10 par défaut, réglée par « − » et « + » sur la ligne, de 1 à 30 par pas de 1, enregistrée à chaque appui (règle des champs) ; le bouton se grise à la borne. « Nouveau cours » la montre dans « Autres réglages ».
2. Étant donné la série du jour d'un cours de langue, alors ses cartes nouvelles comptent au plus ce nombre de mots, une carte par mot (une carte écrite à la main compte comme un mot) ; les cartes suivantes d'un mot déjà commencé (US-59 CA-2) viennent avant et n'y comptent pas.
3. Étant donné la série du jour d'un cours de langue, alors elle prend toutes les cartes à revoir, puis les nouvelles, jusqu'à 100 cartes ; une séance de plus (US-43) prend ce qui reste à revoir, sinon se complète à 20 cartes.
4. Étant donné ce réglage, alors un encadré bleu pâle dessous dit la charge prévue (« Charge prévue : environ 15 min de révision par jour d'ici 2 mois. », à 5 minutes près), recalculée à chaque appui.
5. Étant donné une charge prévue de plus de 100 cartes par jour, alors l'encadré passe en ambre et ajoute « Plus de 100 cartes par jour : prévoyez une séance de plus. »
6. Étant donné un cours qui n'est pas de langue, alors rien ne change.
7. Étant donné le lecteur d'écran, alors le réglage se lit avec sa valeur, et la charge prévue est lue après lui.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026 ; l'apprenant travaille aujourd'hui 10 mots par jour en 15 minutes). Réécrite le 10 décembre 2026, d'accord avec l'utilisateur : « Cartes par série » supprimée (20 cartes ne suffisaient pas à 10 mots par jour), vérification des cartes hors de la charge prévue. Charge prévue : environ 10 révisions par jour pour un mot nouveau par jour après deux mois, à 8 secondes la carte ; ordre de grandeur, dans `configuration.dart`, à recaler à l'usage. Données : `cours.mots_par_jour`, schéma 23. Rétention visée par FSRS inchangée (90 %). Aucun effet sur le coût de l'IA. Pour essayer CA-5 : 11 mots par jour ou plus. Essai bon le 10 décembre 2026. CA-1 à CA-5 revus par US-81 le 14 décembre 2026 (cartes par jour, avec un minimum de mots nouveaux).

## US-81 Régler les cartes par jour d'un cours de langue
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 10. Fiche du cours, accueil (carte du cours) · Dépend de : US-43, US-56, US-58, US-59

En tant qu'apprenant d'une langue, je veux régler combien de cartes je révise par jour, avec une part toujours gardée aux mots nouveaux, afin que ma série du jour ait la taille que j'attends sans que l'apprentissage s'arrête.

**Critères d'acceptation**
1. Étant donné un cours de langue, alors le bloc « Apprentissage » de sa fiche remplace « Nouveaux mots à réviser par jour » par deux lignes réglées par « − » et « + » : « Cartes par jour » (30 par défaut, de 10 à 100 par pas de 5 ; aide : « La taille habituelle de la série du jour. ») et « Mots nouveaux par jour, au moins » (3 par défaut, de 1 à 30 ; aide : « Même quand les cartes à revoir sont nombreuses. ») ; enregistrées à chaque appui, le bouton grisé à la borne ; « Nouveau cours » les montre dans « Autres réglages ».
2. Étant donné la série du jour d'un cours de langue, alors elle prend, dans l'ordre : toutes les cartes à revoir (jusqu'à 100, comme aujourd'hui), les cartes suivantes d'un mot déjà commencé (US-59 CA-2), la grammaire (3 cartes au plus, US-56 CA-6), puis les mots nouveaux : au moins le minimum, et autant qu'il reste de place jusqu'aux cartes par jour.
3. Étant donné des cartes à revoir plus nombreuses que les cartes par jour, alors la série dépasse le total du minimum de mots nouveaux : aucune carte à revoir n'est reportée et l'apprentissage ne s'arrête jamais.
4. Étant donné les mots nouveaux d'un module, alors les mots ajoutés le plus récemment passent en premier ; les mots d'un même ajout (une liste sur un thème, un lot) gardent leur ordre ; les modules restent servis à tour de rôle (US-47 CA-6).
5. Étant donné la carte du cours sur l'accueil, avant la séance, alors la légende sous la barre dit la composition de la série, par exemple « 9 à revoir · 10 mots nouveaux · 3 de grammaire » (les cartes suivantes d'un mot commencé comptent avec les mots nouveaux) ; une part vide n'est pas dite ; un cours qui n'est pas de langue garde « N nouvelles ».
6. Étant donné les réglages, alors l'encadré dessous dit la durée de la série (« Environ 4 min par jour. », à 8 secondes la carte) ; s'il est prévu que les cartes à revoir dépassent les cartes par jour d'ici 2 mois au rythme du minimum, il passe en ambre et dit « D'ici 2 mois, les cartes à revoir dépasseront ce total : la série grandira. »
7. Étant donné un cours existant, alors la mise à jour lui donne 30 cartes par jour et un minimum de 3 mots nouveaux ; un cours qui n'est pas de langue ne change pas ; une séance de plus (US-43) ne change pas.
8. Étant donné le lecteur d'écran, alors chaque réglage se lit avec sa valeur, l'encadré après eux, et la composition de la série avec la carte du cours.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 14 décembre 2026, après une série de 13 cartes pour un réglage de 10 mots (10 mots nouveaux + 3 cartes de grammaire, lu dans sa sauvegarde du jour) : « Nouveaux mots à réviser par jour » se lisait comme le total de la série. Revient sur US-58 CA-1 à CA-5 (décision de la version 2). Un total seul arrêtait l'apprentissage une fois les cartes à revoir nombreuses, et rendait inutile un mot ajouté : d'où le minimum de mots nouveaux (« un mix », choix de l'utilisateur). CA-4 répond à un défaut vu le même jour : un mot ajouté à la main attendait derrière les 141 cartes de mots de son module. Lexique : « cartes par jour », la taille habituelle de la série du jour d'un cours de langue. Valeurs de départ (30, 3) à recaler à l'usage, dans `configuration.dart` : un minimum de 5 aurait mis l'encadré en ambre dès le réglage par défaut (5 × 10 = 50 cartes à revoir prévues, plus que 30) ; minimum ramené à 3, choix de l'utilisateur du 14 décembre 2026. Les mots d'un même ajout sont ceux d'une même génération de cartes. Données : deux colonnes de `cours` au prochain schéma (`mots_par_jour` devient le minimum). Place de la composition (CA-5) : la légende existante de la carte du jour (maquette de l'accueil v10, inchangée), détaillée pour un cours de langue, choix de l'utilisateur du 14 décembre 2026. Aucun effet sur le coût de l'IA. Comment essayer : jeu d'essai avec un cours de langue de 40 cartes à revoir, puis 0. Remplace US-45 au sprint 12 (décision de l'utilisateur du 14 décembre 2026).

## US-75 Ajouter une liste de mots sur un thème
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : « Mots », et un écran nouveau, la liste à relire · Dépend de : US-50, US-51, US-56

En tant qu'apprenant d'une langue, je veux demander les mots d'un thème à mon niveau, afin d'enrichir mon vocabulaire sans chercher les mots un par un.

**Critères d'acceptation**
1. Étant donné l'écran d'ajout, alors un troisième choix, « Thème », s'ajoute à « Mot » et « Grammaire » : je décris le thème en une ligne et je choisis le nombre de mots, 10, 20 ou 30 (20 au départ).
2. Étant donné « Proposer », alors un seul appel court au service d'IA rend la liste, au niveau du cours, ou à celui écrit dans le thème (« B2 ») ; chaque mot vient avec son sens voulu.
3. Étant donné la liste, affichée sous le formulaire dans l'écran « Mots » (maquette du 13 décembre 2026, variante A), alors je la relis avant tout ajout : chaque mot a un interrupteur, ouvert au départ, et son sens voulu, que je corrige en touchant la ligne ; les mots déjà dans le cours (US-50 CA-5) en sont retirés d'avance, et une ligne dit combien.
4. Étant donné « Ajouter », alors les mots retenus (interrupteur ouvert) deviennent des mots en attente, comme s'ils avaient été tapés ; le plafond du module s'applique, et l'ajout continue dans le module suivant (US-50 CA-6). Aucune carte n'est générée à cette étape.
5. Étant donné un thème trop vague ou hors de la langue apprise, alors l'application le dit et propose de le préciser, sans liste (comme US-56 CA-7).
6. Étant donné un essai réel avec Sonnet 5.5, alors trois thèmes, à deux niveaux, donnent des listes justes, relues avec l'utilisateur ; le coût d'une liste est relevé.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026 (« 30 mots de vocabulaire à connaître de niveau B2 »). Le thème donne des mots, pas des cartes : la relecture écarte les mots déjà connus avant de payer leurs cartes, et les doublons, le plafond du module, la vérification et l'échelle du mot servent tels quels. Coût de l'IA : un appel court par liste (de l'ordre de 500 jetons écrits ; le modèle le moins cher qui suffit) ; les cartes coûtent comme celles des mots tapés, environ 0,02 $ par mot avec Sonnet (mesure d'US-51), soit 0,60 $ pour 30 mots. Les mots entrent en révision au rythme des mots nouveaux par jour (US-58), pas tous le même jour. Consigne « thème » fixée dans le code, comme celle de l'approfondissement (US-48), sans mise à jour du schéma : la liste ne donne aucune carte, il n'y a pas de génération à rattacher à une version de consigne. Essais du 13 décembre 2026 (Sonnet 5.5, effort bas) : 0,007 $ pour 20 mots, 0,0045 $ pour 10, 3 à 5 secondes ; l'effort moyen ne faisait pas mieux. La liste à relire est un écran nouveau : maquette à deux variantes faite (`docs/maquettes/us-75-liste-sur-un-theme.pdf`) ; l'utilisateur a retenu la variante A, liste sur place, avec des interrupteurs à la place des cases. Lexique : thème.

## US-76 Ajouter un mot lu dans Strata
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 5. Séance, et la feuille « Ajouter un mot » d'US-55 · Dépend de : US-55, US-48

En tant qu'apprenant d'une langue, je veux ajouter à mes mots un mot lu dans une carte, afin de l'apprendre sans le recopier.

**Critères d'acceptation**
1. Étant donné, dans un cours de langue, la réponse révélée, l'éclaircissement, l'approfondissement ou l'explication d'une erreur, alors un appui long sélectionne un mot, et la sélection peut s'étendre à une expression.
2. Étant donné une sélection, alors le menu de sélection propose « Ajouter aux mots », à côté de « Copier ».
3. Étant donné « Ajouter aux mots », alors la feuille « Ajouter un mot » d'US-55 s'ouvre, remplie : le mot, la phrase d'où il vient, le cours de la séance et son module courant ; après « Ajouter », on revient à la carte telle qu'on l'avait laissée.
4. Étant donné la question, ou les propositions avant la réponse, alors rien n'y est sélectionnable : l'appui y garde son rôle.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026 (« appui long sur un mot, dans Approfondir »). Aucun appel au service d'IA à l'ajout : le mot est généré plus tard avec les autres, au même coût (US-51). Un mot français sélectionné part tel quel : voir l'idée « mot saisi en français reconnu et traduit », non décidée. Menu de sélection d'Android et feuille existante : pas de maquette. Faite le 13 décembre 2026, essai bon : « Ajouter aux mots » vient en tête du menu (à la fin, Android le rangeait sous « ⋮ ») ; la feuille porte le sous-titre « Depuis une carte » ; le temps passé dans la feuille ne compte pas dans la durée de la carte (comme US-72 CA-3). Limite : les phrases des cartes à taper ou à reconstruire ne sont pas sélectionnables (zones de saisie).

## US-77 Traduire un mot tapé dans sa langue
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : « Mots » · Dépend de : US-50, US-75

En tant qu'apprenant d'une langue, je veux taper un mot dans ma langue et obtenir sa traduction, afin d'ajouter un mot que je ne sais pas dire.

**Critères d'acceptation**
1. Étant donné le choix « Mot » et un mot tapé, alors un bouton « Traduire » est proposé à côté du champ ; rien n'est détecté seul (« table », « important » existent dans les deux langues).
2. Étant donné « Traduire », alors un seul appel court au service d'IA rend une à trois traductions dans la langue apprise, au niveau du cours, chacune avec sa nuance (« a ladle : ustensile de cuisine »).
3. Étant donné une traduction choisie, alors elle remplit le champ du mot, et le mot tapé remplit le sens voulu ; on ajoute ensuite comme d'habitude. Une traduction déjà dans le cours le dit (US-50 CA-5).
4. Étant donné un mot inconnu, mal écrit ou ambigu (« avocat », « livre »), alors Strata le dit ou propose les sens possibles, sans rien ajouter.
5. Étant donné un essai réel avec Sonnet 5.5, alors dix mots, dont des mots ambigus, donnent des traductions justes, relues avec l'utilisateur ; le coût d'une traduction est relevé.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026 (« ça me permet de demander une traduction »). Bouton explicite plutôt que détection : une détection coûterait un appel par mot tapé et se tromperait sur les mots communs aux deux langues. Reprend l'appel court d'US-75 (consigne fixée dans le code, arrêt, erreurs, mots déjà dans le cours). Coût de l'IA : un appel très court par traduction, mesuré à 0,003 $ avec Sonnet 5.5, effort bas (essai du 14/12 sur douze mots : 970 jetons lus, 90 écrits) ; aucune carte générée à cette étape. Maquette du 14/12, version B retenue : les traductions dans le volet de choix habituel ; bouton « Traduire » à l'icône globe, distincte de celle des mots ; un mot déjà dans la langue apprise est signalé sous le champ, comme un mot inconnu. Lexique : traduction.

## US-79 Ajouter un mot lu partout où la langue apprise s'affiche
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 4. Vérification, cartes du module, revoir une séance, 5. Séance · Dépend de : US-76, US-09, US-31

En tant qu'apprenant d'une langue, je veux ajouter à mes mots un mot lu dans n'importe quelle carte de mon cours de langue, afin de ne pas devoir attendre de le revoir en séance.

**Critères d'acceptation**
1. Étant donné une carte d'un cours de langue affichée en lecture, alors la question, la réponse, les propositions d'un QCM et « En savoir plus » sont sélectionnables, et le menu de sélection propose « Ajouter aux mots » : vérification des cartes (US-07), cartes du module (US-09), revoir une séance (US-31).
2. Étant donné la séance, alors la règle d'US-76 reste : sélection après la réponse révélée seulement, la question et les propositions gardant leur rôle avant.
3. Étant donné « Ajouter aux mots », alors la feuille d'US-55 s'ouvre remplie (le mot, la phrase d'où il vient, le cours et son module courant) ; après « Ajouter », on revient à la carte telle qu'on l'avait laissée, décision de vérification comprise.
4. Étant donné un cours qui n'est pas de langue, alors rien ne change : pas de sélection ajoutée.
5. Étant donné le balayage de la vérification (accepter, rejeter), alors l'appui long qui sélectionne ne le déclenche pas.
6. Étant donné le menu de sélection d'Android dans une autre application, alors l'entrée de Strata (US-55) se lit « Ajouter dans Strata » (« Ajouter dans Strata dev » pour la version de développement) ; dans Strata, cette entrée n'apparaît pas : « Ajouter aux mots » la remplace, en tête du menu.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 14 décembre 2026 après l'essai d'US-76 (« la sélection ne semble pas fonctionner lors de la vérification des cartes ») : partout où un texte de la langue apprise s'affiche en lecture. Réutilise la zone sélectionnable d'US-76 ; pas d'écran nouveau, pas de maquette. Coût de l'IA : aucun à cette étape.

## US-80 Déplacer et renommer un module à tout moment
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 2. Liste des modules, 3. Fiche du module · Dépend de : US-02, US-17, US-32, US-47, US-61

En tant qu'apprenant, je veux réordonner mes modules et les renommer quand je veux, afin que le cours suive l'ordre dans lequel je veux apprendre.

**Critères d'acceptation**
1. Étant donné un module actif qui n'est pas bloqué (en préparation, généré, validé débloqué, maîtrisé ou à consolider), alors sa poignée permet de le déplacer à n'importe quelle place parmi les modules actifs ; un module archivé ou bloqué n'a pas de poignée et ne se déplace pas.
2. Étant donné un déplacement, alors un module déjà débloqué le reste : le nouvel ordre ne vaut que pour les déblocages à venir, on ne perd jamais l'accès à un module ouvert.
3. Étant donné un cours dont le premier module en préparation précède un module validé, alors le premier module validé qui a des cartes est débloqué (cas vu dans la base de l'utilisateur le 14 décembre 2026 : module validé resté bloqué).
4. Étant donné la fiche d'un module, quel que soit son état, alors son nom se modifie (champ directement modifiable, barre « Annuler » et « Enregistrer ») ; un nom déjà pris dans le cours est refusé, comme aujourd'hui.
5. Étant donné un module en génération, alors il ne se déplace pas et ne se renomme pas tant qu'elle dure.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 14 décembre 2026 (« Qu'est-ce qui empêcherait de déplacer l'ordre des modules qui ne sont pas validés ? », « on devrait pouvoir le faire tout le temps »). Revient sur RG-05 du cahier des charges (seul un module en préparation se renomme et change de place), qui reste figé comme document d'origine : décision de la version 2. Le nom d'un module n'entre pas dans les cartes : le changer est sans effet sur elles. Un module n'a pas de description : à décider à part si elle doit servir (envoyée au service d'IA, elle coûterait quelques jetons par génération). Pas d'écran nouveau, pas de maquette. Coût de l'IA : aucun.

## US-82 Ajouter un cours en photos
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 4. Fiche du module (ajout d'une ressource), écran nouveau « Photos à transcrire » · Dépend de : US-03, US-05, US-21, US-78

En tant qu'apprenant, je veux photographier les pages d'un cours imprimé, afin d'en tirer des cartes comme d'un PDF.

**Critères d'acceptation**
1. Étant donné l'ajout d'une ressource à un module, alors « Ajouter » ouvre un volet « Un fichier » (PDF, notebook, Markdown : le sélecteur de fichiers, comme avant) / « Des photos » ; pour des photos, je prends les pages avec l'appareil photo ou je les choisis dans la galerie, plusieurs à la fois ; un conseil dit « Cadrez toute la page, bien à plat. »
2. Étant donné des photos choisies, alors elles s'affichent en grille de vignettes (trois par ligne), numérotées dans l'ordre des pages, avec une case « Ajouter » ; un appui sur une photo ouvre un volet « Avancer / Reculer / Retirer », un appui long la déplace au doigt ; une photo en double est cerclée d'ambre, marquée « En double » et signalée par un encart.
3. Étant donné une transcription, alors elle se fait avec le modèle choisi pour le cours, sinon avec celui choisi dans Paramètres, sinon avec le cran « Équilibré », à l'effort bas, chez le fournisseur de la clé d'accès, Claude ou Mistral, comme la génération (19 décembre 2026 : la première version imposait une clé d'Anthropic) ; avec Mistral Medium ou Small, l'écran avertit, sans bloquer, que des mots peuvent manquer et que Large est plus fidèle ; l'écran des photos n'a ni choix de modèle ni prix (décision de l'utilisateur du 17 décembre 2026 : pas de réglage à part pour les photos, et un prix seulement s'il est affiché partout, en euros).
4. Étant donné « Transcrire », alors chaque photo part au service d'IA en un appel, réduite à 1 568 pixels de côté, et revient en Markdown (titres, listes, tableaux, formules, sans en-têtes ni numéros de page, un passage illisible ou coupé par le bord marqué) ; la progression se voit page par page ; « Arrêter » garde les pages déjà transcrites.
5. Étant donné les pages transcrites, alors elles forment une ressource « Photos », nommée d'après le premier titre transcrit, découpée en sections d'après ses titres, générée et vérifiée comme un PDF ; Strata garde le texte, pas les photos. Un appui sur une ressource, quel que soit son type, ouvre son texte mis en forme (titres, listes, tableaux), les passages illisibles ou coupés surlignés en ambre (demande du 17 décembre 2026).
6. Étant donné une clé d'accès absente, alors l'application le dit ; une page en échec se relance seule ; chaque appel compte dans « Coût ce mois-ci » (US-78).
7. Étant donné l'acceptation, alors la transcription a été essayée sur les 10 photos de l'essai du 14 décembre 2026 avec les modèles de Claude ; Mistral suit le modèle choisi sans essai préalable (décision de l'utilisateur du 19 décembre 2026).
8. Étant donné le lecteur d'écran, alors chaque vignette se lit avec son numéro de page et propose « Avancer », « Reculer » et « Retirer », et la progression se lit.

Remarque : version 2, hors cahier des charges (idée V2-09) ; demandée par l'utilisateur le 14 décembre 2026, avec le choix du modèle et de l'effort. Essai du 14 décembre 2026 (spike, 10 photos d'un guide imprimé : pages penchées, surlignées, une floue, un doublon) : Sonnet 5.5, effort bas, fidèle, environ 1 800 jetons lus, 0,014 $ et 5 s par page ; Haiku 5.5 à 0,001 $ par page complète le texte coupé, invente un titre et se trompe de numéro : proposé avec cet avertissement dans le volet. Essai du 17 décembre 2026 (CA-7), mêmes photos réduites à 1 568 pixels : Opus 5.5, effort bas, fidèle, marque le texte coupé par le doigt au lieu de le compléter, 0,028 $ et 7 s par page (0,28 $ les 10 photos) ; Sonnet et Haiku non relancés (essai du 14). Mistral Medium essayé le 19 décembre 2026 sur une fiche en trois colonnes : 15 verbes sur 67 et un titre inventé, sans le signaler ; consigne précisée (toutes les colonnes, toutes les entrées, rien d'inventé) : Medium en rend 42 sur 67, 21 dans la mauvaise partie, et invente encore un titre ; Large rend les 67, bien rangés. Coût de l'IA : environ 0,14 $ pour un cours de 10 pages, une seule fois ; la génération des cartes coûte ensuite autant qu'avec un PDF. Les photos ne sont pas gardées (base et sauvegarde plus légères) : la vérification des cartes montre le texte transcrit, pas l'image. Données : type de ressource « photos » (schéma 41). Maquette validée le 17 décembre 2026 (`docs/maquettes/us-82-cours-en-photos.html`) : entrée de la variante A (volet derrière « Ajouter »), grille de A avec un appui court qui ouvre « Avancer / Reculer / Retirer » ; la ressource prend le premier titre transcrit comme nom ; un passage illisible est surligné en ambre à la relecture ; « Transcrire » est grisé si la clé d'accès manque. Lexique : « transcription », le texte d'une photo de page rendu par le service d'IA.

## US-84 Générer les cartes en différé, à moitié prix
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 4. Fiche du module · Dépend de : US-05, US-51, US-78

En tant qu'apprenant, je veux pouvoir générer les cartes d'un module moins cher, quitte à attendre, afin de dépenser moins.

**Critères d'acceptation**
1. Étant donné le lancement d'une génération, dans la fenêtre « Générer » de la fiche comme à l'étape 3 de l'assistant de création, alors je choisis « Maintenant » ou « En différé, moitié prix » (prêt en général en moins d'une heure, au plus en 24 h) ; le dernier choix est retenu.
2. Étant donné une génération en différé, alors la demande part en lot chez le fournisseur (Anthropic ou Mistral) ; Strata vérifie où elle en est à l'ouverture, au retour sur l'application et en arrière-plan, même fermée (tâche de fond d'Android, environ tous les quarts d'heure), puis range les cartes comme une génération normale ; un lot échoué ou expiré laisse le module en préparation, avec un message qui propose de relancer « Maintenant ».
3. Étant donné des cartes prêtes, alors une notification dit « Cartes de « module » prêtes à vérifier ».
4. Étant donné un module en attente, alors sa fiche dit « Génération en différé, envoyée à 14 h 05 » ; « Arrêter », plein (après « Cartes » à contour si le module en a), arrête la demande (« Annuler » seul, à contour, déroutait : retours du 18/12).
5. Étant donné une génération en différé terminée, alors « Coût ce mois-ci » compte le prix réduit.
6. Étant donné l'acceptation, alors un essai réel avec Sonnet 5.5 a mesuré le délai et le coût.

Remarque : version 2, hors cahier des charges ; proposée le 14 décembre 2026 pour diminuer le coût de l'IA. Anthropic et Mistral facturent les lots 50 % moins cher. Essai du 14 décembre (module « Preprocessing », 19 sections) : Sonnet 5.5, 29 cartes en 1,5 min, 0,061 $ au lieu de 0,123 $ ; Mistral Large, 21 cartes en 2,4 min, environ 0,031 $. Modules à ressources seulement : les cartes de mots, demandées par petites séries, se génèrent toujours « Maintenant ». Un lot n'a pas le repli du service sur un autre modèle (US-39). Tâche de fond : WorkManager (outil d'Android qui lance une tâche même quand l'application est fermée), choisi par l'utilisateur le 14 décembre. Coût de l'IA : la génération des cartes divisée par deux. Données : la demande en lot à suivre, au prochain schéma.

## US-86 Partager un cours avec un autre Strata
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 2. Cours (volet d'un cours, « Importer un cours ») et un écran nouveau « Aperçu de l'import » · Dépend de : US-09, US-50, US-80

En tant qu'apprenant, je veux partager un cours avec un autre Strata et en recevoir un, afin de réviser des cartes déjà vérifiées sans les générer.

**Critères d'acceptation**
1. Étant donné le volet « ⋮ » d'un cours, alors « Partager le cours » fabrique un fichier « Python.strata » et ouvre le volet de partage d'Android (messagerie, courriel, Drive). Un courriel reçoit un objet (« Cours Strata : Python ») et un message tout prêts : ce que contient le cours, puis les étapes numérotées de l'import par Strata (enregistrer le fichier joint, « + » puis « Importer un cours », choisir le fichier dans « Téléchargements ») ; pas « toucher le fichier », qui échoue sur un Samsung (retours du 18/12).
2. Étant donné le fichier, alors il contient le cours (nom, type, réglages), ses modules dans leur ordre, leurs cartes acceptées (question, réponse, propositions, palier, « En savoir plus ») et, pour un cours de langue, ses mots ; ni la progression, ni les séances, ni la clé d'accès, ni le texte des ressources.
3. Étant donné un fichier « .strata » reçu, alors il s'ouvre par trois chemins : le toucher puis choisir Strata dans « Ouvrir avec » (Strata vérifie le contenu et refuse ce qui n'est pas un cours Strata), le « Partager » vers Strata, ou « + » de l'onglet Cours puis « Importer un cours » (choix du fichier dans le téléphone) ; un aperçu dit alors ce qui arrive (« Python : 6 modules, 180 cartes ») avec « Annuler » et « Importer ».
4. Étant donné l'import, alors les cartes sont prêtes à réviser, sans vérification ; les modules arrivent validés et suivent le déblocage du cours.
5. Étant donné un cours du même nom déjà présent, alors le cours reçu arrive à côté, nommé « Python (2) » ; rien n'est remplacé.
6. Étant donné un fichier abîmé, ou venu d'une version plus récente de Strata, alors il est refusé avec un message, et rien n'est ajouté.
7. Étant donné le lecteur d'écran, alors il lit l'aperçu et le bilan de l'import.

Remarque : version 2, hors cahier des charges. Remplace le 14 décembre 2026, à la demande de l'utilisateur, l'import de cartes depuis un fichier CSV ou Excel (idée V2-37, jugée inutile), et tranche l'idée « partager un cours avec un autre Strata » : un fichier, pas de base dans le nuage. Le texte des ressources n'est pas envoyé : fichier plus léger, et pas de diffusion du contenu de cours dont l'utilisateur n'a pas les droits ; chez celui qui reçoit, une carte n'ouvre donc pas sa section d'origine et un module reçu ne se régénère pas. Android ne reconnaît pas l'extension « .strata » : une messagerie ou un courriel annoncent souvent le fichier comme un fichier quelconque ; d'où les trois chemins de CA-3, à essayer en début de story sur le Galaxy avec un faux fichier envoyé par messagerie, courriel et Drive. Aperçu de l'import : écran nouveau, maquette à une variante (choix du 14 décembre ; `docs/maquettes/us-86-partager-un-cours.pdf`). Coût de l'IA : nul pour celui qui reçoit, qui n'a aucune carte à générer. Lexique : fichier d'échange (fichier « .strata » qui porte un cours d'un Strata à l'autre). Réalisation (16 décembre 2026) : le fichier est du JSON (format « strata-cours », version 1) ; Android le donne pour un fichier quelconque (« application/octet-stream », vu sur le Galaxy), d'où Strata proposé pour ces fichiers et le contenu vérifié avant l'aperçu ; une carte reçue a l'origine « import » (schéma 39), sans génération, sans ressource dans un cours de ressources, avec son mot dans un cours de langue ; les exercices des mots se fabriquent chez celui qui reçoit. L'essai séparé d'ouverture d'un faux fichier a été abandonné à la demande de l'utilisateur : les trois chemins s'essaient avec la story finie. Essai du 16/12 sur le Galaxy : l'ouverture depuis une application (« Ouvrir avec ») et le « Partager » vers Strata marchent ; dans Mes fichiers de Samsung, toucher un fichier d'extension inconnue mène au Play Store sans demander à Android (aucune intention envoyée) : il s'ouvre par appui long, « Ouvrir avec », ce que dit le message du partage. Le partage remplit l'objet et le message d'un courriel ; Strata s'annonce « Importer dans Strata ».

## US-87 Générer en différé les cartes de mots et de sujets
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 3. Fiche du module · Dépend de : US-84, US-51, US-56

En tant qu'apprenant d'une langue, je veux choisir « En différé » aussi pour les cartes de mots et de sujets de grammaire, afin de payer moitié prix partout où Strata génère des cartes.

**Critères d'acceptation**
1. Étant donné « Générer » sur un module de mots ou de sujets de grammaire, alors la fenêtre propose « Maintenant » ou « En différé », comme pour un module à ressources (US-84 CA-1), avec le même dernier choix retenu.
2. Étant donné « En différé », alors toutes les demandes de cette génération (un paquet de mots par demande, un sujet par demande) partent dans un seul lot, facturé moitié prix.
3. Étant donné le lot reçu, alors les cartes de chaque mot et de chaque sujet sont rangées comme en génération immédiate (cartes à vérifier, mot servi, sujet trop vague signalé dans le bandeau de fin, US-56 CA-7), puis la notification « cartes prêtes » part (US-84 CA-3).
4. Étant donné un lot dont une partie des demandes échoue, alors les cartes reçues sont gardées, et les mots ou sujets restés sans cartes attendent la génération suivante.
5. Étant donné l'attente, alors la fiche du module la montre avec « Arrêter », comme US-84 CA-4 ; des mots ajoutés pendant l'attente attendent la génération suivante.

Remarque : version 2, hors cahier des charges (remarque de l'utilisateur, 16 décembre 2026 : « la génération doit systématiquement passer par la demande de génération a posteriori, peu importe d'où on l'appelle »). US-84 ne le proposait qu'aux modules à ressources. Hors champ : « Approfondir », « Expliquer » et la traduction, réponses attendues pendant la séance, qui ne créent pas de cartes. Un lot à plusieurs demandes : les deux services l'acceptent (un identifiant par demande). Coût de l'IA : moitié prix sur les cartes de mots et de sujets, en différé ; aucun appel de plus. Essai réel du 16/12 : un lot à deux demandes (« g1 », « g2-s9 », efforts différents) accepté et rendu demande par demande chez Claude (Sonnet 5.5) et Mistral, en moins de deux minutes ; coût de l'essai inférieur à 0,01 $. Chaque demande garde sa génération en base, sous le même lot : aucun changement de schéma.

## US-89 Les sujets de grammaire suivent les types de cartes cochés
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 3. Fiche du module · Dépend de : US-56, US-62, US-66

En tant qu'apprenant d'une langue, je veux que les cartes d'un sujet de grammaire respectent les types de cartes que j'ai cochés, afin de ne pas recevoir d'exercices que j'ai écartés.

**Critères d'acceptation**
1. Étant donné les types du module (ou ceux du cours, si le module est réglé « comme ceux du cours », US-62), quand les cartes d'un sujet sont générées, alors les QCM ne sont demandés que si « Choisir » est coché, et les traductions que si « Retrouver » l'est.
2. Étant donné un sujet, alors il garde toujours ses phrases à compléter : un sujet sans elles n'aurait plus d'exercice (US-56 CA-2).
3. Étant donné un sujet qui oppose deux mots dont les QCM ou les traductions sont écartés, alors leur place revient aux phrases à compléter : il garde dix cartes (US-66 CA-1).
4. Étant donné les cartes reçues, alors aucune carte d'un type écarté n'est rangée, même si le service en renvoie.
5. Étant donné le volet des types d'un cours de langue, alors son pied dit ce que les types donnent aussi pour un sujet de grammaire.

Remarque : version 2, hors cahier des charges (remarque de l'utilisateur, 16 décembre 2026 : des QCM dans un module de grammaire réglé comme le cours, où « Choisir » n'est pas coché). Jusqu'ici, les types ne valaient que pour les mots ; un sujet suivait US-66 quels que soient les types cochés. Correspondance : « Choisir » (choisir parmi plusieurs) donne les QCM, « Retrouver » (écrire dans la langue apprise) les traductions. La consigne des sujets passe à la version 1.4, par migration (schéma 38 ; règle des consignes) : la demande dit les exercices voulus (« Exercices voulus : QCM, traductions », ou « aucun »). Essai réel du 16 décembre 2026 avec Sonnet 5.5 : « seem vs look » sans « Choisir » donne 8 phrases et 2 traductions, « say vs tell » sans exercice 10 phrases, comme demandé ; qualité des phrases égale à la 1.3. Coût de l'IA : environ 0,03 $ par sujet, comme avant (dix cartes dans tous les cas), mais plus aucune carte écartée d'avance ; essai : 0,06 $.

---

## US-97 Créer un module de cours dans un cours de langue
Épic A · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : assistant du module, 4. Fiche du module, 10. Fiche du cours (création), 6. Séance · Dépend de : US-05, US-49, US-82, US-98

En tant qu'apprenant d'une langue, je veux tirer des cartes d'un cours écrit (un fichier, des photos de pages) dans mon cours de langue, afin de réviser une règle (les emplois des verbes en -ing) avec mes mots, sans créer un cours à part.

**Critères d'acceptation**
1. Étant donné un cours de langue, quand j'ajoute un module, alors la première étape de l'assistant demande, sous le nom du module, « Que contient-il ? », en deux cadres (maquette du 19/12, variante B) : « Des mots, des règles » (« Votre vocabulaire ou vos sujets de grammaire, pour générer les cartes. »), choisi au départ, ou « Des documents » (« Le cours à réviser, en fichier ou en photos, pour générer les cartes. ») ; tant que le module n'a ni mot ni document, le choix se change, dans l'assistant ou par la ligne « Contenu » de la fiche du module ; ensuite il est fixé, l'écran dit pourquoi, et il se lit dans « Informations ».
2. Étant donné un module « Des documents », alors sa fiche montre les documents comme dans un cours « Documents » (US-98) : « Ajouter » ouvre « Un fichier » / « Des photos » (US-82), puis « Générer » et la vérification comme pour un PDF (US-05, US-07) ; pas de mots, ni de « Ajouter des mots ».
3. Étant donné la génération d'un module « Des documents », alors une consigne propre au cours de langue écrit les cartes : l'énoncé et l'explication dans votre langue, les exemples et les réponses dans la langue apprise ; une phrase à trou n'a rien entre parenthèses : un indice en votre langue, au-dessus d'elle, dit le sens de ce qui manque (« voir un inconvénient à » ; « Would you ___ opening the window? » → « mind »), sans dire la forme ; la réponse ne se devine pas d'après le sujet du cours (le verbe, la préposition ou la forme à trouver, à parts égales) ; ses types de cartes sont ceux de ses « Réglages du module » (au départ, ceux du cours), tous au choix, sauf les quatre marches propres à un mot (reconnaissance, sens, définition, formes, US-59), qui n'y sont pas proposées.
4. Étant donné une carte générée, alors elle renvoie aussi, quand cela a du sens, une phrase dans la langue apprise qui illustre la règle (« I enjoy swimming in the sea. ») ; Strata en fabrique, sans autre appel, la dictée, la phrase à reconstruire et « À voix haute » si ces types sont cochés, comme pour un mot (US-53, US-54, US-65) ; une carte sans phrase n'en donne pas. Un exercice attend que sa carte ait été vue (la dictée donnerait la réponse de la phrase à trou), et une même phrase ne passe qu'une fois par jour ; une fois les cartes générées, seuls les exercices se choisissent encore.
5. Étant donné ces cartes en séance, alors elles se révisent avec celles des autres modules du cours (même série du jour, mêmes flammes) ; un texte dans la langue apprise a son haut-parleur (US-52) et son micro (US-96) ; l'indice prend la place de la question, sous « Complétez, à la bonne forme. » ; la vérification montre chaque carte comme la séance une fois la réponse donnée (consigne, indice, phrase complétée) ; le titre de la section, qui peut donner la réponse, n'apparaît qu'après elle ; sur l'accueil, elles se comptent à part (« 6 de documents »).
6. Étant donné le partage d'un cours (US-86), alors un module « Des documents » part avec ses cartes acceptées, comme un module de mots.
7. Étant donné la création d'un cours, alors le choix de son type le dit, avec les mêmes mots que l'assistant : « Documents » (« Un cours écrit, en PDF ou en photos, devient des cartes. ») et « Langue » (« Vos mots et vos cours de langue deviennent des cartes. », choisie par l'utilisateur le 18/12) ; le type n'est qu'un départ pour chaque module.
8. Étant donné l'acceptation, alors la consigne a été essayée sur l'exemple de l'utilisateur (emplois des verbes en -ing) et sur les photos de l'essai du 14 décembre 2026 (`import/photos-essai/`), avec le modèle « Équilibré » ; l'utilisateur juge les cartes et les phrases avant toute autre génération.
9. Étant donné le nombre de cartes, alors Paramètres et la fiche du cours disent tous deux « Cartes générées au maximum par module » (au lieu de « Cartes au plus par module »), avec une ligne d'aide : « Valeur par défaut de vos cours, pour les modules avec des documents. » dans Paramètres, « Pour les modules avec des documents. » sur la fiche du cours ; un cours qu'on n'a pas réglé suit Paramètres (30 au départ), cours de langue compris ; un module de mots prend 100 cartes au plus, sans réglage, et un nombre choisi avant sur un cours de langue ne vaut plus que pour ses documents (revient sur US-22 CA-1 et US-61 CA-5 et CA-6 ; décidé le 19/12).

Remarque : version 2, hors cahier des charges (idée de l'utilisateur du 18 décembre 2026, « verbes en -ing »), retenue pour le sprint 16. Revient sur « type du cours fixé dès le premier module » : le type du cours devient la valeur par défaut de ses modules, réglable par module (colonne de contenu sur `module`, migration rejouable). **Coût** : une génération comme pour un PDF, des réponses à peine plus longues (une phrase par carte, pas d'appel de plus) (une transcription en plus par photo, US-82 : 0,014 $ par page avec Sonnet à l'effort bas) ; une seule consigne nouvelle, versionnée par migration, essayée sur deux exemples avant de l'ouvrir ; rien n'est régénéré. Décidé le 18/12 : tous les types au choix du module sauf les marches d'un mot ; dictée, reconstruction et lecture tirées de la phrase que renvoie la carte. Énoncés et explications dans votre langue, exemples et réponses dans la langue apprise, l'une et l'autre telles que réglées sur le cours, rien de fixé en dur ; l'anglais et le français des exemples ne sont qu'une illustration (décidé le 18/12). Le choix est sur la première étape de l'assistant, avec le nom (décidé le 18/12). Maquettes : assistant, `docs/maquettes/us-97-contenu-du-module.html`, variante B ; carte en séance, `docs/maquettes/us-97-indice-de-la-carte.html`, version A ; choisies le 19/12. Première vraie génération le 19/12 sur Strata dev, Mistral Large, 26 cartes : anglais juste, autant de « -ing » que de « to » ; 3 cartes à rejeter et quelques indices qui répétaient la phrase, d'où la consigne précisée (l'indice donne seulement le sens de ce qui manque ; la phrase montre toujours la règle), pas encore essayée. Essais de la consigne le 19/12 sur une fiche de verbes en -ing photographiée : trois générations, 0,26 $ en tout, transcription comprise (0,09 $ pour les 21 cartes de la dernière) ; consigne retenue par l'utilisateur : `spikes/us97_cours_langue/consigne.md`, avec deux corrections (autant de « -ing » que de « to », traductions qui obligent à la tournure) à vérifier à la première génération dans l'application.

---

## US-98 Dire « document » plutôt que « ressource »
Épic A · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 4. Fiche du module, assistant du module, 10. Fiche du cours, 2. Paramètres · Dépend de : US-03, US-82

En tant qu'apprenant peu habitué à la technique, je veux que Strata parle de « documents » et me dise clairement ce que j'ajoute, afin de comprendre d'emblée d'où viennent mes cartes.

**Critères d'acceptation**
1. Étant donné un texte de l'application qui dit « ressource », alors il dit « document » : l'encart « Documents » de la fiche du module, « Aucun document », « 1 document », « Document ajouté », « Retirer ce document ? », l'étape « Quels documents pour ce module ? » de l'assistant, les phrases de Paramètres sur ce qui est envoyé (US-42) ; le type de cours « Ressources » devient « Documents ». Les noms dans le code et dans la base ne changent pas.
2. Étant donné « Ajouter » d'un module, alors le volet s'intitule « Ajouter un document » et dit d'abord en une ligne à quoi il sert : « Le cours à réviser : Strata en tire les cartes. » ; puis « Un fichier » (« Un PDF, un notebook ou un fichier Markdown du téléphone. ») et « Des photos » (« Les pages d'un cours imprimé, photographiées ou prises dans la galerie ; l'IA les recopie. »).
3. Étant donné l'encart vide d'un module, alors il dit ce qu'on attend : « Ajoutez le cours à réviser : un fichier ou des photos de pages. »
4. Étant donné le lecteur d'écran, alors il lit les mêmes mots.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur du 18 décembre 2026, avec US-97). « Ressource » reste le mot du cahier des charges et de l'étude de cas, figés : seule l'application change, et le backlog dit « document » pour les stories à venir. Aucun effet sur le coût de l'IA (les consignes ne changent pas). Textes validés par l'utilisateur le 19 décembre 2026.

---

## US-99 Un indice au-dessus des phrases à compléter
Épic A · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, vérification des cartes · Dépend de : US-53, US-56, US-66, US-97

En tant qu'apprenant d'une langue, je veux lire en français le sens de ce qui manque, au-dessus de la phrase, afin de trouver le mot et sa forme dans une phrase entièrement dans la langue apprise.

**Critères d'acceptation**
1. Étant donné une phrase à compléter tirée d'un sujet de grammaire, alors elle n'a plus rien entre parenthèses : un indice en votre langue est affiché au-dessus (« habiter » ; « She ___ here since 2019. » → « has lived »), à la même place et dans la même forme que pour un module de documents (US-97).
2. Étant donné une négation ou une question, alors l'indice dit tout ce qu'il faut placer, sans dire le temps : « ne pas appeler » (« He ___ yet. » → « hasn't called »), « tu, aller » (« Where ___ last summer? » → « did you go »).
3. Étant donné un sujet qui oppose des mots (« seem vs look »), alors l'indice donne ces mots, dans la langue apprise et toujours dans le même ordre : « seem ou look ».
4. Étant donné plusieurs mots justes pour un indice, alors la génération les donne tous en réponses admises (« to leave », « to go »).
5. Étant donné une réponse refusée, alors « Compter juste » (US-53 CA-4) l'ajoute aussi aux réponses admises par la carte, pour les fois suivantes, sans appel au service d'IA et sans bouton de plus ; pas si elle ressemble trop à la bonne réponse (faute de frappe : « to laeve ») : elle n'est alors comptée juste que cette fois. Pas pour une dictée, une phrase à reconstruire ni une lecture à voix haute.
6. Étant donné les cartes déjà générées, alors elles gardent leur forme et leur mémorisation ; rien n'est régénéré.
7. Étant donné la phrase à trous d'un mot (US-53), alors elle ne change pas : sa traduction est déjà au-dessus, sans parenthèses.
8. Étant donné le lecteur d'écran, alors il lit l'indice avant la phrase.
9. Étant donné un essai réel, alors un sujet de temps et un sujet qui oppose des mots donnent des cartes justes, relues par l'utilisateur.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur du 19 décembre 2026, pendant l'essai d'US-97 : l'indice plutôt que des parenthèses, pour toutes les phrases à compléter ; accepter une autre réponse juste). Revient sur US-56 CA-3 et CA-9. L'indice et son affichage viennent d'US-97 ; ici, une nouvelle version de la consigne « sujet », posée par migration. **Coût** : le même nombre d'appels, réponses à peine plus longues ; un essai d'environ 0,10 $ à confirmer. Retenir une réponse ne coûte rien.
