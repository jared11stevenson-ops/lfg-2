#!/bin/bash
# bal.sh <mode> <n> : splits n across 4 seeds in parallel and merges
G=${GODOT:-godot}; cd "$(dirname "$0")/.."
for k in 1 2 3; do timeout 90 $G --headless --path . -s tests/balance.gd -- $1 $2 $((k*7919)) 2>&1 & done | awk '/^SP/{w[$2]+=$3;c[$2]+=$4} /^TIME|^ARENA|^NIGHT|SCRIPT|ERROR|error/{print} END{for(k in w) printf "%-22s %5.1f%% (%d)\n",k,100*w[k]/c[k],c[k]}' | sort -k2 -rn
