# Building Qaws

You need Nim 2.4.4 or newer, the Retro Nim UI kit in a folder beside this one (`../retroui`) or from
nimble, clang with lld (or zig), a JDK 17 or newer, Python 3, and the Android SDK (`ANDROID_HOME`: a platform and its
build-tools). The kit alone needs no SDK: it is here for GeckoView, which is an Android library, and for Qaws's own Java.
The NDK is not needed, nor used where there is one: the kit carries what Android's C needs.

```sh
nimble desktop                 # the window on a computer, a stand-in for the engine
nimble test                    # the model, the command bar, versions, the search of the settings, the backup
nimble speed                   # how long the parts between two frames take
nimble apk                     # build/qaws-VERSION-arm64.apk
```

`tools/build-apk.sh` says each setting. The first build fetches GeckoView (some 80 MB) from
Mozilla's Maven, and `tools/engine.py` makes Qaws's own engine of it, in `build/engine`.

**What is changed in the engine**, none of which needs the engine itself to be built:

- Its Java: a page in an isolated process may not bind Android services, and so had no video decoder and no key for
  protected films. It asks the app's process now, which has them (`src/qaws/android/engine/MediaBroker.java`).
- One of its scripts: a closed page is let go of whole.
- What Qaws never opens is left out. A file that is kept and names one that is not stops the build.

Each change looks for the words it replaces, and stops the build when an engine has others: then look whether the change
is still needed.

**Your signing key.** An update installs over an app only when both are signed with one key.
`retroapk` makes one the first time, in `~/.retro/android`; keep that folder, or give your own with
`KEY=key.pem CERT=cert.der`.

**A release at GitHub.** `.github/workflows/build.yml` tests and builds every push. When the commit has its
version's tag it also makes the release, and every Qaws from 1.3.0 on finds it within a day:

```sh
# the version in src/qaws/state.nim, qaws.nimble and assets/qaws/manifest.json, its part at the top of CHANGELOG.md
python3 tools/release.py --check
git commit -am "Qaws 1.6.1" && git tag v1.6.1
git push origin main v1.6.1
```

GitHub may let a run wait for hours. Should an older version's release come after a newer one's, the newer stays the
latest: that is the one devices find.

It signs with one of the repository's secrets, `ANDROID_KEY_PEM` (Settings, Secrets and variables, Actions, New
repository secret): the text of the key's file, `~/.retro/android/debug-key.pem`, as it is or in base64.

```sh
gh secret set ANDROID_KEY_PEM < ~/.retro/android/debug-key.pem
```

The key's certificate is `tools/cert.der`; every APK carries it, it is no secret. A release with another key would not
install over the ones before, so none is made: `tools/key.sh` looks whether the two belong together, before anything
is built. For a key of your own put its certificate there. Keep a copy of the key somewhere safe, and never in the
repository. `tools/release.py` writes `update.json`, which the app reads: the version, what is new, the APK's address, its size and SHA-256. Before
it installs one, the app checks all of them, and that it is signed as the app itself is.

**For the stores.** `STORE=1 sh tools/build-apk.sh` makes the bundle for Google Play, `STORE=apk` an APK for the
stores that take one. Neither renews itself, and neither asks to install packages. [STORES.md](STORES.md) has the rest.

**Its size.** The build leaves out what nothing uses of the libraries' classes (R8, from the SDK) and packs
the APK again at the highest level (`tools/pack.py`, `pip install deflate` for a little less still): 82 MB.
`FULL=1` does none of it, and is quicker.

**A newer engine.** `.github/workflows/engine.yml` looks for one each night. It builds Qaws with it, tries it on an
emulator (`tests/android/try.py`) and opens a pull request; merged, `build.yml` makes the release. GitHub lets a workflow
open one only where that is allowed, once for the repository:

```sh
gh api -X PUT repos/foxoman/qaws/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```

Without it the branch is there, and an issue has the link. By hand it is

```sh
python3 tools/engine.py --newest
python3 tools/engine.py --take 163.0.20270115000000     # its version and its fingerprints written down
python3 tools/next.py                                   # Qaws's version one more, a line in the changelog
```

## The parts

