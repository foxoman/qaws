## The small cards that come up for one thing and go: the tabs last used, a page's contents, a site being
## mended, a picture of a part of a page, all that plays, the device a tab is sent to.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, tables, math, os, sets, unicode]
import retroui, retroui/[system, device, allow, picture, jobs]
from retroui/imaging import copyPicture
import model, omni, engine, state, look, acts, getlist, devices, start

var
  cardBy: Table[string, int]          # (a phone's cards, drawn down by a finger)
  cardHeld: Table[string, bool]
  framed = true
  partPic, partFramed: Bitmap
  partOf = ""
  partHigh = 0
  rateMenu = 0

template card*(key, title: string; wide: int; open: untyped; body: untyped) =
  ## A card in the middle of the window, a sheet at a phone's foot; `open` is off as it is left.
  let id0 = idOfLabel("qaws:card", key)
  let was0 = ui.curDialog
  ui.curDialog = id0
  ui.dialogTopNow = id0
  pushLayer(LayerDialog)
  let t0 = if prefs.motion: animated(1.0, 170, "qaws:card" & key, start = 0) else: 1.0
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 110 else: 56) * t0)))
  let st0 = addr state(id0)
  let low0 = phoneNow
  let cardW {.inject.} = if low0: min(ui.w, dp(560)) else: min(dp(wide), ui.w - dp(30))
  let h0 = min(max(dp(150), st0.aux + (if low0: ui.safe.bottom + dp(10) else: 0)), ui.h - ui.safe.top - dp(24))
  let cardR {.inject.} = if low0: rect((ui.w - cardW) div 2, ui.h - h0 + cardBy.getOrDefault(key) + int(float(h0) * (1 - t0)), cardW, h0)
           else: clearOfFold(rect((ui.w - cardW) div 2, max(ui.safe.top + dp(10), (ui.h - h0) div 2 + int((1 - t0) * dpf(14))), cardW, h0))
  notePlaced(cardR)
  if low0: sheet(cardR) else: floating(cardR, 22)
  var left0 = false
  if low0 and grip("card" & key, cardR, cardBy.mgetOrPut(key, 0), cardHeld.mgetOrPut(key, false), high = dp(64)): left0 = true
  let top0 = dp(if low0: 18 else: 14)
  pushFrame(rect(cardR.x + dp(20), cardR.y + top0, cardR.w - dp(40), 0))
  block:
    let q0 = place(0, dp(38), fill = true)
    let s0 = style(bold = true, size = 1.22)
    say(q0.x, midY(q0, s0), tr(title), pal.ink, s0, w = q0.w - dp(46))
    if iconButton("cardx" & key, "x", "Close", rtl(rect(q0.x + q0.w - dp(36), q0.y + dp(1), dp(36), dp(36)), q0), ink = pal.soft).clicked: left0 = true
  beginScroll(cardR.h - top0 - dp(46) - (if low0: ui.safe.bottom else: dp(8)), "qaws:card" & key, framed = false)
  let y0 = layoutY()
  body
  let used0 = layoutY() - y0 + top0 + dp(56)
  endScroll()
  discard popFrame()
  if st0.aux != used0:
    st0.aux = used0
    ui.redraw = true
  if canInput() and ui.popup == 0 and (keyHit(KeyEsc) or (ui.pressed and not over(cardR) and t0 >= 0.99)): left0 = true
  popLayer()
  ui.curDialog = was0
  siteCard = false
  if left0:
    cardBy.del key
    open = false

# ---- the tabs last used -------------------------------------------------------------------------------

