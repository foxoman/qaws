## Event fuzzer: sends every engine event with missing, wrong, huge, negative or empty fields while the UI is drawn and
## clicked. The app must not crash and must not save data that it cannot load again. Included in qaws.nim with
## `-d:qawsFuzz`:
##
##   nim c -d:release -d:useMalloc -d:qawsFuzz -d:retroCheck -o:build/fuzz src/qaws.nim
##   QAWS_FUZZ=1 QAWS_DATA=/tmp/fuzz RETRO_SNAPSHOT=/tmp/fuzz.png RETRO_SCRIPT="wait:20" build/fuzz
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[random, sequtils]

const
  Events = {
    "addon": "code did id name", "addonicon": "id path", "addons": "list", "addontab": "front key", "allowinstall": "",
    "ask": "id kind k addon clipboard data from may mic name perms sites third what guid icon items known label line many maskable off on only place site text title url user users why wrong yes value home feed",
    "back?": "can k", "back": "t list", "bare": "k", "battery": "charging level", "brought": "goes name ok why", "broughtin": "ok many why added changed",
    "button": "back badge id ink k on title", "buttonicon": "id path", "cleared": "clear site", "close": "k", "composite": "k",
    "dropped": "bad k large no", "letterless": "k", "trim": "level",
    "download": "got id mime name parts size state uri url why", "downlost": "id", "error": "code k url", "filed": "k", "filegone": "uri",
    "filmdevice": "codecs hdcp level version", "foot": "k on", "found": "at k of", "front": "k", "full": "k on", "fwd?": "can k",
    "gone": "how k", "heard": "end text why", "homeput": "ok", "iconmade": "id ok out", "key": "name", "keyup": "name",
    "lang": "error from k now to", "langs": "to", "leaves": "k url", "logins": "saved", "look": "k",
    "media": "album art artist at k next of off on prev seek title", "memory": "all free list", "menu": "alt k link src text type x y",
    "netback": "", "nettrouble": "", "noapp": "mime url", "nofolder": "", "notify": "from id tag text title private", "offer": "k", "openurl": "url",
    "other": "k tapped url", "paint": "k", "parted": "card h path w", "places": "saved", "pressed": "k", "preview": "k url", "progress": "k p",
    "pull": "by done k up", "reads": "on", "ready": "version", "renew": "got path size state why", "secure": "by excused host k none ok",
    "select": "can flags h k text w x y", "serve": "body id", "served": "no", "shape": "", "shot": "name uri", "shown": "k", "slept": "k",
    "slow": "id k", "snap": "k path", "start": "k url", "stop": "k ok", "text": "k text", "there": "k", "thumb": "path uri", "title": "k title",
    "tone": "b g k r", "toobig": "k url", "translated": "k off ok why", "trouble": "what where", "unask": "id", "unselect": "k", "url": "k url",
    "video": "full h k w", "wallpaper": "", "window": "k key url", "popup": "k key url",
    "perms": "k l",
    "page": "k t is r g b href data answer seen done parts site code name url icon maskable title by html words rtl ok w h auto f long at l text rate live has of n out x y vw vh sel none"}
  Kinds = ["account", "addon", "addonmore", "addonupdate", "alert", "app", "auth", "bookmarks", "camera", "choice", "clipboard", "color", "confirm",
           "cookies", "date", "datetime", "file", "geolocation", "home", "leave", "login", "management", "mic", "month", "network", "nofilm",
           "notifications", "picklogin", "pickplace", "popup", "privacy", "proxy", "redirect", "refused", "repost", "savelogin", "saveplace", "share",
           "storage", "tabs", "text", "time", "unliked", "vr", "week", "", "none such"]
  Pages = ["tone", "article", "icon", "took", "refused", "nofilm", "home", "unliked", "reader", "popped", "far", "outline", "markdown", "film",
           "tonote", "did", "part", "finds", "unpopped", "zapped", "letters", "silent", "typed", ""]
  Urls = ["https://example.com/", "http://a.test/b?c=d#e", "about:blank", "", "data:text/html,x", "javascript:1", "https://", "https:///", "x", "file:///",
          "content://media/1", "https://xn--p1ai/", "https://\xD9\x82\xD9\x88\xD8\xB3.com/", "https://a.test/%s", "blob:https://a/b", "moz-extension://1/2.html"]
  Texts = ["", "a", "null", "Hello, world", "\xD9\x82\xD9\x88\xD8\xB3 \xD9\x82\xD9\x88\xD8\xB3", "\xFF\xFE\x80", "\0", "a\tb\nc", "2026-02-31", "0000-00", "99:99", "2026-W99",
           "#ff0000", "#zz", "-1", "1e999", "PASTE", "going", "done", "failed", "paused", "crash", "kill", "COPY", "\xF0\x9F\x94\xA5", "<b>&amp;", "%", "%s", "\"", "{", "[1,"]

