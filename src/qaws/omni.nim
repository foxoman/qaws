## What is typed in the command bar: an address or a search, the search engines, how well each thing
## the browser knows answers it, and what the person took for it before.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, uri, tables, json, math, algorithm]

type
  Engine* = object
    name*, key*: string      ## `key` and a space first: this engine, this once
    url*, hints*: string     ## "%s" where the words go; `hints`: its suggestions (OpenSearch's JSON)
  FoundKind* = enum
    fkGo, fkSearch, fkTab, fkFav, fkPinned, fkHistory, fkHint, fkAction, fkSpace, fkArchive, fkCalc, fkNote, fkSetting,
    fkSite,                   ## a site to be searched: `detail` is its line
    fkEmoji, fkFar             ## an emoji; a tab open on another device
    fkCopied                  ## the link on the clipboard: `detail` is it, where it could be read without asking
  Found* = object
    kind*: FoundKind
    title*, detail*, icon*: string
    id*: int                 ## a tab's, an action's, a space's
    score*: float
  Visit* = object
    url*, title*: string
    at*: int64
    count*: int
    space*: int                     ## the space it was opened in (0: not known, from before 1.8)
    marks*: uint64                  ## (the letters in both: most pages are passed over by a look at this)

const Engines* = [
  Engine(name: "Google", key: "g", url: "https://www.google.com/search?q=%s",
         hints: "https://suggestqueries.google.com/complete/search?client=firefox&q=%s"),
  Engine(name: "DuckDuckGo", key: "d", url: "https://duckduckgo.com/?q=%s", hints: "https://duckduckgo.com/ac/?type=list&q=%s"),
  Engine(name: "Bing", key: "b", url: "https://www.bing.com/search?q=%s", hints: "https://www.bing.com/osjson.aspx?query=%s"),
  Engine(name: "Brave", key: "br", url: "https://search.brave.com/search?q=%s", hints: "https://search.brave.com/api/suggest?q=%s"),
  Engine(name: "Startpage", key: "s", url: "https://www.startpage.com/sp/search?query=%s", hints: ""),
  Engine(name: "Ecosia", key: "e", url: "https://www.ecosia.org/search?q=%s", hints: "https://ac.ecosia.org/autocomplete?type=list&q=%s"),
  Engine(name: "Wikipedia", key: "w", url: "https://en.wikipedia.org/w/index.php?search=%s",
         hints: "https://en.wikipedia.org/w/api.php?action=opensearch&search=%s"),
  Engine(name: "YouTube", key: "y", url: "https://www.youtube.com/results?search_query=%s",
         hints: "https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&q=%s"),
  Engine(name: "GitHub", key: "gh", url: "https://github.com/search?q=%s", hints: ""),
  Engine(name: "Maps", key: "m", url: "https://www.google.com/maps/search/%s", hints: "")]

func ends*(s: string; n: int): int =
  ## Where the last `n` bytes of `s` begin, or a little later: never in the middle of a letter.
  result = max(0, s.len - n)
  while result < s.len and ord(s[result]) in 0x80 .. 0xBF: inc result

func cut*(s: string; n: int): string =
  ## `s`, or as many of its first `n` bytes as are whole letters.
  if s.len <= n: return s
  var i = n
  while i > 0 and ord(s[i]) in 0x80 .. 0xBF: dec i
  s[0 ..< i]

func digitsAt*(s: string; at, n: int; default: int): int =
  ## The number that stands in `n` digits at `at` in `s`; `default` when they are not there.
  if at < 0 or at + n > s.len: return default
  for i in at ..< at + n:
    if s[i] notin {'0'..'9'}: return default
    result = result * 10 + ord(s[i]) - ord('0')

func dateIn*(s: string; y, m, d: int): tuple[y, m, d: int] =
  ## The day a page writes as 2026-12-25 or 2026-12 (what stands after it is let be); `y`, `m`, `d` where it is none.
  result = (digitsAt(s, 0, 4, 0), digitsAt(s, 5, 2, 0), digitsAt(s, 8, 2, 1))
  if result.y < 1 or result.m notin 1 .. 12 or result.d < 1: return (y, m, d)
  const Days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
  let leap = result.m == 2 and result.y mod 4 == 0 and (result.y mod 100 != 0 or result.y mod 400 == 0)
  result.d = min(result.d, Days[result.m - 1] + ord(leap))

