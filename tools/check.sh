#!/usr/bin/env bash
# Runs every check at once: rules, slow bot matches, compile check and the UI flow.
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/Tools/godot/godot}
$GODOT --headless --path . --import >/dev/null 2>&1
export SKIP_IMPORT=1
L=$(mktemp -d)
tools/test.sh >"$L/rules" 2>&1 & P1=$!
tools/test.sh slow >"$L/slow" 2>&1 & P2=$!
tools/lint.sh >"$L/lint" 2>&1 & P3=$!
timeout 60 $GODOT --headless --path . -s res://tools/flow_test.gd >"$L/flow" 2>&1 & P4=$!
R=0
for p in $P1 $P2 $P4; do wait $p || R=1; done
wait $P3; grep -q "lint: 0 bad" "$L/lint" || R=1
grep -hE "FAIL|^ +- |[0-9]+ tests|^lint|^BAD|^flow|SCRIPT ERROR" "$L"/*
[ $R -eq 0 ] && echo "ALL OK" || echo "FAILED (logs: $L)"
exit $R
