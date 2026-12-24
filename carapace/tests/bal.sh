#!/bin/bash
# bal.sh <mode> <n> : splits n across 4 seeds in parallel and merges
G=${GODOT:-/tmp/claude-0/s/971548942599/scratchpad/godot/Godot_v4.7-stable_linux.x86_64}; cd "$(dirname "$0")/.."
for k in 1 2 3; do $G --headless --path . -s tests/balance.gd -- $1 $2 $((k*7919)) 2>&1 & done | awk '/^SP/{w[$2]+=$3;c[$2]+=$4} /^TIME|ERROR|error/{print} END{for(k in w) printf "%-22s %5.1f%% (%d)\n",k,100*w[k]/c[k],c[k]}' | sort -k2 -rn