proc drawSwitch() =
  ## Ctrl+Tab: the tabs last used, each as it looked. Ctrl let go of goes to the one chosen; opened from a menu,
  ## they wait to be pressed.
  if not switchOn: return
  let l = recentNow(8)
  if l.len < 2 or barOpen:
    switchOn = false
    return
  recentAt = clamp(recentAt, 0, l.high)
  let id = idOfLabel("qaws", "switch")
  let was = ui.curDialog
  ui.curDialog = id
  ui.dialogTopNow = id
  pushLayer(LayerDialog)
  let t = if prefs.motion: animated(1.0, 120, "qaws:switch", start = 0) else: 1.0
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 110 else: 60) * t)))
  let gap = dp(10)
  let cols = if phoneNow: 2 else: min(4, l.len)
  let rows = (l.len + cols - 1) div cols
  let room = ui.w - dp(36)
  var cw = min(dp(230), (room - dp(28) - (cols - 1) * gap) div cols)
  let most = (ui.h - ui.safe.top - ui.safe.bottom - dp(70)) div rows - gap
  let ch = min(cw * 62 div 100 + dp(38), max(dp(60), most))
  let w = cols * cw + (cols - 1) * gap + dp(28)
  let h = rows * ch + (rows - 1) * gap + dp(28)
  let r = clearOfFold(rect((ui.w - w) div 2, max(ui.safe.top + dp(8), (ui.h - h) div 2), w, h))
  notePlaced(r)
  floating(r, 24)
  if accessOn: accessBegin(arDialog, "Recent Tabs", r, id, {asModal})
  var go = 0
  for k, tab in l:
    let c = rtl(rect(r.x + dp(14) + (k mod cols) * (cw + gap), r.y + dp(14) + (k div cols) * (ch + gap), cw, ch), r)
    let hit = control(idOfLabel("qaws:switch", $tab), c, arButton, rowTitle(tab), focusable = false)
    if hit.hover and canHover() and ui.mouseMoved: recentAt = k
    let on = k == recentAt
    let pr = rect(c.x, c.y, c.w, c.h - dp(38))
    roundRect(c, dpf(14), if on: withAlpha(pal.accent, if pal.dark: 90 else: 50) else: onGround(if hit.down: 26 else: 12))
    let q = inset(pr, dp(6))
    let b = shotOf(tab)
    if b != nil and b.w > 0 and q.h > dp(20):
      beginMask(q, dpf(9))
      let ph = q.w * b.h div b.w
      drawBitmap(rect(q.x, q.y, q.w, ph), b)
      if ph < q.h: fill(rect(q.x, q.y + ph, q.w, q.h - ph), pal.card)
      endMask()
    elif q.h > dp(20):
      roundRect(q, dpf(9), onGround(14))
      withRow(m, tab, row): drawRowIcon(row, rect(q.x + (q.w - dp(30)) div 2, q.y + (q.h - dp(30)) div 2, dp(30), dp(30)))
    if on: roundFrame(c, dpf(14), dpf(2.5), pal.accent)
    let nr = rect(c.x + dp(10), c.y + c.h - dp(36), c.w - dp(20), dp(32))
    withRow(m, tab, row): drawRowIcon(row, rtl(rect(nr.x, nr.y + dp(8), dp(16), dp(16)), nr))
    let st = style(bold = on, size = 0.9)
    say(nr.x + dp(24), midY(nr, st), rowTitle(tab), pal.ink, st, w = nr.w - dp(26))
    if hit.clicked: go = tab
  if accessOn: accessEnd()
  let on0 = canInput()
  let (esc, next, prev, enter) = (on0 and (keyHit(KeyEsc) or (ui.pressed and not over(r))), on0 and (keyHit(KeyRight) or keyHit(KeyDown)), on0 and (keyHit(KeyLeft) or keyHit(KeyUp)), on0 and keyHit(KeyEnter))
  let step = if on0 and hotkeyPressed("Ctrl+Tab"): 1 elif on0 and hotkeyPressed("Ctrl+Shift+Tab"): -1 else: 0
  popLayer()
  ui.curDialog = was
  siteCard = false
  if step != 0: switchStep(step)
  elif go != 0:
    switchOn = false
    show(go)
  elif esc: switchOn = false
  elif next: (recentAt = (recentAt + 1) mod l.len; switchPressed = 0)
  elif prev: (recentAt = (recentAt + l.len - 1) mod l.len; switchPressed = 0)
  elif enter: switchGo()
  elif switchPressed > 0:
    # (Ctrl let go of: seen here, or told by the page that has the keyboard -- which may lose it before that)
    if switchHeld: (if CtrlPressed notin ui.mods: switchGo())
    elif ui.now - switchPressed > 3000: switchGo()
    else: wakeIn(3020 - (ui.now - switchPressed))

