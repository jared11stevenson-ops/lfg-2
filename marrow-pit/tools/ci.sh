#!/usr/bin/env bash
# Runs import, tests, and a boot smoke test. Exit nonzero on any failure.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . -s tools/run_tests.gd
godot --headless --path . -s tools/validate_content.gd
out=$(godot --headless --path . --quit-after 120 2>&1)
echo "$out" | tail -5
# Exit-time leak reports from the audio server (music playing at shutdown) are known and benign; see DECISIONS D-029.
if echo "$out" | grep -vE "resources still in use at exit|at: clear \(core/resource|RID allocations" | grep -qE "SCRIPT ERROR|^ERROR"; then echo "BOOT SMOKE FAILED"; echo "$out" | grep -E "SCRIPT ERROR|^ERROR"; exit 1; fi
echo "CI OK"
