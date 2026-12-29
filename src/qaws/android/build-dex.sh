#!/bin/sh
# Makes classes.dex in this folder: Qaws' Java (src/) built against GeckoView, made dex by d8.
# GeckoView itself is not in it: the APK takes it with retroapk's --maven (tools/build-apk.sh).
#
# Needs java and javac, an android.jar (ANDROID_JAR, or the newest platform in ANDROID_HOME), d8
# (D8, or the SDK's build-tools), and GeckoView's .aar (GECKOVIEW_AAR: tools/engine.py makes it). The
# rest is fetched, or taken from a folder laid out as a Maven repository (MAVEN_MIRROR).
#
# Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
set -e
here=$(cd "$(dirname "$0")" && pwd)
[ -f "$GECKOVIEW_AAR" ] || { echo "no GECKOVIEW_AAR: tools/build-apk.sh does it all"; exit 1; }
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
jar=${ANDROID_JAR:-$(ls "$sdk"/platforms/*/android.jar | sort -V | tail -1)}
d8=${D8:-$(ls "$sdk"/build-tools/*/d8 | sort -V | tail -1)}
[ -f "$jar" ] && [ -x "$d8" ] || { echo "no Android SDK: set ANDROID_HOME"; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
get() { # path, repository, file
  if [ -n "$MAVEN_MIRROR" ] && [ -f "$MAVEN_MIRROR/$1" ]; then cp "$MAVEN_MIRROR/$1" "$3"
  else curl -sfL --retry 3 -o "$3" "$2/$1"; fi || { echo "cannot get $1"; exit 1; }
}
unzip -q -o "$GECKOVIEW_AAR" classes.jar -d "$work"
get androidx/annotation/annotation/1.5.0/annotation-1.5.0.jar https://dl.google.com/android/maven2 "$work/annotation.jar"
get androidx/core/core/1.15.0/core-1.15.0.aar https://dl.google.com/android/maven2 "$work/core.aar"
mkdir -p "$work/core" "$work/stub/org/retro" "$work/classes" "$work/out"
unzip -q -o "$work/core.aar" classes.jar -d "$work/core"
cat > "$work/stub/org/retro/RetroGlue.java" <<'JAVA'
package org.retro;
public final class RetroGlue {
  public static void post(String channel, String event, String data) {}
  public static void view(android.app.Activity a, String key, android.view.View v) {}
  public static void forget(android.app.Activity a, String key) {}
}
JAVA
mkdir -p "$work/stubc"
javac -nowarn -source 8 -target 8 -Xlint:-options -cp "$jar" -d "$work/stubc" "$work"/stub/org/retro/*.java
javac -nowarn -source 8 -target 8 -Xlint:-options -encoding UTF-8 \
  -cp "$jar:$work/classes.jar:$work/stubc:$work/annotation.jar:$work/core/classes.jar" -d "$work/classes" "$here"/src/*.java
"$d8" --release --min-api 26 --lib "$jar" --classpath "$work/classes.jar" --classpath "$work/stubc" \
  --output "$work/out" $(find "$work/classes" -name '*.class')
cp "$work/out/classes.dex" "$here/classes.dex"
echo "classes.dex: $(($(wc -c < "$here/classes.dex") / 1024)) KB, against $(basename "$GECKOVIEW_AAR" .aar)"
