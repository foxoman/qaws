version       = "1.2.0"
author        = "Sultan Al Isaiee (@foxoman)"
description   = "Qaws: a browser for Android tablets, phones and folding phones in the manner of Arc, on Firefox's engine"
license       = "MIT"
srcDir        = "src"
bin           = @["qaws"]

requires "nim >= 2.4.4", "retroui >= 0.99.51"

task desktop, "the window on a computer, with a stand-in for the engine: to work on the interface":
  exec "nim c -r -d:release -d:useMalloc -d:retroFonts=none -o:build/qaws src/qaws.nim"
task apk, "the APK":
  exec "sh tools/build-apk.sh"
task test, "the tests with no window":
  exec "nim r --hints:off tests/test_model.nim"
  exec "nim r --hints:off tests/test_omni.nim"
