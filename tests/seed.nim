## A person's Qaws, made up: for the desktop stand-in's pictures (QAWS_DATA=DIR; nim r tests/seed DIR).
import std/[os, json]
import ../src/qaws/model
let dir = paramStr(1)
createDir(dir)
var m = start()
m.spaces[0].hue = 212
m.spaces[0].icon = "home"
template tab(sp: int; u, t: string; pin = false): int =
  let id = m.addTab(u, space = sp, front = false)
  withRow(m, id, r): (r.title = t; r.home = u)
  if pin: m.move(id, scPinned, sp, 999)
  id
let mail = tab(0, "https://mail.google.com/", "Inbox")
let cal = tab(0, "https://calendar.google.com/", "Calendar")
let wa = tab(0, "https://web.whatsapp.com/", "WhatsApp")
let yt = tab(0, "https://www.youtube.com/", "YouTube")
let gh = tab(0, "https://github.com/foxoman/retroui", "foxoman/retroui")
let ma = tab(0, "https://maps.google.com/", "Maps")
for x in [mail, cal, wa, yt, gh, ma]: m.move(x, scFavorites, 0, 999)
discard tab(0, "https://news.ycombinator.com/", "Hacker News", true)
let f = m.addFolder(0, "Reading", at = 1)
let r1 = tab(0, "https://nim-lang.org/docs/manual.html", "Nim Manual")
let r2 = tab(0, "https://arstechnica.com/", "Ars Technica")
m.move(r1, scPinned, 0, 2)
m.move(r2, scPinned, 0, 3)
withRow(m, r1, r): r.depth = 1
withRow(m, r2, r): r.depth = 1
withRow(m, f, r): r.open = true
discard tab(0, "https://www.timesofoman.com/", "Times of Oman", true)
let w = tab(0, "https://en.wikipedia.org/wiki/Sohar", "Sohar - Wikipedia")
discard tab(0, "https://www.booking.com/city/om/sohar.html", "The 10 best hotels in Sohar")
discard tab(0, "https://docs.python.org/3/", "Python 3 Documentation")
let s1 = tab(0, "https://weather.com/", "Weather today")
let s2 = tab(0, "https://www.bbc.com/arabic", "بي بي سي عربي - الأخبار")
discard s1
discard s2
m.newSpace("Work", "briefcase", 22)
discard tab(1, "https://all.accor.com/", "Accor", true)
discard tab(1, "https://docs.google.com/", "Staff Handbook")
m.newSpace("Travel", "plane", 150)
m.at = 0
m.spaces[0].active = w
m.notes.add Note(id: 9001, title: "Trip ideas", text: "Wadi Shab in the morning\nMusandam by boat", at: nowSec())
m.styles.add Style(site: "example.com", on: true, hue: -1, dark: true)
writeFile(dir / "qaws.json", m.toText)
writeFile(dir / "prefs.json", $(%*{"met": true, "hints": false}))
