# R8 keep rules for the engine classes (tools/build-apk.sh, --keep-rules). The Java code of Qaws is compiled separately
# and uses the GeckoView API, and the engine's native code finds its classes by name.
-keep class org.mozilla.** { *; }
-keep interface org.mozilla.** { *; }
-keep enum org.mozilla.** { *; }
# HLS: ExoPlayer requests an audio session id from Android even though the engine plays the audio itself. In an isolated
# process this call would block forever.
-assumenosideeffects class androidx.media3.common.util.Util { public static int generateAudioSessionId(android.content.Context) return 0; }
-keepclassmembers class * { native <methods>; }
-keepclassmembers class * implements android.os.Parcelable { public static final ** CREATOR; }
