#!/usr/bin/env bash
# Publie dans Remote Config le numéro de la dernière version envoyée aux testeurs (US-44 CA-1) : Strata le compare au
# sien à l'ouverture et annonce une version plus récente. Appelé par scripts/diffuser.sh après un envoi.
# Usage : scripts/publier-version.sh [numéro]   (par défaut : le nombre après « + » dans pubspec.yaml)
# Essai : publier un numéro plus grand que la version installée, ouvrir Strata, puis republier le bon numéro.
# Le modèle de Remote Config est remplacé en entier : ce paramètre est le seul que Strata lit.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"

PROJET=strata-e4b68
numero=${1:-$(awk '/^version:/ {print $2; exit}' pubspec.yaml | cut -d+ -f2)}
[[ "$numero" =~ ^[0-9]+$ ]] || { echo "Numéro invalide : « $numero » (un nombre entier)." >&2; exit 1; }

# « firebase deploy » lit firebase.json dans le dossier courant : un dossier temporaire, rien dans le dépôt.
dossier=$(mktemp -d)
trap 'rm -rf "$dossier"' EXIT
cat > "$dossier/firebase.json" <<JSON
{ "remoteconfig": { "template": "remoteconfig.template.json" } }
JSON
cat > "$dossier/remoteconfig.template.json" <<JSON
{
  "parameters": {
    "derniere_version": {
      "defaultValue": { "value": "$numero" },
      "description": "Numéro (après « + ») de la dernière version envoyée aux testeurs (US-44).",
      "valueType": "NUMBER"
    }
  }
}
JSON
(cd "$dossier" && firebase deploy --only remoteconfig --project "$PROJET" --non-interactive)
echo "Remote Config : derniere_version = $numero."
