## Phone layout: full width page, bottom bar (tabs, back, URL, new tab, menu) and the sidebar as a bottom sheet. Also
## the video controls on the lower half of a foldable that stands on a table.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, math]
import retroui, retroui/[system, device]
import model, omni, engine, state, look, acts, side

const FootHigh* = 56                ## bar height in design pixels, 48 in landscape

var
  sheetBy = 0                       # swipe distance of the sheet
  sheetHeld = false
  pillWay = 0                       # swipe direction on the URL: 0 unknown, 1 horizontal, 2 up
  pillBy = 0
  pillHeld = false
  footMenu = Rect()

proc footH*(): int = dp(if ui.h < dp(480): 48 else: FootHigh)

proc tabsButton(r: Rect) =
  ## Button with the number of today's tabs, opens the tab list.
  let h = control(idOfLabel("qaws:foot", "tabs"), r, arButton, "Tabs", focusable = false)
  if h.down: roundRect(r, dpf(12), onGround(28))
  let s = dp(21)
  roundFrame(rect(r.x + (r.w - s) div 2, r.y + (r.h - s) div 2, s, s), dpf(6), dpf(1.9), pal.ink)
  var n = m.cur.today.len
  for id, l in lives:            # open pinned tabs and favorites count too, a page is never "0 tabs"
    if not l.started or id <= 0: continue
    let w = m.find(id)
    if w.i >= 0 and (w.section == scPinned and w.space == m.at or w.section == scFavorites and id == activeId()): inc n
  let st = style(bold = true, size = if n > 9: 0.66 else: 0.76)
  let words = if n > 99: "99" else: $n
  text(r.x + (r.w - textWidth(words, st)) div 2, r.y + (r.h - lineHeight(st)) div 2, words, pal.ink, st)
  if h.held:
    haptic(hTap)
    openPopupMenu("qaws:goto", r.x, r.y)
  elif h.clicked:
    if deskNow: act(acSpaces) else: sideFloat = true
    siteCard = false

proc neighbor(d: int): int =
  ## Previous or next tab in the list of the space (0 = none).
  let l = m.order(m.at)
  let i = l.find(activeId())
  if i < 0 or i + d notin 0 .. l.high: 0 else: l[i + d]

proc hostWords(id: int): string =
  let u = rowUrl(id)
  if u.startsWith("moz-extension:"): return tr("Add-on")
  let h = placeOf(u)
  if h.len > 0: h elif u.len > 0: u else: tr("Search or enter an address")

