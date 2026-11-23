# Strata

Application Android de révision « apprendre par étapes » (Flutter, Android 13 ou plus récent, SQLite, planification FSRS).

## Organisation

- `backlog/` : source texte des user stories et de leurs critères d'acceptation ; chaque critère devient un test.
- Le code Flutter sera créé au sprint 0.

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
- `flutter config --no-enable-web --no-enable-linux-desktop` : seule la cible Android est active ; statistiques d'usage de Flutter désactivées ;
- licences Android acceptées.

Installation (pour refaire le poste) :
1. Flutter : `git clone --depth 1 -b stable https://github.com/flutter/flutter.git ~/development/flutter`.
2. JDK : archive Temurin 21 pour Linux x64 (adoptium.net), décompressée dans `~/development/jdk-21`.
3. Android : archive `commandlinetools-linux-*_latest.zip` (developer.android.com) décompressée dans `~/Android/Sdk/cmdline-tools/latest`, puis `sdkmanager --licenses` et `sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.1.0"`.
4. Ajouter le bloc de `~/.bashrc` ci-dessus, ouvrir un nouveau terminal, lancer `flutter doctor`.

Vérification : `flutter doctor` est vert (Flutter, chaîne Android, ressources réseau) ; une application vide se construit (`flutter build apk --debug`), s'installe sur le téléphone et se recharge à chaud en 1 seconde environ.

## Documents de référence

Le cahier des charges, le BPMN et la méthode sont dans le projet voisin `../iFastLearn/docs/` (fichiers Word, non versionnés ici).
