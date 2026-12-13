# Épic 0. Socle technique

Objectif : un squelette qui marche, c'est-à-dire l'application vide installée sur le téléphone, avec ses tests, sa base de données et l'intégration continue. Il lève aussi les trois incertitudes qui pourraient changer les stories : l'import OneDrive, la lecture des PDF et la consigne de génération.

Limite : on construit seulement ce qu'il faut pour livrer US-01 avec ses tests, et le reste viendra avec les stories.

Ordre : T-01 à T-07, puis T-09. T-08 (FSRS) se fait plus tard, juste avant l'épic C.

---

## T-01 Environnement de développement
Épic 0 · Taille M
Décisions : DT-02, DT-03 · Dépend de : rien

**Objectif.** Installer Flutter et Android SDK dans Ubuntu (WSL), relier le téléphone par le débogage sans fil, et développer dans VS Code connecté à WSL.

**Critères d'acceptation**
1. Étant donné le téléphone (Android 13 ou plus récent) et le PC sur le même Wi-Fi, quand on associe le téléphone par le débogage sans fil, alors la commande `adb devices` le voit depuis Ubuntu.
2. Étant donné une application Flutter vide, quand on la lance, alors elle s'installe et s'affiche sur le téléphone.
3. Étant donné l'application lancée, quand on modifie un texte dans le code, alors la modification apparaît sur le téléphone en quelques secondes, sans réinstaller l'application.
4. Étant donné un redémarrage du téléphone ou du PC, quand on suit la procédure écrite dans `docs/environnement.md`, alors la liaison se rétablit en moins de 5 minutes.
5. Étant donné VS Code connecté à WSL, quand on appuie sur F5, alors l'application se lance sur le téléphone.

Repli : si le critère 1 ou 4 ne tient pas, passer au câble USB avec `usbipd-win`, et noter pourquoi.

---

## T-02 Projet Flutter et thème Strata
Épic 0 · Taille S
Décisions : DT-02 · Exigences : ENF-05, ENF-06 · Dépend de : T-01

**Objectif.** Créer le projet avec sa structure en couches (données, règles, écrans), l'analyse automatique du code, et le thème du design system Strata, qui suit la charte « Strata – Identité visuelle (logo et charte) ».

