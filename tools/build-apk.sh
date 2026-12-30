#!/bin/sh
# Builds Qaws's APK for an Android tablet (arm64), with Firefox's engine in it.
#
#   sh tools/build-apk.sh                 build/qaws-VERSION-arm64.apk
#   ABI=x86_64 DEBUG=1 sh tools/build-apk.sh     one for the emulator, debuggable
#   STORE=1 sh tools/build-apk.sh         build/qaws-VERSION-play.aab, for Google Play: it does not renew itself
#                                         (the store does), and does not ask to install packages
#   STORE=apk sh tools/build-apk.sh       the same as an APK, for the stores that take one
#
# Needs: Nim 2.4.4 or newer, the kit (../retroui, or nimble's) with its retroapk, clang with lld or zig, a JDK
# (17 or newer) and the Android SDK's build-tools and a platform (ANDROID_HOME); no NDK. GeckoView (some 80 MB) is fetched
# from Mozilla's Maven the first time, and a few things of it changed (tools/engine.py says which and
# why); MAVEN_MIRROR: a folder that has it already, nothing fetched.
# FULL=1: the libraries' classes whole and the APK packed the quick way.
# KEY and CERT: your signing key (else retroapk's own of this computer, ~/.retro/android) -- an
# update installs over an app only when both are signed with one key.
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
  [ -x "$kit/build/retroapk" ] && retroapk=$kit/build/retroapk
done
[ -n "$retroapk" ] || { echo "no retroapk: nimble install retroui, or RETROAPK=..."; exit 1; }
# (the kit with its scrolling right on every graphics chip: tools/kit.py says what)
QAWS_KIT=$(python3 tools/kit.py)
export QAWS_KIT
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
# (the changed engine is in build/engine, and what comes with it in Google's repository and Maven Central)
set -- "$@" --maven-repo:"$PWD/build/engine"
if [ -n "$MAVEN_MIRROR" ]; then set -- "$@" --offline --maven-repo:"$MAVEN_MIRROR"; fi
[ -n "$KEY" ] && set -- "$@" --key:"$KEY" --cert:"$CERT"
# (what nothing uses of the libraries' classes left out: R8, which comes in the SDK's d8.jar)
r8=${RETRO_R8_JAR:-$(ls -d "$ANDROID_HOME"/build-tools/*/lib/d8.jar 2>/dev/null | tail -1)}
if [ -z "$FULL" ] && [ -f "$r8" ]; then
  export RETRO_R8_JAR=$r8
  set -- "$@" --shrink --keep-rules:src/qaws/android/keep.pro
fi
# (Qaws's own native part guarded as the engine's is: a buffer written past its end, or a return address, stops it)
set -- "$@" --nim:--passC:-fstack-protector-strong --nim:--passC:-D_FORTIFY_SOURCE=2
[ "$abi" = arm64-v8a ] && set -- "$@" --nim:--passC:-mbranch-protection=standard
[ -n "$DEBUG" ] && set -- "$@" --debuggable --nim:-d:qawsLog
"$retroapk" "$@"
# (and all of it deflated as hard as it goes: some 16 MB less to download)
[ -z "$DEBUG$FULL" ] && python3 tools/pack.py "$out" "${KEY:-$HOME/.retro/android/debug-key.pem}" "${CERT:-$HOME/.retro/android/debug-cert.der}"
ls -l "$out"
