## How long the parts take that run between two frames, with a full history: five thousand pages, a thousand
## tabs put away, a hundred notes.  nim r -d:release -d:useMalloc tests/speed.nim
import std/[times, monotimes, random, strutils]
import ../src/qaws/[omni, model]

template took(what: string; times: int; body: untyped) =
  let t0 = getMonoTime()
  for i in 1 .. times: body
  echo alignLeft(what, 40), align(formatFloat(float((getMonoTime() - t0).inNanoseconds) / 1e6 / float(times), ffDecimal, 3), 8), " ms"

var r = initRand(5)
const W = ["sohar", "hotel", "rates", "january", "booking", "oman", "news", "nim", "manual", "github", "issues", "arabic", "font", "reader",
  "weather", "muscat", "flight", "review", "python", "video"]
proc words(n: int): string =
  for i in 1 .. n: result.add (if i > 1: " " else: "") & W[r.rand(W.high)]

var h: seq[Visit]
for i in 0 ..< 5000:
  h.visit("https://www." & W[r.rand(W.high)] & $r.rand(300) & ".com/" & words(3).replace(' ', '/') & "?id=" & $i, words(6).capitalizeAscii, 1_700_000_000 + i * 999)
for q in ["s", "sohar ho", "zzz"]:
  var n = 0
  took("the history, '" & q & "' typed", 50):
    n = 0
    let s = sought(q)
    for v in h:
      if (s.marks and not v.marks) == 0 and max(fits(s, v.title), fitsUrl(s, v.url)) > 0: inc n
  doAssert (n > 0) == (q != "zzz")
var t = ""
took("the history written whole", 20): t = historyText(h)
took("... one page of it", 2000):
  t.setLen(0)
  h[0].line(t)
t = historyText(h)
took("the history read", 20): (let x = historyOf(t); doAssert x == h)
var m = Model(nextId: 1)
m.spaces.add Space(id: m.newId, name: "Home")
for i in 0 ..< 60: m.spaces[0].today.add Row(id: m.newId, url: h[i].url, title: h[i].title)
for i in 0 ..< 1000: m.archive.add Archived(row: Row(id: m.newId, url: h[i].url, title: h[i].title), space: 1, at: i)
for i in 0 ..< 100: m.notes.add Note(id: m.newId, title: words(4), text: words(300), html: words(400))
took("tabs and notes written, " & $(m.toText.len div 1024) & " KB", 20): t = m.toText
took("... read", 20): (let x = fromText(t); doAssert x.notes.len == 100)
