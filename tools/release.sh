#!/usr/bin/env bash
# Builds every platform and packs it into build/release/, with licences and checksums.
set -eo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/Tools/godot/godot}
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
[ -f keystore/release.jks ] || { echo "keystore/release.jks is missing: refusing to release a debug-signed APK"; exit 1; }
[ "$(grep -c "version/name=\"$V\"" export_presets.cfg)" = 2 ] || { echo "export_presets.cfg has another version than $V"; exit 1; }
tools/build.sh all
O=build/release; W=$(mktemp -d); rm -rf $O; mkdir -p $O
N=ThrowingShowdown-$V
$GODOT --headless --path . -s res://tools/licences.gd -- "$W/LICENCES.txt" >/dev/null
printf 'Throwing Showdown %s\nMade by Jake Side Quests\nhttps://jakesidequests.com\nhttps://www.facebook.com/JakeSideQuests\n\nStart ThrowingShowdown. Everyone needs the same version to play together over Wi-Fi.\n' "$V" >"$W/README.txt"
for p in windows linux; do mkdir -p "$W/$p/ThrowingShowdown"; cp "$W"/*.txt "$W/$p/ThrowingShowdown/"; done
cp build/ThrowingShowdown.exe "$W/windows/ThrowingShowdown/"
cp build/ThrowingShowdown.x86_64 "$W/linux/ThrowingShowdown/"; chmod +x "$W/linux/ThrowingShowdown/ThrowingShowdown.x86_64"
R=$PWD/$O
(cd "$W/windows" && zip -qr "$R/$N-windows.zip" ThrowingShowdown) & A=$!
tar -C "$W/linux" -czf "$R/$N-linux.tar.gz" ThrowingShowdown & B=$!
cp build/ThrowingShowdown.apk "$O/$N-android.apk"
wait $A; wait $B
(cd $O && sha256sum ThrowingShowdown-* >SHA256SUMS.txt)
ls -lh $O
