## The page's side of the window: the page in its card, its bar, a split's panes, find on page, what
## can be done with chosen words, a link's menu, the site's card, the peek, an add-on's popup, a
## video's small window.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, tables, math]
import retroui, retroui/[system, device, allow, picture]
import model, omni, answers, engine, state, look, acts, side, start, cards

var
  covered* = false                 ## something of the app's lies over the page now
  paneBar: int                     ## (the bar between two panes that is dragged: its index + 1)
  paneAt: float
  siteAnchor: Rect
  menuFor: MenuOn
  menuAt: Rect
  focusFind = false
  findShown = false
  findSent = ""                    # (what the page was last asked to look for)
  pageRects*: seq[(int, Rect)]     ## the panes on the screen this frame
  pipMove: tuple[on: bool, dx, dy: int]
  pipSizes = false
  leaves = 0                       ## (a pane asked out of its split)

proc corners(r: Rect; radius: float) =
  ## The page's corners rounded: the window's color over them (a page is a surface of the system's).
  let n = int(radius + 0.5)
  if n < 2: return
  template corner(cx, cy, x, y: int) =
    pushClip(rect(x, y, n, n))
    ring(float(cx), float(cy), radius * 1.5, radius * 0.5, groundAt(y))
    popClip()
  corner(r.x + n, r.y + n, r.x, r.y)
  corner(r.x + r.w - n, r.y + n, r.x + r.w - n, r.y)
  corner(r.x + n, r.y + r.h - n, r.x, r.y + r.h - n)
  corner(r.x + r.w - n, r.y + r.h - n, r.x + r.w - n, r.y + r.h - n)

proc toneOf(l: ptr Live): Color =
  if l != nil and l.tone.a > 0: l.tone else: pal.card

proc wallOf(l: ptr Live): Color =
  ## What a page is waited for on: its own color, unless that is a site's bright bar -- nobody wants a whole
  ## screen of it for a moment.
  result = toneOf(l)
  let spread = max(result.r, max(result.g, result.b)).int - min(result.r, min(result.g, result.b)).int
  if spread > 48 and luma(result) > 0.12: result = pal.card

proc pageBar(r: Rect; id: int; single: bool; focused = true) =
  ## The bar over a page, in the page's own color. `focused`: of a split's pages the one that is typed in,
  ## the one the sidebar speaks of: its bar is whole, the others' are pale.
  let l = live(id)
  let c = toneOf(l)
  let ink = if luma(c) > 0.4: color(24, 26, 32) else: color(244, 245, 248)
  let soft = withAlpha(ink, if focused: 190 else: 100)
  fill(r, c)
  let b = min(dp(36), r.h)
  let y = r.y + (r.h - b) div 2
  let k = $id
  var left = r.x + dp(6)
  var right = r.x + r.w - dp(6)
  template atStart(): Rect = (let q = rtl(rect(left, y, b, b), r); left += b; q)
  template atEnd(): Rect = (right -= b; rtl(rect(right, y, b, b), r))
  if single and not railNow and not phoneNow:
    # (the sidebar gone: one press and it is beside the page again -- over it where there is no room)
    if iconButton("bside" & k, (if prefs.right != arabic: "panel-right" else: "panel-left"), "Show the Sidebar", atStart(), ink = soft).clicked: act(acSide)
  let br = atStart()
  let bk = iconButton("bback" & k, if arabic: "arrow-right" else: "arrow-left", "Back", br, ink = soft, enabled = l != nil and l.canBack)
  if bk.held: openPast(id, br.x, br.y + br.h)
  elif bk.clicked: tell(id, "back")
  if single or r.w > dp(420):
    if iconButton("bfwd" & k, if arabic: "arrow-left" else: "arrow-right", "Forward", atStart(), ink = soft, enabled = l != nil and l.canForward).clicked: tell(id, "forward")
    if iconButton("brel" & k, if l != nil and l.loading: "x" else: "rotate-cw", "Reload", atStart(), ink = soft).clicked:
      if l != nil and l.loading: tell(id, "halt") else: tell(id, "reload", "0")
  if not single:
    if iconButton("bx" & k, "x", "Leave the Split", atEnd(), ink = soft, size = 16).clicked:
      leaves = id                          # (once the panes are drawn: they are of the split as it is)
  let tune = atEnd()
  if iconButton("bsite" & k, "sliders-horizontal", "This Site", tune, ink = soft, on = siteCard and activeId() == id).clicked:
    if activeId() != id: show(id)
    siteCard = not siteCard
    siteAnchor = tune
  if single:
    # (the add-ons' own buttons, as many as there is room for)
    var n = 0
    for e, x in buttons:
      if not x.on or n >= clamp((r.w - dp(560)) div b, 0, 6): continue
      inc n
      let q = atEnd()
      let hit = iconButton("ext" & e, "", x.title, q, ink = soft)
      let s = dp(20)
      let ir = rect(q.x + (b - s) div 2, q.y + (b - s) div 2, s, s)
      let pic = if x.icon.len > 0: pictureBitmap(x.icon, s, s) else: nil
      if pic != nil: drawBitmap(ir, pic) else: icon("puzzle", q.x + b div 2, q.y + b div 2, dp(18), soft)
      if x.badge.len > 0:
        let st = style(bold = true, size = 0.66)
        let w = max(dp(14), textWidth(x.badge, st) + dp(6))
        let br = rect(q.x + b - w + dp(2), q.y + dp(1), w, dp(14))
        roundRect(br, dpf(7), if x.back.a > 0: x.back else: pal.accent)
        text(br.x + (w - textWidth(x.badge, st)) div 2, midY(br, st), x.badge, color(255, 255, 255), st)
      if hit.clicked:
        siteAnchor = q
        ask("ext.click", e, "t" & $id)
    for (kind, name, glyph) in PageTools:
      if name in prefs.tools:
        if iconButton("btool" & name & k, glyph, name, atEnd(), ink = soft).clicked:
          if activeId() != id: show(id)
          act(kind)
    if l != nil and l.article and "Reader" notin prefs.tools:
      if iconButton("bread" & k, "book-open", "Reader", atEnd(), ink = soft).clicked: startReader()
    if l != nil and l.offered and l.lang != l.langTo:
      if iconButton("blang" & k, "languages", "Translate Page", atEnd(), ink = soft).clicked: act(acTranslate)
  # its address in the middle
  let u = rowUrl(id)
  let h0 = placeOf(u)
  let words = if u.startsWith("moz-extension:"): tr("Add-on") elif h0.len > 0: h0 else: tr("New Tab")
  let bad = l != nil and l.security in {seOpen, seBroken} and u.startsWith("http")
  let room = max(dp(40), right - left - dp(16))
  let pillW = min(room, textWidth(words, style(bold = true)) + dp(if bad: 58 else: 36))
  var px = r.x + (r.w - pillW) div 2
  let lo = left
  px = clamp(px, lo + dp(8), max(lo + dp(8), lo + dp(8) + room - pillW))
  let pr = rect(px, r.y + dp(5), pillW, r.h - dp(10))
  let h = control(idOfLabel("qaws:baraddr", k), pr, arButton, words, focusable = false)
  if h.down or (h.hover and canHover()): roundRect(pr, dpf(10), withAlpha(ink, if h.down: 34 else: 18))
  if bad: icon("lock-open", pr.x + dp(18), pr.y + pr.h div 2, dp(15), ink)
  let st = style(bold = focused and not single)
  say(pr.x + dp(if bad: 34 else: 12), midY(pr, st), endOf(words, pr.w - dp(if bad: 42 else: 24), st), (if focused: ink else: withAlpha(ink, 130)), st, w = pr.w - dp(if bad: 42 else: 24), align = 1)
  if focused and not single: roundRect(rect(pr.x + dp(12), r.y + r.h - dp(4), pr.w - dp(24), dp(3)), dpf(1.5), pal.accent)
  if h.clicked:
    if activeId() != id: show(id)
    startBar(u, id)
  if l != nil and l.loading:
    let p = animated(float(max(8, l.progress)) / 100, 300, k)
    let w = int(float(r.w) * p)
    fill(rect(r.x, r.y + r.h - dp(2), w, dp(2)), pal.accent)

