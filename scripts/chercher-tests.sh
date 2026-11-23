#!/usr/bin/env bash
# Trouve les tests qui couvrent une référence du backlog (T-03 CA-2).
# Usage : scripts/chercher-tests.sh "US-12 CA-2"    ou    scripts/chercher-tests.sh T-02
set -euo pipefail
cd "$(dirname "$0")/.."

[ $# -eq 1 ] || { echo "Usage : $0 \"US-12 CA-2\"" >&2; exit 2; }
grep -rnE "(test|testWidgets)\(\s*'$1[ :]" test integration_test --include='*_test.dart' \
  || { echo "Aucun test pour « $1 »." >&2; exit 1; }
