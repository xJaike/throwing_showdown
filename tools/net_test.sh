#!/usr/bin/env bash
# Plays real LAN matches between separate processes on this machine, four scenarios at once.
cd "$(dirname "$0")/.."
# Godot reads controllers even headless: keep a real one from steering the tests.
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0001/0x0001
GODOT=${GODOT:-$HOME/Tools/godot/godot}
[ -n "$SKIP_IMPORT" ] || $GODOT --headless --path . --import >/dev/null 2>&1
L=$(mktemp -d)
run() { exec timeout 75 $GODOT --headless --audio-driver Dummy --path . -s res://tools/net_test.gd -- "$@"; }
scenario() { # name port clients [extra client id]
  local name=$1 port=$2 n=$3 extra=$4 pids="" ok=0
  run role=host id=0 scenario=$name base=$port clients=$n >"$L/$name.0" 2>&1 & pids="$!"
  sleep 1
  for i in $(seq 1 $n) $extra; do
    run role=client id=$i scenario=$name base=$port clients=$n >"$L/$name.$i" 2>&1 & pids="$pids $!"
  done
  # stop the whole scenario as soon as one process fails
  while kill -0 $pids 2>/dev/null; do
    if grep -qE "SCRIPT ERROR|^FAIL" "$L/$name".*; then sleep 1; kill $pids 2>/dev/null; ok=1; break; fi
    sleep 0.3
  done
  for p in $pids; do wait $p || ok=1; done
  grep -q "SCRIPT ERROR" "$L/$name".* && ok=1
  [ "$(grep -hoE '^RESULT.*' "$L/$name".* | sort -u | wc -l)" -gt 1 ] && { echo "  devices disagree on the result"; ok=1; }
  if [ $ok -eq 0 ]; then echo "ok   $name  $(grep -hoE '^RESULT.*' "$L/$name".0)"; else echo "FAIL $name"; grep -HE "^FAIL|^RESULT|ERROR" "$L/$name".* | sort | uniq -c | head -12; fi
  grep -hE "^SMOOTH" "$L/$name".* | sed 's/^/       /'
  return $ok
}
scenario full 47800 7 & A=$!
scenario quit 47810 2 & B=$!
scenario hostquit 47820 1 & C=$!
scenario late 47830 1 9 & D=$!
R=0; for p in $A $B $C $D; do wait $p || R=1; done
[ $R -eq 0 ] && echo "LAN OK" || echo "LAN FAILED (logs: $L)"
exit $R