proc page(r: Rect; id: int; focused, single, bar: bool; clear: bool) =
  ## Tab `id` in its card.
  let l = live(id)
  let rad = dpf(12)
  let bh = if bar: dp(44) else: 0
  if bar: pageBar(rect(r.x, r.y, r.w, bh), id, single, focused)
  let pr = rect(r.x, r.y + bh, r.w, r.h - bh)
  if l == nil or l.gone:
    fill(pr, pal.card)
    if l != nil and l.gone:
      pushFrame(rect(pr.x + (pr.w - dp(320)) div 2, pr.y + pr.h div 3, dp(320), 0))
      emptyState("", tr("This page stopped working"), h = dp(90), detail = tr("Its part of the browser closed. Your other tabs are fine."))
      if button("Load It Again", accent = true, isDefault = focused, w = dp(320), h = dp(44)): wake(id)
      discard popFrame()
  elif pip.id == id:
    # (its video is in the small window, its page with it)
    fill(pr, pal.card)
    pushFrame(rect(pr.x + (pr.w - dp(320)) div 2, pr.y + pr.h div 3, dp(320), 0))
    emptyState("", tr("Its video is in the small window"), h = dp(70))
    if button("Bring It Back", w = dp(320), h = dp(44)): endPip()
    discard popFrame()
  else:
    pageRects.add (id, pr)
    drawPage(id, pr, clear, less = if offer.on and offer.tab == id and offerBar.w > 0: max(0, pr.y + pr.h - offerBar.y) else: 0)
    let much = covers(id)
    if much > 0 and l.pic.w > 0 and abs(l.pic.w * pr.h - l.pic.h * pr.w) * 4 < l.pic.w * pr.h:
      # (as it was last seen, till it is there again: as wide as the page, from its top. One of another shape --
      # the screen turned since -- would show it as it is not)
      if much == 255: fill(pr, wallOf(l))
      pushClip(pr)
      drawBitmapFaded(rect(pr.x, pr.y, pr.w, pr.w * l.pic.h div l.pic.w), l.pic, much)
      popClip()
      if not l.painted and l.loading and not bar and pageFoot == 0:
        let p = animated(float(max(8, l.progress)) / 100, 300, "qaws:waking" & $id)
        fill(rect(pr.x, pr.y, int(float(pr.w) * p), dp(2)), pal.accent)
    elif blankNow(id):
      fill(pr, wallOf(l))
      wakeIn(16)
    elif not l.painted:
      # (its first picture not there yet: the page's own color, not a flash of black)
      fill(pr, wallOf(l))
      if l.loading and ui.now - l.shownAt >= 0:
        spin(pr.x + pr.w div 2, pr.y + pr.h div 2, dp(28), withAlpha(if luma(wallOf(l)) > 0.4: color(0, 0, 0) else: color(255, 255, 255), 120))
  # (a phone's page goes to the screen's edges: rounded where the bar begins, and under the status bar)
  corners(if pageFoot > 0 and single: rect(r.x, r.y, r.w, r.h - pageFoot) else: r, rad)
  if not focused and not single:
    # (a split's other pages stand back a little, their bars with them: one color, page and bar)
    fill(r, withAlpha(if pal.dark: color(0, 0, 0) else: color(60, 64, 76), if pal.dark: 38 else: 26))
  if focused and not single:
    # (the pane the keys go to)
    roundFrame(r, rad, dpf(3), pal.accent, smooth = false)

proc drawPages*(r: Rect; bar: bool) =
  ## The tabs on the screen in `r`: one, or a split's.
  if leaves != 0:
    m.leaveSplit(leaves)
    leaves = 0
    changed()
  pageRects.setLen(0)
  pageDrop = r
  let ps = panes()
  if ps.len == 0:
    startPage(r)
    return
  for id in ps:
    # (each that is to be seen is there: a split's other pages too, as the app begins)
    let l = live(id)
    if l == nil or (l.asleep and not l.gone): wake(id)
  let clear = not covered
  if ps.len == 1:
    page(r, ps[0], true, true, bar, clear)
    return
  let s = m.splitOf(ps[0])
  # (on a phone held upright one over the other, however they were put)
  let down = m.splits[s].down or (phoneNow and r.h > r.w)
  # (a folding phone half open: two panes part where it does)
  let fold = foldState()
  let hx = if rightToLeft(): ui.w - fold.hinge.x - fold.hinge.w else: fold.hinge.x
  let atHinge = fold.separating and ps.len == 2 and not down and fold.hinge.h > fold.hinge.w and hx > r.x + dp(160) and hx < r.x + r.w - dp(160)
  let gap = if atHinge: max(dp(10), fold.hinge.w + dp(8)) else: dp(10)
  let room = (if down: r.h else: r.w) - gap * (ps.len - 1)
  # (the page keeps its size while the bar between is dragged: it is laid out anew once, let go)
  var at = 0
  for i, id in ps:
    let n = if i == ps.high: room - at elif atHinge: hx + fold.hinge.w div 2 - gap div 2 - r.x else: int(float(room) * m.splits[s].parts[i])
    let o = at + i * gap
    let pr = if down: rect(r.x, r.y + o, r.w, n) else: rtl(rect(r.x + o, r.y, n, r.h), r)
    page(pr, id, activeId() == id, false, true, clear)
    # (a press on a pane gives it the keys)
    if ui.pressed and mouseIn(pr) and activeId() != id and canInput() and not covered:
      m.cur.active = id
      lastFocus = id
      changed()
    at += n
  at = 0
  if atHinge: return                   # (the hinge is the bar between them)
  for i in 0 ..< ps.high:
    at += int(float(room) * m.splits[s].parts[i])
    let o = at + i * gap
    let br = if down: rect(r.x, r.y + o - dp(4), r.w, gap + dp(8)) else: rtl(rect(r.x + o - dp(4), r.y, gap + dp(8), r.h), r)
    withId(1000 + i):
      let id = idOf("divider")
      let h = interact(id, br, focusable = false, drags = true)
      if (h.hover or h.dragging) and canHover(): ui.cursor = (if down: curSizeNS else: curSizeWE)
      let c = withAlpha(pal.ink, if h.dragging: 150 elif h.hover: 100 else: 46)
      var mx = br.x + br.w div 2
      var my = br.y + br.h div 2
      if h.dragging:
        paneBar = i + 1
        let total = m.splits[s].parts[i] + m.splits[s].parts[i + 1]
        let start = if down: float(r.y + o - at) + float(at) * 1 else: 0.0
        discard start
        let d = (if down: h.y - h.startY else: (h.x - h.startX))
        var p = m.splits[s].parts[i] + float(d) / float(room)
        p = clamp(p, 0.16, total - 0.16)
        if abs(p - total / 2) < 0.02: p = total / 2          # (it stops at the middle)
        paneAt = p
        let dd = int((p - m.splits[s].parts[i]) * float(room))
        if down: my += dd else: mx += (dd)
        # (where it will be)
        if down: roundRect(rect(r.x, my - dp(2), r.w, dp(4)), dpf(2), pal.accent)
        else: roundRect(rect(mx - dp(2), r.y, dp(4), r.h), dpf(2), pal.accent)
      elif paneBar == i + 1 and not ui.mouseDown:
        let total = m.splits[s].parts[i] + m.splits[s].parts[i + 1]
        m.splits[s].parts[i] = paneAt
        m.splits[s].parts[i + 1] = total - paneAt
        paneBar = 0
        changed()
      if h.clicked and ui.clicks == 2:
        let total = m.splits[s].parts[i] + m.splits[s].parts[i + 1]
        m.splits[s].parts[i] = total / 2
        m.splits[s].parts[i + 1] = total / 2
        changed()
      if down: roundRect(rect(mx - dp(14), my - dp(1), dp(28), dp(3)), dpf(1.5), c)
      else: roundRect(rect(mx - dp(1), my - dp(14), dp(3), dp(28)), dpf(1.5), c)

