# Strata

[![Tests](https://github.com/RonanGuillou-hub/strata/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/RonanGuillou-hub/strata/actions/workflows/tests.yml)

Strata (« apprendre par étapes ») est une application Android de révision. Elle transforme un cours en cartes de questions grâce à un service d'IA, puis fait réviser chaque jour les cartes qui doivent l'être (répétition espacée FSRS). Un cours avance module par module : un module se débloque quand le précédent est assez retenu.

Flutter, Android 13 ou plus récent, base SQLite sur le téléphone, en français.

## Ce que fait Strata

État de la version 1.3.0 (décembre 2026), complété par le sprint 12 sur `main`.

- **Cours de ressources** : on ajoute des PDF et des notebooks, découpés en sections d'après leurs titres ; Strata génère les cartes (questions ouvertes, QCM), qu'on vérifie avant de les réviser.
- **Cours de langue** : on ajoute des mots tapés, traduits depuis sa langue, lus dans une carte ou dans n'importe quelle application Android (« Ajouter dans Strata »), ou une liste de mots sur un thème ; chaque mot a son échelle de cartes et d'exercices (phrase à trous, phrase à reconstruire, dictée, lecture à voix haute) ; des sujets de grammaire ; un nombre de cartes par jour réglable.
- **Révision** : la série du jour, une séance de plus si l'on veut, un rappel quotidien, la progression de chaque module, le fil des séances passées.
- **Service d'IA** : Claude (Anthropic) ou Mistral, avec sa propre clé d'accès ; le coût du mois est affiché dans les Paramètres. Seul le texte nécessaire part au service choisi ; tout le reste reste sur le téléphone.
- **Sauvegarde** dans un fichier à ranger où l'on veut, restauration, signalement d'un problème avec capture, rapport de plantage.

## État du projet

Strata est le cas pratique d'une méthode de business analyst : Lean Canvas, SIPOC, BPMN, cahier des charges, user stories, puis développement en sprints de deux jours, story par story, test d'abord, avec l'aide de Claude Code (`CLAUDE.md`). Ce dépôt contient le code, le backlog (`backlog/`) et le classeur des sprints (`sprints/`) ; l'analyse (cahier des charges, BPMN, guide de méthode) est dans un projet à part, non publié.

Au 14 décembre 2026 : 12 sprints terminés, 103 stories au backlog, schéma de base 36 (15 tables), 1 067 tests automatiques. Pas de version publique : l'application est envoyée à quelques testeurs sur invitation (Firebase App Distribution, [`docs/testeurs.md`](docs/testeurs.md)).

**Essayer depuis le code** : avec Flutter installé et un téléphone Android branché, `flutter run` installe « Strata dev », une application à part (voir plus bas). Il faut une clé d'accès Claude ou Mistral pour générer des cartes. La version signée (`flutter build apk --release`) demande la clé de diffusion, hors dépôt.

## Organisation

```
strata/
├── lib/                  code de l'application (Dart)
├── test/                 tests automatiques (unitaires et d'écran)
├── integration_test/     tests de bout en bout, lancés sur le téléphone
├── android/              enveloppe Android (identifiant fr.strata.strata, partage, écoute, voix, travail en arrière-plan en Kotlin)
├── assets/               polices (avec leurs licences OFL), logo, sources de l'icône
├── tool/                 jeux d'essai fabriqués sans IA (jeu_essai.dart, jeu_langue.dart)
├── pubspec.yaml          carte d'identité du projet : nom, version, bibliothèques, polices, icône
├── analysis_options.yaml règles de l'analyse du code (flutter analyze)
├── backlog/              stories en Markdown : fait foi pour le contenu (story, critères, exigences)
├── sprints/              classeur des sprints : fait foi pour le sprint et l'état de chaque story, revue et rétrospective de chaque sprint
├── docs/                 documents de développement : maquettes/ (maquettes validées des écrans), spikes/ (conclusions des spikes), donnees.json (dictionnaire des données), module-vivant.md, tests.md, environnement.md, testeurs.md
├── diffusion/            notes de la dernière version envoyée aux testeurs
├── spikes/               prototypes jetables des spikes (exclus de l'analyse)
├── scripts/              tests.sh, tests-telephone.sh, chercher-tests.sh, brancher-telephone.sh, installer-telephone.sh, charger-jeu-essai.sh, copier-base.sh, diffuser.sh, publier-version.sh
└── .vscode/              réglages VS Code (lancement par F5, chemin de Flutter)
```

Les dossiers `.dart_tool/`, `build/`, `coverage/`, `.idea/` et `.widget_preview/` sont fabriqués par Flutter et VS Code, et ignorés par git. Les ressources de cours (`import/`) et les copies de la base du téléphone (`bases/`) ne vont jamais dans le dépôt.

Chaque critère d'acceptation du backlog devient au moins un test, dont le nom porte la référence (`US-12 CA-2`).

### Couches de `lib/`

```
lib/
├── main.dart           démarrage de l'application
├── configuration.dart  valeurs fixes (plafond de cartes, série du jour, modèles d'IA…), écrites une seule fois
├── app.dart            l'application : thème, français, premier écran
├── theme/              couleurs (couleurs_strata.dart) et thème (theme_strata.dart) du design system
├── donnees/            base SQLite (sqflite) : schéma des 15 tables et ses mises à jour, dépôts (cours, modules, séances, mots, coûts…), service d'IA, sauvegarde
├── regles/             règles métier sans écran : série du jour, FSRS, charge prévue, consignes des appels à l'IA (traduction, thème…)
└── ecrans/             les écrans : accueil, fiches du cours et du module, séance, vérification, mots, paramètres…
```

Chaque couche n'appelle que celle du dessous (écrans → règles → données) : les règles se testent sans écran ni téléphone. `test/` reprend la même découpe, plus `test/socle/` pour les vérifications sur les fichiers du projet (polices, icône, version d'Android, convention des noms de tests). Tests : à chaque envoi sur GitHub, l'intégration continue (`.github/workflows/tests.yml`) lance l'analyse et les tests unitaires et d'écran ; en local, `scripts/tests.sh` (avec la couverture, `--rapide` sans) et `scripts/tests-telephone.sh` (bout en bout) ; voir [`docs/tests.md`](docs/tests.md).

### Applications séparées sur le téléphone : développement et usage réel

Pour que le développement ne touche jamais aux vraies données (T-04 CA-6) :

| Version | Construite par | Application | Base |
|---|---|---|---|
| Développement | F5 dans VS Code, `flutter run` | « Strata dev » (`fr.strata.strata.debug`) | sa propre `strata.db` |
| Tests de bout en bout | `scripts/tests-telephone.sh` | « Strata dev » | `strata_test.db`, recréée à chaque lancement |
| Mesure des performances | `flutter run --profile` | « Strata profil » (`fr.strata.strata.profile`) | sa propre `strata.db` |
| Usage réel | `flutter build apk --release` (signée par la clé de diffusion, T-11), puis installation à la main (DT-04) | « Strata » (`fr.strata.strata`) | la base des révisions réelles |

#### Comment se fait le basculement entre développement et usage réel

**Le code Dart ne choisit rien** : il ne demande jamais « suis-je en développement ? ». Deux réglages extérieurs au code font le travail, et le même code s'adapte sans le savoir.

**1. La commande choisit le type de construction, qui fixe l'application (réglage Android).**

Flutter construit l'application selon trois types : **debug** (par défaut : F5, `flutter run`, tests), **profile** (`flutter run --profile`) et **release** (`flutter build apk --release`). Dans [`android/app/build.gradle.kts`](android/app/build.gradle.kts), debug et profile reçoivent un suffixe d'identifiant et un nom à eux ; release garde l'identifiant et le nom d'origine :

```kotlin
defaultConfig {
    applicationId = "fr.strata.strata"
    resValue("string", "app_name", "Strata")              // nom par défaut : la version d'usage réel
}
buildTypes {
    debug {
        applicationIdSuffix = ".debug"                    // fr.strata.strata.debug
        resValue("string", "app_name", "Strata dev")
    }
    getByName("profile") {
        applicationIdSuffix = ".profile"                  // fr.strata.strata.profile
        resValue("string", "app_name", "Strata profil")
    }
    release { … }                                         // fr.strata.strata, « Strata »
}
```

Le nom affiché sous l'icône vient de `@string/app_name` (`AndroidManifest.xml`). Pour Android, deux identifiants différents sont **deux applications distinctes**, installées côte à côte, chacune avec son espace privé (`/data/user/0/<identifiant>/`) qu'aucune autre ne peut lire.

**2. Le code ouvre la base de l'application qui tourne.**

`ouvrirBase()` (`lib/donnees/base_strata.dart`) demande à Android où sont ses bases (`getDatabasesPath()`). Android répond avec le dossier de l'application en cours : le même code ouvre donc la base de « Strata dev » ou celle de « Strata », selon l'application dans laquelle il s'exécute.

**3. Une constante fixée à la construction choisit le fichier de base des tests (réglage Dart).**

```dart
const nomFichierBase = String.fromEnvironment('STRATA_BASE', defaultValue: 'strata.db');
```

`String.fromEnvironment` lit une valeur passée **au moment de la construction** par `--dart-define` ; elle est figée dans l'application. Seul `scripts/tests-telephone.sh` passe `--dart-define=STRATA_BASE=strata_test.db` (et `--no-uninstall` : sans lui, `flutter test` désinstallerait ensuite `fr.strata.strata`, la version d'usage réel). Partout ailleurs, c'est `strata.db`.

