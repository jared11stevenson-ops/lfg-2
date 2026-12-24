#!/bin/bash
# whole careers, three personas, 3 seeds each, three at a time.  career.sh [circuits]
G=${GODOT:-godot}; cd "$(dirname "$0")/.."
for p in "newcomer .32" "regular .55" "veteran .8"; do set -- $p ${1:-1}; for s in 1 2 3; do echo "$s $2 $1 ${CAP:-600} ${CIRCUITS:-1}"; done; done | xargs -P 4 -L 1 timeout 150 $G --headless --path . -s tests/career.gd -- 2>&1 | grep -E "^CAREER|SCRIPT ERROR|res://" | sort
