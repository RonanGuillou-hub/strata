# Épic A. Préparer un module

Cahier des charges, section 3.1. Exigences EF-01 à EF-05, règles RG-04 à RG-14, RG-47 et RG-48. Écrans 1 (Accueil), 2 (Modules du cours) et 3 (Module).

---

## US-01 Créer un cours
Épic A · Tranche 1 · Taille S
Exigences : EF-01 · Écran : 1. Accueil · Dépend de : T-04

En tant qu'auteur, je veux créer un cours en lui donnant un nom, afin d'y ranger les modules que j'étudie.

**Critères d'acceptation**
1. Étant donné le premier lancement, quand l'accueil s'affiche, alors il invite à créer un premier cours.
2. Étant donné l'accueil, quand j'appuie sur « + » et que je saisis un nom, alors le cours est créé et apparaît sur l'accueil.
3. Étant donné la création d'un cours, quand je remplis aussi la description et l'origine, alors elles sont enregistrées. Quand je les laisse vides, le cours est créé quand même.
4. Étant donné un cours déjà nommé « Python », quand j'en crée un autre avec le même nom, alors l'application refuse et explique pourquoi.
5. Étant donné un nom vide, quand je valide, alors le cours n'est pas créé.

---

## US-02 Créer et ordonner les modules d'un cours
Épic A · Tranche 1 · Taille M
Exigences : EF-02 · Règles : RG-05, RG-14, RG-49, RG-50 · Écran : 2. Modules du cours · Dépend de : US-01

En tant qu'auteur, je veux créer les modules de mon cours dans l'ordre où je les étudie, afin que chacun se débloque après le précédent.

**Critères d'acceptation**
1. Étant donné un cours, quand je crée un module, alors il s'ajoute à la fin de la liste, à l'état « en préparation ». Son nom est obligatoire et unique dans le cours, sans tenir compte des majuscules ni des espaces ; un nom déjà pris est refusé, avec l'explication.
2. Étant donné un cours, tant que son premier module est « en préparation », alors ce premier module est débloqué et les suivants sont bloqués, y compris après un changement d'ordre.
3. Étant donné un module « en préparation », quand je le renomme depuis sa fiche ou que je le glisse à une autre place, alors la modification est enregistrée. Il ne peut pas passer avant un module « généré » ou « validé ». Pendant le glissement, la ligne du module, en marine transparente, suit le doigt, et une ligne marine montre où elle tombera ; cette ligne n'apparaît qu'aux places permises.
4. Étant donné un module « généré » ou « validé », quand j'ouvre la liste, alors il n'a pas de poignée de déplacement, et sa fiche ne permet pas de le renommer.
5. Étant donné un module, quand je cherche à le supprimer, alors aucune action ne le permet (RG-14).
6. Étant donné l'accueil, quand je touche un cours, alors la liste de ses modules s'ouvre ; quand je touche un module, alors sa fiche s'ouvre.
7. Étant donné la liste des modules, quand elle s'affiche, alors chaque ligne montre : à gauche, une bande de couleur selon l'état de préparation (gris en préparation, ambre généré, vert validé) ; puis la poignée de déplacement si le module est en préparation, sinon l'icône de sa progression (cadenas : bloqué ; flèches circulaires : débloqué ; trophée vert : maîtrisé ; trophée orange : à consolider) ; le nom et, s'il y en a, le nombre de cartes (« 18 cartes à vérifier » pour un module généré) ; à droite, une flèche d'ouverture. Le bouton « + », sans texte, ajoute un module.