| Lancé par | Type | Application | Dossier | Fichier de base |
|---|---|---|---|---|
| `scripts/tests-telephone.sh` | debug | Strata dev | `fr.strata.strata.debug` | `strata_test.db` |
| F5, `flutter run` | debug | Strata dev | `fr.strata.strata.debug` | `strata.db` |
| `flutter run --profile` | profile | Strata profil | `fr.strata.strata.profile` | `strata.db` |
| `flutter build apk --release` | release | Strata | `fr.strata.strata` | `strata.db` |

**Pourquoi pas un `if (kDebugMode)` dans le code ?** Flutter le permet, mais une erreur dans ce test toucherait directement les vraies données. Avec la séparation par Android, aucune erreur de code ne peut atteindre la base de « Strata » : le système l'interdit.

**Voir une base dans VS Code :** `scripts/copier-base.sh` (ou `scripts/copier-base.sh test`) arrête « Strata dev », copie sa base dans `bases/` (ignoré par git : texte de cours et révisions), puis un clic sur le fichier l'ouvre avec l'extension **SQLite Viewer** (`qwtel.sqlite-viewer`, recommandée dans `.vscode/extensions.json`). La copie passe par `adb … run-as`, qu'Android n'accepte que pour une application de développement : la base de « Strata » ne se copie pas, c'est une protection de plus.

