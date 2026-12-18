# Épic E. Régler l'application

Cahier des charges, section 3.5. Exigences EF-25 à EF-27, règles RG-42 à RG-46. Écran 8 (Paramètres).

---

## US-21 Saisir et vérifier la clé d'accès au service d'IA
Épic E · Tranche 1 · Taille M
Exigences : EF-25, EF-27, ENF-02 · Règles : RG-42, RG-43, RG-51 · Décisions : DT-07, DT-12, DT-16 · Écran : 8. Paramètres · Dépend de : T-04

En tant qu'auteur, je veux saisir ma clé d'accès au service d'intelligence artificielle et savoir tout de suite si elle fonctionne, afin de pouvoir générer des cartes.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, ouvert par la roue dentée de l'accueil, quand je colle une clé et que je l'enregistre, alors l'application reconnaît son fournisseur au début de la clé (« sk-ant- » pour Claude, « mstrl_ » pour Mistral, RG-51), la vérifie auprès de lui par un appel gratuit (la liste de ses modèles), puis la conserve avec son fournisseur dans le coffre sécurisé d'Android, pas dans la base de données (DT-12).
2. Étant donné une clé enregistrée, quand j'ouvre les paramètres, alors son cadre montre le fournisseur, seuls les 4 derniers caractères de la clé (RG-42) et l'état de la vérification : vérifiée avec sa date, non vérifiée, ou refusée.
3. Étant donné une clé refusée par son service, ou qui ne commence ni par « sk-ant- » ni par « mstrl_ », quand je l'enregistre, alors l'application le signale (« Mistral refuse cette clé. », ou « Clé non reconnue » avec les deux préfixes attendus, sans appeler de service), et l'ancienne clé, s'il y en avait une, reste en place.
4. Étant donné le téléphone sans connexion ou le service injoignable, quand j'enregistre une clé, alors elle est enregistrée « non vérifiée », et l'application le signale ; elle est vérifiée de nouveau à chaque ouverture des paramètres. Le champ `cle_verifiee` des paramètres suit l'état de la vérification.
5. Étant donné une clé enregistrée, quand je la remplace par une nouvelle clé valide, alors seule la nouvelle est conservée.
6. Étant donné aucune clé enregistrée, quand j'utilise l'application, alors rien ne me la demande, et vérifier des cartes ou réviser fonctionne (RG-43).
7. Étant donné l'écran Paramètres, quand il s'affiche, alors chaque réglage est un cadre sans bouton ; un crayon signale ceux qu'on peut modifier. Un appui ouvre le cadre sur place, un seul à la fois : le curseur va dans son champ, et ses boutons apparaissent, sans texte dans ces cadres (décision du 25/11) : coche pleine marine pour enregistrer, croix à contour pour annuler, chacun avec son info-bulle. Pour la clé, le cadre ouvert montre le lien « Où trouver ma clé ? » au-dessus du champ, qui dit où créer une clé chez chaque service. Le plafond de cartes par module (30 au départ) est affiché dans son cadre, en lecture seule jusqu'à US-22.

Maquette validée par l'utilisateur le 25 novembre 2026 (version 7, après l'essai de la version 4 sur le téléphone : un cadre clair par réglage, actions seulement sur le réglage ouvert, ouverture par un simple appui plutôt qu'un double appui, peu repérable et gênant pour l'accessibilité, revérification automatique au lieu d'un bouton « Vérifier »). Version 4 : champ neutre « Collez votre clé d'API IA » ; fournisseur reconnu d'après la clé, affiché dans son cadre (correction de la revue du sprint 1, le 25/11 : une clé Mistral commence par « mstrl_ », toute autre clé est refusée) ; deux services reconnus, Claude et Mistral (DT-07), sans choix du service à l'écran ; pas de bouton pour retirer la clé (on la remplace). La charte des boutons vaut pour toute l'application : la fenêtre « Nouveau module » (US-02) y est mise en conformité.

---

## US-22 Régler le plafond de cartes par module
Épic E · Tranche 2 · Taille S
Exigences : EF-26, ENF-07 · Règles : RG-12, RG-44 à RG-46 · Écran : 8. Paramètres · Dépend de : US-21

En tant qu'auteur, je veux régler le nombre maximal de cartes par module, afin d'adapter le volume de cartes, et donc le coût de génération, à mes cours.

