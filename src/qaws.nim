## Qaws -- a browser for Android tablets and phones, in the manner of Arc: the tabs down a sidebar, spaces each
## with its own color and sign-ins, favorites, folders, pages side by side, a peek at a link, a bar
## that finds everything. Its pages are drawn by Firefox's engine (GeckoView), its window by Retro
## Nim UI, both on the graphics card.
##
##   nimble apk        the APK (docs/BUILDING.md)
##   nimble desktop    the window on a computer, a stand-in for the engine: to work on the interface
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[os, strutils, tables, json]
import retroui, retroui/[system, device, allow, notify, gpubackend]
from retroui/uirelays/services import nil
from retroui/typeset import systemGlyph
import qaws/[keeping, model, omni, engine, state, look, acts, side, bar, prompts, pages, panels, phone, easel, notes, tips, speed, getlist, backup, setlist, renew, photos, words, cards, codes, films, bring, more, moves, serve, devices]

var
  ready = false
  wasOn: seq[int]                  # the pages on the screen last frame
  sideT = 1.0                      # how far the sidebar is in
  langOf = -1
  darkWas = -1
  serving = ""                     # what the service holds the app awake for
  servedFar = -1
  servedAt = 0
  freshStart = true
  floatsTold = false
  sizeWas = (0, 0)
  sizeAt = 0
  lettersReady = false
  away = false                     # the app is not on the screen, and nothing plays
  restBottom = 0                   # the system's bar under the window, the keyboard away
  shapeWas = (0, 0)                # the window's size the screen was last asked about for
  turned = ""                      # how the screen was turned for a video
  barsAway = false                 # the system's bars are off the screen, for a film
  sentTab = 0                      # the tab another device sent last
  falls = 0                        # how many starts before this one did not last
  lasted = false                   # this one has
  heldBack = 0                     # the tab that was not opened for it
  refusedAt = 0                    # when it was last said that the device is full
  secretTold = (false, false)      # the screen is a private space's, or the passwords': Android was told to keep no picture of it
  coverTold = false                # ... and to have nothing of another app's over it

proc language() =
  ## The interface in the person's language: Arabic is mirrored.
  let want = if prefs.lang == 1: 1 elif prefs.lang == 2: 2 elif systemLanguage().startsWith("ar"): 2 else: 1
  if want == langOf: return
  langOf = want
  arabic = want == 2
  if arabic: setUiLanguage("ar", Arabic) else: setUiLanguage("en")
  if engineVersion.len > 0: tellEngine(isDark())

proc screenKind() =
  ## A phone's screen or a tablet's -- a folding phone has one of each --: sites are told which.
  fitUnit()                        # (each frame: how fine a screen is comes a moment after how large it is)
  if shapeWas == (ui.w, ui.h): return
  shapeWas = (ui.w, ui.h)
  let small = when defined(android): ask("small") == "1" else: min(ui.w, ui.h) < dp(600)
  if small == smallScreen: return
  smallScreen = small
  if engineVersion.len > 0 and (prefs.seen != 0 or prefs.seenBy.len > 0): tellNames()
  if engineVersion.len > 0: tellEngine(isDark())

when defined(qawsFuzz): include ../tests/fuzz_events

