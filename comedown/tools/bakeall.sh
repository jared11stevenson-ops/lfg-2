#!/bin/bash
# Bakes characters, four at a time. Usage: bakeall.sh [names...]
cd "$(dirname "$0")"; names=${@:-eddie nobody mara danny ruth leon lantern widow breaker hook gunner brute shield watch civA civB civC aunt foreman pawn heron moth glim gram dutch mara2 mara3 danny2 tamm dov denise nell marcus}
echo $names | tr ' ' '\n' | xargs -P 4 -I{} sh -c 'JOBS=1 node cast.mjs {} 2>&1 | tail -3'
node pack.mjs $names && node check_pack.mjs
