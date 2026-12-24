#!/bin/bash
# run.sh <script.py> <size> name...   two bakes at a time (each bake is already multithreaded)
PY=${PY:-python3}; s=$1; z=$2; shift 2
printf '%s\n' "$@" | xargs -P2 -I{} sh -c "$PY $s {} $z 2>&1 | grep -E 'done|Error:|line '"
