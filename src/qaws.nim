## Qaws -- a browser for Android tablets, in the manner of Arc: the tabs down a sidebar, spaces each
## with its own color and sign-ins, favorites, folders, pages side by side, a peek at a link, a bar
## that finds everything. Its pages are drawn by Firefox's engine (GeckoView), its window by Retro
## Nim UI, both on the graphics card.
##
##   nimble apk        the tablet's APK (docs/BUILDING.md)
##   nimble desktop    the window on a computer, a stand-in for the engine: to work on the interface
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[os, strutils, tables, json]
import retroui, retroui/[system, device, allow, service, notify, gpubackend]
from retroui/uirelays/services import nil
import qaws/[model, omni, engine, state, look, acts, side, bar, prompts, pages, panels, easel, notes, words]

var
  ready = false
  wasOn: seq[int]                  # the pages on the screen last frame
  sideT = 1.0                      # how far the sidebar is in
  langOf = -1
  darkWas = -1
  serving = false
  servedAt = 0
  freshStart = true
  floatsTold = false
  away = false                     # the app is not on the screen, and nothing plays
  restBottom = 0                   # the system's bar under the window, the keyboard away

proc language() =
  ## The interface in the person's language: Arabic is mirrored.
  let want = if prefs.lang == 1: 1 elif prefs.lang == 2: 2 elif systemLanguage().startsWith("ar"): 2 else: 1
  if want == langOf: return
  langOf = want
  arabic = want == 2
  if arabic: setUiLanguage("ar", Arabic) else: setUiLanguage("en")
  if engineVersion.len > 0: tellEngine(isDark())

proc begin() =
  ## The first frame: what was kept read, the engine started, the last tab opened.
  ready = true
  viewsSoon()                      # (pages come under the app's picture: its window made for that now)
  loadAll()
  language()
  if not prefs.met and m.spaces.len == 1 and m.spaces[0].name == "Home": m.spaces[0].name = tr("Home")
  hookEngine()
  tellEngine(isDark())
  darkWas = ord(isDark())
  startEngine()
  readBlock()
  tellStyles()
  sweepStates()
  ask("ext.list")
  if not prefs.met: onTop = pnWelcome

proc background() =
  ## What plays goes on with the app away: a service of the system's holds it there.
  let want = prefs.background and (block:
    var on = false
    for l in lives.values:
      if l.media.playing: on = true
    on)
  if want: servedAt = ui.now
  if want and not serving and canRunService():
    serving = startService("Qaws", tr("Playing in the background"))
  elif serving and not want and ui.now - servedAt > 60_000:
    stopService()
    serving = false

proc fromOutside() =
  ## Links and words other apps sent, and a page's notification pressed.
  while true:
    let l = takeLink()
    if l.len == 0: break
    # (begun again from the list of recent apps: the link is of the last time)
    if freshStart and ask("again") == "1": continue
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
    elif a.tag == "shortcut":
      case a.action
      of "new": startBar()
      of "private": newPrivate()
      else: discard

pauseHooks.add proc () {.nimcall.} =
  # (the app going away: what changed written here and now -- it may never come back)
  if not ready: return
  for id in panes(): keepState(id)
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
if prefs.draw == 1: setGpuApis([gaGl])
setBareWindow()
systemFiles(true)                  # (files opened and saved through the tablet's own file manager)

