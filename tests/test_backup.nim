## A backup taken and brought back: everything as it was, and beside what is there under numbers of its own.
##   nim r tests/test_backup.nim
import std/[os, sets]
import retroui/zip
include ../src/qaws/backup

let home = getTempDir() / "qaws-test-backup"
removeDir(home)
createDir(home)
putEnv("QAWS_DATA", home)
loadAll()

proc put(folder, name, text: string) =
  createDir(home / folder)
  writeFile(home / folder / name, text)

# ---- what there is ----
let first = m.at
m.spaces[first].name = "Home"
let a = m.addTab("https://a.example/", "A")
let b = m.addTab("https://b.example/", "B")
let sp = m.newSpace("Travel", "map", 40)
let c = m.addTab("https://c.example/", "C", space = sp)
let photo = $a & "-7.png"
put("spaces", photo, "a photo")
m.spaces[sp].icon = PhotoMark & photo
let e = m.newId
m.easels.add Easel(id: e, title: "Map")
put("easels", $e & ".json", "{\"of\":1}")
let n = m.newId
m.notes.add Note(id: n, title: "List", text: "Dates, coffee")
prefs.noteW = 377
history = @[Visit(url: "https://a.example/", title: "A", at: 1000, count: 3)]
let file = home / "backup.zip"
writeFile(file, archiveOf(home, m.toText, $prefs.toJson, historyText(history), picks.toText, aboutNow()))

let f = look0(file)
doAssert f.why == "" and f.spaces == 2 and f.tabs == 3 and f.notes == 1 and f.version == Version, $f
let whole = m.toText

# ---- all of it lost, and brought back ----
m = Model()
m.newSpace("Other", "house", 10)
discard m.addTab("https://new.example/", "New")
prefs = Prefs()
history.setLen(0)
removeDir(home / "spaces")
removeDir(home / "easels")
doAssert replaceWith(file)
doAssert m.toText == whole
doAssert prefs.noteW == 377 and prefs.met
doAssert history.len == 1 and history[0].count == 3 and history[0].space == m.spaces[0].id
doAssert readFile(home / "spaces" / photo) == "a photo"
doAssert readFile(home / "easels" / $e & ".json") == "{\"of\":1}"

# ---- beside what is there: nothing here lost, nothing under a number that is another's ----
m = Model()
m.newSpace("Other", "house", 10)
let mine = m.addTab("https://new.example/", "New")
history = @[Visit(url: "https://a.example/", title: "A", at: 9000, count: 1), Visit(url: "https://z.example/", title: "Z", at: 9000, count: 1)]
doAssert addFrom(file)
doAssert m.spaces.len == 3 and m.spaces[0].name == "Other" and m.spaces[2].name == "Travel"
doAssert m.row(m.find(mine)).url == "https://new.example/"
var seen: HashSet[int]
for s in m.spaces:
  for r in s.pinned & s.today: doAssert not seen.containsOrIncl(r.id), "a number twice"
for x in m.easels: doAssert not seen.containsOrIncl(x.id)
doAssert m.notes.len == 1 and m.notes[0].text == "Dates, coffee"
# (what was seen in its spaces is of those, under their new numbers, and what was here stays as it was)
doAssert history.len == 3 and history[0].url == "https://a.example/" and history[0].count == 1
doAssert history[2].count == 3 and history[2].space == m.spaces[1].id
let icon = m.spaces[2].icon
doAssert isPhoto(icon) and readFile(photoDir() / icon[PhotoMark.len .. ^1]) == "a photo", icon
doAssert readFile(home / "easels" / $m.easels[0].id & ".json") == "{\"of\":1}"

# ---- what is no backup ----
writeFile(home / "no.zip", "words")
doAssert look0(home / "no.zip").why.len > 0 and not replaceWith(home / "no.zip")
doAssert m.spaces.len == 3
removeDir(home)
echo "a backup taken, brought back and added: ok"