func timeIn*(s: string): tuple[h, m: int] =
  ## The time a page writes as 14:30; noon where it is none.
  result = (digitsAt(s, 0, 2, 99), digitsAt(s, 3, 2, 99))
  if result.h > 23 or result.m > 59: result = (12, 0)

proc hostOf*(url: string): string =
  ## A page's site, "www." left out ("" for what has none).
  let a = url.find("://")
  if a < 0: return ""
  var e = a + 3
  while e < url.len and url[e] notin {'/', '?', '#'}: inc e
  result = url[a + 3 ..< e]
  let u = result.rfind('@')
  if u >= 0: result = result[u + 1 .. ^1]
  let p = result.rfind(':')
  if p >= 0 and p > result.rfind(']') : result = result[0 ..< p]
  result = result.toLowerAscii
  if result.startsWith("www.") and result.count('.') > 1: result = result[4 .. ^1]

const TwoPart = ["co.uk", "org.uk", "gov.uk", "ac.uk", "com.au", "net.au", "org.au", "co.nz", "co.jp", "or.jp", "ne.jp", "com.br",
                 "co.in", "co.kr", "com.cn", "com.tr", "com.sa", "gov.sa", "edu.sa", "com.om", "gov.om", "edu.om", "net.om", "org.om",
                 "co.om", "com.qa", "com.kw", "com.bh", "com.eg", "co.za", "com.mx", "com.sg", "com.my", "com.pk", "github.io", "co.il"]

proc siteOf*(host: string): string =
  ## The site a host is one of: "mail.example.com" is "example.com"'s, "a.b.co.uk" "b.co.uk"'s.
  let p = host.split('.')
  if p.len <= 2 or host.allCharsInSet({'0'..'9', '.'}) or ':' in host: return host
  let last = p[^2] & "." & p[^1]
  if last in TwoPart: p[^3] & "." & last else: last

proc looksLikeUrl*(s: string): bool =
  ## What is typed is an address, not words to search for.
  let t = s.strip
  if t.len == 0 or ' ' in t or '\n' in t: return false
  let low = t.toLowerAscii
  for p in ["http://", "https://", "about:", "view-source:", "file://", "moz-extension://", "data:", "blob:", "ftp://"]:
    if low.startsWith(p): return low.len > p.len
  var host = low
  for i in 0 ..< low.len:
    if low[i] in {'/', '?', '#'}:
      host = low[0 ..< i]
      break
  if host.startsWith("["): return ']' in host
  let c = host.rfind(':')
  if c > 0:
    if not (c + 1 < host.len and host[c + 1 .. ^1].allCharsInSet({'0'..'9'})): return false
    host = host[0 ..< c]
    if host == "localhost" or '.' notin host: return host.allCharsInSet({'a'..'z', '0'..'9', '-'})
  if host == "localhost": return true
  let p = host.split('.')
  if p.len < 2: return false
  for x in p:
    if x.len == 0 or x.startsWith("-"): return false
    for ch in x:
      if ch.ord < 128 and ch notin {'a'..'z', '0'..'9', '-', '_'}: return false
  if host.allCharsInSet({'0'..'9', '.'}): return p.len == 4     # (3.14 is a number, 192.168.1.1 an address)
  p[^1].len >= 2 and not p[^1].allCharsInSet({'0'..'9'})

proc toUrl*(s: string): string =
  ## An address typed, whole: https unless it says otherwise, http for this network's own.
  let t = s.strip
  let low = t.toLowerAscii
  if "://" in low or low.startsWith("about:") or low.startsWith("view-source:") or low.startsWith("data:") or
     low.startsWith("blob:"): return t
  var host = low.split({'/', '?', '#'}, 1)[0]
  let c = host.rfind(':')
  if c > 0: host = host[0 ..< c]
  let near = host == "localhost" or host.startsWith("192.168.") or host.startsWith("10.") or host.startsWith("127.") or
             host.endsWith(".local") or '.' notin host
  (if near: "http://" else: "https://") & t

