#!/usr/bin/env bash
# Lance les tests de bout en bout (integration_test/) sur le téléphone relié (T-03 CA-4).
# Usage : scripts/tests-telephone.sh [fichier de test]   (par défaut : tout integration_test/)
# Garder le téléphone déverrouillé pendant les tests.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/brancher-telephone.sh >/dev/null || scripts/brancher-telephone.sh
appareil=$(adb devices | awk 'NR>1 && $2 == "device" {print $1; exit}')
[ -n "$appareil" ] || { echo "Aucun téléphone prêt." >&2; exit 1; }

echo "Tests de bout en bout sur le téléphone $appareil…"
flutter test "${1:-integration_test}" -d "$appareil"