**Critères d'acceptation**
1. Étant donné une installation neuve, quand j'ouvre les paramètres, alors le plafond vaut 30, sur la ligne « Cartes au plus par module » du bloc « Création des cartes ».
2. Étant donné la ligne du plafond, quand j'appuie sur « − » ou « + », alors la valeur change par pas de 5, sans sortir de 5 à 100 (RG-44 ; US-63).
3. Étant donné une nouvelle valeur, alors elle est enregistrée à chaque appui (règle des champs) et retrouvée après un redémarrage.
4. Étant donné l'écran Paramètres, quand je le parcours, alors les autres valeurs (20 cartes par séance, 10 nouvelles au plus, seuils de progression) ne sont pas réglables (RG-46).
5. Étant donné l'écran Paramètres, quand le cadre de la clé est ouvert pour la remplacer, alors le reste est estompé et ne réagit pas ; dans ce cadre, les boutons n'ont pas de texte : coche pleine marine pour enregistrer, croix à contour pour annuler, chacun avec son info-bulle.

Ajoutée au sprint 1 le 25 novembre 2026 (sprint fini en avance), avec l'accord de l'utilisateur ; elle était prévue au sprint 4. Son ancien critère 3 (un nouveau module respecte le plafond, les modules déjà générés gardent leurs cartes, RG-45) passe dans US-05, qui fait la génération : US-22 ne dépend donc plus d'US-05. Maquette validée le 25 novembre 2026 : cadre et crayon comme la clé, « − », champ et « + », boutons sans texte dans les cadres de réglages (décision de l'utilisateur ; fiches, fenêtres et écrans gardent icône et libellé).

---

## US-34 Sauvegarder et restaurer ses données
Épic E · Tranche 2 · Taille M
Exigences : EF-35 · Décisions : DT-14 · Écran : 8. Paramètres · Dépend de : T-04

En tant qu'apprenant, je veux enregistrer une copie de mes données dans un fichier et pouvoir la recharger, afin de ne pas perdre mes cours, mes cartes et leur mémoire si le téléphone est perdu, changé ou réinitialisé.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, quand il s'affiche, alors une section « Mes données » porte à droite de son titre une pastille d'état, « Jamais sauvegardées » en ambre, ou « Sauvegardées le 02/12 » en vert ; son cadre dit en une phrase ce que contient la copie, où la ranger et que la clé d'accès n'y est pas ; puis « Restaurer » (contour) et « Sauvegarder » (plein).
2. Étant donné le cadre, quand j'appuie sur « Sauvegarder », alors le menu de partage d'Android s'ouvre avec le fichier « strata-2026-12-02.db », OneDrive compris (« Charger dans OneDrive ») ; une application choisie, la notification verte le dit (« Sauvegarde envoyée : strata-2026-12-02.db ») et la pastille passe au vert, datée ; partage fermé sans choix, rien ne change, sans message.
3. Étant donné une dernière sauvegarde de plus de 30 jours, quand Paramètres s'affiche, alors la pastille repasse à l'ambre : « Dernière sauvegarde il y a 35 jours » ; aucun rappel ailleurs dans l'application.
4. Étant donné le cadre, quand j'appuie sur « Restaurer » et que je choisis un fichier, alors une fenêtre « Remplacer vos données ? » compare son contenu à celui d'aujourd'hui (nombres de cours, de cartes et de séances) et propose « Annuler » ou « Restaurer » ; restaurées, l'application rouvre sur l'accueil, avec la notification « Données restaurées : sauvegarde du 28 novembre ».
5. Étant donné un fichier qui n'est pas une sauvegarde de Strata, abîmé, ou d'une version du schéma plus récente que l'application, quand je le choisis, alors la restauration est refusée par une notification rouge qui dit pourquoi, et rien ne change.
6. Étant donné une sauvegarde d'une version plus ancienne du schéma, quand je la restaure, alors elle est mise à jour comme au démarrage.
7. Étant donné la clé d'accès au service d'IA, alors elle n'est jamais dans le fichier (ENF-02) ; elle reste sur le téléphone après une restauration.
8. Étant donné le cadre du plafond, quand il s'affiche, alors le crayon ne touche plus la valeur (défaut vu le 2 décembre 2026).

