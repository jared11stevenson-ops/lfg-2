#!/bin/bash
# run.sh <script.py> <size> name...   two bakes at a time (each bake is already multithreaded)
PY=${PY:-/tmp/claude-0/s/971548942599/scratchpad/venv/bin/python}; s=$1; z=$2; shift 2
printf '%s\n' "$@" | xargs -P2 -I{} sh -c "$PY $s {} $z 2>&1 | grep -E 'done|Error:|line '"
