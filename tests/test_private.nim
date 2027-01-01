## The private space beside the others: always there with the setting on, last in the row, never saved, and the last normal
## space cannot be deleted because of it.
##   nim r tests/test_private.nim
import std/[os, sequtils, strutils]
import ../src/qaws/[model, state, engine, acts]

let home = getTempDir() / "qaws-private-test"
removeDir(home)
createDir(home / "state")
putEnv("QAWS_DATA", home)

proc hidden(): int =
  result = -1
  for i, s in m.spaces:
    if s.private: (doAssert(result < 0, "two private spaces"); result = i)

prefs = Prefs()
m = start()
let work = m.newSpace("Work", "briefcase", 20)
doAssert prefs.privateHere and hidden() < 0
keepPrivate()
keepPrivate()
doAssert hidden() == 2 and m.openSpaces == 2 and m.at == 0 and m.bare(2)

# a new space goes before it, and the current space stays the same
m.at = 2
let trip = m.newSpace("Trip", "plane", 150)
doAssert trip == 2 and hidden() == 3 and m.at == 3 and m.cur.private
m.at = work
doAssert m.newSpace("Home 2", "house", 10) == 3 and m.at == work and hidden() == 4

# it is not in the saved file, tabs in it neither, and the saved current space is a normal one
m.at = hidden()
let t = m.addTab("https://secret.test/", "Secret", space = hidden())
doAssert not m.bare(hidden()) and "secret.test" notin m.toText and "Private" notin m.toText
let back = fromText(m.toText)
doAssert back.spaces.len == 4 and not back.cur.private

# closing it deletes the tabs, and a new empty one with a new id takes its place
let was = m.spaces[hidden()].id
dropSpaceAt(hidden())
doAssert hidden() < 0 and not m.has(t) and not m.archive.anyIt(it.row.id == t)
keepPrivate()
doAssert hidden() == m.spaces.high and m.spaces[hidden()].id != was and m.bare(hidden())

# the last normal space stays
while m.openSpaces > 1: (doAssert m.mayDrop(0); dropSpaceAt(0))
doAssert not m.mayDrop(0) and m.mayDrop(1)
dropSpaceAt(0)
doAssert m.openSpaces == 1 and m.spaces.len == 2 and m.dropSpace(0).len == 0

# setting off: an empty one goes away after the user left it, one with tabs stays
prefs.privateHere = false
m.at = hidden()
keepPrivate()
doAssert hidden() >= 0
let u = m.addTab("https://x.test/", "", space = hidden(), front = false)
m.at = 0
keepPrivate()
doAssert hidden() >= 0
m.close(u)
keepPrivate()
doAssert hidden() < 0 and m.spaces.len == 1 and m.at == 0
# and it is still created on demand
newPrivate()
doAssert hidden() == 1 and m.at == 1 and barOpen

# the row: all that fit, else the ones around the current space, and the private one is always the last
block:
  var o = start()
  for i in 1 .. 7: discard o.newSpace("S" & $i, "", 0)
  var l: seq[int]
  for p in -1 .. o.spaces.high:
    for s in o.spaces.mitems: s.private = false
    if p >= 0: o.spaces[p].private = true
    for at in 0 .. o.spaces.high:
      o.at = at
      for fit in 1 .. 10:
        for pin in [false, true]:
          o.inRow(fit, pin, l)
          doAssert l.len == min(fit, o.spaces.len) and l.deduplicate.len == l.len and l.allIt(it in 0 .. o.spaces.high)
          if fit >= 2 or not pin: doAssert at in l, $(p, at, fit, l)
          if pin and p >= 0 and fit >= 2 and fit < o.spaces.len: doAssert l[^1] == p
removeDir(home)
echo "private: ok"