Remarque : proposée au lancement du sprint 5 (1er décembre 2026), retenue par l'utilisateur : la version 1 n'avait aucune sauvegarde (DT-14), et la base de l'usage réel n'a survécu au chargement du jeu d'essai que par la copie du script. Sauvegarde à la main, sans nuage ni automatisme. Exigence EF-35 et DT-14 réécrite au cahier des charges 0.36. Maquette validée le 2 décembre 2026 (version 2, variante A, https://claude.ai/artifact/Pe1hemtGyqmkiaPnkGoGHH) : une section de Paramètres ; la variante B (un écran Sauvegarde) est écartée. Retenus sans objection : rappel ambre après 30 jours dans Paramètres seulement, fichier d'abord puis confirmation avec la comparaison, nom daté. Le fichier est une copie de la base SQLite ; la clé vit dans le coffre d'Android, hors de la base (DT-12). Hérite du sélecteur de fichiers (US-03) et des pastilles de la clé (US-21) ; taille M gardée pour la restauration et ses refus. Prête. Essai du 2 décembre 2026 : OneDrive n'apparaît pas dans le sélecteur d'Android en mode « enregistrer » (l'application OneDrive n'y accepte pas de nouveau fichier ; elle y figure pour ouvrir) ; « Sauvegarder » passe donc par le menu de partage (bibliothèque `share_plus`), où OneDrive figure (CA-2 réécrit, accord de l'utilisateur). Android dit seulement qu'une application a été choisie : la pastille se date dès l'envoi.

## US-39 Choisir le modèle du service d'IA
Épic E · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 8. Paramètres · Dépend de : US-21, US-05

En tant qu'apprenant, je veux choisir le modèle qui génère mes cartes, afin d'arbitrer entre la qualité des cartes et le coût de la génération, par exemple pour les personnes à qui je fais essayer l'application.

**Critères d'acceptation**
1. Étant donné une clé d'accès enregistrée, quand Paramètres s'affiche, alors le bloc « Création des cartes » montre, sous la clé, une ligne « Intelligence artificielle » avec le modèle en cours et ▾ (US-63).
2. Étant donné cette ligne, quand j'appuie dessus, alors un volet du bas, comme celui des paliers, propose les modèles du fournisseur de la clé, chacun avec un mot qui l'explique : pour Claude, Opus 5.5 (« Meilleure qualité »), Sonnet 5.5 (« Équilibré »), Haiku 5.5 (« Économique ») ; pour Mistral, Large (« Meilleure qualité »), Medium (« Équilibré »), Small (« Économique »). Le modèle en cours est coché.
3. Étant donné un modèle choisi, alors il sert à la prochaine génération ; une génération en cours garde son modèle. La notification verte le dit (« Intelligence artificielle : Sonnet 5.5 »).
4. Étant donné aucun choix, alors le modèle est celui fixé à la construction de l'application (`STRATA_MODELE_CLAUDE`, `STRATA_MODELE_MISTRAL` dans `configuration.dart`), qui reste la valeur par défaut.
5. Étant donné un choix fait pour chaque fournisseur, quand je remplace une clé Claude par une clé Mistral, puis l'inverse, alors chaque fournisseur retrouve son modèle (un réglage par fournisseur, dans la table `parametres`, schéma version 10) ; une sauvegarde (US-34) garde ces choix.
6. Étant donné un modèle que le service refuse (retiré, inconnu), quand une génération démarre, alors elle s'arrête avec la notification rouge « Claude ne propose plus ce modèle : choisissez-en un autre dans Paramètres. », et rien n'est perdu.
7. Étant donné le lecteur d'écran, alors la ligne se lit avec sa valeur (« Intelligence artificielle, Opus 5.5 »).

Remarque : demande de l'utilisateur (4 décembre 2026), pour la diffusion à des testeurs : le modèle par défaut, Opus 5.5, est le plus cher. Aujourd'hui le modèle se règle seulement à la construction (`--dart-define`). Petite adaptation d'un écran existant : pas de maquette, jugée à l'essai (rétrospective du sprint 5). À vérifier en codant : les paramètres envoyés (effort, réflexion) sont acceptés par chaque modèle de la liste ; essai réel d'une génération avec chacun des six modèles sur un même module, pour comparer qualité, durée et coût. Hors cahier des charges (décision du 4 décembre 2026 : la version 2 sort de l'étude de cas). Brouillon validé par l'utilisateur le 4 décembre 2026 : prête. Codage (5 décembre 2026) : schéma version 10 (`parametres.modele_claude`, `modele_mistral`, ajoutés aussi à `docs/donnees.json`, le cahier étant figé) ; Haiku 5.5 n'accepte pas le repli côté serveur (documentation de Claude) : ni en-tête ni `fallbacks` pour lui ; modèle refusé = statut 404, ou 400 qui le nomme ; le signalement (US-41) cite le modèle choisi. Section « Clé d'accès au service d'IA » renommée « Service d'IA ». Essai sur le Galaxy : mise à jour du schéma sur la base réelle, choix de Haiku 5.5 et génération réussie ; les six modèles n'ont pas été essayés un par un (coût), seulement Haiku, le seul à réglage particulier.