Maquette validée par l'utilisateur le 24 novembre 2026 (version 5), après quatre tours : pas de numéro d'ordre ni de texte sur le bouton « + », pas de mode « Réorganiser » ni de menu sur la ligne (renommer se fait dans la fiche), pas de geste de glissement latéral (archiver : V2-04 ; générer reste un bouton de l'écran « Module »). Le 25 novembre, après l'essai sur le téléphone, le glisser-déposer standard (trou peu visible, fond blanc sous la carte) a été remplacé par la carte marine transparente et la ligne de dépôt.

---

## US-03 Ajouter une ressource à un module
Épic A · Tranche 1 · Taille L
Exigences : EF-03 · Règles : RG-04, RG-05, RG-07 · Décisions : DT-05, DT-06 · Écran : 3. Module · Dépend de : US-02, T-06, T-07

En tant qu'auteur, je veux ajouter à un module un PDF ou un notebook choisi dans mon espace de stockage en ligne, afin que les cartes soient générées à partir de mes cours.

**Critères d'acceptation**
1. Étant donné un module « en préparation », quand j'appuie sur « Ajouter une ressource », alors le sélecteur de fichiers d'Android s'ouvre et je peux choisir un fichier dans OneDrive.
2. Étant donné un PDF contenant du texte, quand je le choisis, alors la ressource est ajoutée au module, et son texte est découpé en sections d'après ses titres.
3. Étant donné un notebook, quand je le choisis, alors la ressource est ajoutée, et ses sections suivent ses titres.
4. Étant donné un fichier dans un autre format, quand je le choisis, alors l'application refuse l'ajout et indique les formats acceptés.
5. Étant donné un PDF scanné ou imprimé sous forme d'image, quand je le choisis, alors l'application refuse l'ajout et explique pourquoi.
6. Étant donné un module « généré », quand je l'ouvre, alors le bouton « Ajouter une ressource » n'apparaît pas (RG-06).

---

## US-04 Voir et retirer les ressources d'un module
Épic A · Tranche 2 · Taille S
Exigences : EF-04 · Règles : RG-05, RG-06 · Écran : 3. Module · Dépend de : US-03

En tant qu'auteur, je veux voir les ressources d'un module et en retirer une, afin de corriger une erreur avant la génération.

**Critères d'acceptation**
1. Étant donné un module, quand je l'ouvre, alors je vois la liste de ses ressources, avec leur nom et leur type.
2. Étant donné un module « en préparation », quand je retire une ressource, alors elle disparaît de la liste et n'est pas utilisée pour la génération.
3. Étant donné un module « généré », quand je l'ouvre, alors le bouton « Retirer » n'apparaît pas.

---

## US-05 Générer les cartes d'un module
Épic A · Tranche 1 · Taille L
Exigences : EF-05, EF-26, ENF-04, ENF-07 · Règles : RG-01, RG-06 à RG-08, RG-11 à RG-13, RG-45, RG-47, RG-48 · Décisions : DT-07 · Écran : 3. Module · Dépend de : US-03, US-21, US-22, T-09

En tant qu'auteur, je veux lancer la génération des cartes d'un module, afin d'obtenir des cartes à vérifier sans les écrire moi-même.

**Critères d'acceptation**
1. Étant donné un module « en préparation » avec au moins une ressource et une clé d'accès enregistrée, quand j'appuie sur « Générer les cartes », alors l'application montre qu'elle travaille pendant toute la génération (ENF-04).
2. Étant donné une génération réussie, quand elle se termine, alors le module passe à « généré », ses cartes sont prêtes à vérifier, et le bouton « Vérifier les cartes » apparaît.
3. Étant donné les cartes générées, quand on les examine, alors chacune a un type (QCM ou question ouverte, RG-01), est rattachée à la section d'où elle vient, rédigée en français avec les termes techniques du cours dans leur langue, porte un palier proposé et un éclaircissement, et est liée à la génération qui l'a produite, avec le modèle utilisé (RG-07, RG-08, RG-11, RG-47, RG-48).
4. Étant donné le plafond réglé dans les paramètres (30 au départ, US-22), quand le service produit davantage de cartes, alors l'application ne garde que les premières, jusqu'au plafond (RG-12) : le plafond est imposé par le code, pas seulement demandé dans la consigne. Un plafond changé après coup ne touche pas les modules déjà générés, qui gardent leurs cartes (RG-45 ; critère venu d'US-22).
5. Étant donné un module sans ressource, quand je l'ouvre, alors la génération ne peut pas être lancée.
6. Étant donné une absence de connexion, un service indisponible, ou une clé absente ou refusée, quand je lance la génération, alors un message clair l'explique, et le module reste « en préparation ». Sans clé, le message renvoie vers les paramètres.
7. Étant donné une génération interrompue (application fermée), quand je rouvre le module, alors les cartes déjà produites sont effacées, et le module est « en préparation », prêt à relancer.
8. Étant donné une carte générée qui échoue à un contrôle automatique (QCM sans quatre propositions ou dont la réponse n'est pas l'une d'elles, section inconnue), quand la génération se termine, alors elle est écartée avant la vérification.

Remarque : enseignements de T-09 (`docs/spikes/T-09-consigne.md`). Les colonnes `palier`, `palier_corrige` et `eclaircissement` de la table `carte` arrivent par une mise à jour du schéma (T-04 CA-4), puis `docs/donnees.json` est réexporté du cahier des charges 0.24. La génération envoie la consigne en vigueur, la liste des motifs de rejet, les leçons des modules vérifiés (US-06), le plafond et les sections. Une réponse du service en plusieurs morceaux (réflexion, puis texte) ne garde que le texte ; un libellé « En savoir plus : » répété en tête de l'éclaircissement est retiré ; après une limite de débit (erreur 429), l'application réessaie. La génération appelle le service du fournisseur de la clé enregistrée, Claude ou Mistral (US-21), par le point d'accès unique (DT-07).

---

## US-06 Tenir compte des rejets passés et écarter les doublons
Épic A · Tranche 2 · Taille M
Exigences : EF-05 · Règles : RG-09, RG-10 · Décisions : DT-13 · Dépend de : US-05, US-10

En tant qu'auteur, je veux que la génération apprenne de mes rejets et écarte les cartes en double, afin d'avoir moins de cartes à rejeter au fil des modules.

**Critères d'acceptation**
1. Étant donné des cartes rejetées dans les modules précédents du cours, quand je génère un nouveau module, alors la consigne envoyée contient leurs motifs de rejet, des exemples de cartes acceptées et les paliers corrigés.
2. Étant donné une carte générée dont la question est très proche d'une carte déjà présente dans le cours, quand la génération se termine, alors cette carte est écartée avant la vérification (seuil de 0,6, réglé par T-09, DT-13).
3. Étant donné une carte écartée comme doublon, quand on consulte la génération, alors elle est enregistrée comme écartée, et elle n'apparaît pas dans les cartes à vérifier.

Remarque : cette story vient du même besoin que US-05 (EF-05), coupé en deux. La génération de base apporte déjà de la valeur ; l'apprentissage des rejets et le tri des doublons l'améliorent ensuite.
