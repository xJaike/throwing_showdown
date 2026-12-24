#!/usr/bin/env bash
# Runs every check at once: rules, bot matches, power balance, compile check, UI flow and LAN.
cd "$(dirname "$0")/.."
# Godot reads controllers even headless: keep a real one from steering the tests.
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0001/0x0001
GODOT=${GODOT:-$HOME/Tools/godot/godot}
[ -n "$SKIP_IMPORT" ] || $GODOT --headless --path . --import >/dev/null 2>&1
export SKIP_IMPORT=1
L=$(mktemp -d)
tools/test.sh >"$L/rules" 2>&1 & P1=$!
tools/test.sh slow >"$L/slow" 2>&1 & P2=$!
tools/lint.sh >"$L/lint" 2>&1 & P3=$!
timeout 60 $GODOT --headless --path . -s res://tools/flow_test.gd >"$L/flow" 2>&1 & P4=$!
tools/net_test.sh >"$L/lan" 2>&1 & P5=$!
SHARDS=12
for i in $(seq 0 $((SHARDS-1))); do
  timeout 120 $GODOT --headless --path . -s res://tools/balance.gd -- $i $SHARDS >"$L/bal$i" 2>&1 & B="$B $!"
done
R=0
for p in $B; do wait $p || R=1; done
cat "$L"/bal* | awk '/^P /{g[$2]+=$3; w[$2]+=$4} END{for(p in g){n++; r=w[p]/g[p]; printf "  %-10s %2.0f%% of %d\n",p,r*100,g[p]; if(r>0.30)bad=1} exit (bad||n!=10)}' || { echo "power balance FAIL"; R=1; }
for p in $P1 $P2 $P4 $P5; do wait $p || R=1; done
wait $P3; grep -q "lint: 0 bad" "$L/lint" || R=1
grep -hE "FAIL|^ +- |[0-9]+ tests|^lint|^BAD|^flow|SCRIPT ERROR" "$L"/{rules,slow,lint,flow}
cat "$L/lan"
[ $R -eq 0 ] && echo "ALL OK" || echo "FAILED (logs: $L)"
exit $R
