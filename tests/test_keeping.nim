## What is kept on the device: whole files, the newest last, copies of days, and a file that is hurt.
import std/[os, strutils, times]
import ../src/qaws/keeping

let dir = getTempDir() / "qaws-keeping"
removeDir(dir)
let f = dir / "qaws.json"

block order:
  let a = nextNumber()
  let b = nextNumber()
  doAssert keepWhole(f, """{"n":2}""", b)
  doAssert keepWhole(f, """{"n":1}""", a)                    # (an older one that comes late)
  doAssert readFile(f) == """{"n":2}"""
  doAssert refusals() == 0

block added:
  # (a history: lines added beside it, and all of it now and then)
  let (h, late) = (dir / "h.txt", dir / "h.new")
  let n1 = nextNumber()
  let n2 = nextNumber()
  let n3 = nextNumber()
  doAssert addTo(late, h, "one\n", n1) and readFile(late) == "one\n"
  doAssert addTo(late, h, "three\n", n3)
  doAssert keepOver(h, late, "one\ntwo\n", n2)
  doAssert fileExists(late)                                  # (three came after what was written whole)
  doAssert keepOver(h, late, "one\ntwo\nthree\n", nextNumber()) and not fileExists(late)
  doAssert addTo(late, h, "two\n", n2) and not fileExists(late)         # (late, and in there already)

block falls:
  let t = dir / "trying"
  doAssert tryBegins(t) == 0 and tryBegins(t) == 1 and tryBegins(t) == 2
  tryLasted(t)
  doAssert tryBegins(t) == 0
  tryLasted(t)

block days:
  proc old(days: int) = setLastModificationTime(f, getTime() - initDuration(days = days))
  doAssert daysOf(f).len == 0
  old(1)
  doAssert keepWhole(f, """{"n":3}""", nextNumber(), days = true)
  doAssert daysOf(f).len == 1 and readFile(daysOf(f)[0].file) == """{"n":2}"""
  doAssert keepWhole(f, """{"n":4}""", nextNumber(), days = true)      # (once a day)
  doAssert daysOf(f).len == 1
  for i in countdown(30, 2):
    # (thirty days, one after another)
    setLastModificationTime(f, getTime() - initDuration(days = i))
    writeFile(f, "{\"day\":" & $i & "}")
    setLastModificationTime(f, getTime() - initDuration(days = i))
    if i == 30: forgetDays(f)
    doAssert keepWhole(f, "{}", nextNumber(), days = true)
  let l = daysOf(f)
  doAssert l.len == DaysKept, $l.len
  doAssert readFile(l[0].file) == """{"day":2}""" and l[0].at > l[1].at
  # (what is hurt is not copied)
  writeFile(f, "")
  old(1)
  doAssert keepWhole(f, "{}", nextNumber(), days = true)
  doAssert daysOf(f).len == DaysKept and daysOf(f)[0].file == l[0].file

block reading:
  var got = ""
  var at: int64
  proc takes(t: string): bool =
    got = t
    t.startsWith("{") and t.endsWith("}")
  writeFile(f, """{"n":9}""")
  doAssert readKept(f, takes, at) == kpGood and got == """{"n":9}""" and at == 0
  writeFile(f, """{"n":""")                                  # (half a file: the newest day's instead, and it is kept aside)
  doAssert readKept(f, takes, at) == kpDay and got == """{"day":2}""" and at > 0
  var aside = 0
  for k, x in walkDir(dir): (if x.endsWith(".unread"): inc aside)
  doAssert aside == 1 and not fileExists(f)
  doAssert readKept(f, takes, at) == kpDay                   # (gone altogether: the same)
  forgetDays(f)
  doAssert readKept(f, takes, at) == kpNone
  writeFile(f, "")
  doAssert readKept(f, takes, at) == kpLost

when defined(posix):
  import std/posix
  block full:
    # (a disk that is full: the file as it was, and it is said)
    doAssert keepWhole(f, """{"n":1}""", nextNumber())
    signal(SIGXFSZ, SIG_IGN)
    var was, none: RLimit
    discard getrlimit(1, was)                                # (RLIMIT_FSIZE)
    none = RLimit(rlim_cur: 0, rlim_max: was.rlim_max)
    doAssert setrlimit(1, none) == 0
    let ok = keepWhole(f, """{"n":2}""", nextNumber())
    discard setrlimit(1, was)
    doAssert not ok and refusals() == 1 and refusals() == 0
    doAssert readFile(f) == """{"n":1}"""
    doAssert keepWhole(f, """{"n":2}""", nextNumber()) and readFile(f) == """{"n":2}"""

removeDir(dir)
echo "keeping: ok"
