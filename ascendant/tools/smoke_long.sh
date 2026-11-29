#!/bin/bash
# Smoke-test the long-running experiment tools for a few seconds BEFORE launching them for hours (a parse error cost an hour once).
# Usage: tools/smoke_long.sh   -> prints OK/FAIL per tool.
source "$(dirname "$0")/get_godot.sh"; cd "$(dirname "$0")/.."
ok=1
run() {  # name, expected-regex, args...
  local name="$1" pat="$2"; shift 2
  out=$(timeout 90 "$GODOT" --headless --path . -s "res://tools/$name.gd" -- "$@" 2>&1)
  if echo "$out" | grep -q "SCRIPT ERROR\|Parse Error"; then echo "FAIL $name: script error"; echo "$out" | grep -A1 "SCRIPT ERROR" | head -4; ok=0
  elif echo "$out" | grep -Eq "$pat"; then echo "OK   $name"
  else echo "FAIL $name: expected output matching /$pat/ not found"; ok=0; fi
}
run sentient_world "^year" seed=3 years=20 report=40
run civ_curve "^t " seed=3 ticks=100
run society_report "^society" seed=3 ticks=60
run chronicle "^event counts" seed=3 ticks=60
run sim_diag "^regions" seed=3 ticks=60
run profile_sim "^t " seed=3 ticks=100
[ $ok = 1 ] && echo "ALL OK" || { echo "SMOKE FAILED"; exit 1; }
