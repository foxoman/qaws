## Qaws, an Arc style browser for Android tablets and phones: vertical tabs, spaces with their own color and logins,
## favorites, folders, split view, peek and a command bar. Pages are rendered by the Firefox engine (GeckoView), the UI
## by Retro Nim UI, both on the GPU.
##
##   nimble apk        builds the APK (docs/BUILDING.md)
##   nimble desktop    runs the UI on a computer with a mock engine, for UI work
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[os, strutils, tables, json]
import retroui, retroui/[system, device, allow, notify, gpubackend]
from std/unicode import runeSubStr
from retroui/uirelays/services import nil
from retroui/typeset import systemGlyph
from retroui/gfx import gpuAgain, gpuComing
import qaws/[keeping, model, omni, engine, state, look, acts, side, bar, prompts, pages, panels, phone, easel, notes, tips, speed, getlist, backup, setlist, renew, photos, words, cards, codes, films, bring, more, moves, serve, devices]

var
  ready = false
  wasOn: seq[int]                  # tabs visible in the last frame
  sideT = 1.0                      # sidebar animation, 0 hidden to 1 visible
  langOf = -1
  darkWas = -1
  serving = ""                     # reason for the foreground service
  servedFar = -1
  servedAt = 0
  freshStart = true
  floatsTold = false
  listedWas = false                # the tab list or the tab switcher was open in the last frame
  sizeWas = (0, 0)
  sizeAt = 0
  lettersReady = false
  away = false                     # app in the background and nothing plays
  restBottom = 0                   # bottom system inset without the keyboard
  shapeWas = (0, 0)                # window size at the last screen check
  turned = ""                      # forced orientation for a video
  barsAway = false                 # system bars hidden for fullscreen video
  sentTab = 0                      # last tab received from another device
  falls = 0                        # failed starts before this one
  lasted = false                   # this start was successful
  heldBack = 0                     # tab not opened because of failed starts
  refusedAt = 0                    # time of the last "storage full" message
  secretTold = (false, false)      # FLAG_SECURE is set for a private space or the passwords
  coverTold = false                # overlays of other apps are blocked
  gpuHad = false                   # the GPU has drawn the UI
  gpuAsked = 0                     # time a new surface was requested after the GPU was lost
  gpuTries = 0

proc language() =
  ## Sets the UI language. Arabic is mirrored.
  let want = if prefs.lang == 1: 1 elif prefs.lang == 2: 2 elif systemLanguage().startsWith("ar"): 2 else: 1
  if want == langOf: return
  langOf = want
  arabic = want == 2
  if arabic: setUiLanguage("ar", Arabic) else: setUiLanguage("en")
  if engineVersion.len > 0: tellEngine(isDark())

proc screenKind() =
  ## Updates phone or tablet mode, also when a foldable opens or closes. It is sent to the engine for the user agent.
  fitUnit()                        # every frame, because the density can change after the size
  if shapeWas == (ui.w, ui.h): return
  shapeWas = (ui.w, ui.h)
  let small = when defined(android): ask("small") == "1" else: min(ui.w, ui.h) < dp(600)
  if small == smallScreen: return
  smallScreen = small
  if engineVersion.len > 0 and (prefs.seen != 0 or prefs.seenBy.len > 0): tellNames()
  if engineVersion.len > 0: tellEngine(isDark())

proc gpuTend() =
  ## Called once per frame. Gets the GPU back after Android took it away, for example because its driver restarted. The kit
  ## draws the next frames without it, and then Android refuses the GPU on that surface. Without this the UI was drawn
  ## without the GPU, and slowly, until the app was closed. So the UI gets a new surface.
  if drawnWithGpu():
    gpuHad = true
    gpuAsked = 0
    return
  if not gpuHad or ui.paused or gpuTries > 3: return
  if gpuComing():
    # the kit tries it once by itself, a few frames later
    drawAllAnew()
    wakeIn(16)
  elif gpuAsked == 0:
    inc gpuTries
    if gpuTries > 3: troubles.add "the GPU was lost and did not come back: " & gpuDescription()
    else:
      gpuAsked = max(1, ui.now)
      ask("surface")
      wakeIn(4050)
  elif ui.now - gpuAsked > 4000: gpuAsked = 0

backHooks.add proc () {.nimcall.} =
  # The window has a new surface. Nothing has drawn on it yet, so this is the moment to start the GPU.
  if gpuHad and not drawnWithGpu(): gpuAgain()

when defined(qawsFuzz): include ../tests/fuzz_events
when defined(qawsWindows): include ../tests/windows

