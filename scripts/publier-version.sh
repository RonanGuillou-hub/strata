#!/usr/bin/env bash
# Publie dans Remote Config le numéro de la dernière version envoyée aux testeurs (US-44 CA-1) : Strata le compare au
# sien à l'ouverture et annonce une version plus récente. Publie aussi son nom (« 1.2.0 »), que Strata affiche (T-21).
# Appelé par scripts/diffuser.sh après un envoi.
# Usage : scripts/publier-version.sh [--modele] [numéro [nom]]
#   par défaut : le numéro après « + » et le nom avant « + » dans pubspec.yaml
#   --modele   affiche le modèle de Remote Config, sans rien publier
# Essai : publier un numéro plus grand que la version installée, ouvrir Strata, puis republier le bon numéro.
# Le modèle de Remote Config est remplacé en entier : ces deux paramètres sont les seuls que Strata lit.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"

PROJET=strata-e4b68
modele=non
if [ "${1:-}" = --modele ]; then modele=oui; shift; fi
version=$(awk '/^version:/ {print $2; exit}' pubspec.yaml)
numero=${1:-$(cut -d+ -f2 <<< "$version")}
nom=${2:-$(cut -d+ -f1 <<< "$version")}
[[ "$numero" =~ ^[0-9]+$ ]] || { echo "Numéro invalide : « $numero » (un nombre entier)." >&2; exit 1; }
[[ "$nom" =~ ^[0-9]+(\.[0-9]+)*$ ]] || { echo "Nom invalide : « $nom » (comme 1.2.0)." >&2; exit 1; }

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
    },
    "derniere_version_nom": {
      "defaultValue": { "value": "$nom" },
      "description": "Nom (avant « + ») de la dernière version envoyée aux testeurs (T-21).",
      "valueType": "STRING"
    }
  }
}
JSON
if [ "$modele" = oui ]; then cat "$dossier/remoteconfig.template.json"; exit 0; fi
(cd "$dossier" && firebase deploy --only remoteconfig --project "$PROJET" --non-interactive)
echo "Remote Config : derniere_version = $numero, derniere_version_nom = $nom."
