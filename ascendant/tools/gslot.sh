#!/usr/bin/env bash
# Run ONE command in a shared "heavy job" slot. The container has 4 cores and many agents share it, so every Godot run (tests, checks, renders, bots, sims) goes through here:
#   tools/gslot.sh tools/run_tests.sh some_filter
#   tools/gslot.sh xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/X.gd -- --touch /tmp/me/prefix
# It waits for a free slot (GSLOT_N, default 3), gives the command a PRIVATE Godot user dir (XDG_DATA_HOME / XDG_CONFIG_HOME keyed by this checkout, so parallel agents do not share
# running.flag / settings.cfg / saves) and limits llvmpipe to 2 threads. The private dir lives in /tmp/udata/<id>; delete it for a fresh first-run state.
N=${GSLOT_N:-3}
ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
ID=$(printf '%s' "$ROOT" | md5sum | cut -c1-8)
export XDG_DATA_HOME="/tmp/udata/$ID" XDG_CONFIG_HOME="/tmp/uconf/$ID" XDG_CACHE_HOME="/tmp/ucache/$ID"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
export LP_NUM_THREADS=${LP_NUM_THREADS:-2}
T0=$(date +%s)
for ((;;)); do
  for i in $(seq 1 "$N"); do
    exec 9>"/tmp/gslot.$i"
    if flock -n 9; then
      W=$(( $(date +%s) - T0 )); [ "$W" -gt 20 ] && echo "[gslot] waited ${W}s for slot $i" >&2
      "$@"; exit $?
    fi
  done
  sleep 2
done
