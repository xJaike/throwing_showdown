#!/usr/bin/env bash
# Takes several screenshots at once. Usage: tools/shots.sh outdir "args for shot 1" "args for shot 2" ...
cd "$(dirname "$0")/.."
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0001/0x0001
GODOT=${GODOT:-$HOME/Tools/godot/godot}
LINT=$(tools/lint.sh); echo "$LINT"; [[ $LINT == *"lint: 0 bad"* ]] || exit 1
O=$1; shift; i=0
for a in "$@"; do i=$((i+1))
  timeout 40 $GODOT --path . --audio-driver Dummy -s res://tools/shot.gd -- "$O/q$i.png" $a >"$O/q$i.log" 2>&1 &
done
wait
grep -h ERROR "$O"/q*.log | sort | uniq -c | sort -rn | head -5
