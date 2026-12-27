## What was done to the sidebar, taken back.
import std/os
import ../src/qaws/[model, state, engine, acts]
putEnv("QAWS_DATA", getTempDir() / "qaws-undo-test"); createDir(getEnv("QAWS_DATA")); createDir(getEnv("QAWS_DATA") / "state")
m = start()
let a = m.addTab("https://a.test/", "A")
let b = m.addTab("https://b.test/", "B")
let w = m.newSpace("Work", "briefcase", 20)
let c = m.addTab("https://c.test/", "C", space = w, front = false)
undoPoint("Move")
m.move(a, scToday, w, 0)
withRow(m, a, r): r.title = "A, newer"
m.spaces[w].name = "Office"
let late = m.addTab("https://late.test/", "Late", space = w, front = false)
let n = m.newSpace("Newer", "star", 5)
let x = m.addTab("https://x.test/", "X", space = n, front = false)
undoSide()
doAssert m.find(a).space == 0 and m.find(late).space == w and m.find(c).space == w and m.find(x).space == n and m.spaces[w].name == "Office"
withRow(m, a, r): doAssert r.title == "A, newer"
closeRow(b)
doAssert not m.has(b) and m.archive.len == 1
undoSide()
doAssert m.has(b) and m.archive.len == 0
dropSpaceAt(w)
doAssert not m.has(c)
undoSide()
doAssert m.has(c) and m.spaces.len == 3
let p = m.newSpace("Hidden", "ghost", 0)
m.spaces[p].private = true
let s = m.addTab("https://secret.test/", "S", space = p, front = false)
undoPoint("Move")
dropSpaceAt(p)
undoSide()
doAssert not m.has(s) and m.spaces.len == 3
while canUndoSide(): undoSide()
undoSide()
doAssert m.has(a) and m.has(b) and m.has(c) and m.has(x)
echo "test_undo: ok"
