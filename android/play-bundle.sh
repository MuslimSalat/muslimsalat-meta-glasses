#!/bin/zsh
# Build the glasses testers' bundle for Play, small enough (under 10 MB) to upload from a browser:
# arm64 only, no R8 map, adhan audio re-encoded in mono. The store build is not touched.
#   android/play-bundle.sh <unused version code>      (needs lame)
set -e
code=$1
[[ -n $code ]] || { echo "usage: android/play-bundle.sh <unused version code>"; exit 2 }
glasses=${0:A:h}/..
app=$glasses/../android
res=$glasses/dist/res-small
rm -rf $res && mkdir -p $res/raw
for name in adhan adhan_fajr; do
  lame --quiet --mp3input -m m -b 48 $app/app/src/main/res/raw/$name.mp3 $res/raw/$name.mp3
done
(cd $app && ./gradlew --no-daemon -q -Pglasses=developer -PglassesVersionCode=$code -PglassesSmallRes=$res :app:bundleRelease)
out=$glasses/dist/MuslimSalat-glasses-testers-$code.aab
# Moved, not copied: app/build is where the store bundle is expected.
mv $app/app/build/outputs/bundle/release/app-release.aab $out
ls -l $out
