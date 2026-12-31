## The engine's side the app talks to: tabs opened, laid out, let go of, and what they say. On Android
## it is GeckoView, Firefox's engine, through Java (android/src/). On a computer there is none: a small
## stand-in answers as it would -- pages with a title, a color, a load that takes a moment --, so the
## app is built and tested without a tablet.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, tables, strutils, os, times]
import retroui
from retroui/uirelays/input import interruptWaitEvent
import omni
when defined(android): import retroui/glue

const hasEngine* = defined(android)

when defined(android): retroGlue(android = "android")

type
  Security* = enum
    seNone, seSafe, seOpen, seBroken
  Media* = object
    ## What a tab plays.
    here*, playing*, next*, prev*, seek*: bool
    title*, artist*, album*, art*: string
    at*, duration*: float
    since*: int              ## (when `at` was true: `ui.now`)
  Live* = object
    ## An open tab as it is now (nothing of it is kept).
    key*, view*: string      ## its session's, its surface's
    asleep*, loading*, painted*, canBack*, canForward*, full*, article*, gone*, offered*: bool
    zoom*: int                   ## how large its page is made now, in percent (0: not told)
    fellAt*: int                 ## when its process last ended by itself (`ui.now`; 0: never)
    started*: bool           ## the engine has it
    again*: int              ## how often the person loaded it again
    progress*: int
    security*: Security
    issuer*: string
    tone*: Color             ## the page's color at its top (alpha 0: not known)
    toneSeen: bool           ## (... as it is on the screen, not as the page says)
    kept*: int               ## ads and trackers kept out of this page
    took*: tuple[seen, done, parts: int]   ## how long it took to be seen, and to be all there (ms); its parts
    over: bool               ## its surface lies over the other pages'
    findAt*, findOf*: int
    lang*, langTo*, langNow*: string   ## the page's language, the person's, what it is shown in
    preview*: string
    media*: Media
    shownAt*: int            ## (`ui.now` it was last on the screen)
    want: string             ## (the address asked for)
    blank: bool              ## (what loads is about:blank: before the page itself, mostly)
    blankAt: int
    stoppedAt: int           ## (it was all there then, seen or not)
    padOn: bool
    padAt: Rect
    padLess: int
    active: bool
    wide*: int               ## its video that fills the screen is wider than high (1), higher (-1), or is none
    footHid*: bool           ## the phone's bar went down as this page was read on
    foot: (int, int)         ## (its height and how much of it is down, as the engine was told)
    pic*: Bitmap             ## the page as it was last seen, over it until it is there again
    deep: bool               ## (it was scrolled down: its place comes back after its first picture)
    holdTill*: int           ## its picture goes from then on (0: with the page's own)
    goneAt: int              ## (the picture began to go)
    far*: float              ## how far down it is read (0 .. 1), where it is long enough to be read down
    long*: bool
    failed*: bool            ## its page did not come
    title*, url*, icon*: string   ## what it said of itself: for a page loaded before it was asked for
    lookedAt*: int           ## `ui.now` the person went to it (0: it is there)
    bare*: bool              ## (awake, but its picture was let go of: made again as it is gone to)
    woken*: bool             ## ... and it had to be loaded for that
  Say* = proc (event: string; j: JsonNode)

var
  lives*: Table[int, Live]          ## by the row's id
  keyIds*: Table[string, int]         ## a session's key to its row's id
  onSay*: Say                       ## what the engine says that is not kept here
  config*: JsonNode = newJObject()  ## what the engine is started with
  engineVersion*: string
  directTouch* = true               ## fingers straight to the engine (`QawsPad`)
  blockedTotal*: int                ## ads and trackers kept out since the app started
  switches*, wakes*: seq[int]       ## how long the last tabs gone to took to be seen (ms): awake ones, sleeping ones
  loads*: seq[tuple[answer, seen, done: int]]   ## ... and how long the last pages took to answer, to be seen, to be all there
  started = false

proc live*(id: int): ptr Live =
  ## Tab `id` as it is now (nil: not open).
  if lives.hasKey(id): addr lives[id] else: nil

proc tabOf*(key: string): int = keyIds.getOrDefault(key, 0)

proc handle(event: string; j: JsonNode)

when defined(android):
  const cls = "net.foxoman.qaws.Qaws"
  proc cmd(what: string; args: varargs[string]): string {.discardable.} =
    when defined(qawsLog):
      if what notin ["block", "link"]: echo "QAWS > ", what, " ", args.join(" | ")[0 ..< min(200, args.join(" | ").len)]
    glueCall(cls, what, args)
