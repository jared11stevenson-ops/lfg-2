#!/usr/bin/env bash
# Builds silverback/android/build/silverback.apk. Needs a JDK (17+) and, in $ANDROID_HOME,
# platforms/android-35 and build-tools 35.0.0. Usage: ./build.sh [versionCode versionName]
set -euo pipefail
cd "$(dirname "$0")"
code=${1:-1} name=${2:-1.0}
bt=$ANDROID_HOME/build-tools/35.0.0 jar=$ANDROID_HOME/platforms/android-35/android.jar

rm -rf build && mkdir -p build/{assets/www,gen,classes,dex}
# The web game one folder up is the only copy; it is packed in as it stands.
cp -r ../index.html ../style.css ../js ../vendor build/assets/www/

"$bt/aapt2" compile --dir res -o build/res.zip
"$bt/aapt2" link build/res.zip -I "$jar" --manifest AndroidManifest.xml -A build/assets \
  --java build/gen --min-sdk-version 26 --target-sdk-version 35 \
  --version-code "$code" --version-name "$name" -o build/base.apk
javac --release 17 -Xlint:-options -cp "$jar" -d build/classes $(find src build/gen -name '*.java')
"$bt/d8" --release --min-api 26 --lib "$jar" --output build/dex $(find build/classes -name '*.class')
(cd build/dex && zip -q ../base.apk classes.dex)
"$bt/zipalign" -f 4 build/base.apk build/aligned.apk
# A shared sideload key, so a new build installs over an old one and keeps the save.
# It is public. Use a private key for a store release.
"$bt/apksigner" sign --ks sideload.keystore --ks-pass pass:android --out build/silverback.apk build/aligned.apk
rm -f build/silverback.apk.idsig
ls -l build/silverback.apk