proc begin() =
  ## First frame: load the saved data, start the engine, open the last tab.
  ready = true
  viewsSoon()                      # pages are placed below the app surface, so prepare the window for it early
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
      tell2("The qaws command could not start, because its port is in use")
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
    # tab received from another device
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
    # keep the last tab in the list and show the start page
    heldBack = m.cur.active
    m.cur.active = 0
  # delete unused files, but only if all data was loaded correctly
  if tabsFrom.how in {kpGood, kpNone}:
    sweepStates()
    sweepPhotos()
    sweepEasels()
  ask("ext.list")
  if not prefs.met: onTop = pnWelcome
  onRefused = proc () {.nimcall.} =
    if refusedAt == 0 or ui.now - refusedAt > 600_000:
      refusedAt = max(1, ui.now)
      tell2("The storage is full. New changes cannot be saved", proc () = openLib(ltDownloads), "Downloads")
  renewed()
  if tabsFrom.how == kpDay:
    tell2(tr("Your tabs could not be read. Restored the copy from") & " " & dayWords(tabsFrom.at))
  elif tabsFrom.how == kpLost:
    tell2("Your tabs could not be read, so Qaws started empty. The old file was kept")
  elif falls >= 2:
    let was = heldBack
    if was > 0 and m.has(was):
      tell2("Qaws crashed twice at start, so the last page was not opened", proc () = show(was), "Open It")

proc background() =
  ## Keeps the app running in the background with a foreground service while media plays or downloads are active.
  var plays = false
  if prefs.background:
    for l in lives.values:
      if l.media.playing: plays = true
  let (n, share) = downsGoing()
  let want = if plays: "media" elif n > 0: "download" else: ""
  if want.len > 0: servedAt = ui.now
  # short pause between two songs: keep the notification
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
  ## Handles links and text from other apps, and taps on web notifications.
  while true:
    let l = takeLink()
    if l.len == 0: break
    # started again from the recent apps list: the intent is old
    if freshStart and ask("again") == "1": continue
    # Any app can send a link, so only http and https are accepted. No file, about or engine URLs.
    let low = l.toLowerAscii
    if not (low.startsWith("http://") or low.startsWith("https://")): continue
    openLink(l, quick = prefs.links == 0 and not freshStart)
  let s = sharedIn()
  if s.text.len > 0:
    let t = s.text.strip
    # shared page: title and URL in one text
    var u = ""
    for w in t.splitWhitespace:
      if w.startsWith("http://") or w.startsWith("https://"): u = w
    openLink(if u.len > 0: u else: searchUrl(Engines[prefs.engine], t.runeSubStr(0, 300)), quick = prefs.links == 0 and not freshStart)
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
  # going to the background: save now, the app may be killed
  if not ready: return
  # closed normally, so the start counts as good
  tryLasted(tryingFile())
  easelKept()
  for id in panes(): keepState(id)
  restTabs()
  if prefs.syncOn: look()
  lockNow()
  lockLogins()
  keepNow(wait = true)
  # nothing plays: ask the engine to free memory soon, later with the Fastest setting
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
loadPrefs()                        # before the window, because it contains the renderer setting
# Count starts that fail early. After two the last page is not opened, after three this start uses OpenGL.
falls = tryBegins(tryingFile())
# Free the full-window GPU buffer after a minute without changes, sooner on low memory.
if prefs.power == 0: restDeepMs = 10_000
if not prefs.apart and driverFell(peekFaults()):
  prefs.apart = true
  prefsChanged()
if prefs.draw == 1 or falls >= 3: setGpuApis([gaGl])
setBareWindow()
unitNow = fineUnit()
systemFiles(true)                  # use the system file picker for open and save