proc searchUrl*(e: Engine; words: string): string = e.url.replace("%s", encodeUrl(words.strip, usePlus = false))

proc engineOf*(s: string; default: int): (int, string) =
  ## The engine for what is typed and the words for it: "w nim" is Wikipedia's "nim".
  let sp = s.find(' ')
  if sp > 0 and sp + 1 < s.len:
    let k = s[0 ..< sp].toLowerAscii
    for i, e in Engines:
      if e.key == k: return (i, s[sp + 1 .. ^1])
  (clamp(default, 0, Engines.high), s)

proc go*(s: string; engine: int; custom = ""): string =
  ## Where Enter goes for what is typed ("" for nothing typed).
  let t = s.strip
  if t.len == 0: return ""
  if looksLikeUrl(t): return toUrl(t)
  let (e, w) = engineOf(t, engine)
  if custom.len > 0 and "%s" in custom and w == t: return custom.replace("%s", encodeUrl(t, usePlus = false))
  searchUrl(Engines[e], w)

# ---- how well a thing answers ---------------------------------------------------------------------

type Sought* = object
  ## What is typed, made ready once to be looked for in thousands of texts.
  words: seq[string]                ## (in small letters)
  marks*: uint64                    ## (which letters there are in it at all)

func lower(c: char): char {.inline.} = (if c in 'A'..'Z': char(ord(c) + 32) else: c)

func mark(c: char): uint64 {.inline.} =
  ## Letters and digits have a bit each, the rest of the bytes share what is left.
  let c = lower(c)
  1'u64 shl (if c in 'a'..'z': ord(c) - ord('a') elif c in '0'..'9': 26 + ord(c) - ord('0') else: 36 + ord(c) mod 28)

func marksOf*(s: openArray[char]): uint64 =
  for c in s: result = result or mark(c)

func sought*(q: string): Sought =
  for w in q.toLowerAscii.splitWhitespace:
    result.marks = result.marks or marksOf(w)
    result.words.add w

func any*(q: Sought): bool = q.words.len > 0

func fits*(q: Sought; s: openArray[char]): float =
  ## How well `q` is found in `s` (0: not): a word's start before its middle, all its words before
  ## some, a short text before a long one. Letters are compared without their case, and nothing is
  ## made on the way: thousands of these are asked for at each letter typed.
  if q.words.len == 0: return 0.01
  if s.len == 0: return 0
  var sum = 0.0
  for w in q.words:
    var best = 0.0
    let first = w[0]
    let last = s.len - w.len
    for at in 0 .. last:
      if lower(s[at]) != first: continue
      var k = 1
      while k < w.len and lower(s[at + k]) == w[k]: inc k
      if k < w.len: continue
      if at == 0: best = 4.0
      elif s[at - 1] in {' ', '.', '/', '-', '_', ':', '(', '@'}: best = 3.0
      else: best = max(best, 1.0)
      if best > 1: break                # (nothing further on is better)
    if best == 0: return 0
    sum += best + float(w.len) / float(s.len + 4) * 2
  sum / float(q.words.len)

func fits*(q, s: string): float = (if q.len == 0: 0.01 else: fits(sought(q), s))

func bare*(url: string): Slice[int] =
  ## Which part of an address `shown` shows.
  var (a, b) = (0, url.len - 1)
  if url.startsWith("https://"): a = 8
  elif url.startsWith("http://"): a = 7
  if url.continuesWith("www.", a): a += 4
  if b >= a and url[b] == '/':
    var n = 0
    for i in a .. b:
      if url[i] == '/': inc n
    if n == 1: dec b
  a .. b

func shown*(url: string): string = url[bare(url)]
  ## An address as the bar shows it: no "https://", no "www.", no "/" alone at its end.

func fitsUrl*(q: Sought; url: string): float =
  ## `fits` for an address as it is shown.
  let p = bare(url)
  fits(q, url.toOpenArray(p.a, p.b))

