## Each space shows what was opened, kept and closed in it, and no other's.
##   nim r tests/test_spaces.nim
import std/[os, sequtils, strutils, times]
import ../src/qaws/[model, omni, state, engine, acts]

let home = getTempDir() / "qaws-spaces-test"
removeDir(home)
createDir(home / "state")
putEnv("QAWS_DATA", home)

# ---- what an older Qaws kept, that did not say whose ----
let now = getTime().toUnix
block:
  var o = start()
  let w = o.newSpace("Work", "briefcase", 20)
  let ids = (o.spaces[0].id, o.spaces[w].id)
  discard o.addTab("https://news.test/", "News", space = 0)
  discard o.addTab("https://desk.test/1", "Desk", space = w)
  o.later.add Later(id: o.newId, url: "https://desk.test/9", title: "To read")
  writeFile(home / "qaws.json", o.toText)
  writeFile(home / "history.txt", $now & "\t2\thttps://desk.test/7\tSeven\n" & $(now - 90_000) & "\t1\thttps://any.test/\tAny\n")
  loadAll()
  doAssert history.mapIt(it.space) == @[ids[1], ids[0]] and m.later[0].space == ids[1]
  doAssert dirtyHistory > 0 and dirtyModel > 0
let (one, two) = (0, 1)
m.at = one

# ---- what is closed in a space is brought back in it, and not from another ----
let a = m.addTab("https://a.test/", "A", space = one)
let b = m.addTab("https://b.test/", "B", space = two)
let b2 = m.addTab("https://b2.test/", "B2", space = two)
visited("https://a.test/", "A", m.spaces[one].id)
visited("https://a.test/", "A", m.spaces[two].id)
doAssert history.countIt(it.url == "https://a.test/") == 2 and history.countIt(it.url == "https://a.test/" and inSpace(it.space)) == 1
closeRow(b)
doAssert m.at == one and m.archive.len == 1 and not inSpace(m.archive[0].space)
let before = m.cur.today.len
reopen()
doAssert m.archive.len == 1 and m.cur.today.len == before, "another space's tab came back here"
m.at = two
reopen()
doAssert m.archive.len == 0 and m.at == two and m.cur.today.anyIt(it.url == "https://b.test/")

# ---- an undo brings its own tab, whatever was closed after it ----
closeRow(b2)
closeRow(a)
comeBack(b2)
doAssert m.cur.today.anyIt(it.url == "https://b2.test/") and m.archive.len == 1 and m.archive[0].row.id == a

# ---- the tabs last used ----
let shown = m.addTab("https://c.test/", "C", space = one)
show(shown)
doAssert m.at == one
for id in recentNow(20): doAssert m.find(id).space == one, "another space's tab among the last used"
# (a favorite is every space's, but was used where it was used)
let fav = m.addTab("https://fav.test/", "F", space = one)
m.move(fav, scFavorites, 0, 0)
show(fav)
doAssert fav in recentNow(20)
m.at = two
doAssert fav notin recentNow(20)
show(fav)
doAssert m.at == two and fav in recentNow(20)
m.at = one
m.spaces[one].active = shown
prefs.ownPast = false
doAssert recentNow(20).anyIt(m.find(it).space == two) and inSpace(m.spaces[two].id)
prefs.ownPast = true

# ---- many brought back while one is in another space ----
m.at = two
let had = m.spaces[one].today.mapIt(it.url)
var gone: seq[int]
for r in m.spaces[one].today: gone.add r.id
for x in gone: closeRow(x, quiet = true)
doAssert m.spaces[one].today.len == 0 and m.at == two
comeBack(gone)
doAssert m.at == two and m.spaces[one].today.mapIt(it.url) == had

# ---- a page that never was one is not among the closed ----
let e = m.addTab("https://empty.test/", "", space = one)
let was = m.archive.len
closeRow(e, quiet = true, kept = false)
doAssert m.archive.len == was and not m.has(e)

# ---- a private space's favorite is kept no more than its tabs ----
block:
  newPrivate()
  let at = m.at
  let p = m.addTab("https://secret.test/", "S", space = at)
  let t = m.addTab("https://secret.test/2", "S2", space = at)
  m.move(p, scFavorites, at, 0)
  doAssert privateRow(p) and privateRow(t) and not privateRow(fav)
  doAssert "secret.test" notin m.toText
  let n = m.favs.len
  dropSpaceAt(at)
  doAssert not m.has(p) and m.favs.len == n - 1 and m.has(fav) and "secret.test" notin m.toText
  m.at = one

# ---- full: the busy space's oldest goes ----
m.archive.setLen(0)
let q = m.addTab("https://quiet.test/", "Q", space = two, front = false)
m.close(q)
for i in 0 ..< 2010:
  m.close(m.addTab("https://busy.test/" & $i, "", space = one, front = false))
doAssert m.archive.len == 2000 and m.archive[^1].row.url == "https://quiet.test/"
removeDir(home)
echo "test_spaces: ok"
