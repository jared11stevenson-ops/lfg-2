#!/bin/bash
# light.sh <out dir>: a copy of the project with every model texture at half size, for the browser build and the small APK.
# The full-size project stays as it is; run Godot's --import in the copy, then export from there.
set -e; src="$(cd "$(dirname "$0")/.." && pwd)"; out="$1"; [ -n "$out" ] || { echo "usage: light.sh <out dir>"; exit 2; }
mkdir -p "$out"; cd "$src"
tar -c --exclude ./.godot --exclude ./build --exclude ./art_src --exclude ./tests --exclude ./tools --exclude '*.import' . | tar -x -C "$out"
 find assets -name '*.import' | python3 -c '
import sys,re,struct,os
out=sys.argv[1]
for p in sys.stdin.read().split():
    s=open(p).read(); png=p[:-7]
    if png.endswith(".png") and "compress/mode=2" in s:
        w=struct.unpack(">I",open(png,"rb").read(24)[16:20])[0]; s=re.sub(r"process/size_limit=\d+","process/size_limit=%d"%max(256,w//2),s)
    d=os.path.join(out,p)
    if not os.path.exists(d) or re.sub(r"(?m)^(uid|path|dest_files|source_file).*","",open(d).read())!=re.sub(r"(?m)^(uid|path|dest_files|source_file).*","",s): open(d,"w").write(s)
' "$out"