**Installer ou mettre à jour la version d'usage réel :**

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

`-r` remplace l'application en gardant ses données ; Android refuse la mise à jour si l'APK n'est pas signé par la même clé que la version installée. Une nouvelle version de « Strata » applique les mises à jour du schéma aux vraies données : les éprouver d'abord dans « Strata dev », sur une base remplie.

#### Signer la version d'usage réel (T-11)

« Strata » est signée par la **clé de diffusion** de Strata, jamais par la clé de débogage : Android n'installe une mise à jour que si elle est signée par la même clé que la version en place. Clé perdue = plus aucune mise à jour possible chez les testeurs sans désinstaller, donc sans perdre leurs données.

| Quoi | Où | Dans git ? |
|---|---|---|
| Le keystore (fichier de la clé) | `~/.strata/strata-diffusion.jks` | Non (`*.jks` ignoré) |
| Ses réglages et son mot de passe | `android/key.properties` (modèle : `android/key.properties.exemple`) | Non (ignoré) |
| La copie de secours (keystore + mot de passe) | OneDrive, dossier `Strata` (keystore) ; mot de passe rangé à part | Non |

**Créer la clé (une seule fois)**, dans le terminal WSL ; keytool demande un mot de passe (au moins 6 caractères, le même pour la clé), puis nom, organisation et pays (« Strata », « FR » suffisent) :

```bash
mkdir -p ~/.strata && keytool -genkeypair -v -keystore ~/.strata/strata-diffusion.jks -storetype PKCS12 -keyalg RSA -keysize 4096 -validity 10000 -alias strata
```

Puis copier `android/key.properties.exemple` en `android/key.properties` et y mettre le mot de passe. Sans ce fichier, `flutter build apk --release` (et `flutter run --release`) s'arrête avec le message « Clé de diffusion absente ». « Strata dev » et « Strata profil » restent signées par la clé de débogage.

