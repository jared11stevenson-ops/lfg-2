#!/usr/bin/env bash
# Run a command and report the PEAK resident memory (VmHWM) of every process it starts (its whole process tree: xvfb-run -> Godot), sampled every 0.2 s.
# Usage (always through the slot wrapper): tools/gslot.sh tools/peak_mem.sh OUT.txt <command...>
# Written for the crash audit (docs/overhaul/crash_audit.md): /usr/bin/time is not installed here. Only this command's own descendants are sampled, never other agents' Godot runs.
OUT=$1; shift
"$@" > "$OUT" 2>&1 &
P=$!
T0=$(date +%s%N); peak=0; who=""
tree() { local p; for p in $(ps -o pid= --ppid "$1" 2>/dev/null); do echo "$p"; tree "$p"; done; }
while kill -0 "$P" 2>/dev/null; do
  for g in $(tree "$P"); do
    h=$(awk '/VmHWM/{print $2}' "/proc/$g/status" 2>/dev/null)
    if [ -n "$h" ] && [ "$h" -gt "$peak" ]; then peak=$h; who=$(cat "/proc/$g/comm" 2>/dev/null); fi
  done
  sleep 0.2
done
wait "$P"; rc=$?
echo "peak_mem: rc=$rc peak_rss=$((peak / 1024)) MB ($who) wall=$(( ($(date +%s%N) - T0) / 1000000 )) ms"