# ---- over the page ------------------------------------------------------------------------------------

proc drawFind*(area: Rect) =
  ## Find on page, at the page's upper end.
  if not finding or onTop != pnNone:
    finding = false
    findShown = false
    return
  if not findShown:
    findShown = true
    findSent = findText
    focusFind = true
  let a = activeId()
  let l = live(a)
  if l == nil:
    finding = false
    return
  let w = min(dp(380), area.w - dp(24))
  var r = rtl(rect(area.x + area.w - w - dp(12), area.y + dp(12), w, dp(50)), area)
  if phoneNow:
    # (over the keyboard, or the bar)
    let kb = keyboardRect()
    r = rect((ui.w - w) div 2, (if kb.h > 0: kb.y else: area.y + area.h) - dp(60), w, dp(50))
  beginFloating(r)
  floating(r, 16)
  let b = dp(34)
  var right = r.x + r.w - dp(8)
  template ender(): Rect = (right -= b; rtl(rect(right, r.y + (r.h - b) div 2, b, b), r))
  if iconButton("findx", "x", "Close", ender(), ink = pal.soft).clicked or (ui.focus != 0 and keyHit(KeyEsc)):
    finding = false
    tell(a, "find", "", "1")
  let nx = iconButton("findn", "chevron-down", "Next", ender(), enabled = l.findOf > 0)
  let pv = iconButton("findp", "chevron-up", "Previous", ender(), enabled = l.findOf > 0)
  let st = style(size = 0.9)
  let count = if findSent.len == 0: "" elif l.findOf > 0: $l.findAt & "/" & $l.findOf else: "0"
  let cw = max(dp(34), textWidth(count, st) + dp(10))
  let fw = right - r.x - dp(12) - cw
  pushFrame(rect(r.x + dp(10), r.y + dp(6), fw, 0))
  styled(fieldStyle, ControlStyle(face: paint(pal.card, pal.card), selected: paint(pal.card, pal.card), ink: pal.ink, radius: 10)):
    discard edit(findText, w = fw, h = dp(38), hint = tr("Find on page"))
  let fid = ui.lastId
  # (letter for letter, the word the keyboard still holds with it; that word done, nothing new is looked for)
  let seek = withWord(findText)
  if seek != findSent:
    findSent = seek
    tell(a, "find", seek, "1")
  if focusFind:
    ui.focus = fid
    focusFind = false
  if ui.focus == fid and keyHit(KeyEnter): tell(a, "find", seek, if ShiftPressed in ui.mods: "0" else: "1")
  discard popFrame()
  say(r.x + dp(12) + fw, midY(r, st), count, pal.soft, st, w = cw, align = 1)
  if nx.clicked: tell(a, "find", seek, "1")
  if pv.clicked: tell(a, "find", seek, "0")
  endFloating()

proc inPage(r: Rect; x, w: int): int =
  ## Where the page's own `x` is in the window (a page is never mirrored, the window is in Arabic).
  if arabic: r.x + r.w - x - w else: r.x + x

proc drawSelection*() =
  ## What can be done with the words chosen in a page, over them.
  selBar = Rect()
  if not sel.on or barOpen or asks.len > 0: return
  var pr = Rect()
  for (id, r) in pageRects:
    if id == sel.id: pr = r
  if pr.w == 0: return
  pr.h -= pageFoot
  var items: seq[(string, string)]
  template add0(a, words: string) =
    if a in sel.can: items.add (a, words)
  add0("CUT", "Cut")
  add0("COPY", "Copy")
  add0("PASTE", "Paste")
  add0("SELECT_ALL", "Select All")
  let words = sel.text.strip
  # (an address written in plain words is as good as a link)
  let isUrl = words.len < 2000 and looksLikeUrl(words.strip(leading = false, chars = {'.', ',', ';', ')'})) and '.' in words
  if isUrl:
    items.add ("open", "Open")
    items.add ("peek", "Peek")
  if words.len > 0 and not sel.editable:
    if not isUrl: items.add ("search", "Search")
    items.add ("note", "Add to Note")
    items.add ("ask", "Ask")
    if words.len >= 12: items.add ("quote", "Picture")
    items.add ("share", "Share")
  if items.len == 0: return
  let st = style(bold = true, size = 0.95)
  # (in one line, or as many as the page's width asks for)
  let most = pr.w - dp(20)
  var w, line = dp(8)
  var lines = 1
  for (_, s) in items:
    let bw = textWidth(tr(s), st) + dp(26)
    if line + bw > most and line > dp(8):
      inc lines
      line = dp(8)
    line += bw
    w = max(w, line)
  let h = lines * dp(38) + dp(6)
  let k = max(1, pxScale)
  let sr = rect(inPage(pr, sel.r.x div k, sel.r.w div k), pr.y + sel.r.y div k, sel.r.w div k, sel.r.h div k)
  var y = sr.y - h - dp(12)
  if y < pr.y + dp(6): y = min(sr.y + sr.h + dp(34), pr.y + pr.h - h - dp(8))
  let r = rect(clamp(sr.x + sr.w div 2 - w div 2, pr.x + dp(6), max(pr.x + dp(6), pr.x + pr.w - w - dp(6))), max(y, pr.y + dp(6)), w, h)
  selBar = r
  beginFloating(r)
  floating(r, 14)
  var x = r.x + dp(4)
  var ly = r.y + dp(3)
  for (a, s0) in items:
    let s = tr(s0)
    let bw = textWidth(s, st) + dp(26)
    if x + bw > r.x + r.w and x > r.x + dp(4): (x, ly) = (r.x + dp(4), ly + dp(38))
    let br = rect(x, ly, bw, dp(38))
    let hit = control(idOfLabel("qaws:sel", a), br, arButton, s0, focusable = false)
    if hit.down or (hit.hover and canHover()): roundRect(br, dpf(10), onGround(if hit.down: 34 else: 16))
    text(x + dp(13), midY(br, st), s, pal.ink, st)
    if hit.clicked or hit.held:           # (a slow finger means the same as a quick one)
      case a
      of "open":
        newTab(toUrl(words.strip(leading = false, chars = {'.', ',', ';', ')'})), under = max(0, sel.id))
        sel.on = false
      of "peek":
        openPeek(toUrl(words.strip(leading = false, chars = {'.', ',', ';', ')'})), from0 = max(0, sel.id))
        sel.on = false
      of "quote":
        quoteCard(sel.text)
        sel.on = false
      of "search":
        newTab(searchUrl(Engines[prefs.engine], sel.text), under = max(0, sel.id))
        sel.on = false
      of "note":
        addToNote(sel.text)
        sel.on = false
      of "ask":
        askAbout(sel.text)
        sel.on = false
      of "share":
        discard share(text = sel.text)
        sel.on = false
      else:
        # (the words are here already: put on the clipboard at once, whatever the engine makes of it. It adds how
        # they look, for an app that takes that)
        if a in ["COPY", "CUT"] and sel.text.len > 0:
          putClipboardText(sel.text)
          tell2("Copied")
        tell(sel.id, "selection", a)
        giveKeys(sel.id)                  # (the page goes on with the keyboard: a press here took it)
        if a != "SELECT_ALL": sel.on = false
    x += bw
  endFloating()
  if sel.goes and not ui.mouseDown: sel.on = false

