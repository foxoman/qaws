## What a site is told of the browser it is seen in: Qaws itself, or another one, for the sites that take no other.
## (No window here: `tests/test_names.nim`.)
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, json]

const
  SeenNames* = ["Qaws", "Chrome on Windows", "Chrome on Android", "Edge on Windows", "Safari on a Mac", "Safari on an iPhone",
                "Firefox on Windows", "Your Own Words"]
  SeenOwn* = 0
  SeenChrome* = 1
  SeenChromePhone* = 2
  SeenEdge* = 3
  SeenSafari* = 4
  SeenSafariPhone* = 5
  SeenFirefox* = 6
  SeenWords* = 7

type SeenBy* = object
  ## One site, and what it is told.
  site*: string
  who*: int

proc chromeNow*(now: int64): int =
  ## Chrome's version these days: 153 came on 8 September 2026, and there is a new one every two weeks since. (Told
  ## an old one, sites ask for an update; a week is left for it to reach people, and it stops after four years.)
  const (first, since, day) = (153, 1_788_825_600'i64, 86_400'i64)
  first + int(clamp((now - since - 7 * day) div (14 * day), 0, 104))

proc seenText*(who: int; now: int64; engine, words: string; phone: bool): string =
  ## The browser's line as `who` writes it; "" for Qaws's own. `engine`: Firefox's version in it.
  let c = $chromeNow(now) & ".0.0.0"
  let v = (if engine.len > 0: engine.split('.')[0] else: "162") & ".0"
  case who
  of SeenChrome: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/" & c & " Safari/537.36"
  of SeenChromePhone: "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/" & c & (if phone: " Mobile" else: "") & " Safari/537.36"
  of SeenEdge: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/" & c & " Safari/537.36 Edg/" & c
  of SeenSafari: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.3 Safari/605.1.15"
  of SeenSafariPhone: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.3 Mobile/15E148 Safari/604.1"
  of SeenFirefox: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:" & v & ") Gecko/20100101 Firefox/" & v
  of SeenWords: words.strip.multiReplace(("\n", " "), ("\r", " "), ("\t", " "))
  else: ""

proc seenAs*(l: openArray[SeenBy]; host: string; all: int): int =
  ## What `host` is told: its own line of the list, the closest one, else what every site is told.
  result = all
  var most = 0
  for x in l:
    if x.site.len > most and (host == x.site or host.endsWith("." & x.site)):
      most = x.site.len
      result = x.who

proc setSeen*(l: var seq[SeenBy]; site: string; who, all: int) =
  ## ... from now on. (What every site is told anyway is not written down for one.)
  for i in countdown(l.high, 0):
    if l[i].site == site: l.delete(i)
  if site.len > 0 and who != l.seenAs(site, all): l.add SeenBy(site: site, who: who)

proc computer*(who: int): bool = who in [SeenChrome, SeenEdge, SeenSafari, SeenFirefox]
  ## (a browser on a computer)

proc hints*(ua: string): JsonNode =
  ## What Chrome and its like say of themselves beside that line, in headers of their own; null for the others.
  let at = ua.find("Chrome/")
  if at < 0: return newJNull()
  var v = ""
  for c in ua[at + 7 .. ^1]:
    if c notin Digits: break
    v.add c
  if v.len == 0: return newJNull()
  let brand = if "Edg/" in ua or "EdgA/" in ua: "Microsoft Edge" elif "OPR/" in ua: "Opera" else: "Google Chrome"
  %*{"sec-ch-ua": "\"Chromium\";v=\"" & v & "\", \"" & brand & "\";v=\"" & v & "\", \"Not_A Brand\";v=\"24\"",
     "sec-ch-ua-mobile": (if "Mobile" in ua: "?1" else: "?0"),
     "sec-ch-ua-platform": (if "Windows" in ua: "\"Windows\"" elif "Android" in ua: "\"Android\"" elif "Mac OS X" in ua: "\"macOS\"" elif "CrOS" in ua: "\"Chrome OS\"" else: "\"Linux\"")}
