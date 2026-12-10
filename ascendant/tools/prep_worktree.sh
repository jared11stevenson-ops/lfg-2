#!/usr/bin/env bash
# Make a fresh git worktree of this repo runnable: copy the Godot import cache from the main checkout (so the first import is quick) and import. Usage (from the worktree's ascendant/ folder): tools/prep_worktree.sh
set -u
source "$(dirname "$0")/get_godot.sh"
cd "$(dirname "$0")/.."
MAIN=/home/user/lfg-2/ascendant
if [ "$(pwd)" != "$MAIN" ] && [ -d "$MAIN/.godot" ] && [ ! -d .godot ]; then cp -a "$MAIN/.godot" .godot; fi
tools/gslot.sh "$GODOT" --headless --path . --import >/dev/null 2>&1
echo "prep-done: $(pwd)  GODOT=$GODOT"
