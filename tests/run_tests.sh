#!/bin/bash
# Renders both UGens offline (NRT) and analyses the result. Install the UGens first.
# Usage: bash tests/run_tests.sh   (set SCLANG if sclang is somewhere else)
cd "$(dirname "$0")" || exit 1
SCLANG="${SCLANG:-/Applications/SuperCollider.app/Contents/MacOS/sclang}"
OUT="$(mktemp -d)"; status=0
for t in crossfade resonator; do
  echo "=== $t ==="
  "$SCLANG" "$t.scd" "$OUT" > "$OUT/$t.log" 2>&1
  [ -f "$OUT/$t.wav" ] || { echo "No audio rendered:"; tail -20 "$OUT/$t.log"; status=1; continue; }
  python3 "$t.py" "$OUT/$t.wav" || status=1
done
exit $status