proc begin() =
  ## The first frame: what was kept read, the engine started, the last tab opened.
  ready = true
  viewsSoon()                      # (pages come under the app's picture: its window made for that now)
  loadAll()
  screenKind()
  language()
  if not prefs.met and m.spaces.len == 1 and m.spaces[0].name == "Home": m.spaces[0].name = tr("Home")
  hookEngine()
  onShape = proc () {.nimcall.} = shapeWas = (0, 0)
  windowCame(m.cur.active)
  onOpenDown = openDown
  onTold = proc (event: string; id: int; j: JsonNode): bool =
    startTold(event, id, j{"url"}.getStr)
    case event
    of "memory":
      memoryTold(j)
      return true
    of "renew":
      renewTold(j)
      return true
    of "iconmade":
      photoMade(j)
      return true
    of "thumb":
      thumbs[j{"uri"}.getStr] = j{"path"}.getStr
      return true
    of "title": return probeTold(id, j{"title"}.getStr)
    of "page":
      if j{"t"}.getStr == "took": tookTold(id, j{"answer"}.getInt)
    of "heard":
      heard(j)
      return true
    of "serve":
      let n = j{"id"}.getInt
      serve.serve(j{"body"}.getStr, proc (t: string) = answer(n, %*{"text": t}))
      return true
    of "served":
      prefs.serve = false
      tell2("The qaws command could not begin: something else uses its place")
      return true
    of "snap": return snapped(j{"path"}.getStr)
    else: discard
  tellEngine(isDark())
  darkWas = ord(isDark())
  startEngine()
  tellBlock()
  tellNames()
  tellStyles()
  tellDark()
  ask("netwatch")
  if prefs.serve: serveNow()
  onSent = proc (url, title, frm: string; far: float) =
    # (a tab the person sent from another of their devices)
    let n = newTab(url, space = (if m.cur.private: spaceUsedLast() else: m.at), front = false)
    sentTab = n
    withRow(m, n, r): (if r.title.len == 0: r.title = title)
    if far > 0.03: tell(n, "tell", $(%*{"t": "farto", "f": far}))
    if ui.paused: discard notify(tr("Tab from") & " " & frm, title, tag = "sent")
    tell2(tr("Tab from") & " " & frm & ": " & title, proc () = show(n), "Open")
  onGive = giveSpace
  onLinks = proc (text: string): int = bringLinks(text, tr("Links"))
  onHear = hear
  onBring = onBrought
  if prefs.startsWith == 1 or falls >= 2:
    # (the tab one was in stays in the list; what is shown is a new one)
    heldBack = m.cur.active
    m.cur.active = 0
  # (what is there and belongs to nothing is taken away -- where all that is kept was read as it should be)
  if tabsFrom.how in {kpGood, kpNone}:
    sweepStates()
    sweepPhotos()
    sweepEasels()
  ask("ext.list")
  if not prefs.met: onTop = pnWelcome
  onRefused = proc () {.nimcall.} =
    if refusedAt == 0 or ui.now - refusedAt > 600_000:
      refusedAt = max(1, ui.now)
      tell2("This device has no room left: what you change now cannot be kept", proc () = openLib(ltDownloads), "Downloads")
  renewed()
  if tabsFrom.how == kpDay:
    tell2(tr("Your tabs could not be read. These are of") & " " & dayWords(tabsFrom.at))
  elif tabsFrom.how == kpLost:
    tell2("Your tabs could not be read, and Qaws begins anew. The old file was kept")
  elif falls >= 2:
    let was = heldBack
    if was > 0 and m.has(was):
      tell2("Qaws stopped twice as it opened, so your last page was left closed", proc () = show(was), "Open It")

proc background() =
  ## What plays, and what is downloaded, goes on with the app away: a service of the system's holds it there.
  var plays = false
  if prefs.background:
    for l in lives.values:
      if l.media.playing: plays = true
  let (n, share) = downsGoing()
  let want = if plays: "media" elif n > 0: "download" else: ""
  if want.len > 0: servedAt = ui.now
  # (a sound that stops for a moment -- the next song -- keeps its place)
  if want.len == 0 and serving.len > 0 and serving == "media" and ui.now - servedAt < 60_000: return
  let far = if want == "download": int(share * 100) else: -1
  if want == serving and (want.len == 0 or far == servedFar): return
  serving = want
  servedFar = far
  ask("away", want, (case want
                     of "media": tr("Playing in the background")
                     of "download": tr("Downloading")
                     else: ""), $far)

proc fromOutside() =
  ## Links and words other apps sent, and a page's notification pressed.
  while true:
    let l = takeLink()
    if l.len == 0: break
    # (begun again from the list of recent apps: the link is of the last time)
    if freshStart and ask("again") == "1": continue
    # (any app may send one: an address of the web's is opened, nothing of the device's or the engine's own)
    let low = l.toLowerAscii
    if not (low.startsWith("http://") or low.startsWith("https://")): continue
    openLink(l, quick = prefs.links == 0 and not freshStart)
  let s = sharedIn()
  if s.text.len > 0:
    let t = s.text.strip
    # (a shared page comes as its title and its address)
    var u = ""
    for w in t.splitWhitespace:
      if w.startsWith("http://") or w.startsWith("https://"): u = w
    openLink(if u.len > 0: u else: searchUrl(Engines[prefs.engine], t), quick = prefs.links == 0 and not freshStart)
  for a in notificationActions():
    if a.tag.startsWith("web:"):
      try: ask("answer", a.tag[4 .. ^1], """{"ok":true}""")
      except CatchableError: discard
    elif a.tag == "download": openLib(ltDownloads)
    elif a.tag == "sent":
      if sentTab > 0 and m.has(sentTab): show(sentTab)
    elif a.tag == "shortcut":
      case a.action
      of "new": startBar()
      of "private": newPrivate()
      else:
        if a.action.startsWith("site http://") or a.action.startsWith("site https://"): openSite(a.action[5 .. ^1])

