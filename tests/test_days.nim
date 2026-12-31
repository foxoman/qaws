## The tabs' file hurt or gone: the copy of the day before is taken, and one can go back to a day oneself. Each site as
## large as it was made.
##   nim r tests/test_days.nim
import std/[os, sequtils, strutils, times]
import ../src/qaws/[keeping, model, omni, state, engine, acts, backup]

let home = getTempDir() / "qaws-days-test"
removeDir(home)
createDir(home / "state")
putEnv("QAWS_DATA", home)

proc anew() =
  m = start()
  history.setLen(0)
  prefs = Prefs()

# ---- nothing kept yet ----
anew()
loadAll()
doAssert tabsFrom.how == kpNone

# ---- a day's tabs, then the next day's ----
let a = m.addTab("https://a.test/", "A", space = 0)
doAssert m.has(a)
doAssert keepWhole(modelFile(), m.toText, nextNumber(), days = true)
setLastModificationTime(modelFile(), getTime() - initDuration(days = 1))
discard m.addTab("https://b.test/", "B", space = 0)
doAssert keepWhole(modelFile(), m.toText, nextNumber(), days = true)
doAssert daysOf(modelFile()).len == 1

# ---- the file cut in half: yesterday's, and what is hurt is put aside ----
let whole = readFile(modelFile())
writeFile(modelFile(), whole[0 ..< whole.len div 2])
anew()
loadAll()
doAssert tabsFrom.how == kpDay and tabsFrom.at > 0
doAssert m.spaces[0].today.mapIt(it.url) == @["https://a.test/"]
doAssert dirtyModel > 0
doAssert toSeq(walkDir(home)).anyIt(it.path.endsWith(".unread"))

# ---- empty, as a full disk once left it, and no copy either: a new beginning, said ----
forgetDays(modelFile())
doAssert not toSeq(walkDir(home)).anyIt(it.path.endsWith(".unread"))
writeFile(modelFile(), "")
anew()
loadAll()
doAssert tabsFrom.how == kpLost and m.spaces.len > 0

# ---- back to a day, and back again ----
writeFile(modelFile(), whole)
anew()
loadAll()
doAssert tabsFrom.how == kpGood and m.spaces[0].today.len == 2
let now = m.toText
var o = start()
discard o.addTab("https://old.test/", "Old", space = 0)
doAssert goBackTo(o.toText) and m.spaces[0].today.mapIt(it.url) == @["https://old.test/"]
doAssert goBackTo(now) and m.spaces[0].today.len == 2
doAssert not goBackTo("{ nonsense") and m.spaces[0].today.len == 2

# ---- settings that cannot be read are not the end ----
writeFile(prefsFile(), "{\"theme\": 2, \"zooms\": [\"a.test\\t150\"]")
loadPrefs()
doAssert prefs.theme == 0
# (and what a file of an older Qaws does not say is as it is meant to be)
writeFile(prefsFile(), "{\"met\": true, \"theme\": 1}")
loadPrefs()
block:
  var want = Prefs()
  want.met = true
  want.theme = 1
  doAssert prefs == want, $prefs

# ---- each site its own size ----
doAssert siteZoom("a.test") == 100
keepZoom("a.test", 150)
keepZoom("b.test", 80)
doAssert siteZoom("a.test") == 150 and siteZoom("b.test") == 80 and siteZoom("test") == 100 and siteZoom("a.tes") == 100
keepZoom("a.test", 120)
doAssert prefs.zooms == @["a.test\t120", "b.test\t80"]
keepZoom("b.test", 100)
doAssert prefs.zooms.len == 1
for i in 0 .. 500: keepZoom("s" & $i & ".test", 90)
doAssert prefs.zooms.len == 400 and siteZoom("s500.test") == 90
# (a tab's own, from before: its site's now)
prefs.zooms.setLen(0)
withRow(m, m.spaces[0].today[0].id, r): r.zoom = 130
doAssert m.zoomsMoved and siteZoom(hostOf(m.spaces[0].today[0].url)) == 130 and m.spaces[0].today[0].zoom == 0
doAssert not m.zoomsMoved

# ---- a start that does not last ----
doAssert tryBegins(tryingFile()) == 0 and tryBegins(tryingFile()) == 1 and tryBegins(tryingFile()) == 2
tryLasted(tryingFile())
doAssert tryBegins(tryingFile()) == 0

removeDir(home)
echo "days: ok"