# ---- a page's contents --------------------------------------------------------------------------------

proc drawOutline() =
  if not outlineOn or headings.len == 0: return
  if activeId() != outlineFor or onTop != pnNone:
    outlineOn = false
    return
  var go = -1
  card("outline", "Page's Contents", 420, outlineOn):
    var top = 6
    for x in headings: top = min(top, x.level)
    for i, x in headings:
      let r = place(0, dp(if fingers(): 42 else: 36), fill = true)
      if r.y > ui.h or r.y + r.h < 0: continue
      let h = control(idOfLabel("qaws:outline", $i), r, arListItem, x.text, focusable = false)
      let on = i == outlineHere
      if on: roundRect(r, dpf(10), withAlpha(pal.accent, if pal.dark: 60 else: 34))
      elif pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(10), onGround(if pressSeen(h): 24 else: 12))
      let ind = dp(12) + min(4, x.level - top) * dp(16)
      let st = style(bold = x.level == top)
      say(r.x + ind, midY(r, st), x.text, if x.level > top + 1: pal.soft else: pal.ink, st, w = r.w - ind - dp(8))
      if h.clicked: go = i
  if go >= 0:
    tell(outlineFor, "tell", $(%*{"t": "goto", "i": headings[go].at}))
    outlineOn = false

# ---- a site mended ------------------------------------------------------------------------------------

proc drawRepair() =
  ## What can be tried on a page that does not work, the mildest first; each says what it does.
  if not repairOn: return
  let a = activeId()
  let host = hostOf(rowUrl(a))
  if a == 0 or host.len == 0:
    repairOn = false
    return
  var si = -1
  for i, s in m.styles:
    if s.site == host: si = i
  card("repair", "Repair This Site", 460, repairOn):
    label(host, color = pal.soft)
    space(dp(2))
    template way(glyph, title, about: string; doing: untyped) =
      let r = place(0, dp(58), fill = true)
      let h = control(idOfLabel("qaws:repair", title), r, arButton, title, focusable = false)
      if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(12), onGround(if pressSeen(h): 24 else: 12))
      icon(glyph, rtl(rect(r.x + dp(8), r.y, dp(24), r.h), r).x + dp(12), r.y + r.h div 2, dp(20), pal.ink)
      say(r.x + dp(46), r.y + dp(9), tr(title), pal.ink, w = r.w - dp(54))
      say(r.x + dp(46), r.y + dp(9) + FontH + dp(2), tr(about), pal.soft, style(size = 0.86), w = r.w - dp(54))
      if h.clicked:
        doing
        repairOn = false
    way("rotate-cw", "Load It All Again", "Nothing kept of it is used"): tell(a, "reload", "1")
    if host notin prefs.spared: way("shield-off", "Let Its Ads and Trackers Be", "Some sites stop working without them"): spare(host, true)
    if si >= 0 and m.styles[si].on: way("paintbrush", "Its Own Style Off", "As the site made it; your style is kept"):
      m.styles[si].on = false
      tellStyles()
      changed()
      tell(a, "reload", "0")
    if si >= 0 and m.styles[si].hidden.len > 0: way("scan", "Show the Hidden Parts Again", "What you took off this page"):
      let was = m.styles[si].hidden
      m.styles[si].hidden.setLen(0)
      tellStyles()
      changed()
      tell(a, "reload", "0")
      let at = si
      tell2("The parts are back", proc () =
        if at < m.styles.len: (m.styles[at].hidden = was; tellStyles(); changed(); tell(activeId(), "reload", "0")))
    if prefs.darkSites and isDark() and siteOf(host) notin prefs.lightSites: way("sun", "Its Own Colors", "This site is not made dark"):
      prefs.lightSites.add siteOf(host)
      prefsChanged()
      tellDark()
    if seenWhat(host) == SeenOwn: way("globe", "Open as Chrome", "For a site that takes no other browser"): setSeen(a, if smallScreen: SeenChromePhone else: SeenChrome)
    way("monitor", (if isDesktop(a): (if smallScreen: "As on a Phone" else: "As on a Tablet") else: "Desktop Site"), "Another version of the page"): setDesktop(a, not isDesktop(a))
    var zoomed = false
    withRow(m, a, r): zoomed = r.zoom notin [0, 100]
    if zoomed: way("search", "Zoom to 100%", "The size it is made for"): zoomBy(0, 100)
    if prefs.drm: way("monitor-play", "Check Its Video", "Whether protected films can play on this device"): filmOn = true
    way("trash-2", "Clear What It Keeps Here", "You will be signed out of it"):
      ask("clearsite", siteOf(host))
      tell(a, "reload", "1")

