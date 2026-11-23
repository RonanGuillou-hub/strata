#!/usr/bin/env bash
# Lance les tests unitaires et d'écran, puis affiche la couverture du code (T-03 CA-3).
# Usage : scripts/tests.sh          (depuis la racine du dépôt ou ailleurs)
# Détail par fichier : coverage/lcov.info ; les tests de bout en bout sont dans scripts/tests-telephone.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter test --coverage "$@"

lcov=coverage/lcov.info
[ -f "$lcov" ] || { echo "Pas de fichier $lcov : couverture non calculée." >&2; exit 1; }

echo
echo "Couverture du code (lignes exécutées par les tests) :"
awk -F: '
  /^SF:/ { fichier = substr($0, 4) }
  /^LF:/ { total[fichier] = $2; lignes += $2 }
  /^LH:/ { couvertes[fichier] = $2; touchees += $2 }
  END {
    for (f in total) {
      p = total[f] ? 100 * couvertes[f] / total[f] : 100
      printf "  %5.1f %%  %4d / %-4d  %s\n", p, couvertes[f], total[f], f
    }
    p = lignes ? 100 * touchees / lignes : 100
    printf "  -----\n  %5.1f %%  %4d / %-4d  total\n", p, touchees, lignes
  }' "$lcov" | sed 's/\./,/'
