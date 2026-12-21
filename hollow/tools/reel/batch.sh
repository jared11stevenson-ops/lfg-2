#!/bin/bash
# tools/reel/batch.sh <listfile> : records each line "outname scenario frames [args...]" with Movie Maker into
# /home/user/rec_ashwick/<outname>.avi (skips ones already done). Runs from the shadow project /home/user/reel_proj
# (symlinks to this folder + override.cfg setting a 1920x1080 window), one render at a time.
# The player's save is backed up before and restored after every run.
P=/home/user/reel_proj
R=/home/user/rec_ashwick
U="$HOME/.local/share/godot/app_userdata/ASHWICK- Roads That Return"
cd "$P" || exit 1
while read -r out name fr rest; do
  [ -z "$out" ] && continue
  case "$out" in \#*) continue;; esac
  [ -f "$R/$out.done" ] && continue
  [ -f "$U/ashwick_save.json" ] && cp "$U/ashwick_save.json" "$R/save_backup.json"
  timeout 1200 xvfb-run -a -s "-screen 0 1920x1080x24" /home/user/bin/godot --path . --write-movie "$R/$out.avi" --fixed-fps 30 \
    -- --tool=res://tools/reel.gd --scen="$name" --frames="$fr" $rest > "$R/$out.log" 2>&1
  if [ -f "$R/save_backup.json" ]; then cp "$R/save_backup.json" "$U/ashwick_save.json"; else rm -f "$U/ashwick_save.json"; fi
  grep -q "REEL DONE" "$R/$out.log" && grep -q "REEL START" "$R/$out.log" && touch "$R/$out.done"
  echo "$(date -u +%T) $out $(grep -o 'REEL START [0-9]*' "$R/$out.log")"
done < "$1"
