#!/usr/bin/env bash
# Construit « Strata » signée par la clé de diffusion (T-11) et l'envoie aux testeurs par Firebase App Distribution
# (T-12 CA-1) : groupe « proches », notes de version lues dans diffusion/notes.txt. Puis publie le numéro de la
# version dans Remote Config, pour l'alerte à l'ouverture (US-44 CA-1).
# Usage : scripts/diffuser.sh [groupe]   (par défaut : proches)
# Avant : monter le numéro de version dans pubspec.yaml (le nombre après « + » à chaque envoi) et écrire les notes.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$HOME/development/flutter/bin:$PATH"

# L'identifiant de l'application Android dans le projet Firebase « Strata » (pas un secret).
APPLI_FIREBASE=1:432075534677:android:0d89ecd5f5bb119dc0bfdc
GROUPE=${1:-proches}
NOTES=diffusion/notes.txt
# L'adresse qui reçoit les signalements (US-41 CA-5) : une ligne, hors de git ; jamais écrite dans le code.
ADRESSE=diffusion/adresse-retour.txt
DERNIERE=diffusion/derniere-version.txt

version=$(awk '/^version:/ {print $2; exit}' pubspec.yaml)
[ -f android/key.properties ] || { echo "Clé de diffusion absente : voir « Signer la version d'usage réel » du README." >&2; exit 1; }
if [ -f "$DERNIERE" ] && [ "$(cat "$DERNIERE")" = "$version" ]; then
  echo "La version $version a déjà été envoyée : monter le nombre après « + » dans pubspec.yaml (T-11 CA-3)." >&2
  exit 1
fi
if [ ! -s "$NOTES" ] || ! grep -q "[^[:space:]]" "$NOTES"; then
  echo "Notes de version vides : écrire $NOTES (ce qui change pour les testeurs)." >&2
  exit 1
fi
[ -s "$ADRESSE" ] || { echo "Adresse des signalements absente : écrire $ADRESSE (une ligne, l'adresse)." >&2; exit 1; }
adresse=$(tr -d '[:space:]' < "$ADRESSE")
firebase login:list 2>/dev/null | grep -q "Logged in as" \
  || { echo "Outil firebase non connecté : lancer « firebase login --no-localhost »." >&2; exit 1; }
[ -z "$(git status --porcelain -- lib pubspec.yaml android)" ] \
  || echo "Attention : des modifications non commises seront dans la version envoyée." >&2

echo "Version $version, groupe « $GROUPE »."
echo "--- Notes de version ---"; cat "$NOTES"; echo "-----------------------"
read -r -p "Envoyer ? [o/N] " reponse
[ "$reponse" = "o" ] || [ "$reponse" = "O" ] || { echo "Rien n'est envoyé."; exit 0; }

flutter build apk --release --dart-define=STRATA_ADRESSE_RETOUR="$adresse"
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app "$APPLI_FIREBASE" --release-notes-file "$NOTES" --groups "$GROUPE"
echo "$version" > "$DERNIERE"
# L'envoi est compté ; publier son numéro pour l'alerte à l'ouverture (US-44 CA-1). Un échec ne l'annule pas.
numero=${version##*+}
scripts/publier-version.sh "$numero" \
  || echo "Attention : numéro $numero non publié dans Remote Config ; le refaire : scripts/publier-version.sh $numero" >&2
echo "Envoyée. Commiter $DERNIERE et $NOTES (chore(T-12): diffusion $version), puis vérifier l'arrivée sur un téléphone."