else:
  # ---- the stand-in ---------------------------------------------------------------------------------
  type Fake = object
    url: string
    at, begun: int
    trail: seq[string]
  var
    fakes: Table[string, Fake]
    fakeShots: Table[string, Bitmap]
    owed: seq[(string, JsonNode)]          # (answers that come a frame later, as the engine's do)
    bombing = ""                           # (the tab whose page asks again as soon as it is answered)
  proc later(event: string; j: JsonNode) = handle(event, j)
  proc fakeTitle(u: string): string =
    let h = hostOf(u)
    if h.len == 0: u
    else:
      const known = {"nim-lang.org": "Nim Programming Language", "news.ycombinator.com": "Hacker News", "github.com": "GitHub",
                     "en.wikipedia.org": "Wikipedia, the free encyclopedia", "www.google.com": "Google", "google.com": "Google",
                     "addons.mozilla.org": "Add-ons for Firefox Android", "mozilla.org": "Mozilla", "youtube.com": "YouTube"}
      for (k, v) in known:
        if h == k: return v
      let p = h.split('.')
      let n = if p.len > 1: p[^2] else: h
      n[0].toUpperAscii & n[1 .. ^1]
  proc fakeTone(h: string): (int, int, int) =
    const known = {"news.ycombinator.com": (255, 102, 0), "github.com": (13, 17, 23), "nim-lang.org": (23, 25, 33),
                   "youtube.com": (255, 255, 255), "en.wikipedia.org": (255, 255, 255)}
    for (k, v) in known:
      if h == k: return v
    (255, 255, 255)
  proc fakeGo(key, url: string; push = true) =
    var f = fakes.getOrDefault(key)
    if push:
      if f.trail.len > 0: f.trail.setLen(f.at + 1)
      f.trail.add url
      f.at = f.trail.high
    f.url = url
    f.begun = ui.now
    fakes[key] = f
    later("start", %*{"k": key, "url": url})
    later("progress", %*{"k": key, "p": 30})
    later("back?", %*{"k": key, "can": f.at > 0})
    later("fwd?", %*{"k": key, "can": f.at < f.trail.high})
  proc fakeStep*() =
    ## (once a frame: the loads that are done)
    var done: seq[string]
    let now = move(owed)
    for (e, j) in now: later(e, j)
    for k, f in fakes:
      if f.begun > 0 and ui.now - f.begun > 260: done.add k
    for k in done:
      let u = fakes[k].url
      fakes[k].begun = 0
      let h = hostOf(u)
      let c = fakeTone(h)
      later("url", %*{"k": k, "url": u})
      later("secure", %*{"k": k, "ok": u.startsWith("https:"), "host": h, "by": "CN=Stand-in"})
      later("title", %*{"k": k, "title": fakeTitle(u)})
      later("page", %*{"k": k, "t": "tone", "r": c[0], "g": c[1], "b": c[2]})
      later("page", %*{"k": k, "t": "article", "is": "wiki" in u or "article" in u})
      later("page", %*{"k": k, "t": "icon", "href": "stand-in:" & h})
      later("paint", %*{"k": k})
      later("stop", %*{"k": k, "ok": true})
      if h == "film.test": later("page", %*{"k": k, "t": "refused", "code": "F7111-1957-205064", "site": h})
      if h == "old.test": later("page", %*{"k": k, "t": "unliked"})
      if h == "alerts.test":
        # (one message after the other, as a page does that wants to keep one there)
        bombing = k
        later("ask", %*{"id": 7, "k": k, "kind": "alert", "text": "Your device has 13 viruses. ".repeat(if "long" in u: 200 else: 2)})
      if h == "music.test": later("media", %*{"k": k, "on": true, "title": "Desert Rain", "artist": "The Stand-ins", "next": true, "prev": true, "at": 42.0, "of": 201.0})
    if fakes.len > 0:
      for k, f in fakes:
        if f.begun > 0: wakeIn(40)
  proc cmd(what: string; args: varargs[string]): string {.discardable.} =
    template a(i: int): string = (if args.len > i: args[i] else: "")
    case what
    of "answer":
      if bombing.len > 0 and a(0) in ["7", "8"]: owed.add ("ask", %*{"id": (if a(0) == "7": 8 else: 7), "k": bombing, "kind": "confirm", "text": "Press OK to go on. " & a(1)})
    of "ends": return "2026-12-30 21:04:11  Qaws: it did not answer (Input dispatching timed out), 412 MB, in sight"
    of "falls": return "1"
    of "perms":
      if hostOf(fakes.getOrDefault(a(0)).url) == "example.com":
        owed.add ("perms", %*{"k": a(0), "l": [{"what": "place", "on": false, "third": ""}, {"what": "notify", "on": true, "third": ""}, {"what": "storage", "on": true, "third": "https://login.test"}]})
    of "past":
      let f = fakes.getOrDefault(a(0))
      var l = newJArray()
      for i, u in f.trail: l.add %*[i, fakeTitle(u), u]
      return $(%*{"at": f.at, "l": l})
    of "goto":
      if fakes.hasKey(a(0)):
        fakes[a(0)].at = clamp(parseInt(a(1)), 0, fakes[a(0)].trail.high)
        fakeGo(a(0), fakes[a(0)].trail[fakes[a(0)].at], push = false)
    of "copied":
      let t = getClipboardText().strip
      return if t.startsWith("https://"): $int64(epochTime() * 1000) & "\t" & t else: ""
    of "start": later("ready", %*{"version": "stand-in"})
    of "open":
      let o = parseJson(a(1))
      if not fakes.hasKey(a(0)) or fakes[a(0)].url.len == 0: fakeGo(a(0), o{"url"}.getStr("about:blank"))
    of "load": fakeGo(a(0), a(1))
    of "reload": fakeGo(a(0), fakes.getOrDefault(a(0)).url, push = false)
    of "back":
      if fakes.hasKey(a(0)) and fakes[a(0)].at > 0:
        dec fakes[a(0)].at
        fakeGo(a(0), fakes[a(0)].trail[fakes[a(0)].at], push = false)
    of "forward":
      if fakes.hasKey(a(0)) and fakes[a(0)].at < fakes[a(0)].trail.high:
        inc fakes[a(0)].at
        fakeGo(a(0), fakes[a(0)].trail[fakes[a(0)].at], push = false)
    of "close": fakes.del a(0)
    of "find": later("found", %*{"k": a(0), "at": (if a(1).len > 0: 1 else: 0), "of": (if a(1).len > 0: 7 else: 0)})
    of "media":
      if a(1) in ["play", "pause"]: later("media", %*{"k": a(0), "on": a(1) == "play"})
    of "pop":
      if a(1) == "1":
        owed.add ("page", %*{"k": a(0), "t": "popped", "ok": true, "auto": a(2) == "1", "w": 640, "h": 360})
        wakeIn(30)
    of "tell":
      let o = parseJson(a(1))
      if o{"t"}.getStr == "reader":
        later("page", %*{"k": a(0), "t": "reader", "title": fakeTitle(fakes.getOrDefault(a(0)).url), "by": "A Writer", "site": hostOf(fakes.getOrDefault(a(0)).url),
          "html": "<p>" & "A calm page to read, with nothing beside it. ".repeat(12) & "</p><h2>A second part</h2><p>" & "More of the same, in the same quiet way. ".repeat(14) & "</p>", "words": 260, "rtl": false})
      elif o{"t"}.getStr == "outline":
        var l = newJArray()
        for i, (h, t) in [(1, "The Whole of It"), (2, "How It Began"), (3, "The First Year"), (3, "The Second Year, Which Was Longer Than Anyone Had Thought It Would Be"), (2, "What Came of It"), (2, "See Also")]:
          l.add %*{"t": t, "h": h, "i": i}
        later("page", %*{"k": a(0), "t": "outline", "l": l})
        later("page", %*{"k": a(0), "t": "far", "f": 0.4, "long": true, "at": 1})
      elif o{"t"}.getStr == "film": later("page", %*{"k": a(0), "t": "film", "rate": (if o{"do"}.getStr == "rate": parseFloat(o{"to"}.getStr) else: 1.0), "live": false, "has": true, "words": o{"do"}.getStr == "words"})
      elif o{"t"}.getStr == "markdown": later("page", %*{"k": a(0), "t": "markdown", "text": "# " & fakeTitle(fakes.getOrDefault(a(0)).url)})
      elif o{"t"}.getStr == "home": later("page", %*{"k": a(0), "t": "home", "name": fakeTitle(fakes.getOrDefault(a(0)).url), "url": "https://" & hostOf(fakes.getOrDefault(a(0)).url) & "/", "icon": "", "maskable": false})
      elif o{"t"}.getStr == "part": later("page", %*{"k": a(0), "t": "part", "x": 10, "y": 10, "w": 300, "h": 200, "vw": 800, "vh": 600})
    of "part", "quote":
      let o = parseJson(if what == "part": a(1) else: a(0))
      let f = o{"file"}.getStr
      if fileExists("docs/qaws.png"):
        copyFile("docs/qaws.png", f)
        copyFile("docs/qaws.png", f.replace(".png", "-framed.png"))
        owed.add ("parted", %*{"path": f, "w": 300, "h": 200})
        wakeIn(30)
    of "langs": later("langs", %*{"to": [["ar", "Arabic"], ["en", "English"], ["fr", "French"], ["hi", "Hindi"]]})
    of "ext.list": later("addons", %*{"list": [
      {"id": "ublock", "name": "uBlock Origin", "version": "1.71.0", "on": true, "about": "An efficient content blocker. Easy on CPU and memory.", "by": "Raymond Hill", "options": "moz-extension://x/", "perms": ["storage", "tabs", "webRequest"], "sites": ["<all_urls>"], "icon": ""},
      {"id": "dark", "name": "Dark Reader", "version": "4.9.110", "on": false, "about": "Dark mode for every website.", "by": "Dark Reader Ltd", "options": "", "perms": ["storage"], "sites": ["<all_urls>"], "icon": ""}]})
    of "places": return """[{"guid":"1","name":"Sara Example","org":"","street":"12 Harbour Street","city":"Sohar","region":"Al Batinah North","post":"311","country":"OM","tel":"+968 0000 0000","mail":"sara@example.com"}]"""
    of "countries": return """[["OM","Oman"],["BH","Bahrain"],["FR","France"],["IN","India"],["KW","Kuwait"],["QA","Qatar"],["SA","Saudi Arabia"],["AE","United Arab Emirates"],["GB","United Kingdom"],["US","United States"]]"""
    of "homes": return "1"
    of "home": later("homeput", %*{"ok": true})
    of "film.look": later("filmdevice", %*{"codecs": [{"name": "H.264", "has": 2}, {"name": "H.265", "has": 2}, {"name": "VP9", "has": 2}, {"name": "AV1", "has": 1}], "version": "17.0.0", "level": "L1", "hdcp": "own"})
    of "film.try":
      owed.add ("back", %*{"t": "tried", "what": "film", "ok": true, "why": ""})
      owed.add ("back", %*{"t": "tried", "what": "key", "ok": true, "why": ""})
      wakeIn(30)
    of "bring.pick": later("brought", %*{"ok": true, "name": "Chrome Passwords.csv", "goes": true})
    of "bring.text":
      result = "name,url,username,password,note\ngithub.com,https://github.com/login,foxoman,another,\n" &
        "app,android://x@com.example/,me,x,\n"
      for i in 1 .. 212: result.add "s,https://site" & $i & ".example.com/,sara,word-" & $i & ",\n"
      return
    of "logins.bring": later("broughtin", %*{"ok": true, "added": 212, "changed": 0})
    of "logins": return """[{"guid":"1","origin":"https://github.com","user":"foxoman","pass":"not-a-real-one"}]"""
    else: discard
    "1"
  proc drawFake(key: string; r: Rect) =
    let u = fakes.getOrDefault(key).url
    let h = hostOf(u)
    let pic = "tests/pages/" & h & ".png"
    if not fakeShots.hasKey(h): fakeShots[h] = (if fileExists(pic): loadPicture(pic) else: nil)
    let b = fakeShots[h]
    if b != nil and b.w > 0:
      pushClip(r)
      drawBitmap(rect(r.x, r.y, r.w, r.w * b.h div b.w), b)
      popClip()
      return
    let c = fakeTone(h)
    fill(r, color(c[0], c[1], c[2]))
    let dark = c[0] + c[1] + c[2] < 380
    let ink = if dark: color(255, 255, 255) else: color(20, 22, 28)
    let m = max(dp(24), r.w div 12)
    text(r.x + m, r.y + dp(64), fakeTitle(u), ink, style(bold = true, size = 2.2))
    for i in 0 ..< 9:
      let w = (r.w - 2 * m) * (if i mod 4 == 3: 62 else: 96 - i * 2) div 100
      roundRect(rect(r.x + m, r.y + dp(136 + i * 26), w, dp(10)), 5, withAlpha(ink, 34))

