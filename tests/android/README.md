# Trying Qaws on an emulator

```sh
ABI=x86_64 DEBUG=1 sh tools/build-apk.sh
adb install -r build/qaws-1.3.0-x86_64.apk
python3 tests/android/server.py 8080 &
adb shell am start -a android.intent.action.VIEW -d http://10.0.2.2:8080/index.html \
  -n net.foxoman.qaws/org.retro.RetroActivity
adb logcat | grep QAWS            # each command to the engine, and all it says
```

`python3 tests/android/try.py build/qaws-VERSION-x86_64.apk` tries the main things by itself: a page, a press, two films,
a protected one's key, isolated processes. GitHub does it with every newer engine.

The test page has a text field, a list, an alert, a new window and a download. `foot.html` fixes a line to its
foot, `scale.html` says how large it is drawn, `kept.html` asks for two things that are kept out.

`icons/` has a page with each kind of icon, `login.html` a form to sign in with, `copy.html` a site's own copy
buttons, `paper.pdf` a paper (`?get=1`: sent as a file to keep), `show/` the pages of the pictures in
the stores. The server answers for downloads as good and bad servers do:

| | |
|---|---|
| `/big.bin?mb=24` | a file of that size, made as it is asked for |
| `?slow=200` | 200 KB a second for each connection |
| `?cut=2500` | the connection is cut after 2500 KB, once |
| `?rest=300` | the first six connections say nothing for a minute after 300 KB |
| `?whole=1` | no parts: the whole file or nothing |

A debug build looks for a newer Qaws at `http://10.0.2.2:8080/update.json`: put one in `site/`.

A phone, a folding phone, and back, as the app runs:

```sh
adb shell "wm size 800x1600; wm density 320"
adb shell "wm size reset; wm density reset"
adb shell am start -n net.foxoman.qaws/org.retro.RetroActivity --es RETRO_FOLD book:420
```