proc pill(r: Rect) =
  ## URL field: tap to edit, swipe sideways to change the tab, swipe up for all tabs.
  let a = activeId()
  let l = live(a)
  let u = rowUrl(a)
  let id = idOfLabel("qaws:foot", "address")
  let h = interact(id, r, focusable = false, drags = true)
  accessNode(arButton, (if u.len > 0: hostWords(a) else: tr("Search or enter an address")), id = id, r = r)
  let b = dp(34)
  let rr = rect(r.x + r.w - b - dp(3), r.y + (r.h - b) div 2, b, b)
  let onReload = u.len > 0 and h.startX >= rr.x
  if h.dragging and not onReload:
    let (dx, dy) = (h.x - h.startX, h.y - h.startY)
    pillHeld = true
    if pillWay == 0 and max(abs(dx), abs(dy)) > dp(9): pillWay = if abs(dy) > abs(dx): 2 else: 1
    if pillWay == 2 and dy < -dp(26):
      pillWay = 3
      haptic(hTap)
      if not deskNow: sideFloat = true
    if pillWay == 1:
      # rubber band at the end of the list
      pillBy = if neighbor(if dx < 0: 1 else: -1) == 0: dx div 4 else: dx
  elif pillHeld:
    pillHeld = false
    if pillWay == 1 and abs(pillBy) > r.w div 4:
      let to = neighbor(if pillBy < 0: 1 else: -1)
      if to != 0:
        haptic(hTap)
        show(to)
        pillBy += (if pillBy < 0: r.w else: -r.w)       # continue the animation from the finger position
    pillWay = 0
  elif pillBy != 0:
    pillBy = if abs(pillBy) < dp(3) or not prefs.motion: 0 else: pillBy * 62 div 100
    wakeIn(16)
  roundRect(r, dpf(14), onGround(if h.down: 32 else: 19))
  pushClip(r)
  let st = style(size = 0.98)
  template words(id0, dx: int) =
    if u.len == 0 and id0 == a:
      icon("search", r.x + dx + dp(20), r.y + r.h div 2, dp(17), pal.soft)
      let whole = tr("Search or enter an address")
      say(r.x + dx + dp(38), midY(r, st), (if textWidth(whole, st) > r.w - dp(46): tr("Search") else: whole), pal.soft, st, w = r.w - dp(46))
    else:
      let l0 = live(id0)
      let bad = l0 != nil and l0.security in {seOpen, seBroken} and rowUrl(id0).startsWith("http")
      # Centered. A long one starts at the left, an even longer one is cut at the start, because the end shows the real
      # site.
      let mark = if bad: dp(20) else: 0
      let room = r.w - b - dp(18) - mark
      let st = if textWidth(hostWords(id0), st) > room: style(size = 0.86) else: st
      let s = endOf(hostWords(id0), room, st)
      let w = min(room, textWidth(s, st))
      let x = r.x + dx + min((r.w - w + mark) div 2, r.w - b - dp(4) - w)
      if bad: icon("lock-open", x - dp(12), r.y + r.h div 2, dp(14), badColor())
      say(x, midY(r, st), s, pal.ink, st, w = room)
  words(a, pillBy)
  if pillBy != 0:
    let to = neighbor(if pillBy < 0: 1 else: -1)
    if to != 0: words(to, pillBy + (if pillBy < 0: r.w else: -r.w))
  popClip()
  if u.len > 0:
    if iconButton("footreload", (if l != nil and l.loading: "x" else: "rotate-cw"), (if l != nil and l.loading: "Stop" else: "Reload"), rr, ink = pal.soft, size = 16).clicked:
      if l != nil and l.loading: tell(a, "halt") else: act(acReload)
  if h.held and not onReload and pillWay == 0:
    haptic(hTap)
    footMenu = r
    openPopupMenuBeside("qaws:footaddress", r, rows = 5)
  elif h.clicked and not onReload and pillBy == 0: startBar(u, if u.len > 0: a else: 0)

proc drawFoot*(r: Rect) =
  ## Draws the bar in `r`, full width down to the window edge, behind the system navigation bar.
  let a = activeId()
  let l = live(a)
  beginFloating(r)
  notePlaced(r)
  drawGround(r)
  let high = footH()
  let b = dp(42)
  let y = r.y + (high - b) div 2
  let x0 = r.x + ui.safe.left + dp(5)
  let x1 = r.x + r.w - ui.safe.right - dp(5)
  tabsButton(rect(x0, y, b, b))
  # no page to go back to but one forward: a tap opens the history menu, the bar has no forward button
  let can = (l != nil and l.canBack) or onTop != pnNone
  let ahead = not can and l != nil and l.canForward
  let back = iconButton("footback", if arabic: "arrow-right" else: "arrow-left", "Back", rect(x0 + b, y, b, b), size = 20,
                        ink = (if ahead: pal.soft else: pal.ink), enabled = can or ahead)
  if a > 0 and (back.held or (ahead and back.clicked)):
    haptic(hTap)
    lookPast(a)
    # open above the bar, otherwise the finger is on the last menu item (Close Tab)
    openPopupMenuBeside("qaws:footback", rect(x0 + b, r.y, b, high), rows = 5 + min(pastCount(), 8))
  elif back.clicked: act(acBack)
  if iconButton("footsite", if a > 0: "ellipsis" else: "settings", if a > 0: "This Site" else: "Settings", rect(x1 - b, y, b, b), size = 20, on = siteCard).clicked:
    if a > 0: siteCard = not siteCard else: act(acSettings)
  if iconButton("footnew", "plus", "New Tab", rect(x1 - 2 * b, y, b, b), size = 21).clicked: startBar()
  pill(rect(x0 + 2 * b + dp(4), r.y + dp(7), x1 - x0 - 4 * b - dp(8), high - dp(14)))
  if l != nil and l.loading:
    let p = animated(float(max(8, l.progress)) / 100, 300, "qaws:footload")
    fill(rect(r.x, r.y, int(float(r.w) * p), dp(2)), pal.accent)
  endFloating()