proc fillIn(i: int) =
  answer(offer.id, %*{"ok": true, "at": i})
  offer.on = false
  giveKeys(offer.tab)

proc shutOffer(forNow = false) =
  ## The offer away, and none more on this page (`forNow`: till the next box written in).
  answer(offer.id, %*{"ok": false})
  if not forNow and offer.tab notin offerShut: offerShut.add offer.tab
  offer.on = false

proc drawOffer*() =
  ## The kept sign-ins that fit the box being written in, at the page's foot, over the keyboard. The page keeps
  ## the keyboard meanwhile: another name, a new password are typed as if this was not here.
  let was = offerBar
  offerBar = Rect()
  if not offer.on: return
  if offer.goneAt > 0:
    if ui.now - offer.goneAt > 260 and not (ui.mouseDown and mouseIn(was)):
      offer.on = false
      return
    wakeIn(270)
  if barOpen or asks.len > 0 or onTop != pnNone or finding: return
  var pr = Rect()
  for (id, r) in pageRects:
    if id == offer.tab: pr = r
  if pr.w == 0:
    shutOffer(forNow = true)
    return
  # (something else of the app's pressed: the page has lost the keyboard for good, and its offer goes)
  # (`over`: the bar itself is a window of its own, over which nothing here counts as pressed)
  if ui.pressed and was.w > 0 and not over(was) and underHasKeys().len == 0 and defined(android):
    shutOffer(forNow = true)
    return
  let st = style(bold = true, size = 0.95)
  let bh = dp(36)
  let ends = 2 * bh + dp(16)                      # (the key at its start, the way out at its end)
  let most = min(dp(560), pr.w - dp(16))
  var ws: seq[int]
  var used = 0
  for u in offer.users:
    let w = min(textWidth(if u.len > 0: u else: tr("No name"), st) + dp(30), most - ends - (if offer.users.len > 1: dp(52) else: 0))
    if used + w + dp(6) > most - ends - (if ws.len < offer.users.high: dp(52) else: 0): break
    ws.add w
    used += w + dp(6)
  let rest = offer.users.len - ws.len
  if rest > 0: used += dp(52)
  let w = ends + used
  let t = animated(1.0, 140, "qaws:offer:" & $offer.at, start = 0)
  let h = bh + dp(12)
  # (on a wide page at its corner: a form is most often in the middle)
  let x0 = if pr.w > w + dp(380): (if arabic: pr.x + dp(10) else: pr.x + pr.w - w - dp(10)) else: pr.x + (pr.w - w) div 2
  let r = rect(x0, pr.y + pr.h - pageFoot - h - dp(8) + int((1 - t) * dpf(16)), w, h)
  offerBar = rect(r.x, pr.y + pr.h - pageFoot - h - dp(8), w, h)
  if offerBar != was: ui.redraw = true                      # (the page's touch panel ends above it)
  # (a press here leaves the keyboard with the page: the box written in stays the one that is filled)
  beginKeepsKeys()
  beginFloating(r)
  floating(r, float(h) / 2 / dpf(1))
  var x = r.x + dp(6)
  let y = r.y + dp(6)
  template next(wide: int): Rect = (let q = rtl(rect(x, y, wide, bh), r); x += wide; q)
  var pick = -1
  if iconButton("offerall", (if offer.places: "contact" else: "key-round"), (if offer.places: "Addresses" else: "Passwords"), next(bh), ink = pal.soft).clicked:
    keptPart = ord(offer.places)
    shutOffer(forNow = true)
    openLib(ltPasswords)
  x += dp(4)
  for i, u in offer.users:
    if i >= ws.len: break
    let q = next(ws[i])
    x += dp(6)
    let words = if u.len > 0: u else: tr("No name")
    let hit = control(idOfLabel("qaws:offer", $i & u), q, arButton, tr("Fill In") & " " & words, focusable = false)
    roundRect(q, dpf(18), withAlpha(pal.accent, (if pal.dark: 70 else: 34) + (if hit.down: 50 elif hit.hover and canHover(): 20 else: 0)))
    say(q.x + dp(15), midY(q, st), words, pal.ink, st, w = q.w - dp(28))
    if hit.clicked or hit.held: pick = i
  if rest > 0:
    let q = next(dp(46))
    x += dp(6)
    let hit = control(idOfLabel("qaws", "offermore"), q, arButton, tr("More"), focusable = false)
    roundRect(q, dpf(18), onGround(if hit.down: 40 else: 18))
    say(q.x, midY(q, st), "+" & $rest, pal.ink, st, w = q.w, align = 1)
    if hit.clicked or hit.held: openPopupMenu("qaws:offer", q.x, q.y)
  if iconButton("offerx", "x", "Close", next(bh), ink = pal.soft).clicked:
    let id = offer.tab
    shutOffer()
    giveKeys(id)
  endFloating()
  popupMenu "qaws:offer":
    for i, u in offer.users:
      if i >= ws.len and menuItem(if u.len > 0: u else: tr("No name")): pick = i
  endKeepsKeys()
  if pick >= 0 and offer.on: fillIn(pick)

proc pageMenus*() =
  ## A link's or a picture's menu, where it was pressed.
  if pageMenu.id != 0:
    menuFor = pageMenu
    pageMenu = MenuOn()
    for (id, r) in pageRects:
      if id == menuFor.id:
        let k = max(1, pxScale)
        openPopupMenu("qaws:page", inPage(r, menuFor.x div k, 0), r.y + menuFor.y div k)
    if menuFor.id == peeked.id and peeked.open: openPopupMenu("qaws:page", ui.w div 2, ui.h div 2)
  popupMenu "qaws:page":
    let l = menuFor.link
    let from0 = max(0, menuFor.id)
    if l.len > 0:
      if menuItem("Open in New Tab"):
        newTab(l, front = false, under = from0)
        tell2("Opened behind this one")
      if menuItem("Peek"): openPeek(l, from0 = from0)
      if menuItem("Open Side by Side", enabled = activeId() > 0):
        let a = activeId()
        let n = newTab(l, front = false, under = from0)
        askSplit(a, n)
      submenu "Open in Space":
        for i in 0 ..< m.spaces.len:
          if i != m.at and menuItem(m.spaces[i].name): newTab(l, space = i)
        if menuItem("Private"):
          newPrivate()
          barOpen = false
          newTab(l)
      menuSeparator()
      if menuItem("Copy Link"):
        putClipboardText(l)
        tell2("Link copied")
      if menuFor.text.len > 0 and menuItem("Copy the Link's Words"): putClipboardText(menuFor.text)
      if menuItem("Copy Link as Markdown"):
        putClipboardText("[" & (if menuFor.text.len > 0: menuFor.text.multiReplace(("[", "("), ("]", ")"), ("\n", " ")) else: hostOf(l)) & "](" & l & ")")
        tell2("Link copied")
      if menuItem("Share Link"): discard share(url = l)
      if menuItem("Download Link"): ask("fetch", l, if m.cur.private: "1" else: "0")
    if menuFor.src.len > 0:
      if l.len > 0: menuSeparator()
      let k = clamp(menuFor.kind - 1, 0, 2)
      if menuItem(["Open Picture in New Tab", "Open Video in New Tab", "Open Sound in New Tab"][k]): newTab(menuFor.src, under = from0)
      if menuItem(["Save Picture", "Save Video", "Save Sound"][k]): ask("fetch", menuFor.src, if m.cur.private: "1" else: "0")
      if menuItem(["Copy Picture's Address", "Copy Video's Address", "Copy Sound's Address"][k]): putClipboardText(menuFor.src)
      if menuFor.kind == 1 and menuItem("Search for This Picture"):
        newTab("https://lens.google.com/uploadbyurl?url=" & searchUrl(Engine(url: "%s"), menuFor.src), under = from0)

