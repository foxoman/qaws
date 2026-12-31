# Testing on an emulator

```sh
ABI=x86_64 DEBUG=1 sh tools/build-apk.sh
adb install -r build/qaws-VERSION-x86_64.apk
python3 tests/android/server.py 8080 &
adb shell am start -a android.intent.action.VIEW -d http://10.0.2.2:8080/index.html \
  -n net.foxoman.qaws/org.retro.RetroActivity
adb logcat | grep QAWS            # all commands to the engine and all events from it
```

`python3 tests/android/try.py build/qaws-VERSION-x86_64.apk` runs the smoke test: page load, touch, WebGL, two video formats,
a DRM key and isolated processes. GitHub runs it for every engine update.

## Test pages

- `index.html`: text field, list, alert, new window and download
- `foot.html`: fixed footer
- `scale.html`: shows the zoom of the page
- `kept.html`: two requests that must be blocked
- `icons/`: one page for each favicon format
- `login.html`: login form
- `copy.html`: copy buttons of a site
- `paper.pdf`: PDF, with `?get=1` it is sent as a download
- `show/`: pages used in the store screenshots

The server has options to simulate slow or unreliable downloads:

| URL | Behavior |
|---|---|
| `/big.bin?mb=24` | generated file of this size |
| `?slow=200` | 200 KB/s for each connection |
| `?cut=2500` | drops the connection once after 2500 KB |
| `?rest=300` | the first six connections stop for a minute after 300 KB |
| `?whole=1` | no range requests |

Debug builds check `http://10.0.2.2:8080/update.json` for updates. Put a test file in `site/`.

## Phone and foldable

Switch the screen while the app is running:

```sh
adb shell "wm size 800x1600; wm density 320"
adb shell "wm size reset; wm density reset"
adb shell am start -n net.foxoman.qaws/org.retro.RetroActivity --es RETRO_FOLD book:420
```
