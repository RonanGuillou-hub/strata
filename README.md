# Strata

[![Tests](https://github.com/RonanGuillou-hub/strata/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/RonanGuillou-hub/strata/actions/workflows/tests.yml)

Application Android de révision « apprendre par étapes » (Flutter, Android 13 ou plus récent, SQLite, planification FSRS).

## Organisation

État au 23 novembre 2026 : socle de T-02 en place. L'application démarre sur un accueil vide aux couleurs de Strata (logo, polices de la charte), en français ; les fonctions arrivent story par story.

```
strata/
├── lib/                  code de l'application (Dart)
├── test/                 tests automatiques
├── android/              enveloppe Android générée par Flutter (identifiant fr.strata.strata, version minimale d'Android)
├── assets/               polices (avec leurs licences OFL), logo, sources de l'icône
├── pubspec.yaml          carte d'identité du projet : nom, version, bibliothèques, polices, icône
├── analysis_options.yaml règles de l'analyse du code (flutter analyze)
├── backlog/              stories en Markdown : fait foi pour le contenu (story, critères, exigences)
├── sprints/              classeur des sprints : fait foi pour le sprint et l'état de chaque story
├── docs/                 documents de développement (environnement.md : brancher le téléphone ; tests.md : tests et convention ; pdf-depuis-edge.md : enregistrer une page web en PDF)
├── integration_test/     tests de bout en bout, lancés sur le téléphone
├── scripts/              brancher-telephone.sh, tests.sh, tests-telephone.sh, chercher-tests.sh
└── .vscode/              réglages VS Code (lancement par F5, chemin de Flutter)
```

Les dossiers `.dart_tool/`, `build/`, `.idea/` et `.widget_preview/` sont fabriqués par Flutter et VS Code, et ignorés par git.

Chaque critère d'acceptation du backlog devient au moins un test, dont le nom porte la référence (`US-12 CA-2`).

### Couches de `lib/`

```
lib/
├── main.dart     démarrage de l'application
├── app.dart      l'application : thème, français, premier écran
├── theme/        couleurs (couleurs_strata.dart) et thème (theme_strata.dart) du design system
├── donnees/      base SQLite : les 14 tables, lecture et écriture (vide, arrive avec T-04)
├── regles/       règles métier sans écran : séance, série du jour, FSRS, plafond (vide pour l'instant)
└── ecrans/       les écrans du cahier des charges (pour l'instant accueil.dart)
```

Chaque couche n'appelle que celle du dessous (écrans → règles → données) : les règles se testent sans écran ni téléphone. `test/` reprend la même découpe, plus `test/socle/` pour les vérifications sur les fichiers du projet (polices, icône, version d'Android). Tests : à chaque envoi sur GitHub, l'intégration continue (`.github/workflows/tests.yml`) lance l'analyse et les tests unitaires et d'écran ; en local, `scripts/tests.sh` (avec la couverture) et `scripts/tests-telephone.sh` (bout en bout) ; voir [`docs/tests.md`](docs/tests.md).

Icône de l'application : bouton à tuile vert vif (`assets/icone/`), générée par `dart run flutter_launcher_icons` (réglages dans `pubspec.yaml`).

### Où voir les interfaces

| Quoi | Où |
|---|---|
| Écrans prévus (contenu, enchaînement) | cahier des charges, partie 4 : 9 écrans et schéma de navigation (`../iFastLearn/docs/`) |
| Style visé (couleurs, polices, logo) | design system Strata (artifact claude.ai, lien dans `../iFastLearn/REPRISE.md`), aligné sur la charte `../iFastLearn/docs/Strata – Identité visuelle (logo et charte).pdf` ; logos dans `../iFastLearn/identite/` |
| Code d'un écran | `lib/` (plus tard `lib/ecrans/`) |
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

Règle choisie le 23 novembre 2026, appliquée à partir du sprint 1 :

- **`main` reste toujours dans un état qui marche** : on n'y travaille pas directement.
- **Une branche par story**, partie de `main`, nommée `type/story-description` avec les types des messages de commit : `feat/US-01-creer-un-cours`, `spike/T-09-consigne`, `fix/T-01-reconnexion`. L'intégration continue la teste à chaque envoi sur GitHub.
- **Fusion dans `main` par une demande de fusion** (pull request) sur GitHub, quand la story est acceptée et que les tests de la branche sont verts ; la branche est ensuite supprimée. La demande de fusion se crée depuis la page du dépôt sur GitHub (bouton « Compare & pull request » qui apparaît après l'envoi de la branche).
- **Un tag par sprint**, posé sur `main` après la rétrospective, qui clôt le sprint : `sprint-0`, `sprint-1`… Un tag publié ne se déplace pas (seule exception : `sprint-0`, posé sur la revue avant que la règle ne change). Un **tag** est une étiquette fixe sur un commit : il permet de retrouver le code tel qu'il était à la fin du sprint (`git checkout sprint-0`).

Pas de branche par sprint : la story est l'unité de livraison, et le tag marque la fin du sprint.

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

Le cahier des charges, le BPMN et la méthode sont dans le projet voisin `../iFastLearn/docs/` (fichiers Word, non versionnés ici).