proc footMenus*() =
  popupMenu "qaws:footback":
    let a = activeId()
    let l = live(a)
    pastItems()
    menuSeparator()
    if menuItem("Forward", enabled = l != nil and l.canForward): act(acForward)
    if menuItem("Scroll to Top"): act(acTop)
    if menuItem("Reopen Closed Tab"): act(acReopen)
    if menuItem("Close Tab", enabled = a > 0): act(acClose)
  popupMenu "qaws:footaddress":
    let a = activeId()
    if menuItem("Copy Link", enabled = a > 0): copyLink(a)
    if menuItem("Share", enabled = a > 0): act(acShare)
    if menuItem("Duplicate Tab", enabled = a > 0): act(acDuplicate)
    if a > 0 and m.find(a).section == scToday:
      if menuItem("Pin Tab"): pin(a)
    if menuItem("Paste and Go"):
      let t = getClipboardText().strip
      if t.len > 0: newTab(go(t, prefs.engine, prefs.ownSearch))

proc drawTabsSheet*(top: int) =
  ## Sidebar as a bottom sheet, up to `top`. Swipe down, tap outside or press Back to close.
  let t = if prefs.motion: animated(if sideFloat: 1.0 else: 0.0, 230, "qaws:sheet") else: (if sideFloat: 1.0 else: 0.0)
  if t <= 0:
    (sheetBy, sheetHeld, sheetAt) = (0, false, Rect())
    return
  let whole = rect(0, 0, ui.w, ui.h)
  let w = min(ui.w, dp(560))
  # height fits the content, so a few tabs stay close to the thumb
  let most = ui.h - top - dp(14)
  let want = clamp(sideWants(w) + dp(18) + ui.safe.bottom, min(most, ui.h * 52 div 100), most)
  let high = if prefs.motion: int(animated(float(want), 180, "qaws:sheethigh")) else: want
  let off = sheetBy + int(float(high - sheetBy) * (1 - t))
  let r = rect((ui.w - w) div 2, ui.h - high + off, w, high)
  sheetAt = r
  beginFloating(whole)
  fill(whole, color(0, 0, 0, int((if pal.dark: 130 else: 84) * float(high - off) / float(max(1, high)))))
  notePlaced(r)
  sheet(r, face = pal.ground)
  if grip("tabs", r, sheetBy, sheetHeld, high = dp(62)): sideFloat = false
  drawSide(rect(r.x, r.y + dp(18), r.w, r.h - dp(18) - ui.safe.bottom), float0 = true)
  endFloating()
  if sideFloat and t >= 1 and ui.popup == 0 and not drag.on and spaceEdit < 0 and ui.curDialog == 0 and canInput() and ui.pressed and not over(r): sideFloat = false

# ---- video controls on a foldable -------------------------------------------------------------------------

var
  seekHeld = false
  seekTo = 0.0

proc clockOf(s: float): string =
  let n = max(0, int(s))
  if n >= 3600: $(n div 3600) & ":" & align($(n div 60 mod 60), 2, '0') & ":" & align($(n mod 60), 2, '0')
  else: $(n div 60) & ":" & align($(n mod 60), 2, '0')

