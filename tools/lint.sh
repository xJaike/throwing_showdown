#!/usr/bin/env bash
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/Tools/godot/godot}
[ -n "$SKIP_IMPORT" ] || $GODOT --headless --path . --import >/dev/null 2>&1
timeout 60 $GODOT --headless --path . -s res://tools/lint.gd 2>&1 | grep -E "Parse Error|^BAD|lint:|at: GDScript::reload" | sed 's/SCRIPT ERROR: //; s/ *at: GDScript::reload/    @/' | grep -v "Failed to compile depended" | head -${1:-40}
