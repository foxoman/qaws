#!/bin/sh
# Builds the APK for arm64 with the Firefox engine included.
#
#   sh tools/build-apk.sh                       build/qaws-VERSION-arm64.apk
#   ABI=x86_64 DEBUG=1 sh tools/build-apk.sh    debug build for the emulator
#   STORE=1 sh tools/build-apk.sh               build/qaws-VERSION-play.aab for Google Play, without in-app updates
#                                               and without the install permission
#   STORE=apk sh tools/build-apk.sh             same as an APK, for other stores
#
# Needs Nim 2.4.4 or newer, the kit (../retroui or the nimble package) with retroapk, clang with lld or zig, JDK 17 or
# newer, and the Android SDK (ANDROID_HOME) with build-tools and a platform. No NDK. GeckoView (about 80 MB) is
# downloaded from Mozilla's Maven repository on the first build and patched, see tools/engine.py.
#
# Options: MAVEN_MIRROR = local folder with the Maven files, nothing is downloaded. FULL=1 = no R8 and fast compression.
# KEY and CERT = signing key, default is retroapk's key in ~/.retro/android. Android installs an update only if it has
# the same key.
#
# Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
set -e
cd "$(dirname "$0")/.."
abi=${ABI:-arm64-v8a}
mkdir -p build
version=$(sed -n 's/^  Version\* = "\(.*\)"/\1/p' src/qaws/state.nim)
code=$(echo "$version" | awk -F. '{print $1 * 10000 + $2 * 100 + $3}')
retroapk=${RETROAPK:-$(command -v retroapk || true)}
for kit in ../retroui ../foxoman/retroui; do
  [ -n "$retroapk" ] && break
  [ -x "$kit/build/retroapk" ] || continue
  # retroapk contains the kit's Java part, so one from before a kit update would pack the old one
  if [ "$kit/src/retroui/androiddex.nim" -nt "$kit/build/retroapk" ] || [ "$kit/src/retroapk.nim" -nt "$kit/build/retroapk" ]; then
    echo "retroapk is older than the kit, building it again"
    (cd "$kit" && nim c -d:release --hints:off -o:build/retroapk src/retroapk.nim)
  fi
  retroapk=$kit/build/retroapk
done
[ -n "$retroapk" ] || { echo "no retroapk: nimble install retroui, or RETROAPK=..."; exit 1; }
python3 tools/engine.py "$abi" > build/engine.log 2>&1 || { cat build/engine.log; exit 1; }
gecko=$(sed -n 's/^ENGINE //p' build/engine.log)
grep -v '^Picked up\|^Note' build/engine.log
part=org/mozilla/geckoview/geckoview-$abi/$gecko
GECKOVIEW_AAR=$PWD/build/engine/$part/geckoview-$abi-$gecko.aar sh src/qaws/android/build-dex.sh
out=build/qaws-$version-$(echo "$abi" | sed 's/arm64-v8a/arm64/').apk
[ -n "$STORE" ] && out=build/qaws-$version-store.apk
[ "$STORE" = 1 ] && out=build/qaws-$version-play.aab
set -- src/qaws.nim --name:Qaws --id:net.foxoman.qaws --version:"$version" --code:"$code" --abi:"$abi" \
  --icon:assets/icon.png --icon-fg:assets/icon-fg.png --icon-bg:"#185FBE" \
  --maven:org.mozilla.geckoview:geckoview-"$abi":"$gecko" \
  --links:http,https --share-target:text/plain --pip --cleartext \
  --shortcut:"New Tab=new" --shortcut:"Private Tab=private" \
  --permission:INTERNET --permission:ACCESS_NETWORK_STATE --permission:MODIFY_AUDIO_SETTINGS \
  --permission:CAMERA --permission:RECORD_AUDIO --permission:ACCESS_FINE_LOCATION --permission:ACCESS_COARSE_LOCATION \
  --permission:WAKE_LOCK --permission:POST_NOTIFICATIONS --permission:FOREGROUND_SERVICE \
  --permission:HIDE_OVERLAY_WINDOWS --backup:off \
  --permission:FOREGROUND_SERVICE_MEDIA_PLAYBACK --permission:FOREGROUND_SERVICE_DATA_SYNC \
  --min-sdk:26 --target-sdk:36 --nim:-d:retroFonts=none -o:"$out" "$@"
[ "$STORE" = 1 ] && set -- "$@" --aab
if [ -n "$STORE" ]; then set -- "$@" --nim:-d:qawsStore; else set -- "$@" --permission:REQUEST_INSTALL_PACKAGES; fi
# the patched engine is in build/engine, its dependencies are on Google's repository and Maven Central
set -- "$@" --maven-repo:"$PWD/build/engine"
if [ -n "$MAVEN_MIRROR" ]; then set -- "$@" --offline --maven-repo:"$MAVEN_MIRROR"; fi
[ -n "$KEY" ] && set -- "$@" --key:"$KEY" --cert:"$CERT"
# R8 removes unused classes, it is part of the SDK's d8.jar
r8=${RETRO_R8_JAR:-$(ls -d "$ANDROID_HOME"/build-tools/*/lib/d8.jar 2>/dev/null | tail -1)}
if [ -z "$FULL" ] && [ -f "$r8" ]; then
  export RETRO_R8_JAR=$r8
  set -- "$@" --shrink --keep-rules:src/qaws/android/keep.pro
fi
# same hardening for the native code as the engine: stack protector and return address protection
set -- "$@" --nim:--passC:-fstack-protector-strong --nim:--passC:-D_FORTIFY_SOURCE=2
[ "$abi" = arm64-v8a ] && set -- "$@" --nim:--passC:-mbranch-protection=standard
[ -n "$DEBUG" ] && set -- "$@" --debuggable --nim:-d:qawsLog
"$retroapk" "$@"
# best compression, saves about 16 MB of download
[ -z "$DEBUG$FULL" ] && python3 tools/pack.py "$out" "${KEY:-$HOME/.retro/android/debug-key.pem}" "${CERT:-$HOME/.retro/android/debug-cert.der}"
ls -l "$out"