proc videoDeck*(r: Rect; id: int) =
  ## Lower half with title, position and large buttons, while the video fills the upper half.
  let l = live(id)
  if l == nil: return
  let ink = color(240, 241, 245)
  let soft = color(240, 241, 245, 150)
  fill(r, color(12, 13, 17))
  let w = min(r.w - dp(48), dp(620))
  let x = r.x + (r.w - w) div 2
  var y = r.y + max(dp(14), (r.h - dp(210)) div 2)
  let st = style(bold = true, size = 1.1)
  say(x, y, if l.media.title.len > 0: l.media.title else: rowTitle(id), ink, st, w = w, align = 1)
  y += lineHeight(st) + dp(2)
  say(x, y, if l.media.artist.len > 0: l.media.artist else: hostOf(rowUrl(id)), soft, style(size = 0.9), w = w, align = 1)
  y += dp(34)
  let now = l.media.at + (if l.media.playing: float(ui.now - l.media.since) / 1000 else: 0.0)
  let of0 = l.media.duration
  if of0 > 1:
    let sr = rect(x, y, w, dp(30))
    let h = interact(idOfLabel("qaws", "seek"), sr, focusable = false, drags = true)
    accessNode(arSlider, "Seek", clockOf(now), id = idOfLabel("qaws", "seek"), r = sr)
    if h.dragging or h.down:
      seekHeld = true
      seekTo = clamp(float(ui.mx - x) / float(max(1, w)), 0, 1) * of0
    elif seekHeld:
      seekHeld = false
      l.media.at = seekTo
      l.media.since = ui.now
      tell(id, "media", "seek", formatFloat(seekTo, ffDecimal, 2))
    let at = clamp((if seekHeld: seekTo else: now) / of0, 0, 1)
    let cy = sr.y + sr.h div 2
    roundRect(rect(x, cy - dp(2), w, dp(4)), dpf(2), color(255, 255, 255, 50))
    roundRect(rect(x, cy - dp(2), int(float(w) * at), dp(4)), dpf(2), ink)
    disc(float(x) + float(w) * at, float(cy), dpf(if seekHeld: 9 else: 7), ink)
    y += dp(30)
    let s0 = style(size = 0.84)
    say(x, y, clockOf(if seekHeld: seekTo else: now), soft, s0)
    say(x, y, clockOf(of0), soft, s0, w = w, align = 2)
    y += dp(18)
    if l.media.playing: wakeIn(500)
  let b = dp(60)
  let cx = r.x + r.w div 2
  y += dp(4)
  template jump(d: float) =
    tell(id, "media", "seek", formatFloat(clamp(now + d, 0, max(0, of0)), ffDecimal, 2))
    l.media.at = clamp(now + d, 0, max(0, of0))
    l.media.since = ui.now
  if iconButton("deckplay", if l.media.playing: "pause" else: "play", "Play or Pause", rect(cx - b div 2, y, b, b), ink = ink, size = 30, radius = 30, on = true).clicked:
    tell(id, "media", if not l.media.here: "toggle" elif l.media.playing: "pause" else: "play")
  if of0 > 1:
    if iconButton("deckback", "undo-2", "10 Seconds Back", rect(cx - b div 2 - b - dp(12), y, b, b), ink = ink, size = 24, radius = 30).clicked: jump(-10)
    if iconButton("deckon", "redo-2", "10 Seconds Forward", rect(cx + b div 2 + dp(12), y, b, b), ink = ink, size = 24, radius = 30).clicked: jump(10)
  if iconButton("deckout", "minimize-2", "Exit Full Screen", rect(cx + b div 2 + b + dp(24), y, b, b), ink = soft, size = 21, radius = 30).clicked: tell(id, "exitfull")
  if iconButton("deckpip", "picture-in-picture-2", "Picture in Picture", rect(cx - b div 2 - 2 * b - dp(24), y, b, b), ink = soft, size = 21, radius = 30).clicked:
    tell(id, "exitfull")
    act(acPip)