**Critères d'acceptation**
1. Étant donné le projet, quand on lance l'analyse du code (`flutter analyze`), alors elle ne signale aucun problème.
2. Étant donné l'écran d'accueil vide, quand il s'affiche, alors il reprend les couleurs du design system (fond FFFFFF, texte 333333, couleur principale marine 001749, accent ambre FFB000, réussite vert vif 2BB34A), ses polices (Didact Gothic pour les titres, Atkinson Hyperlegible pour le texte) et le logo retenu.
3. Étant donné le téléphone sans connexion, quand l'application démarre, alors les polices s'affichent quand même : elles sont incluses dans l'application, pas téléchargées (ENF-01).
4. Étant donné l'application, quand elle s'affiche, alors tous ses textes sont en français (ENF-06).
5. Étant donné l'application installée, quand on regarde l'écran d'accueil du téléphone, alors son icône est la toque et les strates au centre d'une tuile blanche, sans texte (fond vert retiré le 24 novembre 2026, à la demande de l'utilisateur).

Le logo retenu est celui du cahier des charges : toque ambre sur trois strates marine, suivie du mot « Strata » (PNG 622 × 190, `iFastLearn/identite/strata-logo-retenu-*.png`). L'icône, choisie par l'utilisateur le 23 novembre 2026 sur tuile verte (`iFastLearn/identite/strata-bouton-application.svg`, vectoriel), passe sur tuile blanche le 24 novembre 2026 : l'avant-plan `assets/icone/strata-icone-avant-plan.svg` est gardé à sa taille, car Android rogne le tiers extérieur de l'icône. Century Gothic, police de la charte, est remplacée par Didact Gothic, libre : une police commerciale ne peut pas être incluse dans l'application.

---

## T-03 Framework de tests
Épic 0 · Taille M
Dépend de : T-02

**Objectif.** Mettre en place les trois sortes de tests (unitaire, d'écran, de bout en bout), avec une convention qui relie chaque test au critère d'acceptation qu'il couvre.

**Critères d'acceptation**
1. Étant donné un test unitaire, un test d'écran et un test de bout en bout d'exemple, quand on les lance, alors ils passent tous les trois.
2. Étant donné la convention de nommage (référence de la story et du critère, par exemple `US-12 CA-2`), quand on cherche une référence dans le code des tests, alors on trouve le ou les tests qui la couvrent.
3. Étant donné le projet, quand on lance une seule commande, alors elle exécute les tests unitaires et d'écran et affiche la couverture du code.
4. Étant donné le téléphone relié, quand on lance les tests de bout en bout, alors ils s'exécutent sur le téléphone.

---

## T-04 Base de données SQLite
Épic 0 · Taille M
Décisions : DT-10, DT-11 · Données : partie 6 du cahier des charges · Exigences : ENF-02, ENF-03 · Dépend de : T-03

**Objectif.** Créer la base avec les 14 tables du dictionnaire de données, selon les conventions de la section 6.2, et préparer la façon de la faire évoluer sans perdre de données.

**Critères d'acceptation**
1. Étant donné une installation neuve, quand l'application démarre, alors la base est créée avec les 14 tables, leurs champs et leurs identifiants externes.
2. Étant donné une ligne ajoutée dans une table, quand on la relit, alors `date_creation` est remplie automatiquement, en temps universel (DT-10).
3. Étant donné une installation neuve, quand la base est créée, alors les tables de référence (types de ressource, types de carte, motifs de rejet) contiennent leurs valeurs de départ, et la table `parametres` sa ligne unique (plafond de 30 cartes, RG-44). La table `consigne` reste vide : sa première valeur vient de T-09.
4. Étant donné une base existante et une nouvelle version du schéma, quand l'application démarre, alors la base est mise à jour sans perte de données.
5. Étant donné une écriture interrompue (application fermée brutalement), quand l'application redémarre, alors la base est intacte (ENF-03).
6. Étant donné les tests de bout en bout ou la version de développement, quand ils écrivent dans la base, alors la base de la version d'usage réel n'est pas touchée : la version de développement est une application à part (« Strata dev »), et les tests de bout en bout ont leur propre base, recréée à chaque lancement.

À consigner : la bibliothèque SQLite retenue, en DT-15 (point ouvert PO-02).

---

## T-05 Intégration continue
Épic 0 · Taille S
Dépend de : T-03

**Objectif.** Lancer automatiquement les tests à chaque envoi sur GitHub, avec GitHub Actions.

**Critères d'acceptation**
1. Étant donné un envoi sur la branche `main`, quand GitHub le reçoit, alors l'analyse du code et les tests unitaires et d'écran se lancent automatiquement.
2. Étant donné un test qui échoue, quand l'intégration continue se termine, alors GitHub l'affiche en échec et nomme le test.
3. Étant donné le dépôt, quand on ouvre sa page sur GitHub, alors un badge indique si les derniers tests sont passés.

Les tests de bout en bout restent lancés à la main sur le téléphone (point ouvert PO-03).

---

## T-06 Spike : import d'un fichier OneDrive
Épic 0 · Taille S · Durée limitée : 1 jour
Décisions : DT-05 · Dépend de : T-01

**Question.** Depuis l'application, le sélecteur de fichiers d'Android permet-il de choisir un PDF ou un notebook rangé dans OneDrive, et de lire son contenu ?

**Critères d'acceptation**
1. Étant donné l'application OneDrive installée sur le téléphone, quand on ouvre le sélecteur de fichiers depuis un prototype, alors OneDrive apparaît parmi les emplacements.
2. Étant donné un PDF présent seulement dans OneDrive (pas encore téléchargé), quand on le choisit, alors le prototype lit son contenu.
3. Étant donné la fin de la journée prévue, quand le spike s'arrête, alors une conclusion est écrite dans `docs/spikes/T-06-onedrive.md` : solution retenue ou solution de repli, et effets sur US-03.
4. Étant donné la conclusion, quand elle est acceptée, alors DT-05 passe de « À vérifier » à « Décidé » dans le cahier des charges.

Le code du prototype est jetable : il n'entre pas dans l'application.

---

## T-07 Spike : lecture du texte d'un PDF et d'un notebook
Épic 0 · Taille S · Durée limitée : 1 jour
Décisions : DT-06 · Règles : RG-04, RG-07 · Dépend de : T-01

**Question.** Une bibliothèque Dart extrait-elle le texte d'un vrai PDF de cours, et peut-on le découper en sections d'après ses titres ?

**Critères d'acceptation**
1. Étant donné 3 PDF d'un cours écrit, quand on en extrait le texte, alors le texte obtenu est lisible et dans le bon ordre.
2. Étant donné ces 3 PDF, quand on les découpe d'après leurs titres, alors les sections obtenues correspondent aux titres du document.
3. Étant donné un PDF scanné (sans texte), quand on tente l'extraction, alors le prototype détecte qu'il n'y a pas de texte exploitable.
4. Étant donné un notebook, quand on le lit cellule par cellule, alors on retrouve ses sections d'après ses titres.
5. Étant donné la fin de la journée prévue, quand le spike s'arrête, alors une conclusion est écrite dans `docs/spikes/T-07-pdf.md`, et DT-06 est mis à jour.

---

## T-08 Intégration de FSRS
Épic 0 · Taille S
Décisions : DT-09, DT-10 · Règles : RG-28, RG-29, RG-34 · Dépend de : T-04 · Placée juste avant l'épic C

**Objectif.** Intégrer le paquet `fsrs` 2.0.1 derrière un point d'accès unique, avec la correspondance des notes.

**Critères d'acceptation**
1. Étant donné une carte jugée par l'apprenant, quand il donne ★, ★★, ★★★ ou ★★★★, alors FSRS reçoit respectivement « à revoir », « difficile », « bien » ou « facile ».
2. Étant donné un QCM, quand la réponse est juste, alors FSRS reçoit « bien » ; quand elle est fausse, il reçoit « à revoir » (point ouvert PO-01).
3. Étant donné une carte, quand elle reçoit une note meilleure, alors sa prochaine révision est plus lointaine (RG-29).
4. Étant donné une révision, quand l'échéance est calculée, alors elle est enregistrée en temps universel, et l'intervalle se calcule par `date_echeance − date_revision` (DT-09, DT-10).
5. Étant donné une séance par jour, quand une carte est notée, alors elle ne revient jamais le jour même : FSRS n'a pas d'étapes dans la journée ; une carte nouvelle juste revient dans 3 jours, une fausse le lendemain, et une carte ratée revient le lendemain, en réapprentissage (DT-09).
6. Étant donné une carte juste (QCM juste, ou ★★ à ★★★★), quand sa prochaine révision est calculée, alors elle tombe au plus tôt deux jours plus tard, même si FSRS prévoit le lendemain (« Hésitant ») ; une carte fausse revient le lendemain.

Remarque : CA-5 ajouté le 30 novembre 2026, à l'essai d'US-26 : avec les étapes par défaut de FSRS (1 et 10 minutes), ramenées au lendemain par la règle « une carte révisée aujourd'hui revient au plus tôt demain », une carte juste revenait demain comme une carte fausse. CA-6 ajouté le 1er décembre 2026, à l'essai suivant (décision de l'utilisateur) : une carte « Hésitant » annonçait encore « demain ».

---

## T-09 Prototype de la consigne de génération
Épic 0 · Taille M · Durée limitée : 2 jours
Décisions : DT-07, DT-08, DT-13 · Règles : RG-08 à RG-13 · Critère de réussite : C2 · Dépend de : T-07

**Objectif.** Régler, avec un prototype Python jetable, la consigne envoyée au service d'intelligence artificielle, avant de coder la génération dans l'application (US-05).

**Critères d'acceptation**
1. Étant donné 2 modules réels d'un cours écrit, quand le prototype génère leurs cartes, alors les cartes respectent le plafond de 30 et mêlent QCM et questions ouvertes (RG-12, RG-13).
2. Étant donné les cartes générées, quand l'auteur les vérifie à la main, alors la part de cartes acceptées est mesurée. Elle doit approcher la cible de C2 : au moins 80 %.
3. Étant donné des cartes de sens très proche, quand on les compare, alors le seuil de détection des doublons est réglé (DT-13).
4. Étant donné la fin du prototype, quand il s'arrête, alors la consigne retenue est enregistrée comme première valeur de la table `consigne` par une mise à jour du schéma de la base (sans perte de données, T-04 CA-4), et ses résultats sont écrits dans `docs/spikes/T-09-consigne.md`. Les règles des motifs de rejet (`motif_rejet.regle_consigne`, texte provisoire posé par T-04) sont affinées de la même façon.

Le prototype n'est pas livré (DT-08).

---

## T-10 Écran de lancement
Épic 0 · Taille S
Exigences : ENF-04 · Dépend de : T-02, T-04

**Objectif.** Au lancement, montrer la marque Strata (logo et « Apprendre par étapes ») pendant l'ouverture de la base, puis l'accueil. Demandé par l'utilisateur le 23 novembre 2026.

Android 12 et plus imposent leur propre écran de démarrage (icône centrée sur une couleur de fond) : l'écran de lancement de Strata est dessiné par l'application juste après lui.

**Critères d'acceptation**
1. Étant donné l'application fermée, quand je la lance, alors l'écran de démarrage d'Android montre l'icône de l'application sur fond blanc, puis l'écran de lancement garde la toque à la même place et à la même taille, et fait apparaître dessous le nom « Strata » et « Apprendre par étapes », centrés, aux couleurs et polices de la charte (maquette validée, variante A « Continuité »). Le lecteur d'écran lit « Strata. Apprendre par étapes. »
2. Étant donné la base ouverte, quand l'écran de lancement est affiché depuis au moins une demi-seconde, alors l'accueil s'affiche par un fondu de 250 ms (sans fondu si le téléphone supprime les animations) ; l'écran ne dure jamais plus longtemps que l'ouverture de la base, à cette demi-seconde près (ENF-04).
3. Étant donné un téléphone à haute densité d'écran, quand l'écran de lancement s'affiche, alors le logo est net : images du logo retenu affichées à leur taille réelle ou plus petites (toque tirée de l'icône de 1024 px, nom « Strata » de 135 × 44 dp découpé dans le logo retenu).
4. Étant donné une base qui ne s'ouvre pas (mémoire pleine, fichier abîmé), quand le lancement échoue, alors l'écran montre « Impossible d'ouvrir vos cours », dit que les cours ne sont pas effacés et propose « Réessayer » dans la barre fixée en bas ; « Réessayer » relance l'ouverture ; aucune donnée n'est effacée ni recréée. Le message est annoncé par le lecteur d'écran.
5. Étant donné une ouverture de la base qui dure plus de 1,5 s (mise à jour du schéma, gros volume), quand ce délai est passé, alors une barre de progression fine apparaît sous la devise, sans texte, étiquetée « Ouverture de vos cours » pour le lecteur d'écran.
6. Étant donné le premier lancement (aucun cours), quand l'accueil s'affiche, alors il reprend la toque, le nom et la devise à la même place que l'écran de lancement, et seuls l'invitation à créer un premier cours, la roue dentée et le bouton « + » apparaissent (US-01 CA-1).

Maquette : `docs/maquettes/ecran-lancement.html` et `.pdf` (version 2, validée le 26 novembre 2026). Le fond de l'écran d'Android n'est pas imposé quand le téléphone est en mode sombre (décision du 26 novembre 2026, à revoir si l'essai montre un écran noir).

## T-11 Signer la version de diffusion
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-01

**Objectif.** Une version que d'autres peuvent installer et mettre à jour : signée par une clé qui n'appartient qu'à Strata, avec un numéro qui monte à chaque envoi. Aujourd'hui, la version d'usage réel est signée par la clé de débogage.

**Critères d'acceptation**
1. Étant donné la construction de la version d'usage réel (`flutter build apk --release`), alors elle est signée par la clé de signature de Strata (keystore) ; la clé et ses mots de passe sont lus dans `android/key.properties`, hors du dépôt (`.gitignore`) ; sans ce fichier, la construction s'arrête avec un message qui dit quoi faire (jamais de repli silencieux sur la clé de débogage).
2. Étant donné la clé créée, alors une copie de secours est rangée hors du PC (avec ses mots de passe), et le README dit où, sans donner les mots de passe : perdue, aucune mise à jour ne pourrait plus être installée par-dessus.
3. Étant donné un envoi aux testeurs, alors le numéro de version (`version:` de `pubspec.yaml`, `1.0.0+1` aujourd'hui) monte : le nombre après « + » à chaque envoi, le numéro lisible à chaque sprint.
4. Étant donné la version « Strata dev » (suffixe `.debug`), alors elle reste signée par la clé de débogage et s'installe toujours à côté de « Strata ».
5. Étant donné « Strata » déjà installé sur le Galaxy, signé par la clé de débogage, quand on passe à la version signée, alors la procédure du README est suivie pas à pas : sauvegarde (US-34), désinstallation, installation de la version signée, restauration ; les données sont retrouvées (cours, cartes, séances), et la clé d'accès est ressaisie (elle n'est pas dans la sauvegarde).

Remarque : version 2, hors cahier des charges ; préparation de la diffusion à des testeurs (décision de l'utilisateur, 4 décembre 2026). Android refuse d'installer une application par-dessus une autre signée par une autre clé : d'où CA-5.

## T-12 Distribuer aux testeurs par Firebase App Distribution
Épic 0 · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-11

**Objectif.** Envoyer une version signée aux testeurs d'une commande ; ils l'installent depuis une invitation par e-mail et sont prévenus des versions suivantes.

**Critères d'acceptation**
1. Étant donné un projet Firebase « Strata » (compte Google de l'utilisateur), quand on lance la commande d'envoi (script `scripts/diffuser.sh` du dépôt, avec les autres scripts), alors l'APK signé (T-11) est construit puis envoyé, avec des notes de version tirées d'un fichier texte, au groupe de testeurs « proches ».
2. Étant donné un testeur invité par son adresse, quand il ouvre l'invitation sur son téléphone, alors il installe l'application « App Tester » de Firebase, puis Strata ; une version suivante lui est annoncée par un e-mail de Firebase.
3. Étant donné la notice des testeurs (`docs/testeurs.md`, une page, exportable en PDF), alors elle dit : comment installer (avec l'autorisation d'installer depuis App Tester), Android 13 ou plus récent, comment saisir la clé d'accès reçue de l'utilisateur, le parcours en cinq étapes (cours, ressource, génération, vérification, séance), comment signaler un problème (US-41), et que les ressources sont envoyées au service d'IA (US-42).
4. Étant donné le README, alors il décrit la procédure d'envoi : monter le numéro (T-11 CA-3), écrire les notes, lancer le script, vérifier l'arrivée sur un téléphone.
5. Étant donné l'outil `firebase` en ligne de commande, alors il est installé sans droits d'administrateur (pas de sudo dans WSL) et sa version est notée dans le README.

Remarque : version 2, hors cahier des charges. Firebase retenu par l'utilisateur le 4 décembre 2026 (gratuit, invitation par e-mail, mises à jour annoncées) plutôt qu'un APK envoyé à la main. La clé d'accès des testeurs : une clé par testeur, créée par l'utilisateur dans un espace de travail « Testeurs » de la console du service, avec une limite de dépense mensuelle (hypothèse non contredite, 4 décembre 2026). L'iPhone d'un testeur n'est pas couvert (pas de Mac). CA-2 réécrit le 4 décembre 2026, à l'envoi de la 1.0.0 (4) : l'e-mail arrive, App Tester n'envoie pas de notification (la documentation de Firebase n'annonce les versions que par e-mail) ; l'e-mail suffit (décision de l'utilisateur). Une alerte dans Strata à l'ouverture demanderait une story.

## T-13 Recevoir un rapport de chaque plantage
Épic 0 · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-12

**Objectif.** Savoir qu'une erreur imprévue est arrivée chez un testeur, et où, sans qu'il ait à le raconter.

**Critères d'acceptation**
1. Étant donné une erreur imprévue (Dart ou Android) dans la version signée, alors un rapport arrive dans la console Firebase Crashlytics du projet « Strata » : erreur, pile d'appels, écran ouvert, version de l'application et d'Android, modèle du téléphone.
2. Étant donné un rapport, alors il ne contient ni le contenu des cours (ressources, sections, cartes, réponses), ni la clé d'accès, ni l'adresse du testeur ; un test le vérifie sur les données ajoutées au rapport.
3. Étant donné « Strata dev » et les tests, alors rien n'est envoyé (collecte désactivée hors de la version signée).
4. Étant donné l'intégration continue sur GitHub, alors la construction et les tests passent toujours (fichier de configuration Firebase présent ou remplacé dans la CI).
5. Étant donné une erreur provoquée exprès (réglage d'essai seulement, `--dart-define=STRATA_PLANTAGE_ESSAI=1`), quand on l'essaie sur le Galaxy, alors le rapport apparaît dans la console.

Remarque : version 2, hors cahier des charges. Crashlytics plutôt que Sentry : même console que la distribution (T-12), gratuit.

## T-14 Essayer une mise à jour de bout en bout
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-12, T-13

**Objectif.** Vérifier, avant d'inviter les testeurs, qu'une mise à jour par Firebase garde toutes les données.

**Critères d'acceptation**
1. Étant donné la version N installée par App Tester sur un téléphone d'essai, avec un cours, des cartes vérifiées et une séance faite, quand la version N+1 est envoyée et installée par App Tester, alors tout est retrouvé : cours, cartes, séances, réglages, clé d'accès, rappel du matin.
2. Étant donné la version N+1, quand elle porte une mise à jour du schéma de la base, alors elle est appliquée au démarrage sans perte (si le sprint n'en a pas, essai fait avec la migration vers la version 10 d'US-39).
3. Étant donné l'essai, alors son déroulé et son résultat sont notés dans le README (procédure d'envoi, T-12 CA-4).

Remarque : version 2, hors cahier des charges ; téléphone d'essai : le Galaxy, avec « Strata » installé par App Tester après T-11 CA-5.

## T-15 Rendre fiables les tests de la sauvegarde
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : US-34

**Objectif.** Que `test/ecrans/sauvegarde_test.dart` donne toujours le même verdict : aujourd'hui, un test y échoue de temps en temps sur la suite complète (US-34 CA-4), alors qu'il passe seul et à la relance ; un test instable cache les vraies régressions.

**Critères d'acceptation**
1. Étant donné le test qui échoue, alors la cause est trouvée et écrite dans la remarque (attente fondée sur un délai, état partagé entre tests, fichier temporaire commun, horloge…), puis corrigée à la source, sans augmenter un délai d'attente ni relancer le test automatiquement.
2. Étant donné la cause trouvée, alors la preuve en est faite : en réduisant l'attente, l'ancien code fait échouer les tests, et l'attente sur un état de l'écran les fait passer ; la suite complète passe. (Réécrit le 5 décembre 2026 : 20 passages de la suite ne prouvaient rien sur un défaut aussi rare, décision de l'utilisateur.)
3. Étant donné les autres tests d'écran qui suivent la même façon d'attendre, alors ils sont corrigés de la même manière s'ils ont le même défaut.

Remarque : version 2, hors cahier des charges. Relevé pendant T-11 (4 décembre 2026) et reporté à la revue du sprint 6. À faire en premier dans le sprint 7 : un test instable brouille le verdict des stories qui suivent. Codage (5 décembre 2026) : cause, une attente de durée fixe (1 s dans `sauvegarde_test.dart`, 0,4 et 0,6 s dans `generation_test.dart` et `assistant_test.dart`, 0,1 s dans `verification_test.dart`) que de vraies lectures et écritures de fichiers dépassaient sur un PC chargé ; remplacée par `attendreQue` (`test/aides/ecrans.dart`), qui attend un état de l'écran et échoue au bout de 15 s en disant ce qu'il attendait. Avec l'attente ramenée à 1 ms, l'ancien code faisait échouer 4 tests de la sauvegarde. Suite complète : un échec non identifié sur le premier passage, lancé pendant l'arrêt d'une autre série de tests, puis deux passages sans échec ; à surveiller. Le 5 décembre, pendant US-39 : `US-34 CA-2 « Sauvegarder »` a de nouveau échoué sur la suite complète, après 15 s d'attente sans que la copie aboutisse : la cause n'est pas une lenteur mais un blocage, encore à trouver (suivi au tableau « À reporter à la prochaine revue »).

## T-16 Spike : un module vivant, qui reçoit des cartes au fil de l'eau
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : US-05, US-10, US-17

**Objectif.** Décider comment un module peut rester ouvert et recevoir des cartes une à une (un mot saisi, un texte partagé depuis une autre application), sans casser les états de préparation (en préparation, généré, validé), le déblocage ni la rétention. Le lot « langue » (cartes de traduction à partir d'un mot saisi) et l'idée « Partager vers Strata » en dépendent ; ce spike livre une réponse, pas une fonction.

**Critères d'acceptation**
1. Étant donné les idées V2-07, V2-10 et V2-29 et le lot « langue », alors une note compare au moins deux façons de faire (par exemple : un type de module « ouvert » à part ; ou un module validé qui accepte des cartes ajoutées, chacune vérifiée à son arrivée) selon : les états et leurs étiquettes, la vérification des cartes, le déblocage, la jauge de rétention, le quota de cartes nouvelles, la sauvegarde.
2. Étant donné la note, alors elle recommande une façon, dit ce qu'elle change dans le schéma de la base, et propose les stories du lot « langue » avec leur taille.
3. Étant donné la note, alors elle est relue avec l'utilisateur et rangée dans `docs/` du dépôt (`docs/module-vivant.md`) ; les stories proposées entrent au backlog seulement après son accord.

Remarque : version 2, hors cahier des charges. Idées retenues après le sprint 6 (4 décembre 2026) : le lot « langue » demande un module ouvert et un flux limité par le quota de cartes nouvelles. Durée bornée : une demi-journée. Aucun code livré, sauf un essai jetable si une question technique le demande. Note relue et acceptée le 7 décembre 2026 (`docs/module-vivant.md`) : pas de type de cours « langue » ; un module validé reçoit des apports (carte écrite à la main, mots), et le cours porte une langue apprise ; stories T-17, US-46 réécrite, US-49 à US-58 (deux relectures du même jour : types de cartes, réglages du cours, échelle du mot, rythme et coût).

## T-17 Ouvrir un module validé aux apports
Épic 0 · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-16, US-10, US-17

**Objectif.** Poser la base commune décidée par T-16 (`docs/module-vivant.md`) : un module validé reçoit des cartes sans repasser en préparation, sans fausser sa rétention ni son état. US-46 (carte écrite à la main) et le lot « langue » (US-50, US-51) s'appuient dessus.

**Critères d'acceptation**
1. Étant donné la mise à jour du schéma (version 12), alors `carte.ressource_id` et `carte.generation_id` deviennent facultatifs, et la nouvelle colonne `carte.origine` (`generation` ou `main`, `generation` par défaut) est obligatoire ; les cartes existantes gardent tout ce qu'elles avaient, recopiées à l'identique.
2. Étant donné la mise à jour, alors `type_ressource` reçoit la colonne `apport` (booléen) et la ligne `mot` (sans sections, `apport` vrai) ; `docs/donnees.json` les décrit. Les réglages d'un cours de langue viennent avec US-49 et US-57.
3. Étant donné un module validé, alors une ressource d'un type `apport` y est acceptée ; un fichier (PDF, notebook, Markdown) est toujours refusé (RG-06, `ModuleFige`).
4. Étant donné un module dont des cartes n'ont jamais été vues, alors « à consolider » se juge sur ses seules cartes vues : une carte nouvelle n'est pas un oubli. La jauge de rétention reste calculée sur toutes les cartes (US-28).
5. Étant donné un module maîtrisé qui reçoit au moins une carte acceptée, alors il redevient débloqué : une ligne au journal des changements d'état, sans feu d'artifice ni médaillon ; le module suivant reste débloqué.
6. Étant donné une sauvegarde faite avant la version 12, alors sa restauration passe par la mise à jour et rend les mêmes cartes (US-34).
7. Étant donné une génération terminée, quel que soit le service d'IA, alors elle enregistre les jetons envoyés et reçus (`generation.jetons_entree`, `generation.jetons_sortie`, lus dans la réponse) ; ils sont vides pour les générations d'avant la version 12.

Remarque : version 2, hors cahier des charges (décision du 7 décembre 2026, T-16). Aucun écran : les écrans viennent avec US-46, US-49 à US-51. CA-7 mesure le coût d'une génération au lieu de l'estimer (`docs/module-vivant.md`, section 7), pour l'essai réel d'US-51. SQLite ne rend pas une colonne facultative : la table `carte` est recréée et recopiée dans la transaction de la mise à jour. Pour essayer CA-5 sur le téléphone : un module maîtrisé de « Strata dev », puis une carte ajoutée à la main (US-46). Lexique : apport.

## T-18 Rendre fiables les tests qui comparent une date à l'heure du système
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-15, T-04

**Objectif.** Ôter le dernier risque d'échec rare relevé par T-15 : des tests comparent une date à l'heure du système (`DateTime.now()`) avec une marge de 1 s à 1 min, qu'un saut de l'horloge de WSL peut dépasser. Et dire clairement à l'apprenant pourquoi Strata ne s'ouvre pas quand sa base vient d'une version plus récente (T-04 CA-4).

**Critères d'acceptation**
1. Étant donné les tests de `base_test.dart` et `cle_acces_test.dart` qui comparent une date à l'heure du système, alors ils comparent à des bornes lues juste avant et juste après l'action, ou à une heure fixée par le test, sans élargir la marge.
2. Étant donné les autres fichiers de `test/` qui lisent l'heure du système (`depot_cours_test.dart`, `progression_test.dart`, `onglet_progression_test.dart`), alors chacun est relu : corrigé de même s'il compare à l'heure du système, laissé tel quel sinon, et le verdict est noté dans la remarque.
3. Étant donné une base venue d'une version plus récente de Strata, quand l'écran de lancement s'ouvre, alors au lieu du message générique d'erreur il dit : « Vos données viennent d'une version plus récente de Strata. Installez la dernière version depuis App Tester. », sans rien changer à la base ; pas de « Réessayer », qui n'y changerait rien.

Remarque : version 2, hors cahier des charges. Relevé pendant T-15 et le correctif de T-04 (6 décembre 2026), reporté à la revue du sprint 7 (9 décembre 2026). Pour essayer CA-3 : en test seulement (refaire descendre la version installée sur le Galaxy est justement ce qu'on évite). Vu aussi le 9 décembre 2026 : « T-17 CA-6 » (`test/donnees/apports_test.dart`, restauration d'une sauvegarde d'avant la version 12) a échoué une fois pendant la suite complète et passe seul. Verdicts de CA-2 (10 décembre 2026) : `depot_cours_test.dart` corrigé (bornes avant et après) ; `progression_test.dart`, `onglet_progression_test.dart` et `ergonomie_fiches_test.dart` laissés tels quels : ils préparent des dates à plusieurs jours de l'instant présent, sans comparer à la seconde. « T-17 CA-6 » non reproduit (six passages sur six réussis avec les tests de la sauvegarde) : cause inconnue, à surveiller.

## T-19 Accélérer et alléger les tests
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-18

**Objectif.** Attendre moins à chaque modification : la suite complète (854 tests) prend environ 2 minutes sur le PC, et des tests d'écran cassent à chaque retouche sans trouver de vrai défaut.

**Critères d'acceptation**
1. Étant donné les tests les plus lents (plus de 5 secondes), alors la cause de chacun est trouvée et écrite dans la remarque, puis corrigée quand c'est possible ; la durée de la suite complète, sur le PC, est relevée avant et après.
2. Étant donné les tests d'écran qui vérifient un détail d'affichage sans importance (libellé d'aide, emplacement au pixel, nombre d'éléments affichés), alors ils sont allégés ou réunis ; chaque critère d'acceptation reste couvert par au moins un test.
3. Étant donné les tests des données, des règles et de la génération (`test/donnees`, `test/regles`), alors aucun n'est retiré.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 10 décembre 2026. Les plus lents ce jour-là : « T-17 CA-5 » (13 s), « US-51 CA-1 » (12 s), puis la sauvegarde et `retour_accueil_test.dart` (5 à 7 s). Aucun effet sur le coût de l'IA. Faite le 10 décembre 2026 : suite complète de 129 à 70 secondes environ sur le PC, 854 tests gardés. Causes : « T-17 CA-5 », la sauvegarde et les autres tests sur fichier attendaient le disque, à plusieurs à la fois (bases d'essai désormais en mémoire vive) ; « US-51 CA-1 » attendait dix minutes de temps simulé derrière un rouet (corrigé) ; l'application était compilée une fois par fichier de tests (fichiers réunis en lots) ; `retour_accueil_test.dart` parcourt beaucoup d'écrans, laissé tel quel. CA-2 : écarts au pixel et vérifications répétées retirés de trois fichiers, règle écrite dans `docs/tests.md`.

## T-20 Remettre à jour le jeu d'essai, avec un cours de langue
Épic 0 · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : US-54, US-56, US-59, US-64

**Objectif.** Essayer chaque story avec des données fabriquées sans service d'IA, qui montrent le cas à juger dès l'ouverture, sans toucher aux données de l'utilisateur.

**Critères d'acceptation**
1. Étant donné le jeu d'essai (`tool/jeu_essai.dart`), alors il compte aussi un cours de langue : des mots à chaque échelon, les trois exercices, un sujet de grammaire, un mot à vérifier, et des types de cartes alternés dans un cours, non alternés dans un autre.
2. Étant donné le jeu chargé, quand j'ouvre Strata, alors la carte du jour propose une séance d'essai courte, une dizaine de cartes, où chaque type de carte vient au moins une fois.
3. Étant donné le script de chargement, alors il met le jeu dans « Strata dev », l'application de développement installée à côté de Strata, par l'adb de Windows ; la base de Strata n'est ni lue ni modifiée.
4. Étant donné une story en cours, alors le jeu peut en mettre le cas rare en tête de séance, par une option de la commande.
5. Étant donné « Strata dev », alors son icône et sa couleur principale sont violettes, pour ne pas la confondre avec Strata, qui reste marine.
6. Étant donné « Strata dev », alors une fine bande « Version de test » reste en haut de tous les écrans, sans rien cacher ; Strata ne la montre pas.

Remarque : version 2, hors cahier des charges ; décidée à la rétrospective du sprint 9 (11 décembre 2026), sur une idée de l'utilisateur : l'essai d'US-54 a demandé plusieurs échanges, l'alternance des types cachant l'exercice. Le jeu d'essai du 1er décembre n'a pas de cours de langue, et son chargement remplaçait la base de Strata. Ne remplace pas l'essai de la mise à jour du schéma sur une vraie sauvegarde avant chaque envoi. Aucun coût d'IA. Lexique : jeu d'essai. Couleur violette (CA-5) et bande (CA-6) demandées par l'utilisateur à l'essai. Faite, essai bon le 11 décembre 2026.

## T-21 Annoncer le vrai numéro de la nouvelle version
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : US-44

**Objectif.** L'alerte reprend le nom de la version installée : les testeurs de la 1.0.0 (5) voient « 1.0.0 (6) disponible » alors que la 1.1.0 (6) est envoyée.

**Critères d'acceptation**
1. Étant donné un envoi, alors `scripts/publier-version.sh` publie aussi le nom de la version (« 1.2.0 ») dans Remote Config, sans changer le numéro lu par les versions déjà installées.
2. Étant donné une version plus récente connue, alors Paramètres montre son nom et son numéro : « Version 1.2.0 (7) disponible ».
3. Étant donné un nom absent de Remote Config, alors Strata dit « Nouvelle version disponible », sans nom faux.

Remarque : version 2, hors cahier des charges (11 décembre 2026). Vaut pour les alertes vues depuis une version qui porte ce correctif, donc à partir de l'envoi d'après. Aucun coût d'IA.

## T-22 Construire Strata dev par le script, avec son adresse de retour
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : T-20, US-72

**Objectif.** Le script du jeu d'essai construit une Strata dev complète, drapeau de signalement compris, sans construction à la main.

**Critères d'acceptation**
1. Étant donné `scripts/charger-jeu-essai.sh`, alors il construit Strata dev avec l'adresse lue dans `diffusion/adresse-retour.txt`, jamais affichée : le drapeau de signalement y marche.
2. Étant donné ce fichier absent, alors la construction se fait quand même, et une ligne dit que le signalement est désactivé.
3. Étant donné `--sans-construire`, alors rien ne change.

Remarque : version 2, hors cahier des charges ; décidée à la rétrospective du sprint 10 (13 décembre 2026) : Strata dev a été construite trois fois à la main pour avoir le drapeau. Aucun coût d'IA. Faite, essai bon le 13 décembre 2026.

## T-23 Mettre à jour les paquets
Épic 0 · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Dépend de : aucune

**Objectif.** Partir d'une base de paquets à jour, sans changer le comportement de Strata.

**Critères d'acceptation**
1. Étant donné `flutter pub upgrade`, lancé dans les bornes de `pubspec.yaml`, alors seuls les paquets sans changement de version majeure montent, dans un commit à part.
2. Étant donné la mise à jour, alors `flutter analyze` ne fait aucune remarque, la suite de tests passe en une fois, et un essai rapide dans Strata dev (génération, séance, voix) est bon.
3. Étant donné un changement de version majeure disponible (`cupertino_icons` 2.0.0), alors il n'est pas pris : il est noté en remarque.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026, en voyant la liste des paquets plus récents. Aucun coût d'IA. Faite le 13 décembre 2026 : 26 paquets montés (dont sqflite, http, file_picker, syncfusion_flutter_pdf), essai bon. Non pris : cupertino_icons 2.0.0 (version majeure, icônes iOS seulement) ; cross_file, material_color_utilities et cli_util sont fixés par Flutter.