# ---- commands --------------------------------------------------------------------------------------

proc ask*(what: string; args: varargs[string]): string {.discardable.} = cmd(what, args)
  ## A command of the engine's that is not one tab's.

proc startEngine*() =
  ## The engine started -- once, as early as can be: the first page waits for nothing else.
  if started: return
  started = true
  when defined(android):
    onGlue("qaws", proc (event, data: string) =
      # (whatever is wrong with it, Qaws goes on)
      try: handle(event, parseJson(data))
      except CatchableError, Defect: echo "qaws: ", event, ": ", getCurrentExceptionMsg())
  cmd("start", $config)

proc configure*() =
  ## The engine's settings told again.
  if started: cmd("config", $config)

proc answer*(id: int; j: JsonNode) = cmd("answer", $id, $j)

proc tell*(id: int; what: string; args: varargs[string]) =
  ## A command to tab `id`'s session.
  let l = live(id)
  if l == nil or not l.started: return
  if what == "reload": inc l.again
  cmd(what, @[l.key] & @args)

proc begin(id: int): ptr Live =
  if not lives.hasKey(id):
    let k = "t" & $id
    lives[id] = Live(key: k, view: "qaws:" & k, progress: 100)
    keyIds[k] = id
  addr lives[id]

proc adopt*(id: int; key: string) =
  ## A session the engine made itself -- a page's new window, an add-on's tab -- is row `id`'s.
  lives[id] = Live(key: key, view: "qaws:" & key, progress: 0, loading: true, started: true)
  keyIds[key] = id