proc recent*(at, now: int64; count: int): float =
  ## How likely a page is wanted again: seen often, seen lately.
  let days = max(0.0, float(now - at) / 86400)
  (1 + ln(float(max(1, count)))) * pow(0.5, days / 14)

type Picks* = object
  ## What was taken for what was typed: the same letters offer it first the next time.
  t*: Table[string, seq[(string, int)]]

proc learn*(p: var Picks; typed, took: string) =
  let k = typed.strip.toLowerAscii
  if k.len == 0 or k.len > 24 or took.len == 0: return
  if p.t.len > 400: p.t.clear()
  var l = p.t.getOrDefault(k)
  for x in l.mitems: x[1] = x[1] * 9 div 10
  for x in l.mitems:
    if x[0] == took:
      x[1] += 10
      p.t[k] = l
      return
  l.add (took, 10)
  if l.len > 6: l.delete(0)
  p.t[k] = l

proc known*(p: Picks; typed, took: string): float =
  for (u, n) in p.t.getOrDefault(typed.strip.toLowerAscii):
    if u == took: return float(n) / 5
  0

proc toText*(p: Picks): string =
  var j = newJObject()
  for k, l in p.t:
    var a = newJArray()
    for (u, n) in l: a.add %*[u, n]
    j[k] = a
  $j

proc picksOf*(text: string): Picks =
  try:
    for k, a in parseJson(text).getFields:
      var l: seq[(string, int)]
      for x in a.getElems: l.add (x{0}.getStr, clamp(x{1}.getInt, 0, 1_000_000))
      result.t[k] = l
  except CatchableError: discard

proc hintsOf*(text: string; most = 6): seq[string] =
  ## A search engine's suggestions: ["words", ["one", "two"]].
  try:
    let j = parseJson(text)
    if j.kind == JArray and j.len > 1 and j[1].kind == JArray:
      for x in j[1]:
        if x.kind == JString and x.getStr.len > 0: result.add x.getStr
        if result.len >= most: break
  except CatchableError: discard

# ---- a sum typed ----------------------------------------------------------------------------------

proc calc*(s: string): string =
  ## A sum's answer ("" when it is not one): + - * / ^ % and brackets.
  var t = s.strip
  if t.endsWith("="): t.setLen(t.len - 1)
  var ops = 0
  for c in t:
    if c notin {'0'..'9', '.', ',', ' ', '+', '-', '*', '/', '^', '(', ')', '%', 'x'}: return ""
    if c in {'+', '-', '*', '/', '^', '%', 'x'}: inc ops
  if ops == 0 or t.len > 80: return ""
  var i = 0
  var bad = false
  proc skip() =
    while i < t.len and t[i] in {' ', ','}: inc i
  proc sum(): float
  proc atom(): float =
    skip()
    if i >= t.len: bad = true; return 0
    if t[i] == '(':
      inc i
      result = sum()
      skip()
      if i < t.len and t[i] == ')': inc i else: bad = true
    elif t[i] == '-': inc i; return -atom()
    else:
      var n = ""
      while i < t.len and t[i] in {'0'..'9', '.', ','}:
        if t[i] != ',': n.add t[i]
        inc i
      try: result = parseFloat(n)
      except ValueError: bad = true
    skip()
    if i < t.len and t[i] == '%' and (i + 1 >= t.len or t[i + 1] in {' ', ')', '+', '-', '*', '/', 'x'}):
      inc i
      result = result / 100
  proc power(): float =
    result = atom()
    skip()
    if i < t.len and t[i] == '^': inc i; result = pow(result, power())
  proc product(): float =
    result = power()
    while true:
      skip()
      if i < t.len and t[i] in {'*', 'x'}: inc i; result *= power()
      elif i < t.len and t[i] == '/':
        inc i
        let d = power()
        if d == 0: bad = true; return 0
        result = result / d
      else: break
  proc sum(): float =
    result = product()
    while true:
      skip()
      if i < t.len and t[i] == '+': inc i; result += product()
      elif i < t.len and t[i] == '-': inc i; result -= product()
      else: break
  let v = sum()
  skip()
  if bad or i < t.len or v != v or abs(v) > 1e15: return ""
  result = formatFloat(v, ffDecimal, 8)
  if '.' in result:
    result = result.strip(leading = false, chars = {'0'})
    if result.endsWith("."): result.setLen(result.len - 1)

