# Building Qaws

## Requirements

- Nim 2.4.4 or newer
- The Retro Nim UI kit, in a folder next to this one (`../retroui`) or from nimble
- clang with lld, or zig
- JDK 17 or newer, and Python 3
- Android SDK (`ANDROID_HOME`) with a platform and build-tools. The kit itself does not need it, but GeckoView is an Android
  library and Qaws has its own Java code.

The NDK is not needed. The kit includes the Android headers and libraries for the C code.

## Commands

```sh
nimble desktop                 # run the UI on a computer with a mock engine
nimble test                    # unit tests
nimble speed                   # benchmark of the work done between two frames
nimble apk                     # build/qaws-VERSION-arm64.apk
```

All options are described at the top of `tools/build-apk.sh`. The first build downloads GeckoView (about 80 MB) from
Mozilla's Maven repository. `tools/engine.py` patches it and writes the result to `build/engine`.

## Engine patches

The engine does not have to be compiled for these:

- **Java:** a page in an isolated process cannot bind Android services, so it has no video decoder and no Widevine. The
  patch gets both through the app process (`src/qaws/android/engine/MediaBroker.java`).
- **Script:** fixes a memory leak for closed pages.
- **Unused files:** removes parts that Qaws does not use. If a remaining file still refers to a removed one, the build
  stops.
- **Unwind tables:** removed from the engine library.

Each patch checks the original code first. If a new engine version changed it, the build stops, and I have to check if the
patch is still needed.

## Signing key

Android installs an update only if it has the same signing key as the installed app. `retroapk` creates a key in
`~/.retro/android` on the first build. Keep that folder, or use your own key with `KEY=key.pem CERT=cert.der`.

## Releases on GitHub

`.github/workflows/build.yml` tests and builds every push. If the commit has a version tag, it also creates the release.
Qaws 1.3.0 and newer finds it within a day.

```sh
# update the version in src/qaws/state.nim, qaws.nimble and assets/qaws/manifest.json, and add an entry to CHANGELOG.md
python3 tools/release.py --check
git commit -am "Qaws 1.6.1" && git tag v1.6.1
git push origin main v1.6.1
```

GitHub can delay a run for hours. If an older version is released after a newer one, the newer one stays marked as the
latest, and that is the one devices look for.

The signing key is the repository secret `ANDROID_KEY_PEM` (Settings, Secrets and variables, Actions, New repository
secret). It contains the PEM file, `~/.retro/android/debug-key.pem`, as text or base64:

```sh
gh secret set ANDROID_KEY_PEM < ~/.retro/android/debug-key.pem
```

The certificate of the key is `tools/cert.der`. It is public and part of every APK. `tools/key.sh` checks that key and
certificate match before the build starts, because a release with another key could not update existing installations. To
use your own key, replace the certificate too. Keep a backup of the key and never commit it.

`tools/release.py` writes `update.json` for the in-app update: version, release notes, APK URL, size and SHA-256. The app
checks all of them and the signing key before it opens the installer.

`python3 tools/notes.py` updates the text of published releases after a change in the changelog (`--dry` only prints it).

## Store builds

`STORE=1 sh tools/build-apk.sh` builds the bundle for Google Play, `STORE=apk` an APK for other stores. Both have no in-app
updates and no install permission. See [STORES.md](STORES.md).

## APK size

R8 removes unused library classes, and `tools/pack.py` recompresses the APK with the highest level (`pip install deflate`
makes it slightly smaller). Result: 82 MB. `FULL=1` skips both steps for a faster build.

## Engine updates

`.github/workflows/engine.yml` checks every night for a new GeckoView version. It builds Qaws with it, runs
`tests/android/try.py` on an emulator and opens a pull request. After merging, `build.yml` creates the release. GitHub
needs this setting once, so that workflows can open pull requests:

```sh
gh api -X PUT repos/foxoman/qaws/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```

Without it, the branch is pushed and an issue has the link to open the pull request. To update by hand:

```sh
python3 tools/engine.py --newest
python3 tools/engine.py --take 163.0.20270115000000     # writes the version and its checksums
python3 tools/next.py                                   # bumps the Qaws version and adds a changelog entry
```

## Source files

