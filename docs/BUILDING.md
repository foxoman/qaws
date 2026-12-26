# Building Qaws

You need Nim 2.4.4 or newer, the Retro Nim UI kit in a folder beside this one (`../retroui`) or from
nimble, a JDK 17 or newer, and the Android SDK (`ANDROID_HOME`: a platform and its build-tools).

```sh
nimble desktop                 # the window on a computer, a stand-in for the engine
nimble test                    # the model and the command bar's rules
nimble apk                     # build/qaws-VERSION-arm64.apk
```

`tools/build-apk.sh` says each setting. The first build fetches GeckoView (some 80 MB) from
Mozilla's Maven.

**Your signing key.** An update installs over an app only when both are signed with one key.
`retroapk` makes one the first time, in `~/.retro/android`; keep that folder, or give your own with
`KEY=key.pem CERT=cert.der`.

**Its size.** The build leaves out what nothing uses of the libraries' classes (R8, from the SDK) and packs
the APK again at the highest level (`tools/pack.py`, `pip install deflate` for a little less still): 96 MB.
`FULL=1` does neither, and is quicker.

**A newer engine.** Put its version in `src/qaws/android/GECKOVIEW`
(https://maven.mozilla.org/?prefix=maven2/org/mozilla/geckoview/geckoview-arm64-v8a/) and build:
the Java is compiled against it first, so what changed is said there. Do it at each Firefox
release: most of them close security holes.

## The parts

| File | What it does |
|---|---|
| `src/qaws.nim` | the window: what stands where, the engine kept with what is on the screen |
| `src/qaws/model.nim` | spaces, tabs, folders, splits, the archive: no window needed |
| `src/qaws/omni.nim` | the command bar's rules: an address or a search, what fits first |
| `src/qaws/engine.nim` | the tabs open in the engine; the stand-in on a computer |
| `src/qaws/acts.nim` | everything the browser does, and what the engine says taken in |
| `src/qaws/side.nim`, `bar.nim`, `pages.nim`, `panels.nim`, `prompts.nim` | what is drawn |
| `src/qaws/notes.nim`, `easel.nim` | the notes; the sheets drawn on |
| `src/qaws/words.nim` | the interface in Arabic (`python3 tools/words.py` says what is missing) |
| `src/qaws/state.nim` | settings, and all that is kept on the device |
| `src/qaws/android/src/*.java` | GeckoView: sessions, prompts, add-ons, media, files |
| `src/qaws/android/assets/qaws/` | the part inside pages: blocking, the reader, styles |

## Testing on Android

`tests/android/README.md`.
