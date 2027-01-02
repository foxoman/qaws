version       = "1.11.2"
author        = "Sultan Al Isaiee (@foxoman)"
description   = "Qaws: a browser for Android tablets, phones and folding phones in the manner of Arc, on Firefox's engine"
license       = "MIT"
srcDir        = "src"
bin           = @["qaws"]

requires "nim >= 2.4.4", "retroui >= 0.99.63"

task desktop, "the window on a computer, with a stand-in for the engine: to work on the interface":
  exec "nim c -r -d:release -d:useMalloc -d:retroFonts=none -o:build/qaws src/qaws.nim"
task apk, "the APK":
  exec "sh tools/build-apk.sh"
task test, "the tests with no window":
  exec "nim r --hints:off tests/test_model.nim"
  exec "nim r --hints:off tests/test_omni.nim"
  exec "nim r --hints:off tests/test_versions.nim"
  exec "nim r --hints:off tests/test_setlist.nim"
  exec "nim r --hints:off tests/test_names.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_backup.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_answers.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_devices.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_moves.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_serve.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_undo.nim"
  exec "nim r --hints:off --warnings:off -d:retroFonts=none tests/test_lists.nim"
task speed, "how long the parts between two frames take":
  exec "nim r --hints:off -d:release -d:useMalloc tests/speed.nim"