proc quickTo*(q: string; words: openArray[string]): (string, string) =
  ## `q` begun with one of the person's own words ("yt cats"; each "word\taddress", %s where the rest
  ## goes): the address, and what is looked for. Empty when it is none.
  let i = q.find(' ')
  let first = (if i < 0: q else: q[0 ..< i]).toLowerAscii
  let rest = if i < 0: "" else: q[i + 1 .. ^1].strip
  for x in words:
    let p = x.split('\t')
    if p.len notin 2 .. 3 or p[0].toLowerAscii != first: continue
    if "%s" in p[^1]:
      if rest.len > 0: return (p[^1].replace("%s", encodeUrl(rest, usePlus = false)), rest)
    elif rest.len == 0: return (p[^1], p[0])

proc rank*(l: var seq[Found]; most: int) =
  l.sort(proc (a, b: Found): int = cmp(b.score, a.score))
  if l.len > most: l.setLen(most)

# ---- the history ----------------------------------------------------------------------------------

proc fairly*[T](l: var seq[T]; most: int; whose: proc (x: T): int {.nimcall.}) =
  ## The list cut to `most`: the oldest one of the space with the most goes, so a busy one does not push out
  ## a quiet one's.
  while l.len > most:
    var n: Table[int, int]
    var top = (0, 0)
    for x in l:
      let s = whose(x)
      let c = n.getOrDefault(s) + 1
      n[s] = c
      if c > top[0]: top = (c, s)
    for i in countdown(l.high, 0):
      if whose(l[i]) == top[1]:
        l.delete(i)
        break

proc visit*(h: var seq[Visit]; url, title: string; at: int64; most = 8000; space = 0) =
  ## A page seen: first in the history, its count one more. Each space has its own line of a page.
  if not (url.startsWith("http://") or url.startsWith("https://")): return
  for i in 0 ..< min(h.len, 4000):
    if h[i].space == space and h[i].url == url:
      var v = h[i]
      if at - v.at > 20: inc v.count
      v.at = at
      if title.len > 0:
        v.title = title
        v.marks = marksOf(v.url) or marksOf(title)
      if i > 0:
        h.delete(i)
        h.insert(v, 0)
      else: h[0] = v
      return
  h.insert(Visit(url: url, title: title, at: at, count: 1, space: space, marks: marksOf(url) or marksOf(title)), 0)
  if h.len > most: h.fairly(most, proc (v: Visit): int {.nimcall.} = v.space)

func put(o: var string; s: string) =
  ## (a line's field: what ends one is a space in it)
  for c in s: o.add (if c in {'\t', '\n', '\r'}: ' ' else: c)

func line*(v: Visit; o: var string) =
  o.addInt v.at
  o.add '\t'
  o.addInt v.count
  o.add '\t'
  o.put v.url
  o.add '\t'
  o.put v.title
  if v.space > 0:
    o.add '\t'
    o.addInt v.space
  o.add '\n'

func historyText*(h: openArray[Visit]): string =
  var n = 0
  for v in h: n += v.url.len + v.title.len + 20
  result = newStringOfCap(n)
  for v in h: v.line(result)