# ---- the browser a site is told ----------------------------------------------------------------------------

proc drawSeen() =
  ## What this site is told: Qaws itself, or another browser.
  if not seenOn: return
  let a = activeId()
  let host = hostOf(rowUrl(a))
  if a == 0 or host.len == 0:
    seenOn = false
    return
  card("seen", "Open as Another Browser", 440, seenOn):
    paragraph(tr("Some sites take only the browsers they know. Choose what this one is told:") & " " & siteOf(host), color = pal.soft)
    space(dp(2))
    let now = seenWhat(host)
    for i, n in SeenNames:
      if i == SeenWords and prefs.seenWords.strip.len == 0: continue
      let r = place(0, dp(46), fill = true)
      let h = control(idOfLabel("qaws:seen", n), r, arButton, n, checked = i == now, focusable = false)
      if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(12), onGround(if pressSeen(h): 24 else: 12))
      say(r.x + dp(12), midY(r), (if i == SeenOwn: tr("Qaws, as It Is") else: tr(n)), pal.ink, w = r.w - dp(56))
      if i == now: icon("check", rtl(rect(r.x + r.w - dp(32), r.y, dp(20), r.h), r).x + dp(10), r.y + r.h div 2, dp(18), pal.accent)
      if h.clicked and i != now:
        setSeen(a, i)
        seenOn = false
    space(dp(4))
    paragraph("If it then asks again and again whether you are a person, go back to Qaws, as It Is.", color = pal.soft)
    if not m.cur.private and button(tr("Open in Another App..."), w = cardW - dp(40), h = dp(42)):
      ask("elsewhere", rowUrl(a))
      seenOn = false

# ---- a picture of a part, a card of words ----------------------------------------------------------------

proc quoteCard*(text: string) =
  ## Words chosen on a page made a picture to share.
  let a = activeId()
  let p = spacePalette(m.at)
  proc hex(c: Color): string = toHex(int(c.r), 2) & toHex(int(c.g), 2) & toHex(int(c.b), 2)
  var words = text.strip
  if words.runeLen > 900:
    # (as much as is still read on a picture: to the end of a word)
    words = words.runeSubStr(0, 900)
    let k = words.rfind({' ', '\n'})
    words = (if k > 600: words[0 ..< k] else: words) & "…"
  partWords = true
  partAsked = ui.now
  ask("quote", $(%*{"text": words, "title": rowTitle(a), "site": hostOf(rowUrl(a)).replace("www.", ""),
    "a": hex(p.ground), "b": hex(if p.last.a > 0: p.last else: mixColor(p.ground, p.accent, 0.45)), "file": partPath()}))

proc readPart(file, of0: string; inFrame: bool) =
  var j: Job[Bitmap]
  j = job(proc (): Bitmap {.gcsafe.} = {.cast(gcsafe).}: loadPicture(file, 1000, 1000),
    onDone = proc () =
      if of0 == partOf:
        (if inFrame: partFramed = j.value else: partPic = j.value)
        ui.redraw = true
      j = nil)

proc copyFileAsPicture(file: string): bool =
  ## A PNG file on the clipboard, as it is: not read and written again for that.
  when defined(android):
    let to = dataDir("clip") / "copied.png"
    try:
      createDir(to.parentDir)
      copyFile(file, to)
    except OSError, IOError: return false
    systemCall("glue.call", "org.retro.RetroClip\tcopy\t" & to) == "1"
  else:
    let full = loadPicture(file)
    full != nil and copyPicture(full)