| File | What it does |
|---|---|
| `src/qaws.nim` | the window: what stands where, the engine kept with what is on the screen |
| `src/qaws/model.nim` | spaces, tabs, folders, splits, the archive: no window needed |
| `src/qaws/omni.nim` | the command bar's rules: an address or a search, what fits first |
| `src/qaws/engine.nim` | the tabs open in the engine; the stand-in on a computer |
| `src/qaws/acts.nim` | everything the browser does, and what the engine says taken in |
| `src/qaws/side.nim`, `bar.nim`, `pages.nim`, `panels.nim`, `prompts.nim` | what is drawn |
| `src/qaws/phone.nim` | a phone's bar and its sheet of tabs, a film's buttons on a half-folded one |
| `src/qaws/notes.nim`, `easel.nim` | the notes; the sheets drawn on |
| `src/qaws/words.nim` | the interface in Arabic (`python3 tools/words.py` says what is missing) |
| `src/qaws/start.nim`, `tips.nim` | a new tab's page; tips, the name of a space gone to, the pull that loads again |
| `src/qaws/getlist.nim` | the downloads: their button, their card, their page's rows |
| `src/qaws/speed.nim` | the speed test, how long starts take, where the memory goes |
| `src/qaws/backup.nim` | everything in one file, and back |
| `src/qaws/renew.nim`, `versions.nim` | a newer Qaws: looked for, fetched, installed; which is newer, what is trusted |
| `src/qaws/codes.nim` | QR codes: one read with the camera, a page shown as one |
| `src/qaws/films.nim`, `QawsFilm.java`, `assets/qaws/films.js` | what the device can play; the screen's protection told to pages; a film that does not start |
| `QawsPlaces.java`, `QawsHome.java`, `QawsPad.java` | kept addresses; a site on the home screen; the panel over a page, for fingers and for screen readers |
| `src/qaws/bring.nim`, `passfile.nim`, `QawsBring.java` | passwords from another browser's file |
| `src/qaws/names.nim`, `assets/qaws/names.js` | what a site is told of the browser it is seen in |
| `src/qaws/setlist.nim` | every setting by its name, for the search |
| `src/qaws/photos.nim` | a photo as an icon |
| `src/qaws/state.nim` | settings, and all that is kept on the device |
| `src/qaws/keeping.nim` | how it is kept: files whole or not at all, a copy of each day, a start that did not last |
| `src/qaws/android/src/*.java` | GeckoView: sessions, prompts, add-ons, media, files; downloads in parts (`QawsGet`), the installer (`QawsRenew`) |
| `src/qaws/android/assets/qaws/` | the part inside pages: icons, blocking, the reader, styles |
| `tools/engine.py`, `src/qaws/android/engine/` | what is changed in the engine, and how |
| `src/qaws/android/manifest.txt` | what Qaws adds to the manifest: the engine begun with the process |

## Trying a phone, and one that folds

On a computer, with the stand-in for the engine:

```sh
RETRO_TOUCH=1 RETRO_SIZE=412x915 build/qaws                          # a phone
RETRO_TOUCH=1 RETRO_SIZE=840x740 RETRO_FOLD=book:420 build/qaws      # half open, as a book
RETRO_TOUCH=1 RETRO_SIZE=840x740 RETRO_FOLD=tabletop:370 build/qaws  # standing on the table
```

On an emulator `adb shell wm size 1080x2340; adb shell wm density 420` makes a phone of any of them while
Qaws runs, `wm size reset; wm density reset` what it was. `--es RETRO_FOLD tabletop:1000` after `am start`
half folds it.

## Trying to break it

```sh
nim r -d:release tests/fuzz_texts.nim 1 4000        # what is read from outside, with bytes changed (seed, rounds)

nim c -d:release -d:useMalloc -d:qawsFuzz -d:retroCheck -o:build/fuzz src/qaws.nim
QAWS_FUZZ=1 QAWS_DATA=/tmp/fuzz RETRO_SNAPSHOT=/tmp/fuzz.png RETRO_SCRIPT="wait:20" build/fuzz
```

The second is Qaws itself, told nonsense in the engine's name while it is drawn (`tests/fuzz_events.nim`). `QAWS_FUZZ` is the
seed; `QAWS_FUZZ_LOG=file` has each event, the last one is the one it fell over. `QAWS_TEXT=200` shows the screens as with the
device's text at 200 %. With the kit's `tests/faults/faults.c` in front (`LD_PRELOAD`) the system refuses calls as well.

## Its memory

`sh tools/memory.sh` says what each process holds. Qaws has as few as it can: its own, with the engine and
the graphics card's work in it, and one for each few sites. The engine's crash helper is off (`manifest.txt`),
the add-ons' process is there once there is an add-on, the graphics card's with Speed set to Fastest
(`speedSettings` in `state.nim`).

## A crash in the engine

Android's log says where it fell over, and no more: the tables that lead back from there are left out of the engine's
library. `UNWIND=1 sh tools/build-apk.sh` leaves them in, for a build that is to be looked into.

## Testing on Android

`tests/android/README.md`.
