#!/usr/bin/env bash
# Static checks of an exported APK (no phone needed): signature and signer, package / version / abi from the manifest, 16 KB alignment of the native libraries, and which game scripts
# changed compared with another APK (the committed one). Usage: tools/verify_apk.sh NEW.apk [OLD.apk]
# Needs the Android SDK build tools at /root/Android/Sdk (apksigner, aapt2). Prints facts; it does not decide anything.
set -u
NEW="${1:?usage: verify_apk.sh NEW.apk [OLD.apk]}"; OLD="${2:-}"
BT=/root/Android/Sdk/build-tools/34.0.0
echo "== $NEW  ($(stat -c %s "$NEW") bytes)"
echo "-- signature"; "$BT/apksigner" verify --verbose --print-certs "$NEW" 2>&1 | grep -E "Verifies|v2|v3|SHA-256|DN:" | head -6
echo "-- manifest"; "$BT/aapt2" dump badging "$NEW" 2>/dev/null | grep -E "^package:|^sdkVersion|^targetSdk|native-code|^application-label:" | head -6
echo "-- permissions the manifest declares (the game needs VIBRATE for Touch.haptic; the diagnostics app declares none of its own)"; "$BT/aapt2" dump permissions "$NEW" 2>/dev/null | grep -E "^uses-permission" | head -8
T=$(mktemp -d); unzip -q -o "$NEW" 'lib/*' -d "$T" 2>/dev/null
echo "-- native libraries: LOAD segment alignment (16 KB = 0x4000)"
for f in "$T"/lib/*/*.so; do [ -f "$f" ] && echo "$(basename "$f"): $(readelf -lW "$f" | awk '/LOAD/ {print $NF}' | sort -u | tr '\n' ' ')"; done
rm -rf "$T"
if [ -n "$OLD" ]; then
  echo "-- game scripts that differ from $OLD (compiled .gdc inside the pack: compared by the md5 of each zip entry)"
  A=$(mktemp -d); B=$(mktemp -d)
  unzip -q -o "$NEW" -d "$A" 2>/dev/null; unzip -q -o "$OLD" -d "$B" 2>/dev/null
  ( cd "$A" && find assets -type f 2>/dev/null | sort | xargs md5sum ) > "$A.md5" 2>/dev/null
  ( cd "$B" && find assets -type f 2>/dev/null | sort | xargs md5sum ) > "$B.md5" 2>/dev/null
  echo "asset files in the zip: new $(wc -l < "$A.md5"), old $(wc -l < "$B.md5"); differing or new: $(diff "$A.md5" "$B.md5" | grep -c '^<')"
  diff "$A.md5" "$B.md5" | grep '^<' | awk '{print "  " $3}' | grep -v "\.remap$" | head -60
  rm -rf "$A" "$B" "$A.md5" "$B.md5"
fi
