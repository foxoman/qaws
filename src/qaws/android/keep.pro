# What R8 must leave in the engine's classes (tools/build-apk.sh, --keep-rules): Qaws's own Java is made
# apart from it and calls all of GeckoView's, the engine itself finds its own by name.
-keep class org.mozilla.** { *; }
-keep interface org.mozilla.** { *; }
-keep enum org.mozilla.** { *; }
-keepclassmembers class * { native <methods>; }
-keepclassmembers class * implements android.os.Parcelable { public static final ** CREATOR; }
