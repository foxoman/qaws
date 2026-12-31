## Broken or missing data file: restore from a daily copy, automatically and by the user. Also zoom per site.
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

# ---- first run ----
anew()
loadAll()
doAssert tabsFrom.how == kpNone

# ---- two days of changes ----
let a = m.addTab("https://a.test/", "A", space = 0)
doAssert m.has(a)
doAssert keepWhole(modelFile(), m.toText, nextNumber(), days = true)
setLastModificationTime(modelFile(), getTime() - initDuration(days = 1))
discard m.addTab("https://b.test/", "B", space = 0)
doAssert keepWhole(modelFile(), m.toText, nextNumber(), days = true)
doAssert daysOf(modelFile()).len == 1

# ---- truncated file: use yesterday's copy and keep the broken file aside ----
let whole = readFile(modelFile())
writeFile(modelFile(), whole[0 ..< whole.len div 2])
anew()
loadAll()
doAssert tabsFrom.how == kpDay and tabsFrom.at > 0
doAssert m.spaces[0].today.mapIt(it.url) == @["https://a.test/"]
doAssert dirtyModel > 0
doAssert toSeq(walkDir(home)).anyIt(it.path.endsWith(".unread"))

# ---- empty file without copies (full disk): start fresh and report it ----
forgetDays(modelFile())
doAssert not toSeq(walkDir(home)).anyIt(it.path.endsWith(".unread"))
writeFile(modelFile(), "")
anew()
loadAll()
doAssert tabsFrom.how == kpLost and m.spaces.len > 0

# ---- restore a day and undo it ----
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

# ---- broken settings file ----
writeFile(prefsFile(), "{\"theme\": 2, \"zooms\": [\"a.test\\t150\"]")
loadPrefs()
doAssert prefs.theme == 0
# settings from an older version get the defaults for missing fields
writeFile(prefsFile(), "{\"met\": true, \"theme\": 1}")
loadPrefs()
block:
  var want = Prefs()
  want.met = true
  want.theme = 1
  doAssert prefs == want, $prefs

# ---- zoom per site ----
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
# migration of the old zoom per tab
prefs.zooms.setLen(0)
withRow(m, m.spaces[0].today[0].id, r): r.zoom = 130
doAssert m.zoomsMoved and siteZoom(hostOf(m.spaces[0].today[0].url)) == 130 and m.spaces[0].today[0].zoom == 0
doAssert not m.zoomsMoved

# ---- failed starts ----
doAssert tryBegins(tryingFile()) == 0 and tryBegins(tryingFile()) == 1 and tryBegins(tryingFile()) == 2
tryLasted(tryingFile())
doAssert tryBegins(tryingFile()) == 0

removeDir(home)
echo "days: ok"