proc depthOf(state: string): bool =
  ## Whether the page of a kept state was scrolled down.
  let i = state.rfind("\"scroll\":\"")
  if i < 0: return false
  let e = state.find('"', i + 10)
  let c = state.find(',', i + 10)
  if c < 0 or e < c: return false
  try: parseFloat(state[c + 1 ..< e]) > 2
  except ValueError: false

proc openTab*(id: int; url: string; profile = ""; private = false; desktop = false; js = true; shield = true;
              zoom = 100; state = ""; picture = "") =
  ## Tab `id` opened, or woken where it was. `picture`: the file its page is kept in as it looks ("": it is not).
  let l = begin(id)
  if l.started and not l.asleep and not l.gone: return
  l.deep = depthOf(if state.len > 0: state elif l.started: cmd("state", l.key) else: "")
  l.holdTill = 0
  l.goneAt = 0
  # (its page has a view of its own, a new one: placed anew, also where the old one was in sight till now -- told nothing,
  # the kit thinks that it is where it should be, and the new page is drawn nowhere)
  when defined(android):
    if l.started: closeGlueView(l.view)
  l.started = true
  l.asleep = false
  l.gone = false
  l.painted = false
  l.want = url
  l.zoom = zoom
  l.blank = true                    # (the engine's own empty page comes first: its picture is not the page's)
  l.blankAt = 0
  l.loading = true
  l.progress = 5
  cmd("open", l.key, $(%*{"url": url, "profile": profile, "private": private, "desktop": desktop, "js": js,
                          "shield": shield, "zoom": zoom / 100, "state": state, "picture": picture}))