| File | Content |
|---|---|
| `src/qaws.nim` | main window: layout, and sync between the UI and the engine |
| `src/qaws/model.nim` | data model: spaces, tabs, folders, splits, archive (no UI) |
| `src/qaws/omni.nim` | command bar logic: URL or search, ranking |
| `src/qaws/answers.nim` | instant answers: units, currency, emoji, site search |
| `src/qaws/engine.nim` | interface to the engine, and the desktop mock |
| `src/qaws/acts.nim` | all actions, and the handling of engine events |
| `src/qaws/side.nim`, `bar.nim`, `pages.nim`, `panels.nim`, `prompts.nim`, `cards.nim` | UI: sidebar, command bar, page area, library and settings, prompts, dialogs |
| `src/qaws/phone.nim` | phone layout and video controls for foldables |
| `src/qaws/notes.nim`, `easel.nim` | notes and drawings |
| `src/qaws/words.nim` | Arabic translation (`python3 tools/words.py` lists missing texts) |
| `src/qaws/start.nim`, `tips.nim` | start page, tips, pull to refresh indicator |
| `src/qaws/getlist.nim` | downloads: button, panel and list |
| `src/qaws/speed.nim` | speed report |
| `src/qaws/backup.nim` | backup and restore |
| `src/qaws/renew.nim`, `versions.nim`, `QawsRenew.java` | in-app updates |
| `src/qaws/codes.nim` | QR codes |
| `src/qaws/films.nim`, `QawsFilm.java`, `assets/qaws/films.js` | video and DRM support |
| `src/qaws/bring.nim`, `passfile.nim`, `QawsBring.java` | password import |
| `src/qaws/names.nim`, `assets/qaws/names.js` | user agents |
| `src/qaws/setlist.nim` | search index of the settings |
| `src/qaws/photos.nim` | photos as icons |
| `src/qaws/state.nim` | app state, settings and engine preferences |
| `src/qaws/keeping.nim` | safe storage: atomic writes, daily copies, failed starts |
| `src/qaws/android/src/*.java` | GeckoView: sessions, prompts, add-ons, media, files, downloads (`QawsGet`), saved addresses (`QawsPlaces`), home screen shortcuts (`QawsHome`), touch overlay (`QawsPad`) |
| `src/qaws/android/assets/qaws/` | built-in extension: icons, blocking, reader, styles |
| `src/qaws/android/manifest.txt` | additions to the Android manifest |
| `tools/engine.py`, `src/qaws/android/engine/` | engine patches |

## Testing phone and foldable layouts

On a computer with the mock engine:

```sh
RETRO_TOUCH=1 RETRO_SIZE=412x915 build/qaws                          # phone
RETRO_TOUCH=1 RETRO_SIZE=840x740 RETRO_FOLD=book:420 build/qaws      # half open like a book
RETRO_TOUCH=1 RETRO_SIZE=840x740 RETRO_FOLD=tabletop:370 build/qaws  # half open on a table
QAWS_TEXT=200 build/qaws                                             # system text size 200% (with -d:retroCheck)
```

On an emulator, `adb shell wm size 1080x2340; adb shell wm density 420` switches to a phone screen while Qaws is running,
and `wm size reset; wm density reset` switches back. For a half open foldable add `--es RETRO_FOLD tabletop:1000` to
`am start`.

`tests/android/README.md` describes the tests on Android.

## Fuzzing

```sh
nim r -d:release tests/fuzz_texts.nim 1 4000        # file parsers with changed bytes (seed, rounds)

nim c -d:release -d:useMalloc -d:qawsFuzz -d:retroCheck -o:build/fuzz src/qaws.nim
QAWS_FUZZ=1 QAWS_DATA=/tmp/fuzz RETRO_SNAPSHOT=/tmp/fuzz.png RETRO_SCRIPT="wait:20" build/fuzz
```

The second one runs the app and sends random engine events (`tests/fuzz_events.nim`). `QAWS_FUZZ` is the seed.
`QAWS_FUZZ_LOG=file` writes all events, so after a crash the last line is the cause. The kit's `tests/faults/faults.c` can
be loaded with `LD_PRELOAD` to make system calls fail as well.

## Windows and the Back button

```sh
nim c -d:release -d:useMalloc -d:qawsWindows -d:retroCheck -o:build/windows src/qaws.nim
QAWS_DATA=/tmp/windows RETRO_SIZE=1280x800 RETRO_TOUCH=1 RETRO_SNAPSHOT=/tmp/w.png RETRO_SCRIPT="wait:300" build/windows
```

Opens every window, card, menu and question and closes it with Back and with a tap beside it (`tests/windows.nim`). Each must
close alone. Also try `RETRO_SIZE=360x800`. A new window goes into `winList`.

## Memory

`sh tools/memory.sh` prints the memory of each process. Qaws uses one process for the app, the engine and the GPU, and a
few shared ones for pages. There is an add-on process only if an add-on is installed, and a GPU process only with Speed set
to Fastest (`speedSettings` in `state.nim`). The engine's crash helper is off (`manifest.txt`).

## Engine crashes

The Android log shows only the function where the crash happened, because the unwind tables are removed. Build with
`UNWIND=1 sh tools/build-apk.sh` to get full stack traces.