var
  fuzz = initRand(max(1, (try: parseInt(getEnv("QAWS_FUZZ")) except ValueError: 1)))
  fuzzed = 0
  fuzzLog: File

proc oddText(): string =
  case fuzz.rand(9)
  of 0: "long ".repeat(fuzz.rand(3000))
  of 1: "x".repeat(fuzz.rand(20_000))
  of 2:
    var s = ""
    for i in 0 .. fuzz.rand(40): s.add char(fuzz.rand(255))
    s
  else: Texts[fuzz.rand(Texts.high)]

proc oddInt(): int =
  case fuzz.rand(9)
  of 0: -1
  of 1: 0
  of 2: high(int)
  of 3: low(int)
  of 4: int(high(int32)) + 1
  of 5: -fuzz.rand(5000)
  else: fuzz.rand(5000)

proc odd0(deep = 0): JsonNode =
  case fuzz.rand(9)
  of 0: newJNull()
  of 1: %(fuzz.rand(1) == 1)
  of 2, 3: %oddInt()
  of 4: %([0.5, -1.0, 1e300, 3.7][fuzz.rand(3)])
  of 5, 6: %oddText()
  of 7:
    var l = newJArray()
    if deep < 3:
      for i in 0 .. fuzz.rand(5): l.add odd0(deep + 1)
    l
  else:
    var o = newJObject()
    if deep < 3:
      for k in ["t", "h", "i", "host", "n", "id", "name", "label", "items", "value", "0"]:
        if fuzz.rand(2) == 0: o[k] = odd0(deep + 1)
    o

proc someTab(): string =
  let ids = toSeq(lives.keys)
  if ids.len == 0 or fuzz.rand(9) == 0: "t" & $fuzz.rand(9999) else: lives[ids[fuzz.rand(ids.high)]].key

proc fitting(event, key: string): JsonNode =
  ## A mostly valid value.
  case key
  of "k", "key": %someTab()
  of "kind": %Kinds[fuzz.rand(Kinds.high)]
  of "t": (if event == "page": %Pages[fuzz.rand(Pages.high)] else: %"kept")
  of "url", "href", "link", "src", "uri", "icon", "page": %Urls[fuzz.rand(Urls.high)]
  of "id", "n": %fuzz.rand(12)
  of "x", "y", "w", "h", "vw", "vh", "at", "of", "size", "got", "p", "by", "level", "seen", "done", "answer", "parts", "words", "code", "flags", "type": %fuzz.rand(2000)
  of "f", "rate": %fuzz.rand(2.0)
  of "can", "on", "off", "ok", "full", "up", "end", "is", "rtl", "live", "has", "long", "auto", "none", "excused", "charging", "front", "tapped":
    (if event == "select": %["COPY", "PASTE", "SELECT_ALL"] else: %(fuzz.rand(1) == 1))
  of "list", "l", "to", "items", "users", "perms", "sites", "all", "codecs", "place":
    var l = newJArray()
    for i in 0 .. fuzz.rand(6):
      l.add (case fuzz.rand(3)
             of 0: %*{"t": oddText(), "h": oddInt(), "i": i, "id": $i, "name": oddText(), "label": oddText(), "on": true, "host": "a.test", "n": 3, "items": [{"label": "b", "id": "2"}]}
             of 1: %*["ar", "Arabic"]
             of 2: %oddText()
             else: odd0())
    l
  of "state": %["going", "done", "failed", "paused", "ready", "none"][fuzz.rand(5)]
  else: %oddText()

proc fuzzStep() =
  ## a few per frame, none without QAWS_FUZZ, so broken files can be tested alone
  if not existsEnv("QAWS_FUZZ"): return
  if fuzzed == 0 and getEnv("QAWS_FUZZ_LOG").len > 0: discard open(fuzzLog, getEnv("QAWS_FUZZ_LOG"), fmWrite)
  for i in 0 .. fuzz.rand(6):
    let (event, keys) = Events[fuzz.rand(Events.high)]
    # skip events that would close the app or leave the test
    var j = newJObject()
    for k in keys.split(' '):
      if k.len == 0: continue
      case fuzz.rand(9)
      of 0: discard
      of 1, 2: j[k] = odd0()
      else: j[k] = fitting(event, k)
    if fuzz.rand(40) == 0: j = odd0()
    inc fuzzed
    if fuzzLog != nil:
      fuzzLog.writeLine event, " ", ($j)[0 ..< min(1500, ($j).len)]
      flushFile(fuzzLog)
    tellIt(event, j)
  ui.redraw = true
