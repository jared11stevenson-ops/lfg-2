#!/bin/bash
# Phone boot sweep on the Linux build: for each careful level 0..2, start the real Main with --touch, start a new world and check play begins.
# Usage: tools/touch_ladder_sweep.sh   (needs xvfb; software GL, so slow but it exercises the same GDScript paths as a phone)
source "$(dirname "$0")/get_godot.sh"
cd "$(dirname "$0")/.."
D=$(ls -d ~/.local/share/godot/app_userdata/*/ | head -1)
for lv in 0 1 2; do
  printf "[b]\nlevel=$lv\nstage=\"stable\"\ngood=0\n" > "$D/boot_level.cfg"; rm -f "$D/running.flag"
  echo "== careful level $lv"
  timeout 100 xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 -s tools/title_flow.gd -- --touch species=rook ticks=40 wait=40 2>&1 | grep -E "title up|launched|end:|SCRIPT"
done
