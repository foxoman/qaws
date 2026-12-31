## What is read from outside -- files of other browsers, feeds, backups, a space sent by somebody, another device's tabs,
## the answers of search engines -- with bytes changed, cut and doubled: none may end the program, or take long over it.
##
##   nim r -d:release tests/fuzz_texts.nim [SEED [ROUNDS]]
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, monotimes, os, random, strutils, times, tables]
import ../src/qaws/[model, omni, answers, passfile, moves, devices, versions, names, state]

let seed = if paramCount() > 0: parseInt(paramStr(1)) else: 1
let rounds = if paramCount() > 1: parseInt(paramStr(2)) else: 4000
var r = initRand(seed)

const
  Bits = ["\"", "\\", "{", "}", "[", "]", ",", ":", "<", ">", "</", "/>", "&", "&#", "&#x", "&#99999999;", "%", "%s", "\0", "\xFF", "\xC3", "\xE2\x82", "\n", "\r", "\t", " ",
          "-", "-1", "0", "99999999999999999999", "1e999", "null", "true", "http://", "https://", "javascript:", "//", "@", "?", "#", "=", ";", "<![CDATA[", "]]>", "<item>", "<a href=\"",
          "\"id\":", "\"depth\":999", "\"folder\":true", "\xD9\x82", "\xF0\x9F\x94\xA5", "\\u0000", "\\ud800", "\\ud83d\\ude00", "'", "(", ")", "^", "*", "+", "/"]
  Feed = """<?xml version="1.0"?><rss><channel><title>N</title><item><title>One &amp; two</title><link>https://n.test/1</link><guid>1</guid><pubDate>Mon, 07 Dec 2026 10:00:00 GMT</pubDate></item><item><title><![CDATA[Three <b>]]></title><link>https://n.test/2</link></item></channel></rss>"""
  Atom = """<feed xmlns="http://www.w3.org/2005/Atom"><entry><title type="html">A &lt;i&gt;</title><link rel="alternate" href="https://a.test/1"/><id>x</id><updated>2026-12-01T00:00:00Z</updated></entry></feed>"""
  Forge = """[{"number":3,"title":"One","html_url":"https://github.com/a/b/pull/3","state":"open","draft":true,"merged_at":null},{"iid":9,"title":"L","web_url":"https://gitlab.com/a/b/-/issues/9","state":"opened"}]"""
  Csv = "name,url,username,password,note\r\ngithub.com,https://github.com/login,foxoman,\"a,b\"\"c\",\r\nexample.com,http://example.com:8080/,,only-a-word,\"two\nlines\"\r\n"
  Marks = """<!DOCTYPE NETSCAPE-Bookmark-file-1><DL><p><DT><H3 ADD_DATE="1">Bar</H3><DL><p><DT><A HREF="https://a.test/" ICON="data:x">A &quot;b&quot;</A></DL><p><DT><A HREF="https://b.test/">B</A></DL>"""
  Page = """<html><head><link rel="alternate" type="application/rss+xml" href="/feed.xml" title="F"></head><body></body></html>"""
  Newer = """{"version":"9.9.9","notes":{"en":"x","ar":"y"},"files":[{"abi":"arm64-v8a","url":"https://github.com/foxoman/qaws/releases/download/v9/qaws.apk","sha256":"aa","size":5}]}"""
  Space = """{"qaws-space":1,"name":"B","icon":"briefcase","hue":20,"pinned":[{"url":"https://ok.test","depth":4},{"folder":true,"name":"D","feed":"https://n.test/rss","glyph":"x"}],"today":[{"url":"https://t.test"}],"favorites":[{"url":"https://f.test"}],"styles":[{"site":"a.test","css":"x","hidden":["a"],"hue":5}],"routes":["a.test"],"more":[1,2]}"""
  Dev = """{"v":1,"id":"a","name":"Phone","at":1798700000,"tabs":[{"t":"A","u":"https://a.test/","s":"Home","at":5,"f":0.5}]}"""
  Hints = """["ni",["nim","nimble","nim lang"],[],{"google:suggesttype":["QUERY"]}]"""
  Rates = """{"date":"2026-12-31","usd":{"omr":0.385,"eur":0.9}}"""
  Lines = ["100 usd", "5 km in miles", "72 f", "12*(7+3)/2", "2^3^2", "((((1))))", "sin 5", ":fire", "!yt cats", "yt cats", "https://a.b/c?d=e", "a b c", "192.168.1.1:80/x", "[::1]:8080", "user@host.com",
           "3 cups in ml", "15% of 80", "1/0", "\xD9\xA1\xD9\xA2\xD9\xA3 + \xD9\xA4", "about:config", "localhost:3000", "e.g.", "...", "-", "10 am dubai"]