## US-41 Signaler un problème
Épic E · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : tous les écrans à barre du haut · Dépend de : US-34, US-42

En tant que testeur, je veux envoyer un signalement avec ce qui s'est passé et une capture de l'écran, afin que le problème puisse être compris et corrigé sans échange de messages.

**Critères d'acceptation**
1. Étant donné un écran à barre du haut (accueil, cours, module, vérification, cartes du module, séance revue, assistant, Paramètres), quand il s'affiche, alors un drapeau « Signaler » (icône seule, comme la maison, avec son info-bulle) se tient tout à droite de la barre ; l'appuyer ouvre le volet du signalement.
2. Étant donné une notification rouge d'erreur, alors elle porte aussi « Signaler », qui ouvre le même volet.
3. Étant donné le volet, quand il s'ouvre, alors il montre l'aperçu de la capture de l'écran concerné (celui de l'erreur, ou celui où le drapeau a été appuyé, capturé avant l'ouverture du volet), avec « Joindre la capture » coché ; la capture est prise par l'application, gardée en mémoire seulement, jamais écrite dans la base.
4. Étant donné « Envoyer », alors l'application de messagerie du téléphone s'ouvre avec l'adresse du destinataire, l'objet « Strata 1.0.0 (3) : signalement » et un message prérempli : un espace pour décrire le problème, puis la version de l'application, le fournisseur et le modèle du service d'IA (US-39), la version d'Android, le modèle du téléphone et la dernière erreur de génération ; la capture est jointe si la case est cochée.
5. Étant donné l'adresse du destinataire, alors elle est fixée à la construction (`--dart-define=STRATA_ADRESSE_RETOUR`, lue par `scripts/diffuser.sh` dans `diffusion/adresse-retour.txt`, hors de git), jamais écrite dans le code ; sans elle, ni le bouton ni l'action des notifications n'apparaissent.
6. Étant donné le message, alors il ne contient jamais la clé d'accès ; une capture de Paramètres ne montre la clé que masquée (RG-42).
7. Étant donné le lecteur d'écran, alors l'aperçu se lit « Capture de l'écran Module, jointe » ou « non jointe ».

