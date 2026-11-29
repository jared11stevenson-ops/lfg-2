#!/bin/bash
# Run a long checkpointed sentient_world experiment to completion, restarting from the last checkpoint if the process dies
# (two unexplained silent deaths happened ~13 minutes in). Usage: tools/run_long.sh <out-file> <checkpoint> [sentient_world args...]
source "$(dirname "$0")/get_godot.sh"; cd "$(dirname "$0")/.."
OUT="$1"; CKPT="$2"; shift 2
attempt=0
while [ $attempt -lt 40 ]; do
  attempt=$((attempt+1))
  RES=0; [ -f "$CKPT" ] && RES=1
  echo "=== attempt $attempt resume=$RES $(date -u +%H:%M:%S)" >> "$OUT"
  timeout 7000 "$GODOT" --headless --path . -s res://tools/sentient_world.gd -- "$@" resume=$RES checkpoint="$CKPT" >> "$OUT" 2>&1 < /dev/null
  grep -q "^--- who reached orbit" "$OUT" && { echo "=== finished $(date -u +%H:%M:%S)" >> "$OUT"; exit 0; }
  echo "=== process ended without finishing (exit $?); restarting from checkpoint" >> "$OUT"
  sleep 2
done
