# What R8 must leave in the engine's classes (tools/build-apk.sh, --keep-rules): Qaws's own Java is made
# apart from it and calls all of GeckoView's, the engine itself finds its own by name.
-keep class org.mozilla.** { *; }
-keep interface org.mozilla.** { *; }
-keep enum org.mozilla.** { *; }
# (the engine plays the sound of a live stream itself, and the player that takes the stream apart asks Android for the
# number of a sound all the same: from an isolated process it would wait for the answer for good)
-assumenosideeffects class androidx.media3.common.util.Util { public static int generateAudioSessionId(android.content.Context) return 0; }
-keepclassmembers class * { native <methods>; }
-keepclassmembers class * implements android.os.Parcelable { public static final ** CREATOR; }