proc rowSwitch(title: string; on: bool; key: string; glyph: string): bool =
  ## A line of the site's card with a switch; true when it is pressed.
  let r = place(0, dp(44), fill = true)
  let h = control(idOfLabel("qaws:site", key), r, arCheckBox, title, checked = on, focusable = false)
  if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(10), onGround(if pressSeen(h): 24 else: 12))
  icon(glyph, rtl(rect(r.x + dp(8), r.y, dp(20), r.h), r).x + dp(10), r.y + r.h div 2, dp(18), pal.ink)
  let w = dp(42)
  let sr = rtl(rect(r.x + r.w - w - dp(8), r.y + (r.h - dp(24)) div 2, w, dp(24)), r)
  let t = animated(if on: 1.0 else: 0.0, 140, key)
  roundRect(sr, dpf(12), mixColor(mixColor(pal.card, pal.ink, 0.2), pal.accent, t))
  let k = t
  disc(float(sr.x) + dpf(12) + k * dpf(18), float(sr.y) + dpf(12), dpf(9), color(255, 255, 255))
  say(r.x + dp(40), midY(r), tr(title), pal.ink, w = r.w - w - dp(64))
  h.clicked

proc rowPress(title, glyph, key: string; more = ""): bool =
  let r = place(0, dp(44), fill = true)
  let h = control(idOfLabel("qaws:site", key), r, arButton, title, focusable = false)
  if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(10), onGround(if pressSeen(h): 24 else: 12))
  icon(glyph, rtl(rect(r.x + dp(8), r.y, dp(20), r.h), r).x + dp(10), r.y + r.h div 2, dp(18), pal.ink)
  let mw = if more.len > 0: min(r.w div 2, textWidth(more, style(size = 0.9)) + dp(12)) else: 0
  say(r.x + dp(40), midY(r), tr(title), pal.ink, w = r.w - dp(48) - mw)
  if mw > 0: say(r.x + r.w - mw - dp(4), midY(r, style(size = 0.9)), more, pal.soft, style(size = 0.9), w = mw - dp(4), align = 2)
  h.clicked

var transTo = ""
var cardBy = 0                     # (the card drawn down by a finger, on a phone)
var cardHeld = false
var langsAsked = 0

var cardDrawn = -9                # (the frame it was last drawn in)

proc permWords(what, third: string): (string, string) =
  ## (what a site may, its icon)
  case what
  of "place": ("Location", "map-pin")
  of "notify": ("Notifications", "bell")
  of "vr": ("Virtual Reality", "eye")
  of "storage": (tr("Cookies of") & " " & third, "cookie")
  of "device": ("Apps on This Device", "smartphone")
  else: ("Devices on Your Network", "house")