pauseHooks.add proc () {.nimcall.} =
  # (the app going away: what changed written here and now -- it may never come back)
  if not ready: return
  # (put away by the person: it stood)
  tryLasted(tryingFile())
  easelKept()
  for id in panes(): keepState(id)
  restTabs()
  if prefs.syncOn: look()
  lockNow()
  lockLogins()
  keepNow(wait = true)
  # (nothing plays: the engine gives back what it can in a moment -- in one that spends memory to be fast, later)
  var plays = false
  for l in lives.values:
    if l.media.playing: plays = true
  if not plays:
    away = true
    ask("rest", (if prefs.power == 2: "60000" else: "8000"))

uiLook = lookHarmony
systemColors = false
setFontFallback([ffSystem])
setGpuMode(gmGpu)
loadPrefs()                        # (before the window: what draws it)
# (a start that ends before it is over is counted: after two the last page is not opened with it, after three the
# window is drawn with OpenGL that once)
falls = tryBegins(tryingFile())
# (the window's own copy on the graphics card, as large as the screen, let go of a minute after the last thing moved
# in it; sooner where memory is to be spared)
if prefs.power == 0: restDeepMs = 10_000
if not prefs.apart and driverFell(peekFaults()):
  prefs.apart = true
  prefsChanged()
if prefs.draw == 1 or falls >= 3: setGpuApis([gaGl])
setBareWindow()
unitNow = fineUnit()
systemFiles(true)                  # (files opened and saved through the device's own file manager)

