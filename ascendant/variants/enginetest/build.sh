#!/usr/bin/env bash
# Build the three engine-test debug APKs (F, B, D) from this project and put them in ascendant/release/variants/.
# Usage (from the ascendant/ folder): variants/enginetest/build.sh [F B D]      (default: all three)
# Each variant is exported from a scratch copy of this folder (/tmp/etest_build/<id>) whose project.godot is rewritten:
#   F  = this project as committed: gl_compatibility, arm64-v8a only, package com.ascendant.etest.gl, label "ASC F gl"
#   B  = rendering method "mobile" (Vulkan) + rendering/rendering_device/fallback_to_opengl3=true, arm64-v8a only, com.ascendant.etest.vk, "ASC B vulkan"
#   D  = like F plus armeabi-v7a (arm32), com.ascendant.etest.v7, "ASC D arm32+64"
# Same export template (4.7.stable) and same debug keystore as the game (editor setting export/android/debug_keystore = /tmp/apk/debug.keystore).
# The editor settings and export templates live in the real ~/.config/godot and ~/.local/share/godot; tools/gslot.sh gives Godot a private user dir, so they are linked in there first.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"; ASC="$(cd "$HERE/../.." && pwd)"
if [ -z "${ETEST_INNER:-}" ]; then
  cd "$ASC"; export ETEST_INNER=1
  exec tools/gslot.sh bash "$HERE/build.sh" "$@"
fi
source "$ASC/tools/get_godot.sh"
mkdir -p "$XDG_DATA_HOME/godot" "$XDG_CONFIG_HOME/godot"
if [ ! -L "$XDG_DATA_HOME/godot/export_templates" ]; then rm -rf "$XDG_DATA_HOME/godot/export_templates"; ln -s "$HOME/.local/share/godot/export_templates" "$XDG_DATA_HOME/godot/export_templates"; fi
cp -f "$HOME/.config/godot/editor_settings-4.7.tres" "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres"
VARS="${*:-F B D}"
mkdir -p "$ASC/release/variants"
for V in $VARS; do
  W=/tmp/etest_build/$V; rm -rf "$W"; mkdir -p "$W"
  cp -r "$HERE/main.gd" "$HERE/main.tscn" "$HERE/project.godot" "$HERE/export_presets.cfg" "$HERE/icon" "$W/"
  case "$V" in
    F) PRESET="F gl";            OUT=ASC-F-gl.apk ;;
    B) PRESET="B vulkan";        OUT=ASC-B-vulkan.apk
       sed -i -e 's/^variant="F"/variant="B"/' -e 's/^variant_name="F gl"/variant_name="B vulkan"/' \
              -e 's/"GL Compatibility"/"Mobile"/' \
              -e 's/^renderer\/rendering_method="gl_compatibility"/renderer\/rendering_method="mobile"/' \
              -e 's/^renderer\/rendering_method.mobile="gl_compatibility"/renderer\/rendering_method.mobile="mobile"\nrendering_device\/fallback_to_opengl3=true/' "$W/project.godot" ;;
    D) PRESET="D arm32plus64";   OUT=ASC-D-arm32plus64.apk
       sed -i -e 's/^variant="F"/variant="D"/' -e 's/^variant_name="F gl"/variant_name="D arm32+64"/' "$W/project.godot" ;;
    *) echo "unknown variant $V"; exit 2 ;;
  esac
  echo "== $V: $PRESET -> $OUT"; grep -E '^(variant|renderer/|rendering_device/)' "$W/project.godot"
  "$GODOT" --headless --path "$W" --import >/dev/null 2>&1 || true
  mkdir -p "$W/out"
  "$GODOT" --headless --path "$W" --export-debug "$PRESET" "$W/out/$OUT" 2>&1 | grep -v -i -E 'adb|^$' | tail -5 || true
  cp "$W/out/$OUT" "$ASC/release/variants/$OUT"
  ls -l "$ASC/release/variants/$OUT"
done
