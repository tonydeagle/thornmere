#!/usr/bin/env bash
# Run every check at once. None of them changes the desktop.
set -uo pipefail
cd -- "$(dirname -- "$0")/.."
logs=$(mktemp -d)
names=() pids=()
check() { local name=$1; shift; "$@" >"$logs/$name" 2>&1 & names+=("$name"); pids+=("$!"); }
check install python3 -B tests/test-install.py
check control python3 -B almanac/tonydeagle.thornmere/tests/test-control.py
check solar node almanac/tonydeagle.thornmere/tests/test-solar.cjs
check hook ./extras/test-hook.sh
check seasons ./seasons/verify.sh
check plugin omarchy plugin validate "$PWD/almanac/tonydeagle.thornmere"
failed=0
for i in "${!pids[@]}"; do
  if wait "${pids[i]}"; then echo "pass  ${names[i]}"; else echo "FAIL  ${names[i]}"; cat "$logs/${names[i]}"; failed=1; fi
done
exit "$failed"