proc go*(id: int; url: string) =
  let l = live(id)
  if l != nil and l.started and not l.asleep and not l.gone:
    l.want = url
    l.loading = true
    l.progress = 5
    cmd("load", l.key, url)

proc hand*(a, b: int) =
  ## Tab `a`, loaded before it was asked for, is row `b`'s.
  let l = live(a)
  if l == nil: return
  let x = move(l[])
  lives.del a
  keyIds[x.key] = b
  lives[b] = x

proc awaits(l: ptr Live): bool = l.blank and l.want.len > 0 and l.want != "about:blank"
  ## The page asked for has not begun yet: what the engine says is of its own empty one.

proc closeTab*(id: int) =
  let l = live(id)
  if l == nil: return
  if l.started: cmd("close", l.key)
  when defined(android): closeGlueView(l.view)
  keyIds.del l.key
  lives.del id

proc rested(l: ptr Live) =
  ## (its page is no more, let go of or fallen: what the engine was told of it goes for none that comes after)
  l.asleep = true
  l.over = false
  l.painted = false
  l.blank = true
  l.blankAt = 0
  l.loading = false
  l.active = false
  l.foot = (0, 0)
  l.footHid = false
  l.lookedAt = 0
  l.full = false
  l.wide = 0
  l.media = Media()

proc sleepTab*(id: int) =
  ## Tab `id` let go of, its history and its place kept: shown again, it is where it was.
  let l = live(id)
  if l == nil or not l.started or l.asleep: return
  cmd("sleep", l.key)
  rested(l)

