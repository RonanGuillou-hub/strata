#!/usr/bin/env bash
# Lance les tests de bout en bout (integration_test/) sur le téléphone relié (T-03 CA-4).
# Usage : scripts/tests-telephone.sh [fichier de test]   (par défaut : tout integration_test/)
# Garder le téléphone déverrouillé pendant les tests.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/Android/Sdk/platform-tools:$HOME/development/flutter/bin:$PATH"

scripts/brancher-telephone.sh >/dev/null || scripts/brancher-telephone.sh
appareil=$(adb devices | awk 'NR>1 && $2 == "device" {print $1; exit}')
[ -n "$appareil" ] || { echo "Aucun téléphone prêt." >&2; exit 1; }

echo "Tests de bout en bout sur le téléphone $appareil…"
# Base à part pour les tests, recréée à chaque lancement, dans l'application « Strata dev » (T-04 CA-6).
# --no-uninstall : sans lui, flutter test désinstalle ensuite fr.strata.strata (il ignore le suffixe .debug),
# c'est-à-dire la version d'usage réel, avec toutes ses données.
# À la fin, réussite ou échec, on retire « Strata dev » : son point d'entrée est le programme de test, qui reste
# figé sur l'écran de démarrage si on l'ouvre à la main. Identifiant exact : « Strata » n'est jamais touchée.
trap 'adb -s "$appareil" uninstall fr.strata.strata.debug >/dev/null 2>&1 || true' EXIT
flutter test "${1:-integration_test}" -d "$appareil" --dart-define=STRATA_BASE=strata_test.db --no-uninstall
