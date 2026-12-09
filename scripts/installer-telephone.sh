#!/usr/bin/env bash
# Installe la version construite sur le téléphone de test par l'adb de Windows (9/12/2026) : le câble USB est lu
# directement par Windows, sans passer par usbipd, qui lâchait sur les gros fichiers. Remplace l'application sans
# toucher à ses données (install -r) ; ne jamais désinstaller. Procédure : docs/environnement.md.
# Usage : scripts/installer-telephone.sh [fichier.apk]   (par défaut, la version de production construite)
set -eu

APK="${1:-build/app/outputs/flutter-apk/app-release.apk}"
DOSSIER_WIN='C:\Users\ronan.guillou\Android'
DOSSIER="/mnt/c/Users/ronan.guillou/Android"
ADB="$DOSSIER/platform-tools/adb.exe"

[ -x "$ADB" ] || { echo "adb de Windows introuvable : voir docs/environnement.md." >&2; exit 1; }
[ -f "$APK" ] || { echo "Fichier introuvable : $APK" >&2; exit 1; }

# Windows lit mal les fichiers d'Ubuntu : copie dans le dossier Windows.
cp "$APK" "$DOSSIER/strata.apk"
if ! "$ADB" devices | tr -d '\r' | grep -q 'device$'; then
  echo "Téléphone non vu par Windows : câble branché, débogage USB autorisé ?" >&2
  exit 1
fi
"$ADB" install -r "$DOSSIER_WIN\\strata.apk" | tr -d '\r'