proc stateOf*(id: int): string =
  ## Its history and its place, as a text (for the next start of the app).
  let l = live(id)
  if l == nil or not l.started: "" else: cmd("state", l.key)

proc isActive*(id: int): bool =
  let l = live(id)
  l != nil and l.active

proc setActive*(id: int; on: bool; front = false) =
  ## On the screen or not: out of sight, a page draws and works less (what it plays goes on).
  let l = live(id)
  if l == nil or not l.started or l.asleep: return
  l.active = on
  if not on: l.lookedAt = 0                 # (left before it was seen: nothing to count)
  cmd("active", l.key, (if on: "1" else: "0"), (if front: "1" else: "0"))

proc layOver*(id: int; on: bool) =
  ## Tab `id`'s page over the others' (a peek, the small window), or among them again.
  let l = live(id)
  if l == nil or l.over == on: return
  l.over = on
  cmd("over", l.key, (if on: "1" else: "0"))

const
  Fade = 130                        # (a kept picture's going, ms)
  Settles = when defined(qawsLog): 9000 else: 900      # (a page scrolled down has this long to be back at its place)

proc covers*(id: int): int =
  ## How much of tab `id`'s kept picture lies over its page now: 255 all, 0 none. It is there from the moment
  ## the tab is gone to till the page is -- drawn, and scrolled to where it was --, and then it goes.
  let l = live(id)
  if l == nil or l.pic == nil: return 0
  if not l.painted: return 255
  if l.goneAt == 0:
    if ui.now < l.holdTill:
      wakeIn(l.holdTill - ui.now)
      return 255
    l.goneAt = ui.now
  let t = ui.now - l.goneAt
  if t >= Fade:
    l.pic = nil
    return 0
  wakeIn(16)
  255 - 255 * t div Fade

proc lookAt*(id: int; again: bool) =
  ## Tab `id` is gone to. `again`: it was on the screen already.
  let l = live(id)
  if l == nil or again: return
  l.woken = not l.started or l.asleep or not l.painted
  l.lookedAt = ui.now
  l.goneAt = 0
  if l.woken: l.bare = false
  # (its surface is put back, or made anew: a frame or a few with nothing on it -- till it is "shown", or this long)
  if l.painted: l.holdTill = ui.now + 250

proc dressed*(id: int; b: Bitmap) =
  ## The picture kept of tab `id`, read: over its page, if that is not there yet.
  let l = live(id)
  if l == nil or b == nil or (l.painted and ui.now >= l.holdTill): return
  l.pic = b
  ui.redraw = true

proc blankNow*(id: int): bool =
  ## (an awake tab whose surface is being made: nothing on it yet)
  let l = live(id)
  l != nil and l.painted and l.pic == nil and l.lookedAt > 0 and ui.now < l.holdTill

proc seenNow(l: ptr Live) =
  ## (the page it was gone to is on the screen: how long that took)
  if l.lookedAt == 0: return
  let took = ui.now - l.lookedAt
  l.lookedAt = 0
  let to = if l.woken: addr wakes else: addr switches
  to[].insert(took, 0)
  if to[].len > 30: to[].setLen(30)

proc drawPage*(id: int; r: Rect; clear: bool; less = 0) =
  ## Tab `id`'s page at `r`, under what the app draws after it. `clear`: nothing of the app lies over
  ## it now, so fingers go straight to the engine -- but for `less` at its foot, where something does.
  let l = live(id)
  if l == nil or r.w <= 0 or r.h <= 0: return
  l.shownAt = ui.now
  when not defined(android):
    if l.painted: seenNow(l)
  if not l.painted and l.blank and l.blankAt > 0 and l.want in ["", "about:blank"]:
    # (an empty page that stays empty -- a window a page opened to write in -- is shown after a moment)
    if ui.now - l.blankAt > 1500: l.painted = true
    else: wakeIn(1550)
  if not l.painted and l.stoppedAt > 0 and not l.blank:
    # (a page that is all there with nothing on it to say so)
    if ui.now - l.stoppedAt > 700: l.painted = true
    else: wakeIn(720)
  when defined(android):
    glueView(l.view, r)
    let on = clear and directTouch and l.painted
    if on != l.padOn or (on and (r != l.padAt or less != l.padLess)):
      l.padOn = on
      l.padAt = r
      l.padLess = less
      # (an Arabic window is mirrored as it is drawn: the panel goes where the page is seen)
      let x = if rightToLeft(): ui.w - r.x - r.w else: r.x
      cmd("pad", l.key, (if on: "1" else: "0"), $x, $r.y, $r.w, $r.h, $(less * max(1, pxScale)))
  else:
    drawFake(l.key, r)