proc drawSiteCard*(area: Rect; anchor: Rect) =
  ## The site's own card: how safe it is, what is kept out, and what this page can be told.
  if not siteCard: return
  let a = activeId()
  let l = live(a)
  let u = rowUrl(a)
  if a == 0 or l == nil or onTop != pnNone:
    siteCard = false
    return
  let host = hostOf(u)
  if ui.frameNo - cardDrawn > 1:
    # (opened: what the site may is asked of the engine)
    sitePerms.l.setLen(0)
    if host.len > 0: tell(a, "perms")
  cardDrawn = ui.frameNo
  # (a phone: a sheet at the window's foot)
  let low = phoneNow
  let w = if low: min(ui.w, dp(560)) else: dp(340)
  let st = addr state(idOfLabel("qaws", "sitecard"))
  let h = min(max(dp(200), st.aux + (if low: ui.safe.bottom + dp(12) else: 0)), ui.h - ui.safe.top - dp(24))
  var x = if anchor.w > 0: anchor.x + anchor.w - w else: area.x
  x = clamp(x, dp(10), ui.w - w - dp(10))
  var y = if anchor.w > 0: anchor.y + anchor.h + dp(8) else: area.y
  y = clamp(y, ui.safe.top + dp(8), max(ui.safe.top + dp(8), ui.h - h - dp(12)))
  let t = if prefs.motion and low: animated(1.0, 200, "qaws:sitecard", start = 0) else: 1.0
  let r = if low: rect((ui.w - w) div 2, ui.h - h + cardBy + int(float(h) * (1 - t)), w, h) else: clearOfFold(rect(x, y, w, h))
  beginFloating(if low: rect(0, 0, ui.w, ui.h) else: r)
  if low: fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 120 else: 70) * t)))
  notePlaced(r)
  if low: sheet(r) else: floating(r, 20)
  if low and grip("site", r, cardBy, cardHeld, high = dp(72)):
    siteCard = false
    cardBy = 0
  let top = if low: dp(18) else: dp(6)
  pushFrame(rect(r.x + dp(12), r.y + top, r.w - dp(24), 0))
  beginScroll(r.h - top - (if low: ui.safe.bottom else: dp(6)), "qaws:sitecard", framed = false)
  let y0 = layoutY()
  # the site
  block:
    let q = place(0, dp(56), fill = true)
    withRow(m, a, row): drawSite(row.url, row.icon, rtl(rect(q.x + dp(6), q.y + dp(14), dp(28), dp(28)), q))
    let tx = q.x + dp(46)
    say(tx, q.y + dp(8), if host.len > 0: host else: u, pal.ink, style(bold = true, size = 1.05), w = q.w - dp(52))
    let (words, c) = case l.security
                     of seSafe: (tr("Secure connection"), pal.soft)
                     of seOpen: (tr("Not secure"), badColor())
                     of seBroken: (tr("Its certificate cannot be trusted"), badColor())
                     else: ("", pal.soft)
    # (and how fast it was: the first picture of it, all of it)
    proc sec(ms: int): string = formatFloat(float(ms) / 1000, ffDecimal, 2)
    let quickly = if l.took.done > 0: sec(l.took.seen) & " / " & sec(l.took.done) & " s" else: ""
    let st = style(size = 0.9)
    let y1 = q.y + dp(8) + lineHeight(style(size = 1.05))
    let wide = if words.len > 0: textWidth(words, st) + dp(12) else: 0
    if words.len > 0: say(tx, y1, words, c, st, w = q.w - dp(52))
    if quickly.len > 0 and wide < q.w - dp(130):
      say(tx + q.w - dp(56) - textWidth(quickly, st), y1, quickly, pal.soft, st, w = textWidth(quickly, st) + dp(4))
  # the page's size
  block:
    let q = place(0, dp(48), fill = true)
    let z = zoomOf(a)
    let bw = dp(48)
    let zr = rect(q.x + dp(6), q.y + dp(3), q.w - dp(12), dp(42))
    roundRect(zr, dpf(12), onGround(14))
    if iconButton("zout", "", "Smaller", rtl(rect(zr.x, zr.y, bw, zr.h), zr)).clicked: zoomBy(-10)
    let mr = rtl(rect(zr.x, zr.y, bw, zr.h), zr)
    fill(rect(mr.x + mr.w div 2 - dp(6), mr.y + mr.h div 2, dp(12), max(1, dp(2))), pal.ink)
    if iconButton("zin", "plus", "Larger", rtl(rect(zr.x + zr.w - bw, zr.y, bw, zr.h), zr)).clicked: zoomBy(10)
    let zh = control(idOfLabel("qaws:site", "zoom"), rect(zr.x + bw, zr.y, zr.w - 2 * bw, zr.h), arButton, "Zoom to 100%", focusable = false)
    say(zr.x + bw, midY(zr), $z & "%", pal.ink, w = zr.w - 2 * bw, align = 1)
    if zh.clicked: zoomBy(0, 100)
  # what can be done with the page: twenty things, a press each
  block:
    let th = dp(62)
    let q = place(0, CardTools div 4 * th + dp(6), fill = true)
    let tw = q.w div 4
    let st = style(size = 0.84)
    for i in 0 ..< CardTools:
      let (k, name, glyph) = PageTools[i]
      let c = rtl(rect(q.x + (i mod 4) * tw, q.y + dp(4) + (i div 4) * th, tw, th), q)
      let hit = control(idOfLabel("qaws:tile", name), c, arButton, name, focusable = false)
      if pressSeen(hit) or (hit.hover and canHover()): roundRect(inset(c, dp(2)), dpf(12), onGround(if pressSeen(hit): 24 else: 12))
      icon(glyph, c.x + c.w div 2, c.y + dp(22), dp(20), if k == acNotes and noteHere() > 0: pal.accent else: pal.ink)
      let words = tr(name)
      let ww = min(textWidth(words, st), c.w - dp(4))
      say(c.x + (c.w - ww) div 2, c.y + dp(38), words, pal.soft, st, w = ww + dp(2))
      if hit.clicked:
        siteCard = false
        if k == acNotes: openNotes(noteHere()) else: act(k)
  # the add-ons' own buttons: a phone's bar has no room for them
  if phoneNow:
    var l: seq[string]
    for e, x in buttons:
      if x.on: l.add e
    if l.len > 0:
      let q = place(0, dp(50), fill = true)
      let b = min(dp(48), q.w div l.len)
      for i, e in l:
        let x = buttons[e]
        let c = rtl(rect(q.x + dp(4) + i * b, q.y + dp(3), b, dp(44)), q)
        let hit = iconButton("cardext" & e, "", x.title, c)
        let s = dp(24)
        let ir = rect(c.x + (b - s) div 2, c.y + (c.h - s) div 2, s, s)
        let pic = if x.icon.len > 0: pictureBitmap(x.icon, s, s) else: nil
        if pic != nil: drawBitmap(ir, pic) else: icon("puzzle", c.x + b div 2, c.y + c.h div 2, dp(20), pal.soft)
        if x.badge.len > 0:
          let bs = style(bold = true, size = 0.62)
          let bw = max(dp(14), textWidth(x.badge, bs) + dp(6))
          let br = rect(ir.x + s - dp(4), ir.y - dp(6), bw, dp(14))
          roundRect(br, dpf(7), if x.back.a > 0: x.back else: pal.accent)
          text(br.x + (bw - textWidth(x.badge, bs)) div 2, midY(br, bs), x.badge, color(255, 255, 255), bs)
        if hit.clicked:
          siteCard = false
          siteAnchor = c
          ask("ext.click", e, "t" & $a)
  if host.len > 0:
    let on = host notin prefs.spared
    if rowSwitch("Keep Ads and Trackers Out", on and (prefs.ads or prefs.tracking > 0), "ads", if on: "shield-check" else: "shield-off"): spare(host, on)
    if on and l.kept > 0: label(trn(l.kept, "{n} kept out of this page", "{n} kept out of this page"), color = pal.soft)
  if sitePerms.id == a:
    # (what it was allowed or refused: one said in haste is not for ever)
    for i, p in sitePerms.l.mpairs:
      let (name, glyph) = permWords(p.what, p.third)
      if rowSwitch(name, p.on, "perm" & $i, glyph):
        p.on = not p.on
        tell(a, "perm", $i, if p.on: "1" else: "0")
        tell2("It counts from the next time the page loads", proc () = tell(a, "reload", "0"), "Reload")
  if host.len > 0 and rowSwitch("Desktop Site", isDesktop(a), "desk", "monitor"): setDesktop(a, not isDesktop(a))
  if host.len > 0 and rowPress((if seenWhat(host) == SeenOwn: "Open as Another Browser" else: "Opened as"), "globe", "seen",
                                (if seenWhat(host) == SeenOwn: "" else: tr(SeenNames[seenWhat(host)]))):
    siteCard = false
    seenOn = true
  if host.len > 0 and prefs.darkSites and isDark():
    # (light sites are made dark: this one, too?)
    let s = siteOf(host)
    if rowSwitch("Made Dark", s notin prefs.lightSites, "madedark", "moon"):
      let i = prefs.lightSites.find(s)
      if i >= 0: prefs.lightSites.delete(i) else: prefs.lightSites.add s
      prefsChanged()
      tellDark()
  let si = styleOf(host)
  let styled0 = si >= 0 and m.styles[si].on and dragStyle(m.styles[si]).len > 0
  if host.len > 0:
    if not (prefs.darkSites and isDark()) and rowSwitch("Dark Page", m.styles[si].on and m.styles[si].dark, "dark", "moon"):
      # (turning a dark page's colors round would make it light)
      if not m.styles[si].dark and l.tone.a > 0 and luma(l.tone) < 0.3: tell2("This page is dark already")
      else:
        m.styles[si].dark = not (m.styles[si].on and m.styles[si].dark)
        m.styles[si].on = true
        tellStyles()
        tell(a, "tell", $(%*{"t": "try", "css": dragStyle(m.styles[si])}))
        if not m.styles[si].dark: tell(a, "reload", "0")
        changed()
    if rowPress("This Site's Own Style", "paintbrush", "style", if styled0: tr("On") else: ""): startStyle()
  # its language
  if l.langNow.len > 0:
    if rowPress("Show the Original", "languages", "untrans", l.lang & " > " & l.langNow): tell(a, "untranslate")
  else:
    if langs.len == 0 and hasEngine and (langsAsked == 0 or ui.now - langsAsked > 30_000):
      langsAsked = ui.now
      ask("langs")
    let to = if transTo.len > 0: transTo elif arabic: "ar" else: "en"
    if rowPress("Translate Page", "languages", "trans", (if l.lang.len > 0: l.lang & " > " else: "") & to):
      if l.lang.len > 0 and l.lang.split('-')[0] != to:
        tell(a, "translate", l.lang.split('-')[0], to)
        tell2("Translating. The first time it downloads the language")
      else: tell2("This page's language is not known, or it is yours already")
    if langs.len > 0:
      var names: seq[string]
      var at = 0
      for i, (c, n) in langs:
        names.add n
        if c == to: at = i
      if combo(names, at, w = w - dp(24)): transTo = langs[at][0]
  if host.len > 0:
    if not m.cur.private and rowPress("Always Open Here", "route", "route", if m.spaceFor(host) >= 0: m.spaces[m.spaceFor(host)].name else: ""):
      let site = siteOf(host)
      var had = -1
      for i, x in m.routes:
        if x.site == site: had = i
      if had >= 0 and m.routes[had].space == m.cur.id: m.routes.delete(had)
      else:
        if had >= 0: m.routes.delete(had)
        m.routes.add Route(site: site, space: m.cur.id)
        tell2(tr("Links to it open in") & " " & m.cur.name)
      changed()
    if rowPress("Repair This Site", "wrench", "repair"):
      siteCard = false
      repairOn = true
    if rowPress("Clear What It Keeps Here", "trash-2", "clear"):
      ask("clearsite", siteOf(host))
      siteCard = false
      tell(a, "reload", "1")
  if rowPress("Settings", "settings", "settings"): act(acSettings); siteCard = false
  if l.issuer.len > 0:
    let i = l.issuer.find("O=")
    let who = if i >= 0: l.issuer[i + 2 .. ^1].split(',')[0] else: l.issuer
    label(tr("Certificate from") & " " & who, color = pal.soft)
  # (a style begun for nothing is not kept)
  if si >= 0 and si < m.styles.len and styleFor.len == 0 and dragStyle(m.styles[si]).len == 0 and m.styles[si].js.len == 0: m.styles.delete(si)
  let used = layoutY() - y0 + dp(18)
  endScroll()
  discard popFrame()
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  endFloating()
  if canInput() and ui.pressed and not over(r) and not over(anchor):
    siteCard = false
    cardBy = 0

