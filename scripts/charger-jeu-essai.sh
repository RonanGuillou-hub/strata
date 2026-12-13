#!/usr/bin/env bash
# Charge le jeu d'essai (tool/jeu_essai.dart), fabriqué sans service d'IA, dans « Strata dev » sur le téléphone (T-20) :
# l'application de développement, installée à côté de « Strata », dont les données ne sont ni lues ni modifiées.
# Construit et installe « Strata dev », puis remplace sa base. Passe par l'adb de Windows (docs/environnement.md).
# La construction prend l'adresse des signalements (diffusion/adresse-retour.txt, jamais affichée) : le drapeau
# marche dans « Strata dev » (T-22).
#
# Usage : scripts/charger-jeu-essai.sh [--en-tete dictee,sens] [--sans-construire] [base.db]
#   --en-tete          types de cartes à mettre au début de la séance d'essai (T-20 CA-4)
#   --sans-construire  garde la « Strata dev » déjà installée, et ne change que sa base
#   base.db            une autre base que le jeu d'essai, par exemple une copie de sauvegarde
set -euo pipefail
cd "$(dirname "$0")/.."

APPLI=fr.strata.strata.debug
ADRESSE=diffusion/adresse-retour.txt
DOSSIER=/mnt/c/Users/ronan.guillou/Android
DOSSIER_WIN='C:\Users\ronan.guillou\Android'
ADB="$DOSSIER/platform-tools/adb.exe"

en_tete=""; construire=oui; base=""
while [ $# -gt 0 ]; do
  case "$1" in
    --en-tete) en_tete=${2:?types de cartes attendus après --en-tete}; shift 2 ;;
    --sans-construire) construire=non; shift ;;
    -*) echo "Option inconnue : $1" >&2; exit 1 ;;
    *) base=$1; shift ;;
  esac
done

[ -x "$ADB" ] || { echo "adb de Windows introuvable : voir docs/environnement.md." >&2; exit 1; }
"$ADB" devices | tr -d '\r' | grep -q 'device$' \
  || { echo "Téléphone non vu par Windows : câble branché, débogage USB autorisé ?" >&2; exit 1; }

TEMP=$(mktemp -d)
trap 'rm -rf "$TEMP" "$DOSSIER/strata-jeu.db"' EXIT

if [ -n "$base" ]; then
  cp "$base" "$TEMP/strata.db"
else
  echo "1. Génération du jeu d'essai…"
  STRATA_JEU_SORTIE="$TEMP/strata.db" STRATA_JEU_EN_TETE="$en_tete" \
    flutter test tool/jeu_essai.dart --reporter=compact > "$TEMP/journal" 2>&1 || { tail -15 "$TEMP/journal" >&2; exit 1; }
fi

if [ "$construire" = oui ]; then
  echo "2. Construction et installation de « Strata dev »…"
  adresse=""
  if [ -s "$ADRESSE" ]; then
    adresse=$(tr -d '[:space:]' < "$ADRESSE")
  else
    echo "   Adresse des signalements absente ($ADRESSE) : le signalement est désactivé dans « Strata dev »."
  fi
  flutter build apk --debug --target-platform android-arm64 --dart-define=STRATA_COULEURS_TEST=true \
    --dart-define=STRATA_ADRESSE_RETOUR="$adresse" > "$TEMP/journal" 2>&1 || { tail -15 "$TEMP/journal" >&2; exit 1; }
  scripts/installer-telephone.sh build/app/outputs/flutter-apk/app-debug.apk
fi

echo "3. Chargement de la base…"
cp "$TEMP/strata.db" "$DOSSIER/strata-jeu.db"
"$ADB" push "$DOSSIER_WIN\\strata-jeu.db" /data/local/tmp/strata-jeu.db > /dev/null
"$ADB" shell am force-stop "$APPLI"
"$ADB" shell "run-as $APPLI sh -c 'mkdir -p databases && cat /data/local/tmp/strata-jeu.db > databases/strata.db && rm -f databases/strata.db-journal databases/strata.db-wal databases/strata.db-shm'"
"$ADB" shell rm /data/local/tmp/strata-jeu.db
[ "$("$ADB" exec-out run-as "$APPLI" cat databases/strata.db | sha256sum)" = "$(sha256sum < "$TEMP/strata.db")" ] \
  || { echo "La base copiée diffère de la base à charger." >&2; exit 1; }
echo "Jeu d'essai chargé dans « Strata dev »."
