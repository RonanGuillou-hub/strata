#!/usr/bin/env bash
# Lance les tests unitaires et d'écran, puis affiche la couverture du code (T-03 CA-3).
# Usage : scripts/tests.sh            (depuis la racine du dépôt ou ailleurs)
#         scripts/tests.sh --rapide   (sans la couverture : à lancer sur le PC avant un commit)
# Deux accélérations (T-19) : les fichiers de tests sont réunis en lots, pour ne pas compiler l'application une fois
# par fichier, et les bases d'essai sont écrites en mémoire vive, pour ne pas attendre le disque.
# Détail par fichier : coverage/lcov.info ; les tests de bout en bout sont dans scripts/tests-telephone.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

couverture=(--coverage)
if [ "${1:-}" = "--rapide" ]; then couverture=(); shift; fi

nettoyer() { rm -rf test/lots ${memoire:+"$memoire"}; }
trap nettoyer EXIT
if [ -d /dev/shm ] && [ -w /dev/shm ]; then
  memoire=$(mktemp -d /dev/shm/strata-tests.XXXXXX)
  export TMPDIR="$memoire"
fi

# Autant de lots que de processeurs, 12 au plus ; chaque lot reçoit des fichiers d'une taille totale voisine.
processeurs=$(nproc)
lots=$((processeurs < 12 ? processeurs : 12))
rm -rf test/lots && mkdir test/lots
find test -name '*_test.dart' -printf '%s %P\n' | sort -k1,1nr -k2 | awk -v lots="$lots" '
  {
    choisi = 0
    for (i = 1; i < lots; i++) if (taille[i] < taille[choisi]) choisi = i
    taille[choisi] += $1
    imports[choisi] = imports[choisi] sprintf("import \x27../%s\x27 as t%d;\n", $2, NR)
    appels[choisi] = appels[choisi] sprintf("  group(\x27%s\x27, t%d.main);\n", $2, NR)
  }
  END {
    for (i = 0; i < lots; i++) if (imports[i] != "")
      printf "import \x27package:flutter_test/flutter_test.dart\x27;\n%svoid main() {\n%s}\n", imports[i], appels[i] \
        > sprintf("test/lots/lot%02d_test.dart", i + 1)
  }'

flutter test "${couverture[@]}" -j "$lots" "$@" test/lots
[ ${#couverture[@]} -gt 0 ] || exit 0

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
