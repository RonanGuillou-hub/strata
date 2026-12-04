#!/usr/bin/env bash
# Charge le jeu d'essai (tool/jeu_essai.dart), ou la base donnée en argument (une sauvegarde de bases/, une base
# d'essai préparée), dans l'application de production « Strata » du téléphone, à la place de sa base. Les données de « Strata » sont perdues : la base actuelle est d'abord sauvegardée dans bases/.
#
# Android ne laisse écrire dans la base que d'une application débogable (run-as), et Flutter ignore `isDebuggable`
# pour la release. Le script rend donc le manifeste débogable le temps de l'opération, installe cette version
# par-dessus (même clé : les données restent), remplace la base, puis rétablit le manifeste et réinstalle la release
# normale. Le manifeste est rétabli même en cas d'erreur.
#
# Usage : scripts/charger-jeu-essai.sh [base.db]
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"

APPLI=fr.strata.strata
MANIFESTE=android/app/src/main/AndroidManifest.xml
TEMP=$(mktemp -d)
cp "$MANIFESTE" "$TEMP/AndroidManifest.xml"
retablir() { cp "$TEMP/AndroidManifest.xml" "$MANIFESTE"; rm -rf "$TEMP"; }
trap retablir EXIT

scripts/brancher-telephone.sh >/dev/null || scripts/brancher-telephone.sh

if [ $# -ge 1 ]; then
  echo "1. Base donnée : $1"
  cp "$1" "$TEMP/strata.db"
else
  echo "1. Génération du jeu d'essai…"
  STRATA_JEU_SORTIE="$TEMP/strata.db" flutter test tool/jeu_essai.dart --reporter=silent >/dev/null
fi
sqlite3 "$TEMP/strata.db" "SELECT 'Base : ' || (SELECT COUNT(*) FROM cours) || ' cours, ' || (SELECT COUNT(*) FROM carte) || ' cartes, ' || (SELECT COUNT(*) FROM seance) || ' séances.';"

echo "2. Version débogable, le temps de l'opération…"
sed -i '1s|<manifest xmlns:android="http://schemas.android.com/apk/res/android">|<manifest xmlns:android="http://schemas.android.com/apk/res/android" xmlns:tools="http://schemas.android.com/tools">|' "$MANIFESTE"
sed -i '0,/    <application/s|    <application|    <application android:debuggable="true" tools:ignore="HardcodedDebugMode"|' "$MANIFESTE"
flutter build apk --release >/dev/null
adb install -r --no-streaming build/app/outputs/flutter-apk/app-release.apk >/dev/null

echo "3. Sauvegarde de la base actuelle, puis chargement…"
mkdir -p bases
SAUVEGARDE="bases/sauvegarde-prod-$(date +%Y-%m-%d-%H%M).db"
adb shell am force-stop "$APPLI"
if adb shell run-as "$APPLI" ls databases/strata.db >/dev/null 2>&1; then
  adb exec-out run-as "$APPLI" cat databases/strata.db > "$SAUVEGARDE"
  echo "   Ancienne base : $SAUVEGARDE"
fi
adb push "$TEMP/strata.db" /data/local/tmp/strata-jeu.db >/dev/null
adb shell "run-as $APPLI sh -c 'mkdir -p databases && cat /data/local/tmp/strata-jeu.db > databases/strata.db && rm -f databases/strata.db-journal databases/strata.db-wal databases/strata.db-shm'"
adb shell rm /data/local/tmp/strata-jeu.db
[ "$(adb exec-out run-as "$APPLI" cat databases/strata.db | sha256sum)" = "$(sha256sum < "$TEMP/strata.db")" ] ||
  { echo "La base copiée diffère de la base à charger." >&2; exit 1; }

echo "4. Retour à la version normale (non débogable)…"
retablir
trap - EXIT
flutter build apk --release >/dev/null
adb install -r --no-streaming build/app/outputs/flutter-apk/app-release.apk >/dev/null
echo "Base chargée dans « Strata »."
