#!/bin/bash
# Real multiplayer test: 1 authoritative server + 2 client PROCESSES. A chases and bites B. Output must show both see each other and B loses HP.
source "$(dirname "$0")/get_godot.sh"; cd "$(dirname "$0")/.."
PORT=${PORT:-24680}
"$GODOT" --headless --path . -s res://net/mp_server.gd -- port=$PORT seed=7 secs=34 > /tmp/mp_server.log 2>&1 &
SP=$!
sleep 7
"$GODOT" --headless --path . -s res://net/mp_client.gd -- name=A arch=stoat behavior=chase port=$PORT secs=22 > /tmp/mp_A.log 2>&1 &
AP=$!
"$GODOT" --headless --path . -s res://net/mp_client.gd -- name=B arch=stoat behavior=idle port=$PORT secs=22 > /tmp/mp_B.log 2>&1 &
BP=$!
wait $AP $BP; wait $SP
grep -h -E "^\[(server|net|A|B)\]" /tmp/mp_server.log /tmp/mp_A.log /tmp/mp_B.log | grep -v -e ALSA
