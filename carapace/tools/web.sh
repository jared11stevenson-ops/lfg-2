#!/bin/bash
# web.sh <work dir>: light copy, both browser exports, packed page in <work dir>/page. Needs GODOT and the web_nothreads_release template.
set -e; here="$(cd "$(dirname "$0")" && pwd)"; w="$1"; [ -n "$w" ] && [ -n "$GODOT" ] || { echo "usage: GODOT=... web.sh <work dir>"; exit 2; }
"$here/light.sh" "$w/light"; "$GODOT" --headless --path "$w/light" --import > "$w/import.log" 2>&1; mkdir -p "$w/exp/phone" "$w/exp/desk"
"$GODOT" --headless --path "$w/light" --export-release Web "$w/exp/phone/index.html" > "$w/phone.log" 2>&1 &
"$GODOT" --headless --path "$w/light" --export-release "Web desktop" "$w/exp/desk/index.html" > "$w/desk.log" 2>&1 & wait
python3 "$here/pack_web.py" "$w/exp" "$w/page"