func visitOf(l: openArray[char]; v: var Visit): bool =
  ## One line of the kept history.
  var ends: array[4, int]
  var n = 0
  for i, c in l:
    if c == '\t':
      ends[n] = i
      inc n
      if n == 4: break
  if n < 3: return false
  func number(s: openArray[char]): int64 =
    for c in s:
      if c notin '0'..'9': return -1
      if result > 1_000_000_000_000'i64: return -1
      result = result * 10 + ord(c) - ord('0')
  template part(a, b: int): untyped = l.toOpenArray(a, b - 1)
  v.at = number(part(0, ends[0]))
  v.count = int(number(part(ends[0] + 1, ends[1])))
  if v.at < 0 or v.count < 0 or ends[1] + 1 >= ends[2]: return false
  v.url = substr(part(ends[1] + 1, ends[2]))
  var e = l.len - (if l.len > 0 and l[^1] == '\r': 1 else: 0)
  v.space = 0
  if n == 4:
    # (a title has no tab in it: what follows one is the space)
    v.space = int(max(0, number(part(ends[3] + 1, max(ends[3] + 1, e)))))
    e = ends[3]
  v.title = if ends[2] + 1 < e: substr(part(ends[2] + 1, e)) else: ""
  v.marks = marksOf(v.url) or marksOf(v.title)
  true

func historyOf*(text: string; more = ""; most = 8000): seq[Visit] =
  ## The history kept: `text` newest first; `more`, visits written after it, one a line as they were made --
  ## the oldest first, a page's last line the true one.
  result = newSeqOfCap[Visit](min(most, text.len div 80 + 16))
  var had: Table[(string, int), int]        # (a page of each space)
  template each(text: string; body: untyped) =
    var a = 0
    while a < text.len:
      var b = text.find('\n', a)
      if b < 0: b = text.len
      if b > a:
        template it: untyped = text.toOpenArray(a, b - 1)
        body
      a = b + 1
  if more.len > 0:
    var late: seq[Visit]
    each more:
      var v: Visit
      if visitOf(it, v): late.add v
    for i in countdown(late.high, 0):
      if result.len < most and not had.hasKeyOrPut((late[i].url, late[i].space), 1): result.add late[i]
  each text:
    if result.len >= most: break
    var v: Visit
    if visitOf(it, v) and (had.len == 0 or (v.url, v.space) notin had): result.add v

type Clue* = tuple[url: string; space: int; at: int64]
  ## A tab of a space: its page, and when it was looked at last.

proc homeOf*(clues: openArray[Clue]; first: int): proc (url: string; at: int64): int =
  ## Whose a page most likely is that was kept before each space had its own past: the space where that page is open
  ## or was closed; where all the tabs of its site are; whose tab one had gone to just before; else `first`.
  var pages, sites: Table[string, int]
  var times: seq[(int64, int)]
  for t in clues:
    if t.space <= 0 or not t.url.startsWith("http"): continue
    discard pages.hasKeyOrPut(t.url, t.space)
    let s = hostOf(t.url)
    sites[s] = if sites.getOrDefault(s, t.space) == t.space: t.space else: 0       # (0: in more than one)
    if t.at > 0: times.add (t.at, t.space)
  times.sort()
  result = proc (url: string; at: int64): int =
    result = pages.getOrDefault(url)
    if result == 0: result = sites.getOrDefault(hostOf(url))
    if result == 0 and times.len > 0:
      let i = times.lowerBound((at + 1, 0)) - 1
      if i >= 0 and at - times[i][0] < 600: result = times[i][1]
    if result == 0: result = first

proc hostsOf*(text: string): seq[string] =
  ## The sites of a block list: a hosts file's ("0.0.0.0 ads.test"), an ad blocker's ("||ads.test^"),
  ## or one a line. A line with a path, an exception or a rule for one page is not a site's.
  for raw in text.splitLines:
    var l = raw.strip
    if l.len == 0 or l[0] in {'#', '!', '['} or l.startsWith("@@"): continue
    if l.startsWith("||"):
      let e = l.find('^')
      if e < 0 or (e + 1 < l.len and l[e + 1] != '$') : continue
      if e + 1 < l.len and "third-party" notin l: continue
      l = l[2 ..< e]
    else:
      let c = l.find('#')
      if c > 0: l = l[0 ..< c].strip
      let p = l.splitWhitespace
      if p.len == 2 and p[0] in ["0.0.0.0", "127.0.0.1", "::", "::1"]: l = p[1]
      elif p.len != 1: continue
    l = l.toLowerAscii
    if '.' in l and l.allCharsInSet({'a'..'z', '0'..'9', '-', '.', '_'}) and l != "0.0.0.0" and not l.startsWith("."):
      result.add l