proc drawPart() =
  if not partOn: return
  let f2 = partFile.replace(".png", "-framed.png")
  if partOf != partFile & $partAsked & $partSize:
    partOf = partFile & $partAsked & $partSize
    partPic = nil
    partFramed = nil
    readPart(partFile, partOf, false)
    readPart(f2, partOf, true)
  let b = if framed and partFramed != nil: partFramed else: partPic
  let file = if framed: f2 else: partFile
  card("part", (if partWords: "Picture of These Words" else: "Picture of a Part"), 560, partOn):
    if b == nil:
      # (read off the frame: a moment, and the room it will have)
      let q = place(0, max(dp(120), partHigh), fill = true)
      spin(q.x + q.w div 2, q.y + q.h div 2, dp(24), pal.soft)
    elif b.w > 0:
      let room = cardW - dp(40)
      let ph = min(room * b.h div b.w, max(dp(120), ui.h * 46 div 100))
      let pw = min(room, ph * b.w div max(1, b.h))
      partHigh = ph
      let q = place(0, ph, fill = true)
      let r = rect(q.x + (q.w - pw) div 2, q.y, pw, ph)
      beginMask(r, dpf(10))
      drawBitmap(r, b)
      endMask()
    space(dp(8))
    discard toggle("On this space's colors", framed)
    space(dp(4))
    row([-1, -1]):
      if button("Copy", h = dp(44)):
        tell2(if copyFileAsPicture(file): "The picture is on the clipboard" else: "Not copied")
        partOn = false
      if button("Share", h = dp(44)):
        discard share(files = [file])
        partOn = false
    row([-1, -1]):
      if button("Save", accent = true, h = dp(44)):
        ask("savepic", file)
        partOn = false
      if button("Draw On It", h = dp(44)):
        partOn = false
        startEasel(picture = file)

# ---- all that plays -----------------------------------------------------------------------------------

proc clock(s: float): string =
  let n = max(0, int(s))
  if n >= 3600: $(n div 3600) & ":" & align($(n div 60 mod 60), 2, '0') & ":" & align($(n mod 60), 2, '0')
  else: $(n div 60) & ":" & align($(n mod 60), 2, '0')

const Rates = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

proc rateWords(v: float): string = formatFloat(v, ffDecimal, 2).strip(leading = false, chars = {'0'}).strip(leading = false, chars = {'.'}) & "x"