proc setFoot*(id, high, down: int) =
  ## The phone's bar over tab `id`'s foot: how high it is, how much of it is down now (0, 0: none there).
  ## The page keeps its size; what it fixes to its own foot stands on the bar and goes with it.
  let l = live(id)
  if l == nil or not l.started or l.asleep: return
  if l.foot == (high, down): return
  l.foot = (high, down)
  let k = max(1, pxScale)
  cmd("foot", l.key, $(high * k), $(down * k))

proc padsOff*() =
  ## (a page no longer on the screen: its touch panel away with it)
  for l in lives.mvalues:
    if l.padOn and ui.now - l.shownAt > 0:
      l.padOn = false
      cmd("pad", l.key, "0")

proc giveKeys*(id: int) =
  ## The keyboard to tab `id`'s page.
  when defined(android):
    let l = live(id)
    if l != nil: underFocus("glue:" & l.view)

var heldKey = ""

proc holdPage*(id: int) =
  ## Tab `id`'s page (0: none) is not to be told that it lost the keyboard: something of the app's lies over it
  ## that is about it -- the buttons for the words chosen in it, its question. A page that loses the keyboard
  ## lets go of those words, and its buttons went with them before a finger was off them.
  let l = live(id)
  let k = if l == nil: "" else: l.key
  if k == heldKey: return
  if heldKey.len > 0: cmd("hold", heldKey, "0")
  heldKey = k
  if k.len > 0: cmd("hold", k, "1")

proc takeKeys*() =
  ## ... and back to the app.
  when defined(android):
    if underHasKeys().len > 0: underFocus("")

# ---- what it says ----------------------------------------------------------------------------------

proc tidy(k: string; v: JsonNode) =
  ## Numbers brought to where they can be. They come from the engine and from the part of Qaws that is inside pages, and one
  ## of those processes may be in hands that are not its own: nothing it says may make a sum here run over.
  case v.kind
  of JInt:
    let most = case k
               of "x", "y", "w", "h", "vw", "vh", "by": 100_000
               of "size", "got", "back", "all", "free": 1 shl 53
               else: 1_000_000_000
    if v.num notin -most .. most: v.num = clamp(v.num, -most, most)
  of JFloat:
    if not (v.fnum > -1e12 and v.fnum < 1e12): v.fnum = 0          # (nor one that is no number)
  of JString:
    # (a page may name itself with a book)
    if v.str.len > 600 and k in ["title", "name", "artist", "album", "by", "site", "from", "user", "badge", "how", "why", "where", "what", "version", "label"]:
      v.str = cut(v.str, 600)
  of JArray:
    for x in v.elems: tidy(k, x)
  of JObject:
    for name, x in v.fields: tidy(name, x)
  else: discard