app "Qaws", 1280, 800, version = Version, id = AppId, gpu = gmGpu:
  if not ready: begin()
  if away and not ui.paused:
    away = false
    ask("rest")
  when defined(qawsLog):
    if ui.paused: echo "QAWS away: frame ", ui.frameNo, " at ", ui.now
  language()
  if ord(isDark()) != darkWas:
    darkWas = ord(isDark())
    tellEngine(isDark())
  when not defined(android): fakeStep()
  fromOutside()
  if freshStart:
    # (the tab one was in -- or the link the app was opened with, and then not that tab too)
    let was = m.cur.active
    if was > 0 and m.has(was) and live(was) == nil: wake(was)
  settle()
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
  if not barOpen and asks.len == 0:
    for k in PageKeys:
      if k != "Back" and hotkeyPressed(k):
        discard doKey(k)
        break
  if backPressed():
    if goBack(): cancelClose()
    elif serving or playing() != 0: cancelClose()

  if full: fill(whole, color(0, 0, 0)) else: drawGround(whole)

  # ---- where things stand ----
  let narrow = ui.w < dp(820)                     # (upright, or half the screen: the sidebar over the page)
  narrowNow = narrow
  let beside = prefs.side and not narrow
  let railed = not beside and not narrow and prefs.away == 0     # (put away: its icons stay)
  let sw = min(dp(prefs.sideW), ui.w * 86 div 100)
  if not beside and not narrow and prefs.side: sideFloat = false
  let t0 = if prefs.motion: animated(if beside: 1.0 else: 0.0, 220, "qaws:side") else: (if beside: 1.0 else: 0.0)
  sideT = t0
  let kb = keyboardRect()
  if kb.h == 0: restBottom = ui.safe.bottom
  # (the keyboard up for a note: the sidebar and the page stay as they are under it, nothing laid out again)
  let writing = noteSide and onTop == pnNone and kb.h > 0 and not barOpen and ui.focus != 0
  let safe = rect(ui.safe.left, ui.safe.top, ui.w - ui.safe.left - ui.safe.right, ui.h - ui.safe.top - (if writing: restBottom else: ui.safe.bottom))
  let foot = if kb.h > 0: kb.y else: safe.y + safe.h
  let gap = dp(8)
  let bar = case prefs.bar
            of 1: true
            of 2: false
            else: not beside
  # (the page's place: the sidebar slides over it, and it is laid out once, when that is done)
  template sided(r: Rect): Rect =
    # (the sidebar at the window's other end: everything about it the other way round)
    (block:
      let q = r
      if prefs.right: rect(ui.w - q.x - q.w, q.y, q.w, q.h) else: q)
  let sideNow = if beside: sw elif railed: dp(RailW) else: 0
  let left = if beside or railed: 0 else: gap
  # (the notes beside the page, at the other end: the page gives them room -- and keeps its height while
  # the keyboard is up for them, so nothing on it moves as one writes)
  if narrow and noteSide:
    noteSide = false
    onTop = pnNote
  let noted = noteSide and onTop == pnNone and not full
  let noteW = if noted: min(dp(prefs.noteW), (safe.w - sideNow) div 2) else: 0
  let nr = sided(rect(safe.x + safe.w - gap - noteW, safe.y + gap, noteW, foot - safe.y - 2 * gap))
  let low = if writing: safe.y + safe.h else: foot
  let area = sided(rect(safe.x + sideNow + left, safe.y + gap, safe.w - sideNow - left - gap - (if noted: noteW + gap else: 0), low - safe.y - 2 * gap))
  covered = ui.popup != 0 or barOpen or asks.len > 0 or peeked.open or siteCard or extPopup.id != 0 or sideFloat or
            spaceEdit >= 0 or onTop != pnNone or drag.on or finding or styleFor.len > 0 or sel.on or toastTill > ui.now or
            (t0 > 0 and t0 < 1) or pip.id != 0 or ui.curDialog != 0

  # ---- the page, or what lies in its place ----
  if full:
    pageRects.setLen(0)
    if pip.id == 0 and l != nil:
      pageRects.add (a, whole)
      drawPage(a, whole, true)
  elif onTop == pnNone: drawPages(area, bar)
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
    of pnNone: discard

  if onTop != pnReader: readerGone()
  if onTop != pnEasel: easelGone()
  if noted:
    notesColumn(nr, large = false)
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
  elif onTop != pnNote: notesGone()

  if not full:
    # ---- the sidebar ----
    if t0 > 0:
      let sr = sided(rect(-int(float(sw + safe.x) * (1 - t0)), 0, sw + safe.x, ui.h))
      if t0 < 1: drawGround(sr)
      drawSide(sided(rect(safe.x - int(float(sw + safe.x) * (1 - t0)), safe.y, sw, safe.h)))
      # its edge: drawn wider or narrower
      if t0 >= 1:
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
    if not beside and not railed:
      # (away: it comes back over the page from the window's edge -- a pointer there, a finger drawn in)
      let ft = if prefs.motion: animated(if sideFloat: 1.0 else: 0.0, 180, "qaws:float") else: (if sideFloat: 1.0 else: 0.0)
      let er = sided(rect(0, 0, dp(14), ui.h))
      let h = interact(idOfLabel("qaws", "pull"), er, focusable = false, drags = true)
      if not sideFloat and ((canHover() and ui.mouseMoved and mouseIn(sided(rect(0, 0, dp(4), ui.h))) and not ui.mouseDown) or
                            (h.dragging and abs(h.x - h.startX) > dp(16))): sideFloat = true
      if ft > 0:
        let fr = sided(rect(safe.x + gap - int(float(sw + dp(20)) * (1 - ft)), safe.y + gap, sw, safe.h - 2 * gap))
        beginFloating(if fingers(): whole else: fr)
        if fingers(): fill(whole, color(0, 0, 0, int(60 * ft)))
        notePlaced(fr)
        shadow(fr, dpf(16))
        roundRect(fr, dpf(16), pal.ground)
        drawSide(rect(fr.x, fr.y + dp(4), fr.w, fr.h - dp(8)), float0 = true)
        endFloating()
        if sideFloat and ui.popup == 0 and not drag.on:
          if canInput() and ui.pressed and not over(fr): sideFloat = false
          elif canHover() and not fingers() and not ui.mouseDown and ui.mouseMoved and
               not over(rect(fr.x - dp(30), fr.y - dp(30), fr.w + dp(60), fr.h + dp(60))): sideFloat = false
    drawFind(area)
    drawSelection()
    drawSiteCard(area, Rect())
    styleCard(area)
    drawExtPopup(area)
    drawPeek()
  drawPip(area)
  if not pipped:
    if not full:
      drawDrag()
      sideMenus()
    pageMenus()
    noteMenus()
    spaceCard()
    ownDialogs()
    drawBar()
    drawAsks()
    drawToast()

  # ---- the engine kept with what is on the screen ----
  var on: seq[int]
  for (id, r) in pageRects: on.add id
  if extPopup.id != 0: on.add extPopup.id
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
  padsOff()
  tellMedia()
  background()
  # (Home pressed while a video is large or in the small window: it goes on in the system's own)
  let floats = pip.id != 0 or (l != nil and l.full and l.media.playing)
  if floats != floatsTold:
    floatsTold = floats
    setAutoPip(floats, (if pip.id != 0: pip.w else: 16), (if pip.id != 0: pip.h else: 9))
  tend()
  keepSome()
  freshStart = false

keepNow(wait = true)
