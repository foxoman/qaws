#!/bin/sh
# Builds Qaws's APK for an Android tablet (arm64), with Firefox's engine in it.
#
#   sh tools/build-apk.sh                 build/qaws-VERSION-arm64.apk
#   ABI=x86_64 DEBUG=1 sh tools/build-apk.sh     one for the emulator, debuggable
#
# Needs: Nim 2.4.4 or newer, the kit (../retroui, or nimble's) with its retroapk, a JDK (17 or newer)
# and the Android SDK's build-tools and a platform (ANDROID_HOME). GeckoView (some 80 MB) is fetched
# from Mozilla's Maven the first time; MAVEN_MIRROR: a folder that has it already, nothing fetched.
# KEY and CERT: your signing key (else retroapk's own of this computer, ~/.retro/android) -- an
# update installs over an app only when both are signed with one key.
#
# Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
set -e
cd "$(dirname "$0")/.."
abi=${ABI:-arm64-v8a}
version=$(sed -n 's/^  Version\* = "\(.*\)"/\1/p' src/qaws/state.nim)
code=$(echo "$version" | awk -F. '{print $1 * 10000 + $2 * 100 + $3}')
gecko=$(cat src/qaws/android/GECKOVIEW)
retroapk=${RETROAPK:-$(command -v retroapk || true)}
for kit in ../retroui ../foxoman/retroui; do
  [ -n "$retroapk" ] && break
  [ -x "$kit/build/retroapk" ] && retroapk=$kit/build/retroapk
done
[ -n "$retroapk" ] || { echo "no retroapk: nimble install retroui, or RETROAPK=..."; exit 1; }
sh src/qaws/android/build-dex.sh
mkdir -p build
out=build/qaws-$version-$(echo "$abi" | sed 's/arm64-v8a/arm64/').apk
set -- src/qaws.nim --name:Qaws --id:net.foxoman.qaws --version:"$version" --code:"$code" --abi:"$abi" \
  --icon:assets/icon.png --icon-fg:assets/icon-fg.png --icon-bg:"#185FBE" \
  --maven:org.mozilla.geckoview:geckoview-"$abi":"$gecko" \
  --links:http,https --share-target:text/plain --pip --cleartext \
  --shortcut:"New Tab=new" --shortcut:"Private Tab=private" \
  --permission:INTERNET --permission:ACCESS_NETWORK_STATE --permission:MODIFY_AUDIO_SETTINGS \
  --permission:CAMERA --permission:RECORD_AUDIO --permission:ACCESS_FINE_LOCATION --permission:ACCESS_COARSE_LOCATION \
  --permission:POST_NOTIFICATIONS --permission:FOREGROUND_SERVICE --permission:FOREGROUND_SERVICE_SPECIAL_USE \
  --min-sdk:26 --target-sdk:35 --nim:-d:retroFonts=none -o:"$out" "$@"
[ -n "$MAVEN_MIRROR" ] && set -- "$@" --offline --maven-repo:"$MAVEN_MIRROR"
[ -n "$KEY" ] && set -- "$@" --key:"$KEY" --cert:"$CERT"
[ -n "$DEBUG" ] && set -- "$@" --debuggable --nim:-d:qawsLog
"$retroapk" "$@"
ls -l "$out"