Remarque : version 2, hors cahier des charges ; capture demandée par l'utilisateur le 4 décembre 2026. Une capture peut montrer le contenu d'un cours : d'où l'aperçu et la case. Un lien `mailto:` ne joint pas de fichier, et le menu de partage d'Android ne remplit pas le destinataire : d'où la messagerie ouverte directement, préremplie (`flutter_email_sender`, décision de l'utilisateur du 4 décembre 2026) ; sans application de messagerie, un avertissement le dit. La capture devient un fichier du cache le temps de l'envoi. Les seules notifications rouges sont dans Paramètres (rappel, sauvegarde, restauration) ; l'erreur d'une génération s'affiche dans la fiche du module, sans « Signaler » : le drapeau de la fiche du module y supplée, avec la dernière erreur de génération dans le message. Le drapeau dans la barre du haut remplace, le 4 décembre 2026 à la demande de l'utilisateur, un bouton « Signaler » dans « À propos » : Paramètres ne s'ouvrant que depuis l'accueil, la capture montrait toujours l'accueil. La séance, sans barre du haut, n'a pas de drapeau : pendant une révision, un bouton de plus est surtout un risque d'appui par erreur. Décision revue le 13 décembre 2026 : drapeau dans le bandeau de la séance (US-72). Petite adaptation : pas de maquette, jugée à l'essai.

## US-42 Voir la version et ce qui est envoyé au service d'IA
Épic E · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 8. Paramètres · Dépend de : US-21

En tant que testeur, je veux savoir quelle version j'utilise et ce qui quitte mon téléphone, afin de citer la version dans un signalement et d'utiliser l'application en connaissance de cause.

**Critères d'acceptation**
1. Étant donné Paramètres, quand il s'affiche, alors un dernier bloc « À propos », replié, montre la version (« Strata 1.0.0 (3) »), puis « Nouveautés de cette version » (les lignes des notes de diffusion, T-12, sans le conseil d'installation ; retours du 18/12), et les boutons « Vos données » (CA-2) et « Licences », qui ouvre la liste des licences des bibliothèques (page standard de Flutter).
2. Étant donné « À propos », quand je touche « Vos données » (une fenêtre, depuis le 18/12 : la liste n'était pas lue), alors une phrase dit ce qui est envoyé : « Pour générer les cartes, les sections de vos ressources sont envoyées au service d'IA de votre clé (Claude ou Mistral). Le reste (cours, cartes, séances) ne quitte pas le téléphone, sauf vos sauvegardes et les rapports de plantage, sans contenu. »
3. Étant donné le cadre de la clé (US-21), quand aucune clé n'est enregistrée, alors la même information, en une ligne, figure sous le champ de saisie.

Remarque : version 2, hors cahier des charges ; préparation de la diffusion à des testeurs (4 décembre 2026). Petite adaptation : pas de maquette.

## US-44 Être prévenu d'une nouvelle version à l'ouverture
Épic E · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 1. Accueil, 8. Paramètres · Dépend de : T-12, US-42

En tant que testeur, je veux que Strata me dise à l'ouverture qu'une version plus récente existe, afin de ne pas rester sur une ancienne version si je n'ai pas lu l'e-mail de Firebase.

**Critères d'acceptation**
1. Étant donné un envoi réussi par `scripts/diffuser.sh`, alors le script publie le numéro de la version envoyée (le nombre après « + ») dans Remote Config ; si cette publication échoue, l'envoi est quand même compté et le script dit comment la refaire.
2. Étant donné la version signée, quand Strata s'ouvre et que Remote Config donne un numéro plus grand que celui de l'application, alors l'accueil montre la notification habituelle, en ambre : « Une nouvelle version de Strata est disponible. », avec un bouton « Installer ».
3. Étant donné « Installer », quand on appuie, alors App Tester s'ouvre ; si App Tester n'est pas sur le téléphone, la notification dit à la place : « Ouvrez l'e-mail de Firebase pour l'installer. »
4. Étant donné l'ouverture, alors la vérification ne retarde jamais l'écran de lancement ; si elle échoue (pas de connexion, Firebase injoignable) ou si sa réponse arrive après l'accueil, rien ne s'affiche à cette ouverture.
5. Étant donné la notification, alors elle apparaît une fois par ouverture de l'application, pas à chaque retour sur l'accueil.
6. Étant donné une version plus récente connue, alors Paramètres montre tout en haut une ligne ambre « Version 1.0.0 (N) disponible », avec le même bouton « Installer » (US-63 CA-4).
7. Étant donné la version de développement (« Strata dev ») ou les tests, alors rien n'est demandé à Remote Config.
8. Étant donné la phrase de ce qui est envoyé (US-42 CA-2, cadre de la clé, notice des testeurs), alors elle cite aussi la vérification des mises à jour : « … sauf vos sauvegardes, les rapports de plantage et la vérification des mises à jour, sans contenu. »

Remarque : version 2, hors cahier des charges. Demande de l'utilisateur du 4 décembre 2026, après l'envoi de la 1.0.0 (4) : l'e-mail de Firebase suffit pour l'annonce (T-12 CA-2), et Strata la rappelle à l'ouverture. Remote Config préféré aux alertes du SDK App Distribution (en bêta, et chaque testeur devrait se connecter à Google dans Strata). La notification habituelle et « À propos » existent déjà : pas de maquette. Sur le Galaxy de l'utilisateur, installé par `adb`, App Tester est pourtant présent (essai du 6 décembre 2026) : la variante « Ouvrez l'e-mail… » n'est essayée qu'en test (corrigé à la revue du sprint 7). À vérifier en début de story : publier le numéro depuis le script (API REST de Remote Config, avec le compte déjà connecté à l'outil `firebase`) ; si c'est plus long que prévu, taille L, et CA-6 passe en « si le temps le permet ». Comment essayer : publier un numéro supérieur à la version installée sur le Galaxy, ouvrir Strata, puis remettre le bon numéro.

