#!/usr/bin/env bash
# Builds playable debug exports into build/ (gitignored). Usage: tools/build.sh [web|android|linux|all]
# Needs export templates in ~/.local/share/godot/export_templates/4.8.stable/ and, for Android,
# an SDK (build-tools 36.1.0, platforms android-36), a JDK 17+, and a debug keystore set in Godot editor settings
# (export/android/*). See docs/DECISIONS.md D-036.
set -euo pipefail
cd "$(dirname "$0")/.."
T="${1:-all}"
godot --headless --path . --import >/dev/null 2>&1 || true
[[ "$T" == web || "$T" == all ]] && { mkdir -p build/web; godot --headless --path . --export-debug Web build/web/index.html; }
[[ "$T" == android || "$T" == all ]] && { mkdir -p build/android; godot --headless --path . --export-debug Android build/android/marrow_pit_debug.apk; }
[[ "$T" == linux || "$T" == all ]] && { mkdir -p build/linux; godot --headless --path . --export-debug Linux build/linux/marrow_pit.x86_64; }
echo "BUILD OK"