proc parting(): bool =
  ## A folding phone half open, held as a book.
  foldState().separating and foldHalves().b.x > 0

proc foldHalf(right: bool): Rect =
  ## Its half -- the right one, or the left --, in from its edges.
  let (a, b) = foldHalves()
  let h = if right: b else: a
  result = rect(h.x + dp(12), ui.safe.top + dp(12), h.w - dp(80), h.h - ui.safe.top - ui.safe.bottom - dp(24))
  if rightToLeft(): result.x = ui.w - result.x - result.w

proc drawPeek*() =
  ## A page looked at over the others: made a tab, put beside this one, or dismissed.
  if not peeked.open: return
  let t = animated(1.0, 200, "qaws:peek" & $peeked.at, start = 0)
  let id = idOfLabel("qaws", "peek")
  let was = ui.curDialog
  ui.curDialog = id
  ui.dialogTopNow = id
  pushLayer(LayerDialog)
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 150 else: 96) * t)))
  let kb = keyboardRect()
  let bottom = if kb.h > 0: kb.y else: ui.h - ui.safe.bottom
  let mx = if peeked.quick: max(dp(24), (ui.w - dp(900)) div 2) else: max(dp(20), ui.w div 14)
  let my = max(dp(14), ui.h div 26)
  # (its buttons beside it; on a phone under it, and it is as wide as the window)
  let low = phoneNow
  let side0 = if low: 0 else: dp(56)
  let top = ui.safe.top + my
  let full = if low: rect(ui.safe.left + dp(6), ui.safe.top + dp(10), ui.w - dp(12) - ui.safe.left - ui.safe.right, bottom - ui.safe.top - dp(10) - (if kb.h > 0: dp(4) else: dp(64)))
             elif parting(): foldHalf(right = true)
             elif peeked.whole: rect(dp(8), ui.safe.top + dp(8), ui.w - dp(16) - side0, bottom - ui.safe.top - dp(16))
             else: rect(mx, top, ui.w - 2 * mx - side0, bottom - top - my)
  let r = rtl(rect(full.x, full.y + int((1 - t) * dpf(26)), full.w, full.h), rect(0, 0, ui.w, ui.h))
  notePlaced(r)
  shadow(r, dpf(14))
  let l = live(peeked.id)
  let c = toneOf(l)
  let ink = if luma(c) > 0.4: color(24, 26, 32) else: color(244, 245, 248)
  let bh = dp(42)
  roundRect(r, dpf(14), c)
  let pr = rect(r.x, r.y + bh, r.w, r.h - bh)
  let h0 = hostOf(peeked.url)
  say(r.x + dp(50), midY(rect(r.x, r.y, r.w, bh)), if peeked.title.len > 0: peeked.title & "  " & h0 else: h0, ink, w = r.w - dp(100), align = 1)
  if iconButton("pkback", if arabic: "arrow-right" else: "arrow-left", "Back", rtl(rect(r.x + dp(6), r.y + dp(4), dp(34), dp(34)), r), ink = ink, enabled = l != nil and l.canBack).clicked: tell(peeked.id, "back")
  if l != nil:
    # (laid out once it has come up: a page is not laid out at every step of the way)
    if t >= 1:
      if not isActive(peeked.id): setActive(peeked.id, true, front = true)
      layOver(peeked.id, true)
      pageRects.add (peeked.id, pr)
      drawPage(peeked.id, pr, asks.len == 0 and not barOpen and ui.popup == 0)
    if t < 1 or not l.painted:
      fill(pr, c)
      spin(pr.x + pr.w div 2, pr.y + pr.h div 2, dp(28), withAlpha(ink, 120))
    if l.loading:
      let w = int(float(r.w) * animated(float(max(8, l.progress)) / 100, 300, "peekbar"))
      fill(rect(r.x, r.y + bh - dp(2), w, dp(2)), pal.accent)
  # its buttons
  if low: fill(rect(0, r.y + r.h, ui.w, ui.h - r.y - r.h), color(0, 0, 0, int(150 * t)))
  var y = if low: r.y + r.h + dp(10) else: r.y + dp(4)
  let many = 3 + ord(not peeked.quick and peeked.from0 > 0) + ord(peeked.quick and m.spaces.len > 1)
  var bx = if low: (ui.w - many * dp(44) - (many - 1) * dp(16)) div 2 else: r.x + r.w + dp(8)
  template btn(glyph, tip: string): bool =
    let q = rect(bx, y, dp(44), dp(44))
    if low: bx += dp(60) else: y += dp(52)
    roundRect(q, dpf(22), pal.card)
    iconButton("peek" & glyph, glyph, tip, q, radius = 22).clicked
  let close = btn("x", "Close")
  let keep = btn("maximize-2", "Open as a Tab")
  let beside = if not peeked.quick and peeked.from0 > 0: btn("columns-2", "Open Side by Side") else: false
  let copy = btn("link", "Copy Link")
  if peeked.quick and m.spaces.len > 1:
    let q = rect(bx, y, dp(44), dp(44))
    roundRect(q, dpf(22), pal.card)
    if iconButton("peekto", "layers", "Open in Space", q, radius = 22).clicked: openPopupMenu("qaws:peekto", q.x, q.y + q.h)
  popLayer()
  ui.curDialog = was
  popupMenu "qaws:peekto":
    for i in 0 ..< m.spaces.len:
      if menuItem(m.spaces[i].name): keepPeek(space = i)
  if close: closePeek()
  elif keep: keepPeek()
  elif beside: keepPeek(split = true)
  elif copy:
    putClipboardText(peeked.url)
    tell2("Link copied")
  elif canInput() and ui.pressed and t >= 1 and not over(r) and not over(if low: rect(0, r.y + r.h, ui.w, ui.h) else: rect(bx - dp(6), r.y, dp(60), r.h)) and ui.popup == 0 and asks.len == 0 and not barOpen:
    closePeek()

proc drawExtPopup*(area: Rect) =
  ## An add-on's popup, under its button.
  if extPopup.id == 0: return
  let w = min(dp(400), ui.w - dp(20))
  let h = min(dp(580), ui.h - ui.safe.top - dp(80))
  let ax = if siteAnchor.w > 0: siteAnchor else: rect(area.x + area.w - dp(60), area.y, dp(40), dp(40))
  let r = if phoneNow: rect((ui.w - w) div 2, max(ui.safe.top + dp(8), area.y + area.h - h - dp(8)), w, min(h, area.h - dp(16)))
          else: clearOfFold rect(clamp(ax.x + ax.w - w, dp(10), ui.w - w - dp(10)), clamp(ax.y + ax.h + dp(8), ui.safe.top + dp(8), max(ui.safe.top + dp(8), ui.h - h - dp(10))), w, h)
  beginFloating(r)
  notePlaced(r)
  floating(r, 16)
  let pr = inset(r, dp(1))
  let l = live(extPopup.id)
  if l != nil:
    if not isActive(extPopup.id): setActive(extPopup.id, true, front = true)
    layOver(extPopup.id, true)
    drawPage(extPopup.id, pr, true)
    if not l.painted:
      fill(pr, pal.card)
      spin(pr.x + pr.w div 2, pr.y + pr.h div 2, dp(26), pal.accent)
  endFloating()
  if canInput() and ui.pressed and not over(r) and ui.now - extPopup.at > 400:
    closeTab(extPopup.id)
    extPopup = (0, "", 0)