## US-60 Appliquer la règle des champs à Paramètres
Épic E · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 8. Paramètres · Dépend de : US-22, US-39, US-07

En tant qu'apprenant, je veux modifier chaque réglage de la même façon partout, afin de ne pas me demander où valider.

**Critères d'acceptation**
1. Étant donné le plafond de cartes par module, alors il se règle par « − » et « + » sur sa ligne, de 5 à 100 par pas de 5, enregistré à chaque appui ; le cadre avec croix et coche disparaît.
2. Étant donné une ligne qui ouvre un volet de choix (le modèle), alors elle montre sa valeur en gras et ▾ ; la flèche › ne sert plus qu'à ouvrir un autre écran.
3. Étant donné un volet de choix de l'application (modèle, palier), alors la valeur actuelle est sur fond bleu pâle avec une coche à droite, sans bouton d'option.
4. Étant donné la clé d'accès, alors elle garde son cadre au crayon (taper, puis vérifier auprès du service avant d'enregistrer) ; le rappel du matin garde son interrupteur et l'horloge d'Android.
5. Étant donné le lecteur d'écran, alors le plafond se lit avec sa valeur (« Plafond de cartes par module, 30 »), et ses boutons « Un de moins » et « Un de plus ».

Remarque : version 2, hors cahier des charges. Règle des champs décidée par l'utilisateur le 9 décembre 2026, pendant la maquette d'US-50 (version 4, https://claude.ai/artifact/439xaNJi9NJxvoCCMNTds3, écran R3) : ce qui se tape attend « Enregistrer » ; ce qui se choisit ou se compte est enregistré aussitôt. Petite adaptation de Paramètres : pas d'autre maquette. Close le 10 décembre 2026 : faite par US-63.

## US-72 Signaler un problème pendant une séance
Épic E · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 5. Séance · Dépend de : US-41

En tant que testeur, je veux signaler un problème depuis la carte que je révise, afin de montrer la carte fautive telle que je la vois.

**Critères d'acceptation**
1. Étant donné une séance, quand elle s'affiche, alors le drapeau « Signaler » se tient tout à droite de la ligne du nom du cours, dans le bandeau du haut, comme sur les autres écrans (US-41 CA-1) : même icône, même info-bulle, en blanc sur le fond marine.
2. Étant donné le drapeau appuyé, alors le volet du signalement s'ouvre avec la capture de la carte affichée ; à sa fermeture, la séance est telle qu'avant : même carte, même réponse.
3. Étant donné le temps passé dans le volet, alors il ne compte pas dans la durée de la révision de la carte (RG-31), comme une pause.
4. Étant donné une construction sans adresse de retour, alors le drapeau n'apparaît pas (US-41 CA-5).

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026, à l'essai d'US-70. Revient sur la décision d'US-41 (pas de drapeau en séance) : la séance est l'écran où l'on voit le plus de cartes, donc de cartes fautives. Même composant qu'ailleurs : pas de maquette. Aucun coût d'IA.

## US-78 Voir ce que coûte le service d'IA
Épic E · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : Paramètres, bloc « Création des cartes » · Dépend de : US-21, US-39, US-48, US-75

En tant qu'utilisateur qui paie sa clé d'accès, je veux voir ce que me coûte le service d'IA, afin de garder la dépense sous contrôle et de juger ce qui vaut son prix.

**Critères d'acceptation**
1. Étant donné les Paramètres, alors le bloc « Création des cartes » dit le coût du mois en cours (« Ce mois-ci : environ 0,42 $ ») et celui du mois précédent.
2. Étant donné une génération de cartes, alors son coût est calculé d'après les jetons déjà enregistrés (T-17 CA-7) et le prix du modèle qui a répondu.
3. Étant donné un appel court (approfondir, expliquer une erreur, liste sur un thème, traduire), alors ses jetons sont enregistrés aussi et comptent dans le coût du mois.
4. Étant donné un modèle dont le prix n'est pas connu de Strata, alors son coût n'est pas inventé : la ligne dit qu'une partie n'est pas chiffrée.
5. Étant donné le coût affiché, alors il est dit « environ » et rappelle que la facture du fournisseur fait foi.

Remarque : version 2, hors cahier des charges ; proposée le 13 décembre 2026 pour rendre visible la règle de diminuer le coût de l'IA. Aucun appel au service en plus : seulement des jetons enregistrés. Les appels courts ne sont pas notés aujourd'hui : une table de plus, donc une mise à jour du schéma. Prix par million de jetons tenus dans le code avec la liste des modèles (Sonnet 5.5 : 2 $ lus, 10 $ écrits), à revoir quand un prix change. Pas d'écran nouveau : une ligne dans un bloc existant, pas de maquette. Prépare la décision sur la génération en différé, à moitié prix. Réalisé le 14/12 : un seul point d'enregistrement autour du service (table `appel_ia`, schéma 35, générations déjà faites recopiées) ; ligne « Coût ce mois-ci » sous « Intelligence artificielle » ; prix de Mistral non tenus, donc non chiffrés. **Affichage retiré le 17 décembre 2026** (décision de l'utilisateur, avec US-82) : aucun coût d'IA n'est montré à l'utilisateur, qui pourra être facturé plus cher que le coût réel ; CA-1, CA-4 et CA-5 ne valent plus pour l'écran. Les appels restent notés (CA-2, CA-3) pour mesurer le coût réel aux essais.

## US-83 Lire la clé d'accès dans un QR code
Épic E · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 8. Paramètres · Dépend de : US-21

En tant que testeur, je veux lire ma clé d'accès dans un QR code, afin de ne pas avoir à la recopier.

**Critères d'acceptation**
1. Étant donné le cadre de la clé dans les Paramètres, alors un bouton à contour « Scanner », avec l'icône d'un QR code, sous le champ, ouvre l'appareil photo (« Scanner la clé », « Visez le QR code de votre clé. »).
2. Étant donné un QR code lu, alors il remplit le champ et la clé est vérifiée comme une clé collée (US-21).
3. Étant donné un QR code qui ne contient pas de clé, ou l'accès à l'appareil photo refusé, alors l'application le dit en une phrase.
4. Étant donné le lecteur d'écran, alors il lit le bouton « Lire la clé dans un QR code ».

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 14 décembre 2026 : une clé par testeur (espace de travail Anthropic avec plafond mensuel, ou clé Mistral), remise par QR code, pour ne plus payer l'IA des testeurs. La lecture se fait sur le téléphone, sans internet (ML Kit de Google, version embarquée, par le paquet mobile_scanner ; autorisation de l'appareil photo demandée au premier appui). Libellé d'un mot, selon la charte des boutons. La notice des testeurs dit comment recevoir la clé (QR code, ou Google Lens avant l'installation). Aucun effet sur le coût de l'IA.