proc mutated(s: string): string =
  result = s
  for i in 0 .. r.rand(5):
    let at = if result.len > 0: r.rand(result.len) else: 0
    case r.rand(7)
    of 0: result.insert(Bits[r.rand(Bits.high)], at)
    of 1:
      if result.len > 0: result.delete(min(at, result.high) .. min(result.high, at + r.rand(12)))
    of 2: result.setLen(at)
    of 3:
      if result.len > 0: result[min(at, result.high)] = char(r.rand(255))
    of 4: result.insert(result[at ..< min(result.len, at + r.rand(80))], at)
    of 5: result.insert(Bits[r.rand(Bits.high)].repeat(r.rand(1 .. 3000)), at)
    of 6: result.insert(Bits[r.rand(Bits.high)] & Bits[r.rand(Bits.high)] & Bits[r.rand(Bits.high)], at)
    else: result = result & result[0 ..< at]

var m = start()
let sp = m.newSpace("Work", "briefcase", 20)
for i in 0 .. 5: discard m.addTab("https://t" & $i & ".test/", "T", space = i mod 2)
m.spaces[sp].pinned = @[Row(id: m.newId, folder: true, name: "Docs", open: true), Row(id: m.newId, title: "One", url: "https://one.test/", home: "https://one.test/", depth: 1)]
let whole = m.toText
let past = "1798700000\t2\thttps://desk.test/7\tSeven\t1\n1798600000\t1\thttps://any.test/\tAny\t2\n"

var worst = initTable[string, int]()
var last = ""
template tried(name, seedText: string; body: untyped) =
  block:
    let text {.inject.} = mutated(seedText)
    last = name & ": " & text
    let t0 = getMonoTime()
    try: body
    except CatchableError: discard          # (said, and the caller goes on)
    except Defect as e:
      writeFile(getTempDir() / "fuzz-fell.txt", text)
      quit name & " fell (" & e.msg & "), see " & getTempDir() / "fuzz-fell.txt" & "\n" & e.getStackTrace
    let ms = int((getMonoTime() - t0).inMilliseconds)
    if ms > worst.getOrDefault(name):
      worst[name] = ms
      if ms > 400:
        writeFile(getTempDir() / "fuzz-slow.txt", text)
        quit name & " took " & $ms & " ms over " & $text.len & " bytes, see " & getTempDir() / "fuzz-slow.txt"

for i in 1 .. rounds:
  tried("feedOf", Feed): discard feedOf(text)
  tried("feedOf", Atom): discard feedOf(text)
  tried("feedIn", Page): discard feedIn(text, "https://a.test/")
  tried("forgeOf", Forge): discard forgeOf(text)
  tried("loginsOf", Csv): discard loginsOf(text)
  tried("linksOf", Marks): discard linksOf(text)
  tried("spaceOf", Space):
    let f = spaceOf(text)
    if f.ok:
      var n = start()
      discard n.putIn(f, true)
      discard fromText(n.toText)
  tried("deviceOf", Dev): discard deviceOf(text)
  tried("readNewer", Newer): discard readNewer(text, "arm64-v8a", "https://github.com/foxoman/qaws")
  tried("hintsOf", Hints): discard hintsOf(text)
  tried("ratesOf", Rates): discard ratesOf(text)
  tried("historyOf", past): discard historyOf(text, text)
  tried("picksOf", """{"ni":{"https://nim-lang.org/":3}}"""): discard picksOf(text)
  tried("hostsOf", "||ads.test^\n0.0.0.0 x.test\n! c\n"): discard hostsOf(text)
  tried("scriptOf", """{"name":"a","word":"b","js":"c","source":"d"}"""): discard scriptOf(text)
  tried("fromText", whole):
    var n: Model
    if modelOf(text, n):
      # (and what is taken for good can be used: every tab gone to, moved, closed, kept)
      for s in 0 .. n.spaces.high: n.at = s; discard n.cur.active
      var ids: seq[int]
      for s in n.spaces:
        for x in s.pinned & s.today: ids.add x.id
      for id in ids:
        discard n.find(id)
        discard n.splitOf(id)
      discard fromText(n.toText)
  let line = Lines[r.rand(Lines.high)]
  tried("bar", line):
    discard calc(text); discard converted(text); discard moneyIn(text); discard looksLikeUrl(text); discard toUrl(text)
    discard go(text, 0); discard hostOf(text); discard shown(text); discard bareUrl(text); discard emojiFor(text); discard searched(text)
    discard secretish(text); discard siteFor(text, [], []); discard bang(text, [], []); discard sought(text); discard fits(text, "nim lang")
    discard telling(text); discard forgeAt(text); discard countIn(text); discard latinDigits(text); discard cut(text, 20); discard text[ends(text, 20) .. ^1]
    discard dateIn(text, 2026, 1, 1); discard timeIn(text)
var said = ""
for k, v in worst: said.add " " & k & " " & $v
echo "texts: ok, ", rounds, " rounds from seed ", seed, "; the longest, in ms:", said
