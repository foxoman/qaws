# Trying Qaws on an emulator

```sh
ABI=x86_64 DEBUG=1 sh tools/build-apk.sh
adb install -r build/qaws-1.1.1-x86_64.apk
(cd tests/android/site && python3 -m http.server 8080) &
adb shell am start -a android.intent.action.VIEW -d http://10.0.2.2:8080/index.html \
  -n net.foxoman.qaws/org.retro.RetroActivity
adb logcat | grep QAWS            # each command to the engine, and all it says
```

The test page has a text field, a list, an alert, a new window and a download.
