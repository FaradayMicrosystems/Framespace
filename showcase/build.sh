#!/usr/bin/env bash
# Builds Framespace Showcase: the web files (build/www) and the Android app (build/framespace-showcase.apk).
# Needs (Ubuntu): sudo apt-get install -y aapt apksigner zipalign dalvik-exchange libandroid-23-java, and Java 11 or newer.
# "build.sh web" makes only the web files.
set -euo pipefail
cd "$(dirname "$0")"
V=$(tr -d '[:space:]' < VERSION)
rm -rf build && mkdir -p build/www/vendor
cp web/* VERSION ../objects.csv build/www/
cp -r ../vendor/three.module.js ../vendor/lines ../vendor/THREE-LICENSE build/www/vendor/
[ "${1:-}" = web ] && exit 0
JAR=/usr/lib/android-sdk/platforms/android-23/android.jar
CODE=$(awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }' <<< "$V")      # 0.1 -> 100, 0.2 -> 200, 1.0 -> 10000
mkdir -p build/{res,gen,classes,apk/assets}
aapt2 compile --dir android/res -o build/res.zip
aapt2 link -o build/base.apk -I "$JAR" --manifest android/AndroidManifest.xml --java build/gen \
  --min-sdk-version 26 --target-sdk-version 33 --version-code "$CODE" --version-name "$V" build/res.zip
javac -nowarn --release 8 -cp "$JAR" -d build/classes $(find android/src build/gen server -name '*.java')
dalvik-exchange --dex --min-sdk-version=26 --output=build/apk/classes.dex build/classes
cp -r build/www build/apk/assets/www
(cd build/apk && zip -qr ../base.apk classes.dex assets)
zipalign -f 4 build/base.apk build/aligned.apk
# Same key as the headset app, so updates install over the top.
apksigner sign --ks ../native/framespace-sideload.keystore --ks-key-alias framespace --ks-pass pass:framespace-sideload \
  --min-sdk-version 26 --out build/framespace-showcase.apk build/aligned.apk
apksigner verify --min-sdk-version 26 build/framespace-showcase.apk
echo "Built Showcase $V: $(du -h build/framespace-showcase.apk | cut -f1)"