app "Qaws", 1280, 800, version = Version, id = AppId, gpu = gmGpu, zoom = unitNow.zoom, scale = unitNow.scale:
  if not ready:
    begin()
    when defined(retroCheck):
      # (the screens looked through as one who needs large text has them)
      if getEnv("QAWS_TEXT").len > 0: textTried = parseInt(getEnv("QAWS_TEXT"))
  if not lasted:
    if ui.now > 20_000:
      lasted = true
      tryLasted(tryingFile())
    else: wakeIn(20_100 - ui.now)
  if away and not ui.paused:
    away = false
    ask("rest")
    renewBack()
  when defined(qawsLog):
    if ui.paused: echo "QAWS away: frame ", ui.frameNo, " at ", ui.now
  language()
  screenKind()
  if ord(isDark()) != darkWas:
    darkWas = ord(isDark())
    tellEngine(isDark())
    tellDark()
  when not defined(android): fakeStep()
  fromOutside()
  if freshStart:
    # (the tab one was in -- or the link the app was opened with, and then not that tab too)
    let was = m.cur.active
    if was > 0 and m.has(was) and live(was) == nil: wake(was)
  settle()
  lockTend()
  let a = activeId()
  let l = live(a)
  if onTop == pnNone and l != nil and l.tone.a > 0: pageTone = l.tone
  elif a == 0: pageTone = Color()
  let (drawn, toward) = swipePart()
  paint(drawn, toward)
  let pipped = inPictureInPicture()
  let full = (l != nil and l.full and pip.id != a and onTop == pnNone) or pipped
  let whole = rect(0, 0, ui.w, ui.h)

  # ---- keys ----
  if ui.focus == 0 and not barOpen and hotkeyPressed("Ctrl+Z"): act(acUndo)
  if not barOpen and asks.len == 0:
    for k in PageKeys:
      if k != "Back" and hotkeyPressed(k):
        discard doKey(k)
        break
  if backPressed():
    if goBack(): cancelClose()
    elif serving.len > 0 or playing() != 0 or defined(android):
      # (nowhere left to go: away, as the Home button puts it, and back at once as it was. Ended, and opened again
      # before Android had put its window away, it began a second time in the same memory, and fell)
      cancelClose()
      when defined(android): minimizeApp()

  if full: fill(whole, color(0, 0, 0)) else: drawGround(whole)

  # ---- where things stand ----
  # (a phone's window; a small tablet's or half a screen, with no room for the sidebar beside the page;
  # a folding phone half open: a half of the window each side of its hinge)
  let phone = phoneWindow()
  let narrow = phone or ui.w < dp(820)
  let fold = foldState()
  let (halfA, halfB) = foldHalves()
  let parted = fold.separating and halfB.w > 0 and halfB.h > 0
  let desk = parted and halfB.y > 0 and halfA.h >= dp(180) and halfB.h >= dp(150)       # (it stands on a table)
  let book = parted and halfB.x > 0 and min(halfA.w, halfB.w) >= dp(270) and not pipped # (held as a book)
  phoneNow = phone
  # (a question is a page of its own on a phone, a window in the middle of a wide screen)
  dialogPages = if phone: dpPages else: dpWindows
  narrowNow = narrow
  bookNow = book
  deskNow = desk
  let kb = keyboardRect()
  # (the keyboard up for the page itself: the page ends where it begins, and a phone's bar is not in the way)
  let typing = kb.h == 0 and ui.safe.bottom > dp(120)
  if kb.h == 0 and not typing: restBottom = ui.safe.bottom
  # (the keyboard up for something of the app's own -- a note beside the page, the command bar, a question --:
  # the page stays as it is under it, not laid out anew for a moment's typing)
  let mine = kb.h > 0 and onTop == pnNone and (barOpen or finding or asks.len > 0 or spaceEdit >= 0 or sideFloat or
                                              ui.curDialog != 0 or (noteSide and ui.focus != 0))
  var safe = rect(ui.safe.left, ui.safe.top, ui.w - ui.safe.left - ui.safe.right, ui.h - ui.safe.top - (if mine: restBottom else: ui.safe.bottom))
  let under = rect(safe.x, halfB.y, safe.w, max(0, safe.y + safe.h - halfB.y))          # (the table's half)
  if desk: safe.h = halfA.h - safe.y
  let foot = if kb.h > 0: min(kb.y, safe.y + safe.h) else: safe.y + safe.h
  notesFit((not narrow or book) and not desk)
  let noted = noteSide and onTop == pnNone and not full
  # (a book: the page in one half, the sidebar -- or the notes -- in the other)
  var hinge = fold.hinge
  if rightToLeft(): hinge.x = ui.w - hinge.x - hinge.w
  let span = if prefs.right: ui.w - hinge.x - hinge.w else: hinge.x
  let beside = not phone and not desk and prefs.side and (not narrow or book) and not (book and noted)
  let railed = not beside and not phone and not desk and prefs.away == 0 and not book    # (put away: its icons stay)
  railNow = railed
  let sw = if book: span - safe.x else: min(dp(prefs.sideW), ui.w * 86 div 100)
  if beside: sideFloat = false
  let t0 = if phone or desk: 0.0 elif prefs.motion: animated(if beside: 1.0 else: 0.0, 220, "qaws:side") else: (if beside: 1.0 else: 0.0)
  sideT = t0
  let gap = dp(8)
  let bar = if phone or desk: false
            else: (case prefs.bar
                   of 1: true
                   of 2: false
                   else: not beside)
  # (the page's place: the sidebar slides over it, and it is laid out once, when that is done)
  template sided(r: Rect): Rect =
    # (the sidebar at the window's other end: everything about it the other way round)
    (block:
      let q = r
      if prefs.right: rect(ui.w - q.x - q.w, q.y, q.w, q.h) else: q)
  let sideNow = if beside: sw + (if book: hinge.w else: 0) elif railed: dp(RailW) else: 0
  let left = if beside or railed: 0 else: gap
  # (the notes beside the page, at the other end: the page gives them room -- and keeps its height while
  # the keyboard is up for them, so nothing on it moves as one writes)
  let noteW = if noted and book: sw - gap elif noted: min(dp(prefs.noteW), (safe.w - sideNow) div 2) else: 0
  let nr = if book: sided(rect(safe.x + gap, safe.y + gap, noteW, foot - safe.y - 2 * gap))
           else: sided(rect(safe.x + safe.w - gap - noteW, safe.y + gap, noteW, foot - safe.y - 2 * gap))
  let low = if mine: safe.y + safe.h else: foot
  # (a phone: the page from edge to edge, the bar over its foot -- down as one reads on)
  let footed = (phone or desk) and not full and onTop == pnNone and (kb.h == 0 or mine) and not typing
  let several = panes().len > 1
  let floats0 = footed and not desk and not several and a > 0 and l != nil
  let hid = floats0 and prefs.footHides and l.footHid and not l.loading and not sideFloat and not siteCard and not barOpen and not finding and not sel.on
  let hidT = if prefs.motion: animated(if hid: 1.0 else: 0.0, 170, "qaws:foot") else: (if hid: 1.0 else: 0.0)
  let fh = footH()
  let footAt = safe.y + safe.h - fh + int(float(fh) * hidT)
  pageFoot = if floats0: safe.y + safe.h - footAt else: 0
  footNow = if footed: safe.y + safe.h - footAt else: 0
  let area = if phone and not desk: rect(safe.x, safe.y, safe.w, (if footed and not floats0: safe.y + safe.h - fh else: low) - safe.y)
             elif desk: rect(safe.x + gap, safe.y + gap, safe.w - 2 * gap, low - safe.y - 2 * gap)
             elif book and noted: sided(rect(span + hinge.w + (if hinge.w == 0: gap else: 0), safe.y + gap, safe.x + safe.w - span - hinge.w - gap - (if hinge.w == 0: gap else: 0), low - safe.y - 2 * gap))
             else: sided(rect(safe.x + sideNow + left, safe.y + gap, safe.w - sideNow - left - gap - (if noted: noteW + gap else: 0), low - safe.y - 2 * gap))
  # (what is over the page keeps to what is seen of it)
  let seen = rect(area.x, area.y, area.w, area.h - pageFoot)
  covered = ui.popup != 0 or barOpen or asks.len > 0 or peeked.open or siteCard or extPopup.id != 0 or sideFloat or
            spaceEdit >= 0 or onTop != pnNone or drag.on or finding or styleFor.len > 0 or sel.on or toastTill > ui.now or sheetAt.w > 0 or
            (t0 > 0 and t0 < 1) or pip.id != 0 or ui.curDialog != 0 or tipOpen() or downsOpen or cardOpen()

  # ---- the page, or what lies in its place ----
  if full:
    pageRects.setLen(0)
    if pip.id == 0 and l != nil:
      let fr = if desk and not pipped: halfA else: whole
      pageRects.add (a, fr)
      setFoot(a, 0, 0)
      drawPage(a, fr, true)
      if desk and not pipped: videoDeck(halfB, a)
  elif onTop == pnNone:
    drawPages(area, bar)
    for (id, r) in pageRects: setFoot(id, (if floats0: fh else: 0), (if floats0: fh - pageFoot else: 0))
    if siteCard or downsOpen or extPopup.id != 0:
      # (a press beside a card closes it, and does nothing to the page there)
      for (id, r) in pageRects:
        withId(id): discard interact(idOf("beside"), r, focusable = false)
  else:
    case onTop
    of pnLibrary: library(area)
    of pnSettings: settingsPanel(area)
    of pnAddons: addonsPanel(area)
    of pnReader: readerPanel(area)
    of pnNote: notesColumn(area, large = true)
    of pnWelcome: welcome(area)
    of pnEasel: easelPanel(area)
    of pnSpaces: spacesPanel(area)
    of pnSpeed: speedPanel(area)
    of pnTips: tipsPanel(area)
    of pnAwake: awakePanel(area)
    of pnRules: rulesPanel(area)
    of pnDevices: devicesPanel(area)
    of pnDev: devPanel(area)
    of pnNone: discard

  if onTop != pnReader: readerGone()
  if onTop != pnSpeed: endProbe()
  if onTop != pnEasel: easelGone()
  if noted: notesColumn(nr, large = false)
  if noted and not book:
    # (its edge: drawn wider or narrower)
    let er = sided(rect(safe.x + safe.w - gap - noteW - gap, safe.y + gap, gap, safe.h - 2 * gap))
    let h = interact(idOfLabel("qaws", "noteedge"), er, focusable = false, drags = true)
    if (h.hover or h.dragging) and canHover(): ui.cursor = curSizeWE
    if h.dragging:
      let x = if prefs.right: ui.mx else: ui.w - ui.mx
      let w = clamp(int(float(x - gap) / float(dp(100)) * 100), 300, 620)
      if w != prefs.noteW:
        prefs.noteW = w
        prefsChanged()
  if not noted and onTop != pnNote: notesGone()

  if not full:
    # ---- the sidebar ----
    if t0 > 0:
      let sr = sided(rect(-int(float(sw + safe.x) * (1 - t0)), 0, sw + safe.x, ui.h))
      if t0 < 1: drawGround(sr)
      drawSide(sided(rect(safe.x - int(float(sw + safe.x) * (1 - t0)), safe.y, sw, safe.h)))
      # its edge: drawn wider or narrower
      if t0 >= 1 and not book:
        let er = sided(rect(safe.x + sw - dp(3), safe.y, dp(10), safe.h))
        let h = interact(idOfLabel("qaws", "edge"), er, focusable = false, drags = true)
        if (h.hover or h.dragging) and canHover(): ui.cursor = curSizeWE
        if h.dragging:
          let x = if prefs.right: ui.w - ui.mx else: ui.mx
          let w = clamp(int(float(x - safe.x) / float(dp(100)) * 100), 220, 420)
          if w != prefs.sideW:
            prefs.sideW = w
            prefsChanged()
    if railed and t0 < 1:
      if t0 <= 0 or not prefs.motion: drawRail(sided(rect(safe.x, safe.y, dp(RailW), safe.h)))
    if phone or desk:
      if desk:
        # (half folded on a table: the page above, all there is to press below)
        let up = kb.h > 0 and not barOpen
        if not up:
          drawFoot(rect(0, under.y, ui.w, fh))
          let dw = min(under.w, dp(600))
          drawSide(rect(under.x + (under.w - dw) div 2, under.y + fh, dw, under.h - fh), bare = true)
        sideFloat = false
      else:
        if footed or hidT > 0: drawFoot(rect(0, footAt, ui.w, ui.h - footAt))
        drawTabsSheet(safe.y)
    elif not beside:
      # (away: it comes back over the page from the window's edge -- a pointer there, a finger drawn in)
      let ft = if prefs.motion: animated(if sideFloat: 1.0 else: 0.0, 180, "qaws:float") else: (if sideFloat: 1.0 else: 0.0)
      let er = sided(rect(0, 0, dp(14), ui.h))
      let h = if railed: Hit() else: interact(idOfLabel("qaws", "pull"), er, focusable = false, drags = true)
      if not railed and not sideFloat and ((canHover() and ui.mouseMoved and mouseIn(sided(rect(0, 0, dp(4), ui.h))) and not ui.mouseDown) or
                            (h.dragging and abs(h.x - h.startX) > dp(16))): sideFloat = true
      sheetAt = Rect()
      if ft > 0:
        let fr = sided(rect(safe.x + gap - int(float(sw + dp(20)) * (1 - ft)), safe.y + gap, sw, safe.h - 2 * gap))
        beginFloating(if fingers(): whole else: fr)
        if fingers(): fill(whole, color(0, 0, 0, int(60 * ft)))
        notePlaced(fr)
        sheetAt = fr
        shadow(fr, dpf(16))
        roundRect(fr, dpf(16), pal.ground)
        drawSide(rect(fr.x, fr.y + dp(4), fr.w, fr.h - dp(8)), float0 = true)
        endFloating()
        if sideFloat and ui.popup == 0 and not drag.on:
          if canInput() and ui.pressed and not over(fr): sideFloat = false
          elif canHover() and not fingers() and not ui.mouseDown and ui.mouseMoved and
               not over(rect(fr.x - dp(30), fr.y - dp(30), fr.w + dp(60), fr.h + dp(60))): sideFloat = false
    drawPull(seen)
    if not beside and not sideFloat and not desk: drawSpaceName(seen)
    drawFind(seen)
    drawSelection()
    drawOffer()
    drawSiteCard(seen, Rect())
    styleCard(seen)
    drawExtPopup(seen)
    drawPeek()
    if not (siteCard or downsOpen or extPopup.id != 0): drawTip(seen)
  drawPip(area)
  if not pipped:
    if not full:
      drawDrag()
      sideMenus()
    if not full: drawDowns(rect(safe.x, safe.y, safe.w, foot - safe.y))
    pageMenus()
    downsMenu()
    aboveKeys: noteMenus()
    footMenus()
    pastMenu()
    spaceCard()
    dialogRoom:
      ownDialogs()
      backupDialogs()
      photoDialogs()
      moveDialogs()
    devicesTend()
    if not full:
      drawCards()
      drawCodes()
      drawFilms()
      drawBring()
    drawBar()
    drawAsks()
    drawToast()

  # (the screen whole for what fills it: the system's bars away, and back)
  let alone = (l != nil and l.full and pip.id != a and onTop == pnNone and not pipped) or fullWindow
  if alone != barsAway:
    barsAway = alone
    when defined(android): ask("bars", if alone: "0" else: "1") else: fullScreenWindow(alone)
  # (a phone turned on its side for a video that fills it, and back)
  let turn = if smallScreen and prefs.turns and not desk and l != nil and l.full and pip.id == 0 and l.wide != 0: (if l.wide > 0: "wide" else: "tall") else: ""
  if turn != turned:
    turned = turn
    ask("turn", turn)
  # (a private space is not to be seen among the recent apps)
  let words0 = loginsShown() or (asks.len > 0 and asks[0].kind in ["login", "place", "auth"])
  let hidden0 = (m.cur.private or words0, words0 or prefs.lockPrivate)
  if hidden0 != secretTold:
    secretTold = hidden0
    ask("secret", (if hidden0[0]: "1" else: "0"), (if hidden0[1]: "1" else: "0"))
  let cover0 = words0 or (asks.len > 0 and asks[0].kind in ["may", "app", "addon", "clipboard", "confirm"])
  if cover0 != coverTold:
    coverTold = cover0
    ask("cover", (if cover0: "1" else: "0"))
  # ---- the engine kept with what is on the screen ----
  var on: seq[int]
  for (id, r) in pageRects: on.add id
  if extPopup.id != 0: on.add extPopup.id
  if probing(): on.add -900_000
  if pip.id != 0: on.add pip.id
  if popAsked.id != 0 and popAsked.id notin on and live(popAsked.id) != nil: on.add popAsked.id
  for id in on:
    if not isActive(id) and live(id) != nil: setActive(id, true, front = id == a or id == peeked.id)
  for id in wasOn:
    if id notin on and isActive(id): setActive(id, false)
  if a > 0 and lastFocus != a:
    lastFocus = a
    if live(a) != nil: setActive(a, true, front = true)
  wasOn = on
  holdPage(if sel.on: sel.id elif asks.len > 0: tabOf(asks[0].j{"k"}.getStr) elif offer.on: offer.tab else: 0)
  padsOff()
  tellMedia()
  background()
  # (Home pressed while a video is large or in the small window: it goes on in the system's own)
  let floats = pip.id != 0 or (l != nil and l.full and l.media.playing)
  if floats != floatsTold:
    floatsTold = floats
    setAutoPip(floats, (if pip.id != 0: pip.w else: 16), (if pip.id != 0: pip.h else: 9))
  tend()
  busyTend()
  when defined(qawsFuzz): fuzzStep()
  renewTend()
  tipsTend(not covered and not full and onTop == pnNone and a > 0 and not typing and toastTill < ui.now)
  keepSome()
  freshStart = false
  # (another size: the first frames of it still go to the picture as it was -- a phone unfolded had its window in a
  # corner till it was touched --, so it is drawn for a moment more)
  if sizeWas != (ui.w, ui.h):
    if sizeWas != (0, 0): sizeAt = ui.now
    sizeWas = (ui.w, ui.h)
  if sizeAt > 0:
    if ui.now - sizeAt < 1400:
      ui.redraw = true
      wakeIn(60)
    else: sizeAt = 0
  # (the device's Arabic letters made ready once the start is over, not in the first frame that needs them)
  if not lettersReady and ui.now > 2500:
    lettersReady = true
    discard systemGlyph(0x0628)
    discard systemGlyph(0x0628, bold = true)
  elif not lettersReady: wakeIn(2600)

keepNow(wait = true)