**Vérifier qu'un APK est bien signé par la clé de diffusion** (empreinte SHA-256 à comparer à celle du keystore) :

```bash
keytool -list -v -keystore ~/.strata/strata-diffusion.jks -alias strata | grep SHA256
"$HOME/Android/Sdk/build-tools/$(ls ~/Android/Sdk/build-tools | tail -1)/apksigner" verify --print-certs build/app/outputs/flutter-apk/app-release.apk | grep SHA-256
```

**Numéro de version** (`version:` de `pubspec.yaml`, par exemple `1.0.0+2`) : le nombre après « + » (versionCode, lu par Android) monte à **chaque** envoi aux testeurs, sinon Android refuse la mise à jour ; le numéro lisible (`1.0.0`) monte à chaque sprint. `1.0.0+2` : première version signée par la clé de diffusion.

**Passer un téléphone de l'ancienne signature à la nouvelle (une seule fois, T-11 CA-5).** Jusqu'au sprint 6, « Strata » était signée par la clé de débogage : Android refusera d'installer la version signée par-dessus. Il faut donc :

1. Dans « Strata » : Paramètres, « Sauvegarder », envoyer le fichier dans OneDrive ; vérifier qu'il y est (US-34). **Ne désinstaller qu'après avoir vu le fichier du jour** dans `OneDrive/Strata/Sauvegardes` (depuis WSL : `ls -l /mnt/c/Users/<compte>/OneDrive/Strata/Sauvegardes/`) : la désinstallation efface la base, et la sauvegarde automatique d'Android est désactivée sur le Galaxy.
2. Retrouver sa clé d'accès au service d'IA (elle n'est pas dans la sauvegarde).
3. Désinstaller « Strata » : `adb uninstall fr.strata.strata` (« Strata dev » n'est pas touchée).
4. Installer la version signée : `flutter build apk --release`, puis `adb install build/app/outputs/flutter-apk/app-release.apk`.
5. Ouvrir « Strata » : Paramètres, « Restaurer », choisir la sauvegarde ; vérifier cours, cartes et séances.
6. Ressaisir la clé d'accès ; vérifier le rappel du matin dans Paramètres.

Ensuite, les mises à jour s'installent par-dessus (`adb install -r`, ou par Firebase App Distribution, T-12) en gardant les données.

Icône de l'application : toque et strates sur tuile blanche (fond vert retiré le 24 novembre 2026) (`assets/icone/`), générée par `dart run flutter_launcher_icons` (réglages dans `pubspec.yaml`).

#### Envoyer une version aux testeurs (T-12)

Les testeurs (groupe « proches ») reçoivent « Strata » par **Firebase App Distribution** : une invitation par e-mail, l'application App Tester, puis une notification à chaque version. Notice à leur donner : `docs/testeurs.md` (PDF par Edge, voir `docs/pdf-depuis-edge.md`).

| Quoi | Où |
|---|---|
| Projet Firebase | « Strata », compte Google de l'utilisateur ; appli Android `fr.strata.strata`, ID `1:432075534677:android:0d89ecd5f5bb119dc0bfdc` |
| Testeurs | console Firebase, App Distribution, « Testeurs et groupes », groupe `proches` |
| Outil `firebase` | version autonome **15.38.1** dans `~/.local/bin/firebase` (sans sudo, ni Node.js) ; connexion une fois par `firebase login --no-localhost` |
| Notes de version | `diffusion/notes.txt` ; dernière version envoyée : `diffusion/derniere-version.txt` |
| Adresse des signalements (US-41) | `diffusion/adresse-retour.txt`, une ligne, **hors de git** ; passée à la construction (`--dart-define=STRATA_ADRESSE_RETOUR`) ; sans elle, le script refuse d'envoyer |

**Envoyer une version :**

0. Si la version change le schéma de la base : essayer d'abord la mise à jour sur une copie d'une vraie sauvegarde faite avec la version envoyée précédemment, puis, si la version précédente porte déjà le correctif de T-04 (à partir de la version qui suit l'envoi du sprint 7), vérifier qu'une fois réinstallée par App Tester elle refuse la base mise à jour sans l'abîmer (rétrospective du sprint 7 : la 1.0.0 (4) réinstallée par App Tester avait redescendu la base du Galaxy, correctif de T-04).
1. Monter le numéro dans `pubspec.yaml` : le nombre après « + » à chaque envoi (`1.0.0+2` → `1.0.0+3`), sinon le script refuse (T-11 CA-3).
2. Écrire dans `diffusion/notes.txt` ce qui change pour les testeurs, en quelques lignes.
3. Lancer `scripts/diffuser.sh` : il contrôle clé, numéro, notes et connexion, montre la version et les notes, demande confirmation, construit l'APK signé et l'envoie au groupe.
4. Commiter `diffusion/` (`chore(T-12): diffusion 1.0.0+3`).
5. Vérifier l'arrivée sur un téléphone : e-mail de Firebase (T-12 CA-2), alerte de Strata à l'ouverture (US-44), installation par App Tester par-dessus, données gardées.

**Essai de mise à jour de bout en bout (T-14, 4 décembre 2026).** Sur le Galaxy : « Strata » 1.0.0 (2), signée par la clé de diffusion (installée par câble), avec 1 cours, 4 modules, 30 cartes acceptées, 2 séances, la clé d'accès et le rappel ; sauvegarde du jour vérifiée dans OneDrive avant l'envoi. 1.0.0 (3) envoyée par `scripts/diffuser.sh`, App Tester installé depuis l'invitation, mise à jour installée par App Tester par-dessus (sans désinstallation) : **toutes les données retrouvées**. Constats : sans App Tester installé, rien n'annonce la version (seul l'e-mail arrive) ; il faut accepter l'invitation, se connecter avec un compte Google lié à l'adresse invitée, puis autoriser les notifications d'App Tester (notice des testeurs). Mise à jour du schéma de la base non essayée (aucune dans le sprint 6) : à vérifier au premier envoi qui en porte une.

Installer l'outil (une fois) : `curl -sSL -o ~/.local/bin/firebase https://firebase.tools/bin/linux/latest && chmod +x ~/.local/bin/firebase`.

#### Rapports de plantage (T-13)

Dans « Strata » (version signée) seulement, une erreur imprévue part vers **Firebase Crashlytics** (console Firebase, projet `strata-e4b68`, Crashlytics) : type d'erreur, message filtré, pile d'appels, écran ouvert (clé `ecran`), modèle du téléphone, versions d'Android et de Strata. Le filtre (`lib/regles/rapport_plantage.dart`) retire du message les textes entre guillemets, les valeurs entre crochets, les clés d'accès et les adresses ; jamais de contenu de cours. « Strata dev », « Strata profil » et les tests n'ont pas de Firebase : la configuration `google-services.json` n'est que dans `android/app/src/release/` (dans git, le dépôt étant privé ; à retirer s'il devient public).

Une erreur Dart ne ferme pas l'application : le rapport part **au lancement suivant**. **Essayer** : `flutter build apk --release --dart-define=STRATA_PLANTAGE_ESSAI=true`, installer par-dessus, Paramètres, « Planter » tout en bas, fermer et rouvrir Strata ; suivre l'envoi par `adb shell setprop log.tag.FirebaseCrashlytics DEBUG` puis `adb logcat | grep FirebaseCrashlytics` ; réinstaller ensuite la version normale.

### Où voir les interfaces

| Quoi | Où |
|---|---|
| Écrans prévus (contenu, enchaînement) | maquettes validées dans [`docs/maquettes/`](docs/maquettes/) ; cahier des charges, partie 4 (projet d'analyse, non publié) |
| Style visé (couleurs, polices, logo) | `lib/theme/` ; charte d'identité visuelle dans le projet d'analyse (non publié) |
| Code d'un écran | `lib/ecrans/` |
| Écran en vrai | sur le téléphone, F5 dans VS Code ; une modification apparaît en une seconde environ |

### Messages de commit

Depuis le 23 novembre 2026, chaque message de commit suit la convention **Conventional Commits** (« messages de commit conventionnels ») : un type qui dit la nature du changement, la story entre parenthèses, puis une description courte en français.

```
type(story): description
```

| Type | Pour |
|---|---|
| `feat` | une fonction ou un ajout visible |
| `fix` | une correction d'anomalie |
| `docs` | la documentation seule (README, conclusions des spikes, procédures) |
| `test` | des tests ajoutés ou corrigés |
| `ci` | l'intégration continue (GitHub Actions) |
| `chore` | l'entretien : dépendances, configuration, classeur des sprints |
| `refactor` | du code réorganisé sans changer ce qu'il fait |
| `spike` | un prototype jetable (type propre à ce projet) |

Exemples : `feat(US-01): créer un cours`, `fix(T-01): reconnexion du téléphone après redémarrage`, `docs(T-06): conclusion du spike OneDrive`. Sans story, on omet les parenthèses : `chore: mise à jour de Flutter`.

Le corps du message, après une ligne vide, détaille le changement en français. Un commit qui mêle plusieurs natures prend le type dominant, ou se découpe en plusieurs commits. Les commits antérieurs à la convention ne sont pas réécrits.

### Branches et tags

Règle en vigueur depuis le sprint 4 (elle remplace la branche par story des premiers sprints) :

- **`main` reste toujours dans un état qui marche** : on n'y travaille pas directement.
- **Une branche par sprint**, `sprint/N`, partie de `main`. Chaque story acceptée y fait un commit (`feat(US-81): …`), poussé aussitôt ; l'intégration continue la teste à chaque envoi.
- **Une seule fusion dans `main` par sprint**, à la revue, par une demande de fusion (pull request) sur GitHub ; la branche est ensuite supprimée.
- Le tag `sprint-0` marque la fin du sprint 0 ; les sprints suivants se retrouvent par leur commit de fusion (« Merge pull request #n from …/sprint/N »).

#### Mode opératoire : fusionner une branche dans `main`

Une **demande de fusion** (pull request) demande que les commits d'une branche entrent dans `main`. Toujours dans cet ordre, pour ne jamais commiter sur `main` :

**1. Ouvrir la demande de fusion.** Après l'envoi de la branche, page du dépôt sur GitHub → bandeau « Compare & pull request » (ou le lien `…/pull/new/<branche>` affiché par `git push`).
- Vérifier le sens : **base: `main` ← compare: `<branche>`** (la branche entre dans `main`, pas l'inverse) ; « ✓ Able to merge » signifie pas de conflit.
- Titre : « Sprint N : objectif » ; description : objectif, nouveautés (une ligne par story), technique, vérifications.
- « Create pull request ».

**2. Relire ce qui va entrer dans `main`**, dans les onglets de la demande :
- **Commits** : les commits de la branche ;
- **Files changed** : chaque fichier, lignes ajoutées en vert, retirées en rouge (le classeur `.xlsx` est binaire : GitHub montre seulement qu'il a changé) ;
- **Conversation** : la description et, en bas, l'état des vérifications.

**3. Attendre les tests.** En bas de « Conversation », la ligne « Tests » passe du jaune (en cours) au ✓ vert, en un peu plus d'une minute. Ils tournent à chaque envoi, même pour de la documentation. ✗ rouge : ne pas fusionner, corriger sur la branche et renvoyer.

**4. Pour une story : l'accepter, puis la passer à « terminée » sur la branche.** L'utilisateur accepte la story (sur le téléphone s'il y a un écran) ; son état passe à « terminée » dans le classeur des sprints, commité **sur la branche** et renvoyé ; les tests se relancent, attendre à nouveau le vert. Pour une branche sans story à clore (documentation, backlog), sauter cette étape.

**5. Fusionner.** Sur le bouton vert, vérifier avec la petite flèche que l'option est **« Create a merge commit »** (pas « Squash and merge » ni « Rebase and merge », qui réécrivent les commits), puis « Merge pull request » → « Confirm merge ». GitHub crée sur `main` un **commit de fusion** à deux parents (le dernier commit de `main` et celui de la branche) : il referme la boucle visible dans le graphe et porte le nom de la branche.

**6. Supprimer la branche sur GitHub** : bouton « Delete branch », qui apparaît juste après la fusion. Seule l'étiquette disparaît : les commits restent dans `main`, et « Restore branch » permettrait de la recréer. La demande de fusion reste consultable (onglet « Pull requests », filtre « Closed »).

**7. Mettre le poste à jour :**

```bash
git switch main                # revenir sur main
git pull                       # récupérer le commit de fusion créé par GitHub
git branch -d <branche>        # supprimer la branche locale (refusé si elle n'est pas entièrement fusionnée)
git fetch --prune              # oublier l'étiquette de la branche supprimée sur GitHub
```

**8. Vérifier le graphe** : dans VS Code, vue Contrôle de code source (`Ctrl+Maj+G`), section « Graph » ; ou `git log --graph --oneline --decorate --all`. Une nouvelle boucle se referme sur « Merge pull request #n ».

## Environnement technique

Poste de développement : Windows avec Ubuntu 24.04 dans WSL (le sous-système Linux de Windows), et VS Code connecté à WSL. Tout est installé dans le dossier personnel, sans droits administrateur. État au 23 novembre 2026 (T-01).

| Outil | Version | Emplacement | Rôle |
|---|---|---|---|
| Flutter (canal stable) | 3.50.1 | `~/development/flutter` | cadre de développement de l'application |
| Dart | 3.14.0 | inclus dans Flutter | langage de l'application |
| JDK Eclipse Temurin | 21.0.13 | `~/development/jdk-21` | Java complet, avec compilateur, utilisé par Gradle pour construire l'application Android |
| Android SDK, outils en ligne de commande | 23.0 | `~/Android/Sdk/cmdline-tools/latest` | installation des composants Android (`sdkmanager`) |
| Android SDK Platform | 36 | `~/Android/Sdk/platforms` | version d'Android visée à la compilation (l'application reste compatible avec Android 13) |
| Android SDK Build-Tools | 36.1.0 (36.0.0 ajouté par Gradle) | `~/Android/Sdk/build-tools` | outils de fabrication du paquet APK |
| Platform-tools (`adb`) | adb 1.0.41 | `~/Android/Sdk/platform-tools` | liaison avec le téléphone (installation, débogage) |
| usbipd-win (côté Windows) | 5.3.0 | `C:\Program Files\usbipd-win` | prête à WSL le téléphone branché en USB sur le PC |

Téléphone de test : Samsung Galaxy A55, Android 17, relié par câble USB (le débogage sans fil n'a pas pu être utilisé). Branchement et reconnexion : [`docs/environnement.md`](docs/environnement.md) et `scripts/brancher-telephone.sh`.

Un SDK (kit de développement) regroupe les outils et bibliothèques pour programmer une plateforme ; un JDK est le kit de développement Java ; `adb` (Android Debug Bridge) est l'outil qui pilote le téléphone depuis le PC.

Réglages :
- `~/.bashrc` définit `ANDROID_HOME`, `JAVA_HOME` et ajoute Flutter, `sdkmanager` et `adb` au `PATH` (bloc « Flutter et Android (Strata) ») ;
- `flutter config --jdk-dir ~/development/jdk-21` : le Java du système n'est qu'un JRE (Java d'exécution, sans compilateur) ;
- `flutter config --no-enable-linux-desktop --enable-web` : l'application ne vise qu'Android ; la cible web reste active seulement pour l'aperçu de widgets de VS Code (Widget Preview), qui affiche les écrans marqués `@Preview` dans un panneau ; statistiques d'usage de Flutter désactivées ;
- licences Android acceptées.

Installation (pour refaire le poste) :
1. Flutter : `git clone --depth 1 -b stable https://github.com/flutter/flutter.git ~/development/flutter`.
2. JDK : archive Temurin 21 pour Linux x64 (adoptium.net), décompressée dans `~/development/jdk-21`.
3. Android : archive `commandlinetools-linux-*_latest.zip` (developer.android.com) décompressée dans `~/Android/Sdk/cmdline-tools/latest`, puis `sdkmanager --licenses` et `sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.1.0"`.
4. Ajouter le bloc de `~/.bashrc` ci-dessus, ouvrir un nouveau terminal, lancer `flutter doctor`.

Vérification : `flutter doctor` est vert (Flutter, chaîne Android, ressources réseau) ; une application vide se construit (`flutter build apk --debug`), s'installe sur le téléphone et se recharge à chaud en 1 seconde environ.

## Documents de référence

Le cahier des charges, le BPMN, la matrice de traçabilité et le guide de méthode sont dans le projet d'analyse voisin (`../iFastLearn/docs/`, fichiers Word, non publiés). Le backlog de ce dépôt en est tiré et fait foi pour le contenu des stories.

## Licence

Aucune licence n'est accordée pour l'instant : le code est visible, mais tous droits réservés. Les polices de `assets/polices/` restent sous leur licence OFL.