proc handle(event: string; j: JsonNode) =
  ## (an event: what is the tab's is kept with it, then the app is told)
  when defined(qawsLog): echo "QAWS < ", event, " ", ($j)[0 ..< min(260, ($j).len)]
  if j.kind != JObject: return
  tidy("", j)
  let id = tabOf(j{"k"}.getStr)
  let l = live(id)
  ui.redraw = true
  when defined(android):
    if ui.paused: interruptWaitEvent()        # (away: one turn more, what changed told to the system)
  case event
  of "ready": engineVersion = j{"version"}.getStr
  of "pressed":
    giveKeys(id)                           # (the page touched: what is typed is its own)
    if l != nil: l.holdTill = 0
  of "there":
    # (a page scrolled to where it was: its picture is not needed any more, but for a frame or two)
    if l != nil and l.deep:
      l.deep = false
      if l.painted: l.holdTill = min(l.holdTill, ui.now + 60)
  of "back":
    if j{"t"}.getStr == "kept":
      for x in j{"list"}.getElems:
        let host = x{"host"}.getStr
        let n = x{"n"}.getInt
        blockedTotal += n
        if onSay != nil: onSay("kept", %*{"host": host, "n": n})
      return
  of "start":
    if l != nil:
      l.took = (0, 0, 0)
      l.loading = true
      l.stoppedAt = 0
      l.blank = j{"url"}.getStr == "about:blank"
      l.blankAt = if l.blank: ui.now else: 0
      l.progress = max(5, l.progress mod 100)
      l.kept = 0
      l.article = false
      l.gone = false
      l.offered = false
      l.langNow = ""
      l.findOf = 0
      l.footHid = false
      l.toneSeen = false
      l.title = ""
  of "tone":
    if l != nil and not l.blank:
      l.tone = color(j{"r"}.getInt, j{"g"}.getInt, j{"b"}.getInt)
      l.toneSeen = true
  of "url":
    if l != nil: l.url = j{"url"}.getStr
  of "title":
    if l != nil: l.title = j{"title"}.getStr
  of "progress":
    if l != nil and not l.awaits: l.progress = clamp(j{"p"}.getInt, 5, 100)
  of "stop":
    # (the engine's empty page comes and goes before the one asked for: that is not the end of the loading)
    if l != nil and not l.awaits:
      l.loading = false
      l.progress = 100
      l.stoppedAt = ui.now
      if l.painted and l.holdTill > ui.now + 60: l.holdTill = ui.now + 60
  of "bare":
    if l != nil: l.bare = true
  of "composite", "shown":
    # (an awake page on the surface made for it again)
    if l != nil and l.painted:
      l.bare = false
      l.holdTill = ui.now
      if not l.woken: seenNow(l)
  of "paint":
    if l != nil and not l.blank:
      l.holdTill = if l.painted: ui.now elif l.deep and l.loading: ui.now + Settles else: ui.now + 30
      l.painted = true
      seenNow(l)
  of "back?":
    if l != nil: l.canBack = j{"can"}.getBool
  of "fwd?":
    if l != nil: l.canForward = j{"can"}.getBool
  of "secure":
    if l != nil:
      # (a page that did not come is neither: no lock)
      l.security = if j{"none"}.getBool: seNone elif j{"excused"}.getBool: seBroken elif j{"ok"}.getBool: seSafe else: seOpen
      l.issuer = j{"by"}.getStr
  of "full":
    if l != nil: l.full = j{"on"}.getBool
  of "video":
    if l != nil: l.wide = if not j{"full"}.getBool or j{"w"}.getInt <= 0: 0 elif j{"w"}.getInt >= j{"h"}.getInt: 1 else: -1
  of "gone":
    if l != nil:
      l.gone = true
      rested(l)
  of "found":
    if l != nil:
      l.findAt = j{"at"}.getInt
      l.findOf = j{"of"}.getInt
  of "offer":
    if l != nil: l.offered = true
  of "lang":
    if l != nil:
      if j{"from"}.getStr notin ["", "null"]: l.lang = j{"from"}.getStr
      if j{"to"}.getStr notin ["", "null"]: l.langTo = j{"to"}.getStr
      l.langNow = if j{"now"}.getStr == "null": "" else: j{"now"}.getStr
  of "media":
    if l != nil:
      if j{"off"}.getBool: l.media = Media()
      else:
        l.media.here = true
        if j.hasKey("on"):
          if l.media.playing and not j{"on"}.getBool: l.media.at += float(ui.now - l.media.since) / 1000
          l.media.playing = j{"on"}.getBool
          l.media.since = ui.now
        if j.hasKey("title"):
          l.media.title = j{"title"}.getStr
          l.media.artist = j{"artist"}.getStr
          l.media.album = j{"album"}.getStr
        if j.hasKey("art"): l.media.art = j{"art"}.getStr
        if j.hasKey("next"): (l.media.next, l.media.prev, l.media.seek) = (j{"next"}.getBool, j{"prev"}.getBool, j{"seek"}.getBool)
        if j.hasKey("of"):
          l.media.at = j{"at"}.getFloat
          l.media.duration = j{"of"}.getFloat
          l.media.since = ui.now
  of "page":
    if l != nil:
      case j{"t"}.getStr
      of "tone":
        if not l.toneSeen: l.tone = color(j{"r"}.getInt, j{"g"}.getInt, j{"b"}.getInt)
      of "article": l.article = j{"is"}.getBool
      of "icon": l.icon = j{"href"}.getStr
      of "took":
        loads.insert((j{"answer"}.getInt, j{"seen"}.getInt, j{"done"}.getInt), 0)
        if loads.len > 30: loads.setLen(30)
      else: discard
  else: discard
  if onSay != nil: onSay(event, j)

when defined(qawsFuzz):
  proc tellIt*(event: string; j: JsonNode) =
    try: handle(event, j)
    except CatchableError: discard
    ## (tests/fuzz_events.nim: an event as the engine would tell it)