proc drawPlaying() =
  ## Every tab that plays, or did a moment ago: paused, gone to, made faster, its words shown.
  if not playingOn: return
  var l: seq[int]
  for id, x in lives:
    if x.media.here and (x.media.playing or x.media.title.len > 0) and (id > 0 or id == peeked.id) and not (id > 0 and behindLock(m.find(id).space)): l.add id
  var any = false
  card("playing", "What Is Playing", 480, playingOn):
    if l.len == 0: emptyState("", tr("Nothing plays now"), h = dp(110))
    for id in l:
      let x = live(id)
      if x.media.playing: any = true
      let f = filmNow(id)
      # (where it is: as the page said, and what went by since)
      let gone = if x.media.playing: float(ui.now - (if f.long > 0: f.since else: x.media.since)) / 1000 * (if f.long > 0: f.rate else: 1.0) else: 0.0
      let at0 = min(x.media.duration, (if f.long > 0: f.at else: x.media.at) + gone)
      let detail = hostOf(rowUrl(id)).replace("www.", "") & (if f.live: "  -  " & tr("Live") elif x.media.duration > 0: "  -  " & clock(at0) & " / " & clock(x.media.duration) else: "")
      let hit = line("playing" & $id, if x.media.title.len > 0: x.media.title else: rowTitle(id), detail, url = rowUrl(id), act = (if x.media.playing: "pause" else: "play"), actTip = (if x.media.playing: "Pause" else: "Play"),
                     pic = (if x.media.art.len > 0: pictureBitmap(x.media.art, dp(36), dp(36)) else: nil))
      if hit.done: tell(id, "media", if x.media.playing: "pause" else: "play")
      elif hit.pressed:
        show(id)
        playingOn = false
      let r = place(0, dp(40), fill = true)
      let b = dp(38)
      template at(i: int): Rect = rtl(rect(r.x + dp(48) + i * (b + dp(4)), r.y, b, b), r)
      if iconButton("plback" & $id, "rotate-ccw", "10 Seconds Back", at(0), ink = pal.soft, size = 17).clicked: film(id, "by", "-10")
      if iconButton("plon" & $id, "rotate-cw", "10 Seconds On", at(1), ink = pal.soft, size = 17).clicked: film(id, "by", "10")
      if f.has and iconButton("plwords" & $id, "captions", "Subtitles", at(2), ink = pal.soft, on = f.words, size = 18).clicked: film(id, "words")
      let rr = rtl(rect(r.x + dp(48) + (if f.has: 3 else: 2) * (b + dp(4)), r.y, dp(62), b), r)
      let rh = control(idOfLabel("qaws:rate", $id), rr, arButton, "Speed", rateWords(f.rate), focusable = false)
      let st = style(bold = true, size = 0.9)
      roundRect(rr, dpf(10), onGround(if pressSeen(rh): 30 elif rh.hover and canHover(): 18 else: 10))
      say(rr.x, midY(rr, st), rateWords(f.rate), if f.rate != 1: pal.accent else: pal.soft, st, w = rr.w, align = 1)
      if rh.clicked:
        rateMenu = id
        openPopupMenu("qaws:rate", rr.x, rr.y + rr.h)
      if f.live:
        let lr = rtl(rect(rr.x + rr.w + dp(6), r.y, dp(70), b), r)
        let lh = control(idOfLabel("qaws:live", $id), lr, arButton, "Live", focusable = false)
        roundRect(lr, dpf(10), withAlpha(badColor(), if pressSeen(lh): 90 else: 40))
        say(lr.x, midY(lr, st), tr("Live"), pal.ink, st, w = lr.w, align = 1)
        if lh.clicked: film(id, "live")
      wakeIn(500)
    if l.len > 1 and any and button("Pause Everything", h = dp(44), w = cardW - dp(40)): pauseAll()
  popupMenu "qaws:rate":
    for v in Rates:
      if menuItem(rateWords(v), checked = films.getOrDefault(rateMenu).rate == v): film(rateMenu, "rate", $v)

# ---- a tab sent to another device ------------------------------------------------------------------------

proc drawSend() =
  if not sendAsk: return
  let a = activeId()
  if a == 0:
    sendAsk = false
    return
  card("send", "Send Tab to a Device", 420, sendAsk):
    label(rowTitle(a), color = pal.soft)
    if others.len == 0:
      if syncBusy(): spin(cardR.x + cardR.w div 2, place(0, dp(60), fill = true).y + dp(30), dp(26), pal.accent)
      else: emptyState("", tr("No other device yet"), h = dp(110), detail = tr("Turn this on in Qaws on your phone or your other tablet, with the same folder and words."))
    for d in others:
      if line("send" & d.id, d.name, ago(d.at), glyph = "smartphone").pressed:
        let l = live(a)
        sendTab(d, rowUrl(a), rowTitle(a), if l != nil: l.far else: 0.0)
        tell2(tr("Sent to") & " " & d.name)
        sendAsk = false

proc cardOpen*(): bool = switchOn or (outlineOn and headings.len > 0) or repairOn or seenOn or partOn or playingOn or sendAsk or scanOn or qrOn or filmOn or bringOn

proc drawCards*() =
  ## (once a frame, over the page and the sidebar)
  drawOutline()
  drawRepair()
  drawSeen()
  drawPart()
  drawPlaying()
  drawSend()
  drawSwitch()
  # (a picture with nothing to show it for any more is let go of)
  if not partOn and partPic != nil:
    partPic = nil
    partFramed = nil
    partOf = ""
