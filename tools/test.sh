#!/usr/bin/env bash
# Import (builds class cache) then run headless tests. Usage: tools/test.sh [filter]
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/Tools/godot/godot}
[ -n "$SKIP_IMPORT" ] || $GODOT --headless --path . --import >/dev/null 2>&1 || true
if [ -n "$1" ]; then
  exec $GODOT --headless --path . -s res://tests/run_tests.gd -- --filter="$1"
else
  exec $GODOT --headless --path . -s res://tests/run_tests.gd
fi