## US-91 Choisir un affichage sombre
Épic E · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : tous ; le réglage dans Paramètres · Dépend de : T-02, US-60

En tant qu'apprenant, je veux un affichage sombre, afin de réviser le soir sans être ébloui.

**Critères d'acceptation**
1. Étant donné les Paramètres, alors un champ de choix « Thème » propose « Comme le téléphone », « Clair » et « Sombre » ; au départ : « Comme le téléphone ».
2. Étant donné le thème sombre, alors tous les écrans passent en sombre, volets, dialogues et notifications « Annuler » compris.
3. Étant donné le thème sombre, alors chaque couleur de la charte a sa version sombre, avec le même sens (ambre : à faire maintenant ; vert : l'autre part des barres ; rouge : erreurs et cartes rejetées), et le texte garde un contraste d'au moins 4,5 pour 1.
4. Étant donné une carte avec une formule, un tableau ou du code, alors elle reste lisible en sombre.
5. Étant donné un changement de thème, alors il s'applique tout de suite, sans relancer l'application.
6. Étant donné la plus grande taille de police d'Android, alors l'accueil, la séance, la vérification et les Paramètres restent lisibles : aucun texte coupé, aucun bouton masqué.

Remarque : version 2, hors cahier des charges (idée V2-23, retenue par l'utilisateur le 16 décembre 2026). Pas d'écran nouveau, donc pas de maquette ; la palette sombre est présentée sur des captures de quatre écrans (accueil, séance, vérification, Paramètres) et validée par l'utilisateur avant d'être appliquée partout. Taille L : 70 couleurs écrites en dur dans 21 écrans, à ramener aux couleurs du thème. Taille du texte : Strata suit déjà le réglage d'Android ; CA-6 vérifie qu'elle reste lisible plutôt que d'ajouter un réglage. Données : colonne `parametres.theme`, au schéma 40. Aucun coût d'IA. Lexique : « thème », l'ensemble des couleurs de l'application, claires ou sombres.
