#!/usr/bin/env bash
# Runs import, tests, and a boot smoke test. Exit nonzero on any failure.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . -s tools/run_tests.gd
out=$(godot --headless --path . --quit-after 120 2>&1)
echo "$out" | tail -5
if echo "$out" | grep -qE "SCRIPT ERROR|^ERROR"; then echo "BOOT SMOKE FAILED"; exit 1; fi
echo "CI OK"
