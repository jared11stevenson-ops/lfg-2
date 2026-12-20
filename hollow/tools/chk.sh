#!/bin/bash
cd /home/user/lfg-2/hollow
godot --headless --path . res://tools/check.tscn 2>&1 | grep -E "SCRIPT ERROR|FAILED|at: GDScript::reload|LOAD_ALL|ERROR:" | grep -v "ALSA\|audio" | paste - - | sed 's/SCRIPT ERROR: //; s/at: GDScript::reload//' | awk '!seen[$0]++' | head -${1:-60}
