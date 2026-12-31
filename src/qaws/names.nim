## User agents: Qaws itself, or another browser for sites that reject it. No UI, see tests/test_names.nim.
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
  ## A site and its user agent.
  site*: string
  who*: int

proc chromeNow*(now: int64): int =
  ## Current Chrome version by date: 153 was released on 8 September 2026, then a new one every two weeks. Old versions
  ## make sites ask for an update. One week is added for the rollout, and it stops after four years.
  const (first, since, day) = (153, 1_788_825_600'i64, 86_400'i64)
  first + int(clamp((now - since - 7 * day) div (14 * day), 0, 104))

proc seenText*(who: int; now: int64; engine, words: string; phone: bool): string =
  ## User agent string for `who` (empty = Qaws). `engine` = Firefox version.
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
  ## User agent for `host`: the best matching entry in the list, else the global one.
  result = all
  var most = 0
  for x in l:
    if x.site.len > most and (host == x.site or host.endsWith("." & x.site)):
      most = x.site.len
      result = x.who

proc setSeen*(l: var seq[SeenBy]; site: string; who, all: int) =
  ## Saves the choice. An entry equal to the global setting is not stored.
  for i in countdown(l.high, 0):
    if l[i].site == site: l.delete(i)
  if site.len > 0 and who != l.seenAs(site, all): l.add SeenBy(site: site, who: who)

proc computer*(who: int): bool = who in [SeenChrome, SeenEdge, SeenSafari, SeenFirefox]
  ## desktop browser

proc hints*(ua: string): JsonNode =
  ## Client hint headers for Chromium browsers, null for others.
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