proc drawPip*(area: Rect) =
  ## A page's video in a small window over everything; the app away, it is the system's.
  if pip.id == 0: return
  let l = live(pip.id)
  if l == nil:
    pip = (0, 0, 0)
    return
  if inPictureInPicture():
    drawPage(pip.id, rect(0, 0, ui.w, ui.h), false)
    return
  # (its shape the video's own, at the page's lower corner until it is dragged)
  let shape = clamp(float(pip.w) / float(max(1, pip.h)), 0.4, 2.6)
  if pipR.w == 0:
    let w = if phoneNow: min(ui.w, ui.h) * (if shape >= 1: 62 else: 38) div 100 elif shape >= 1: dp(380) else: dp(220)
    let h = int(float(w) / shape)
    pipR = rect(area.x + area.w - w - dp(16), area.y + area.h - h - dp(16), w, h)
  pipR.x = clamp(pipR.x, dp(8), max(dp(8), ui.w - pipR.w - dp(8)))
  pipR.y = clamp(pipR.y, ui.safe.top + dp(8), max(ui.safe.top + dp(8), ui.h - pipR.h - dp(8)))
  let r = pipR
  layOver(pip.id, true)
  beginFloating(r)
  shadow(r, dpf(6))
  drawPage(pip.id, r, false)
  let id = idOfLabel("qaws", "pip")
  let h = interact(id, r, focusable = false, drags = true)
  # (its lower corner makes it larger or smaller, anywhere else moves it)
  if h.dragging:
    if not pipMove.on:
      pipMove = (true, ui.mx - pipR.x, ui.my - pipR.y)
      pipSizes = h.startX > r.x + r.w - dp(44) and h.startY > r.y + r.h - dp(44)
    if pipSizes:
      pipR.w = clamp(ui.mx - pipR.x, dp(150), max(dp(200), ui.w * (if phoneNow: 9 else: 7) div 10))
      pipR.h = int(float(pipR.w) / shape)
    else:
      pipR.x = ui.mx - pipMove.dx
      pipR.y = ui.my - pipMove.dy
  else: pipMove.on = false
  let show0 = animated(if h.hover or h.down: 1.0 else: 0.6, 160)
  let b = dp(38)
  template btn(x: int; glyph, tip: string): bool =
    let q = rect(x, r.y + dp(8), b, b)
    roundRect(q, dpf(19), color(0, 0, 0, int(150 * show0)))
    iconButton("pip" & glyph, glyph, tip, q, ink = color(255, 255, 255), size = 16, radius = 19).clicked
  if btn(r.x + dp(8), "x", "Close"):
    tell(pip.id, "media", "pause")
    endPip()
  elif btn(r.x + r.w - b - dp(8), "corner-down-left", "Back to the Page"):
    let f = pip.id
    endPip()
    if m.has(f): show(f)
  elif l.media.here:
    let q = rect(r.x + (r.w - dp(52)) div 2, r.y + (r.h - dp(52)) div 2, dp(52), dp(52))
    roundRect(q, dpf(26), color(0, 0, 0, int(150 * show0)))
    if iconButton("pipplay", if l.media.playing: "pause" else: "play", "Play or Pause", q, ink = color(255, 255, 255), size = 22, radius = 26).clicked:
      tell(pip.id, "media", if l.media.playing: "pause" else: "play")
  if pip.id != 0 and r.w >= dp(210):
    # (its foot: ten seconds back and on, how fast, its words)
    let f = filmNow(pip.id)
    let y = r.y + r.h - b - dp(8)
    var x = r.x + dp(8)
    template small(key, glyph, tip: string; on = false): bool =
      let q = rect(x, y, b, b)
      x += b + dp(6)
      roundRect(q, dpf(19), if on: withAlpha(pal.accent, int(210 * show0)) else: color(0, 0, 0, int(150 * show0)))
      iconButton("pipf" & key, glyph, tip, q, ink = color(255, 255, 255), size = 16, radius = 19).clicked
    let id1 = pip.id
    if small("back", "rotate-ccw", "10 Seconds Back"): film(id1, "by", "-10")
    if small("on", "rotate-cw", "10 Seconds On"): film(id1, "by", "10")
    if f.has and small("words", "captions", "Subtitles", f.words): film(id1, "words")
    let q = rect(x, y, dp(50), b)
    roundRect(q, dpf(19), color(0, 0, 0, int(150 * show0)))
    let rh = control(idOfLabel("qaws", "piprate"), q, arButton, "Speed", focusable = false)
    let st = style(bold = true, size = 0.84)
    say(q.x, midY(q, st), (if f.live: tr("Live") else: formatFloat(f.rate, ffDecimal, 2).strip(leading = false, chars = {'0'}).strip(leading = false, chars = {'.'}) & "x"), color(255, 255, 255), st, w = q.w, align = 1)
    if rh.clicked:
      if f.live: film(id1, "live")
      else:
        const steps = [1.0, 1.25, 1.5, 2.0, 0.5, 0.75]
        var i = 0
        for k, v in steps:
          if abs(v - f.rate) < 0.01: i = k
        film(id1, "rate", $steps[(i + 1) mod steps.len])
  if canHover() and h.hover and ui.mx > r.x + r.w - dp(44) and ui.my > r.y + r.h - dp(44): ui.cursor = curSizeNWSE
  endFloating()

var toastLines: tuple[text: string; room: int; l: seq[string]; w: int]

proc drawToast*() =
  ## What was just said, at the window's foot -- at its top while the bar one types in is down there.
  if ui.now > toastTill or toastText.len == 0: return
  wakeIn(max(16, toastTill - ui.now))
  let st = style(bold = true, size = 0.96)
  let aw = if toastUndo != nil: textWidth(tr(toastDo), st) + dp(28) else: 0
  let room = min(dp(560), ui.w - dp(if phoneNow: 56 else: 80) - aw)
  if toastLines.text != toastText or toastLines.room != room:
    toastLines = (toastText, room, linesOf(toastText, room), 0)
    for x in toastLines.l: toastLines.w = max(toastLines.w, min(room, textWidth(x)))
  let tw = toastLines.w
  let w = tw + dp(36) + aw
  let lh = lineHeight(TextStyle())
  let high = max(dp(46), toastLines.l.len * lh + dp(22))
  let t = animated(if toastTill - ui.now > 160: 1.0 else: 0.0, 160, "qaws:toast")
  let kb = keyboardRect()
  let bottom = if kb.h > 0: kb.y else: ui.h - ui.safe.bottom
  let y = if barOpen and phoneNow: ui.safe.top + dp(12) - int((1 - t) * dpf(20))
          else: bottom - dp(20) - high - (if kb.h == 0: footNow else: 0) + int((1 - t) * dpf(20))
  let r = rect((ui.w - w) div 2, y, w, high)
  beginFloating(r)
  let face = if pal.dark: color(240, 241, 245) else: color(28, 30, 38)
  let ink = if pal.dark: color(22, 24, 30) else: color(246, 247, 250)
  shadow(r, dpf(23), 0.7)
  roundRect(r, dpf(23), face)
  for i, x in toastLines.l:
    say(r.x + dp(18), r.y + (r.h - toastLines.l.len * lh) div 2 + i * lh, x, ink, w = tw)
  if toastUndo != nil:
    let br = rtl(rect(r.x + r.w - aw - dp(6), r.y + (r.h - dp(34)) div 2, aw, dp(34)), r)
    let h = control(idOfLabel("qaws", "undo"), br, arButton, toastDo, focusable = false)
    roundRect(br, dpf(17), withAlpha(ink, if h.down: 60 else: 30))
    say(br.x, midY(br, st), tr(toastDo), ink, st, w = br.w, align = 1)
    if h.clicked:
      let f = toastUndo
      toastTill = 0
      toastUndo = nil
      f()
  endFloating()
