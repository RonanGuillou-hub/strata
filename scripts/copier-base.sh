#!/usr/bin/env bash
# Copie une base de « Strata dev » depuis le téléphone vers bases/, pour la lire dans VS Code (extension SQLite Viewer).
# Usage : scripts/copier-base.sh [dev|test]   (dev par défaut : strata.db ; test : strata_test.db)
# Seule l'application de développement se laisse lire (run-as) : la base de « Strata », l'usage réel, reste protégée.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"

APPLI=fr.strata.strata.debug
case "${1:-dev}" in
  dev) FICHIER=strata.db ;;
  test) FICHIER=strata_test.db ;;
  *) echo "Usage : scripts/copier-base.sh [dev|test]" >&2; exit 1 ;;
esac

scripts/brancher-telephone.sh >/dev/null || scripts/brancher-telephone.sh

if ! adb shell run-as "$APPLI" ls "databases/$FICHIER" >/dev/null 2>&1; then
  echo "Pas de base $FICHIER dans « Strata dev » : lancer l'application (F5) ou les tests d'abord." >&2
  exit 1
fi

# Arrêter l'application, pour ne pas copier une écriture en cours.
adb shell am force-stop "$APPLI"

mkdir -p bases
SORTIE="bases/strata-${1:-dev}.db"
adb exec-out run-as "$APPLI" cat "databases/$FICHIER" > "$SORTIE"
echo "Copiée : $SORTIE ($(wc -c < "$SORTIE") octets). L'ouvrir dans VS Code (clic sur le fichier)."
