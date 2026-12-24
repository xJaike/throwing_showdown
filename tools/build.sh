#!/usr/bin/env bash
# Builds the game into build/. Usage: tools/build.sh [android|desktop|all|emulator]
# "emulator" makes build/emulator.apk, which draws with OpenGL because the Android emulator shows Vulkan as black.
# Android gives a debug-signed APK for sharing between your own phones (not for the Play Store).
set -eo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/Tools/godot/godot}
export JAVA_HOME=${JAVA_HOME:-$(ls -d $HOME/.local/share/mise/installs/java/temurin-17* | head -1)}
export PATH="$JAVA_HOME/bin:$PATH"
MODE=${1:-all}
mkdir -p build; touch build/.gdignore
$GODOT --headless --path . --import >/dev/null 2>&1
SKIP_IMPORT=1 tools/lint.sh | grep -q "lint: 0 bad" || { echo "scripts do not compile"; exit 1; }
if [ "$MODE" != desktop ]; then
  V=$($GODOT --version | cut -d. -f1-4)               # e.g. 4.7.2.stable
  if [ "$(cat android/.build_version 2>/dev/null)" != "$V" ]; then
    mkdir -p android/build
    unzip -qo "$HOME/.local/share/godot/export_templates/$V/android_source.zip" -d android/build
    touch android/build/.gdignore; echo "$V" >android/.build_version
  fi
  # adds the multicast lock LAN discovery needs, and high refresh rates
  cp tools/android/*.java android/build/src/main/java/com/godot/game/
  PRESET="Android"; APK=build/ThrowingShowdown.apk
  if [ "$MODE" = emulator ]; then PRESET="Android emulator"; APK=build/emulator.apk; fi
  rm -f $APK
  timeout 1500 $GODOT --headless --path . --export-debug "$PRESET" $APK >build/android.log 2>&1 || true
  [ -s $APK ] || { grep -iE "error|fail|wrong" build/android.log | head; exit 1; }
fi
if [ "$MODE" = desktop ] || [ "$MODE" = all ]; then
  $GODOT --headless --path . --export-release "Windows" build/ThrowingShowdown.exe >build/windows.log 2>&1 & W=$!
  $GODOT --headless --path . --export-release "Linux" build/ThrowingShowdown.x86_64 >build/linux.log 2>&1 & L=$!
  wait $W $L
fi
ls -lh build | grep -E "apk|exe|x86"