app "Qaws", 1280, 800, version = Version, id = AppId, gpu = gmGpu, zoom = unitNow.zoom, scale = unitNow.scale:
  if not ready:
    begin()
    when defined(retroCheck):
      # test the screens with large text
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
  when defined(android): gpuTend()
  language()
  screenKind()
  if ord(isDark()) != darkWas:
    darkWas = ord(isDark())
    tellEngine(isDark())
    tellDark()
  when not defined(android): fakeStep()
  fromOutside()
  if freshStart:
    # open the last tab, or only the link the app was started with
    let was = m.cur.active
    if was > 0 and m.has(was) and live(was) == nil: wake(was)
  settle()
  lockTend()
  keepPrivate()
  peekTend()
  when defined(qawsWindows): windowsStep()
  let a = activeId()
  let l = live(a)
  if onTop == pnNone and l != nil and l.tone.a > 0: pageTone = l.tone
  elif a == 0: pageTone = Color()
  let (drawn, toward) = swipePart()
  paint(drawn, toward)
  let pipped = inPictureInPicture()
  let full = (l != nil and l.full and pip.id != a and onTop == pnNone) or pipped
  let whole = rect(0, 0, ui.w, ui.h)

  # ---- keyboard shortcuts ----
  if ui.focus == 0 and not barOpen and hotkeyPressed("Ctrl+Z"): act(acUndo)
  if not barOpen and asks.len == 0:
    for k in PageKeys:
      if k != "Back" and hotkeyPressed(k):
        discard doKey(k)
        break
  if backPressed():
    if goBack(): cancelClose()
    elif serving.len > 0 or playing() != 0 or defined(android):
      # Nothing left to go back to: move the app to the background, like the Home button. Closing it caused a crash if
      # it was opened again before Android had removed the window.
      cancelClose()
      when defined(android): minimizeApp()
    else:
      when defined(qawsWindows): leftApp()

  if full: fill(whole, color(0, 0, 0)) else: drawGround(whole)

  # ---- layout ---- Phone window, narrow window without room for the sidebar, or a half open foldable with one part on
  # each side of the hinge.
  let phone = phoneWindow()
  let narrow = phone or ui.w < dp(820)
  let fold = foldState()
  let (halfA, halfB) = foldHalves()
  let parted = fold.separating and halfB.w > 0 and halfB.h > 0
  let desk = parted and halfB.y > 0 and halfA.h >= dp(180) and halfB.h >= dp(150)       # standing on a table
  let book = parted and halfB.x > 0 and min(halfA.w, halfB.w) >= dp(270) and not pipped # held like a book
  phoneNow = phone
  # prompts: full page on a phone, centered dialog on a wide screen
  dialogPages = if phone: dpPages else: dpWindows
  narrowNow = narrow
  bookNow = book
  deskNow = desk
  let kb = keyboardRect()
  # keyboard for the page: the page ends above it and the phone's bar is hidden
  let typing = kb.h == 0 and ui.safe.bottom > dp(120)
  if kb.h == 0 and not typing: restBottom = ui.safe.bottom
  # keyboard for the app (notes, command bar, prompt): do not resize the page
  let mine = kb.h > 0 and onTop == pnNone and (barOpen or finding or asks.len > 0 or spaceEdit >= 0 or sideFloat or
                                              ui.curDialog != 0 or (noteSide and ui.focus != 0))
  var safe = rect(ui.safe.left, ui.safe.top, ui.w - ui.safe.left - ui.safe.right, ui.h - ui.safe.top - (if mine: restBottom else: ui.safe.bottom))
  let under = rect(safe.x, halfB.y, safe.w, max(0, safe.y + safe.h - halfB.y))          # lower half
  if desk: safe.h = halfA.h - safe.y
  let foot = if kb.h > 0: min(kb.y, safe.y + safe.h) else: safe.y + safe.h
  notesFit((not narrow or book) and not desk)
  let noted = noteSide and onTop == pnNone and not full
  # book: page on one half, sidebar or notes on the other
  var hinge = fold.hinge
  if rightToLeft(): hinge.x = ui.w - hinge.x - hinge.w
  let span = if prefs.right: ui.w - hinge.x - hinge.w else: hinge.x
  let beside = not phone and not desk and prefs.side and (not narrow or book) and not (book and noted)
  let railed = not beside and not phone and not desk and prefs.away == 0 and not book    # collapsed: show the icon rail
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
  # resize the page once after the sidebar animation, not on every step
  template sided(r: Rect): Rect =
    # sidebar on the right: mirror the layout
    (block:
      let q = r
      if prefs.right: rect(ui.w - q.x - q.w, q.y, q.w, q.h) else: q)
  let sideNow = if beside: sw + (if book: hinge.w else: 0) elif railed: dp(RailW) else: 0
  let left = if beside or railed: 0 else: gap
  # Notes docked on the other side make the page narrower. The page keeps its height while typing a note, so it does not
  # jump.
  let noteW = if noted and book: sw - gap elif noted: min(dp(prefs.noteW), (safe.w - sideNow) div 2) else: 0
  let nr = if book: sided(rect(safe.x + gap, safe.y + gap, noteW, foot - safe.y - 2 * gap))
           else: sided(rect(safe.x + safe.w - gap - noteW, safe.y + gap, noteW, foot - safe.y - 2 * gap))
  let low = if mine: safe.y + safe.h else: foot
  # phone: full width page with the bar above its bottom edge, hidden while scrolling down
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
  # panels stay inside the visible part of the page
  let seen = rect(area.x, area.y, area.w, area.h - pageFoot)
  covered = ui.popup != 0 or barOpen or asks.len > 0 or peeked.open or siteCard or extPopup.id != 0 or sideFloat or
            spaceEdit >= 0 or onTop != pnNone or drag.on or finding or styleFor.len > 0 or sel.on or toastTill > ui.now or sheetAt.w > 0 or
            (t0 > 0 and t0 < 1) or pip.id != 0 or ui.curDialog != 0 or tipOpen() or downsOpen or cardOpen()

  # ---- page or panel ----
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
      # a tap outside a card closes it and does not reach the page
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
    of pnContacts: contactsPanel(area)
    of pnReport: reportPanel(area)
    of pnNone: discard

  if onTop != pnReader: readerGone()
  if onTop != pnSpeed: endProbe()
  if onTop != pnEasel: easelGone()
  if noted: notesColumn(nr, large = false)
  if noted and not book:
    # resize handle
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
    # ---- sidebar ----
    if t0 > 0:
      let sr = sided(rect(-int(float(sw + safe.x) * (1 - t0)), 0, sw + safe.x, ui.h))
      if t0 < 1: drawGround(sr)
      drawSide(sided(rect(safe.x - int(float(sw + safe.x) * (1 - t0)), safe.y, sw, safe.h)))
      # resize handle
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
        # half open on a table: page on top, controls below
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
      # hidden: show it with the pointer at the window edge or a swipe from there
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
    if siteCard or downsOpen or extPopup.id != 0 or sideFloat and phoneNow: tipWaits() else: drawTip(seen)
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
    keyboardRests()

  # fullscreen: hide and restore the system bars
  let alone = (l != nil and l.full and pip.id != a and onTop == pnNone and not pipped) or fullWindow
  if alone != barsAway:
    barsAway = alone
    when defined(android): ask("bars", if alone: "0" else: "1") else: fullScreenWindow(alone)
  # phone: rotate for a fullscreen video, and back
  let turn = if smallScreen and prefs.turns and not desk and l != nil and l.full and pip.id == 0 and l.wide != 0: (if l.wide > 0: "wide" else: "tall") else: ""
  if turn != turned:
    turned = turn
    ask("turn", turn)
  # private space: no preview in the recent apps
  let words0 = loginsShown() or (asks.len > 0 and asks[0].kind in ["login", "place", "auth"])
  let hidden0 = (m.cur.private or words0, words0 or prefs.lockPrivate)
  if hidden0 != secretTold:
    secretTold = hidden0
    ask("secret", (if hidden0[0]: "1" else: "0"), (if hidden0[1]: "1" else: "0"))
  let cover0 = words0 or (asks.len > 0 and asks[0].kind in ["may", "app", "addon", "clipboard", "confirm"])
  if cover0 != coverTold:
    coverTold = cover0
    ask("cover", (if cover0: "1" else: "0"))
  # ---- sync with the engine ----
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
  # Home pressed during fullscreen or picture in picture video: continue in Android's picture in picture
  let floats = pip.id != 0 or (l != nil and l.full and l.media.playing)
  if floats != floatsTold:
    floatsTold = floats
    setAutoPip(floats, (if pip.id != 0: pip.w else: 16), (if pip.id != 0: pip.h else: 9))
  # the tab list or the tab switcher opens: load the last used tab, most taps go there
  let listed = sideFloat or switchOn
  if listed and not listedWas and prefs.early:
    let l = recentNow(2)
    if l.len == 2: wakeAhead(l[1])
  listedWas = listed
  tend()
  busyTend()
  when defined(qawsFuzz): fuzzStep()
  renewTend()
  tipsTend(not covered and not full and onTop == pnNone and a > 0 and not typing and toastTill < ui.now)
  keepSome()
  freshStart = false
  # Size changed: draw a few more frames, because the first ones can still use the old surface. An unfolded phone showed
  # the UI in a corner until the next touch.
  if sizeWas != (ui.w, ui.h):
    if sizeWas != (0, 0): sizeAt = ui.now
    sizeWas = (ui.w, ui.h)
  if sizeAt > 0:
    if ui.now - sizeAt < 1400:
      ui.redraw = true
      wakeIn(60)
    else: sizeAt = 0
  # load the Arabic glyphs after the start, not in the first frame that uses them
  if not lettersReady and ui.now > 2500:
    lettersReady = true
    discard systemGlyph(0x0628)
    discard systemGlyph(0x0628, bold = true)
  elif not lettersReady: wakeIn(2600)

keepNow(wait = true)
