#!/usr/bin/env bash
# Builds a signed APK with only the Android build-tools and platform jar (no Gradle).
#   BUILD_TOOLS=…/build-tools/35.0.0 ANDROID_JAR=…/platforms/android-35/android.jar ./build.sh
# Keep the keystore: an update signed with another key cannot install over this one.
set -euo pipefail
cd "$(dirname "$0")"; OUT=build; KEY=${KEYSTORE:-$PWD/debug.keystore}; PASS=${KEYSTORE_PASS:-android}
rm -rf "$OUT"; mkdir -p "$OUT/res/mipmap-xxxhdpi" "$OUT/assets/www" "$OUT/classes" "$OUT/dex"
cp -r res/. "$OUT/res/"; cp ../icons/icon-192.png "$OUT/res/mipmap-xxxhdpi/icon.png"
cp -r ../index.html ../manifest.webmanifest ../css ../js ../fonts ../vendor ../icons "$OUT/assets/www/"; mkdir -p "$OUT/assets/www/models"; cp -r ../models/pack "$OUT/assets/www/models/"
"$BUILD_TOOLS/aapt2" compile --dir "$OUT/res" -o "$OUT/res.zip"
"$BUILD_TOOLS/aapt2" link -o "$OUT/base.apk" -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A "$OUT/assets" "$OUT/res.zip"
javac -nowarn --release 11 -classpath "$ANDROID_JAR" -d "$OUT/classes" $(find src -name '*.java')
"$BUILD_TOOLS/d8" --release --min-api 26 --lib "$ANDROID_JAR" --output "$OUT/dex" $(find "$OUT/classes" -name '*.class')
(cd "$OUT/dex" && zip -q ../base.apk classes.dex)
"$BUILD_TOOLS/zipalign" -f 4 "$OUT/base.apk" "$OUT/aligned.apk"
[ -f "$KEY" ] || keytool -genkeypair -keystore "$KEY" -storepass "$PASS" -keypass "$PASS" -alias game -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Two of Every Sort"
"$BUILD_TOOLS/apksigner" sign --ks "$KEY" --ks-pass "pass:$PASS" --out "$OUT/TwoOfEverySort.apk" "$OUT/aligned.apk"
"$BUILD_TOOLS/apksigner" verify --print-certs "$OUT/TwoOfEverySort.apk" | head -2; ls -l "$OUT/TwoOfEverySort.apk"
