## The sidebar, as Arc's and Pi's: the address, favorites, the space's pinned tabs in folders,
## today's, what plays, and the spaces at its foot. Swiped sideways it goes to the next space, its
## color with it; a row held -- or dragged with the mouse -- is moved: into a folder, among the
## favorites, to another space, onto the page to make a split.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[algorithm, math, strutils, tables, sets]
import retroui, retroui/[system, device, allow, picture]
import model, omni, engine, state, look, acts, getlist, renew, devices

type
  Spot = object
    ## A place a dragged row can be let go at.
    r: Rect
    sec: Section
    at, depth: int
    folder: RowId            ## (into this folder)
    line: Rect               ## what shows it
  Drag* = object
    on*: bool
    id*: RowId
    x*, y*: int              ## the pointer
    dx, dy: int              ## where in the row it was taken

var
  drag*: Drag
  spots, spotsNext: seq[Spot]
  dockSpots: seq[Rect]
  heldId, heldX, heldY = 0
  pageDrop*: Rect                  ## the page's place, for a row dropped on it
  dropSide*: int                   ## (1 left, 2 right, 3 up, 4 down; 0 none)
  dropOn: Spot
  dropSpace = -1
  swipeDx = 0
  swiping = false
  swipeFrom = 0
  menuId, menuSpace*: int
  renameId = 0
  renameText = ""
  renameFocus = false
  wentAt = -10_000
  wentWay = 0
  listScroll: int

proc rowH(): int = dp(if prefs.compact: (if fingers(): 34 else: 29) elif fingers(): 40 else: 36)

proc badge(n: int; right, top: int) =
  ## A count in a small pill, its end at `right`.
  let st = style(bold = true, size = 0.66)
  let words = if n > 99: "99+" else: $n
  let w = max(dp(16), textWidth(words, st) + dp(8))
  let r = rect(right - w, top, w, dp(16))
  roundRect(r, dpf(8), pal.accent)
  text(r.x + (w - textWidth(words, st)) div 2, midY(r, st), words, pal.onAccent, st)

proc markColor(mark: string): Color =
  ## What became of a request or an issue, as GitHub's own colors say it.
  case mark
  of "open": color(46, 160, 67)
  of "merged": color(137, 87, 229)
  of "closed": color(218, 54, 51)
  else: color(140, 146, 158)

template mir(r, whole: Rect): Rect = rtl(r, whole)

proc startRename*(id: RowId) =
  renameId = id
  renameFocus = true
  withRow(m, id, r): renameText = r.label

proc endRename(keep: bool) =
  if renameId == 0: return
  let t = renameText.strip
  if keep:
    withRow(m, renameId, r):
      if r.folder: (if t.len > 0: r.name = t)
      else: r.name = if t == r.title: "" else: t
  renameId = 0
  changed()

proc press(id: RowId; r: Rect; h: Hit; folder: bool): bool =
  ## What a press on a row is: a tap (true), a hold -- its menu, or a drag --, a swipe to another space.
  if h.sideways and not drag.on and m.spaces.len > 1:
    swiping = true
    swipeDx = h.dx
  if h.swiped in {sdLeft, sdRight} and not drag.on:
    swipeFrom = if h.swiped == sdLeft: 1 else: -1
  if h.held and heldId == 0 and not drag.on:
    if finger() and ui.mouseDown:
      heldId = id
      (heldX, heldY) = (ui.mx, ui.my)
      haptic(hTap)
      keepPress()
    else:
      menuId = id
      openPopupMenu("qaws:row", ui.mx, ui.my)
  # (the mouse drags at once; a finger after its hold)
  if h.dragging and not finger() and not drag.on and (abs(h.x - h.startX) > dp(6) or abs(h.y - h.startY) > dp(6)):
    drag = Drag(on: true, id: id, x: ui.mx, y: ui.my, dx: h.startX - r.x, dy: h.startY - r.y)
  h.clicked and heldId == 0 and not drag.on

proc holdFrame() =
  ## (a finger held on a row: moved, it is dragged; let go where it was, its menu)
  if heldId == 0: return
  keepPress()
  if ui.mouseDown:
    if abs(ui.mx - heldX) > dp(8) or abs(ui.my - heldY) > dp(8):
      drag = Drag(on: true, id: heldId, x: ui.mx, y: ui.my, dx: dp(40), dy: rowH() div 2)
      heldId = 0
  else:
    menuId = heldId
    heldId = 0
    openPopupMenu("qaws:row", heldX, heldY)

proc closeMark(id: RowId; r: Rect; ink: Color; glyph, tip: string): bool =
  iconButton("close" & $id, glyph, tip, r, ink = ink, size = 15, radius = 8).clicked

proc drawTab(r: Rect; row: Row; sec: Section; shownRow, narrow: bool) =
  ## A tab's row -- or its part of a split's.
  let l = live(row.id)
  let awake = l != nil and l.started and not l.asleep
  withId(row.id):
    let id = idOf("tab")
    let h = interact(id, r, focusable = false, sideways = true)
    accessNode(arListItem, row.label, id = id, r = r, states = (if shownRow: {asSelected} else: {}))
    let here = drag.on and drag.id == row.id
    let hot = animated(if h.hover and canHover() and not drag.on: 1.0 else: 0.0, 110)
    if shownRow: roundRect(r, dpf(12), if here: withAlpha(pal.active, 90) else: pal.active)
    elif pressSeen(h) or hot > 0.01: roundRect(r, dpf(12), onGround(if pressSeen(h): 26 else: int(15 * hot)))
    let ink = if here: withAlpha(pal.ink, 90) elif shownRow: pal.activeInk else: pal.ink
    let icon = dp(18)
    let pad = dp(if narrow: 8 else: 11)
    let ir = mir(rect(r.x + pad, r.y + (r.h - icon) div 2, icon, icon), r)
    if l != nil and l.loading and awake and shownRow: spin(ir.x + icon div 2, ir.y + icon div 2, dp(17), pal.accent)
    else: drawRowIcon(row, ir, dim = sec != scToday and not awake)
    # (at its end: closing it, what it plays)
    var room = r.w - pad - icon - dp(10) - dp(8)
    let btn = dp(28)
    let picking = choosing and not narrow
    if picking:
      # (several being chosen: a ring at its end, full when it is one of them)
      let on = row.id in chosen
      let cx = r.x + r.w - dp(20)
      ring(float(cx), float(r.y + r.h div 2), dpf(9), dpf(1.8), if on: pal.accent else: withAlpha(pal.ink, 90))
      if on:
        disc(float(cx), float(r.y + r.h div 2), dpf(9), pal.accent)
        look.icon("check", cx, r.y + r.h div 2, dp(13), pal.onAccent)
      room -= btn
    let showClose = not here and not narrow and not picking and (shownRow or (h.hover and canHover()))
    var over = false
    if showClose:
      let cr = mir(rect(r.x + r.w - btn - dp(7), r.y + (r.h - btn) div 2, btn, btn), r)
      over = mouseIn(cr)
      if sec == scToday:
        if closeMark(row.id, cr, ink, "x", "Close Tab"): closeRow(row.id)
      elif awake:
        if closeMark(row.id, cr, ink, "minimize-2", "Let Go of the Page"): closeRow(row.id)
      room -= btn
    if l != nil and l.media.playing and not picking:
      let cr = mir(rect(r.x + r.w - btn * (if showClose: 2 else: 1) - dp(7), r.y + (r.h - btn) div 2, btn, btn), r)
      over = over or mouseIn(cr)
      if closeMark(-row.id, cr, pal.accent, "volume-2", "Pause"): tell(row.id, "media", "pause")
      room -= btn
    if row.mark.len > 0 and not narrow:
      # (a request of a live folder's: how it stands)
      let (mx, my) = (float(ir.x + icon) + dpf(1), float(ir.y + icon) - dpf(1))
      disc(mx, my, dpf(5.5), if shownRow: pal.active else: pal.ground)
      disc(mx, my, dpf(4), markColor(row.mark))
    if renameId == row.id and not narrow:
      pushFrame(rect((ir.x + icon + dp(6)), r.y + dp(3), room, r.h - dp(6)))
      discard edit(renameText, w = room, h = r.h - dp(6))
      if renameFocus: (focusEdit(ui.lastId); renameFocus = false)
      if keyHit(KeyEnter): endRename(true)
      elif keyHit(KeyEsc): endRename(false)
      elif ui.focus != ui.lastId and ui.pressed: endRename(true)
      discard popFrame()
    else:
      let tx = ir.x + icon + dp(10)
      say(tx, midY(r), row.label, if awake or sec == scToday: ink else: withAlpha(ink, 200), w = room)
      # (how far it is read, for a page that is long)
      if prefs.progress and l != nil and l.long and l.far > 0.01 and awake:
        let pr = rect(tx, r.y + r.h - dp(5), room, dp(2))
        roundRect(pr, dpf(1), withAlpha(ink, 26))
        roundRect(rtl(rect(pr.x, pr.y, int(float(room) * l.far), pr.h), pr), dpf(1), withAlpha(pal.accent, 200))
    if press(row.id, r, h, false) and not over and renameId != row.id:
      if picking or CtrlPressed in ui.mods:
        choosing = true
        if row.id in chosen: chosen.excl row.id else: chosen.incl row.id
        ui.redraw = true
      else:
        if siteCard: siteCard = false
        show(row.id)
        sideFloat = false

proc addSpot(r: Rect; sec: Section; at, depth: int; folder: RowId = 0; line = Rect()) =
  spotsNext.add Spot(r: r, sec: sec, at: at, depth: depth, folder: folder, line: line)

proc drawFolder(r: Rect; row: Row; i: int; space: int) =
  withId(row.id):
    let id = idOf("folder")
    let h = interact(id, r, focusable = false, sideways = true)
    accessNode(arTreeItem, row.label, id = id, r = r, states = (if row.open: {asExpanded} else: {}))
    let hot = animated(if h.hover and canHover() and not drag.on: 1.0 else: 0.0, 110)
    let into = drag.on and dropOn.folder == row.id
    if into: roundRect(r, dpf(12), withAlpha(pal.accent, 60))
    elif pressSeen(h) or hot > 0.01: roundRect(r, dpf(12), onGround(if pressSeen(h): 26 else: int(15 * hot)))
    let icon = dp(18)
    let ir = mir(rect(r.x + dp(11), r.y + (r.h - icon) div 2, icon, icon), r)
    if row.glyph.len > 0: drawGlyph(row.glyph, ir.x + icon div 2, ir.y + icon div 2, icon, pal.ink)
    elif row.feed.len > 0: look.icon("rss", ir.x + icon div 2, ir.y + icon div 2, icon, pal.accent)
    else: look.icon(if row.open or into: "folder-open" else: "folder", ir.x + icon div 2, ir.y + icon div 2, icon, pal.ink)
    let room = r.w - dp(11) - icon - dp(18)
    if renameId == row.id:
      pushFrame(rect((ir.x + icon + dp(6)), r.y + dp(3), room, r.h - dp(6)))
      discard edit(renameText, w = room, h = r.h - dp(6))
      if renameFocus: (focusEdit(ui.lastId); renameFocus = false)
      if keyHit(KeyEnter): endRename(true)
      elif keyHit(KeyEsc): endRename(false)
      elif ui.focus != ui.lastId and ui.pressed: endRename(true)
      discard popFrame()
    else:
      say(ir.x + icon + dp(10), midY(r), row.label, pal.ink, style(bold = true), w = room)
    if row.feed.len > 0 and not row.open:
      # (shut: how many of its requests are open)
      var n = 0
      for k in i + 1 ..< blockEnd(m.spaces[space].pinned, i):
        if m.spaces[space].pinned[k].mark in ["open", "draft"]: inc n
      if n > 0: badge(n, r.x + r.w - dp(10), r.y + (r.h - dp(16)) div 2)
    if press(row.id, r, h, true) and renameId != row.id:
      m.spaces[space].pinned[i].open = not row.open
      changed()

proc splitRow(ids: seq[RowId]; r: Rect; space: int) =
  ## A split's tabs in one row.
  let on = m.spaces[space].active in ids
  if on: roundRect(r, dpf(12), pal.active)
  let n = ids.len
  let w = r.w div n
  for k, id in ids:
    let w0 = m.find(id)
    if w0.i < 0: continue
    let cell = mir(rect(r.x + k * w, r.y, (if k == n - 1: r.w - k * w else: w), r.h), r)
    let mine = on and m.spaces[space].active == id
    if mine: roundRect(inset(cell, dp(3)), dpf(9), withAlpha(pal.accent, if pal.dark: 84 else: 46))
    drawTab(cell, m.row(w0), w0.section, false, narrow = true)
    if k > 0:
      let x = cell.x
      fill(rect(x, r.y + dp(11), max(1, dp(1)), r.h - dp(22)), withAlpha(pal.ink, 40))

var soughtFor = 0                  # (the active tab the list last went to)

proc list(area: Rect; space: int) =
  ## A space's pinned tabs and today's.
  let sp = m.spaces[space]
  let H = rowH()
  let gap = dp(2)
  let mine = space == m.at
  let gapWas = ui.m.gap                 # (rows as close as Arc's: the kit's room between controls out)
  ui.m.gap = 0
  pushFrame(area)
  let sid = makeId(fnv("qaws:list", static(fnv("scroll-panel"))))
  let seek = mine and sp.active != soughtFor and not drag.on
  if seek: soughtFor = sp.active
  template seen(r: Rect) =
    # (the tab just chosen, out of the list's view: the list goes to it)
    if seek:
      let over = if r.y < area.y + dp(4): r.y - area.y - dp(4) elif r.y + r.h > area.y + area.h - dp(6): r.y + r.h - area.y - area.h + dp(6) else: 0
      if over != 0:
        var st = state(sid)
        st.scrollY = max(0, st.scrollY + over)
        state(sid) = st
        ui.redraw = true
  beginScroll(area.h, (if mine: "qaws:list" else: "qaws:other"), framed = false)
  block:
    let y0 = layoutY()
    space(dp(2))
    # its name: folds the pinned tabs, its menu at its end
    block:
      let r = place(0, dp(34), fill = true)
      withId(sp.id):
        let id = idOf("space")
        let h = interact(id, r, focusable = false, sideways = true)
        accessNode(arButton, sp.name, id = id, r = r)
        drawSpaceIcon(sp, mir(rect(r.x + dp(12), r.y, dp(16), r.h), r).x + dp(8), r.y + r.h div 2, dp(15), pal.soft)
        let room = r.w - dp(76)
        say(r.x + dp(38), midY(r, style(bold = true, size = 0.93)), sp.name, pal.soft, style(bold = true, size = 0.93), w = room)
        if sp.folded: icon(if arabic: "chevron-left" else: "chevron-right", mir(rect(r.x + min(r.w - dp(60), dp(44) + textWidth(sp.name, style(bold = true, size = 0.93))), r.y, dp(12), r.h), r).x + dp(6), r.y + r.h div 2, dp(13), pal.soft)
        let br = mir(rect(r.x + r.w - dp(34), r.y + dp(3), dp(28), dp(28)), r)
        let b = iconButton("spacemenu", "ellipsis", "Space", br, ink = pal.soft, size = 16)
        if b.clicked:
          menuSpace = space
          openPopupMenu("qaws:space", br.x, br.y + br.h)
        elif h.held:
          menuSpace = space
          openPopupMenu("qaws:space", ui.mx, ui.my)
        elif press(0, r, Hit(sideways: h.sideways, dx: h.dx, swiped: h.swiped, clicked: h.clicked), false) and not mouseIn(br):
          m.spaces[space].folded = not sp.folded
          changed()
      if mine: addSpot(r, scPinned, 0, 0, line = rect(r.x + dp(10), r.y + r.h, r.w - dp(20), dp(2)))
    var done: seq[RowId]
    for i in 0 ..< sp.pinned.len:
      let row = sp.pinned[i]
      if hidden(sp.pinned, i): continue
      if sp.folded and row.id != sp.active: continue
      if row.id in done: continue
      let r0 = place(0, H, fill = true)
      let ind = dp(18) * row.depth
      let r = mir(rect(r0.x + ind, r0.y, r0.w - ind, r0.h), r0)
      let s = if row.folder: -1 else: m.splitOf(row.id)
      if row.folder: drawFolder(r, row, i, space)
      elif s >= 0:
        done.add m.splits[s].panes
        splitRow(m.splits[s].panes, r, space)
      else: drawTab(r, row, scPinned, sp.active == row.id and onTop == pnNone, false)
      if mine:
        # (its upper part: before it; its lower: after it -- a folder's middle: into it)
        let q = r0.h div 4
        let ln = rect(r.x + dp(10), 0, r.w - dp(20), dp(2))
        addSpot(rect(r0.x, r0.y, r0.w, (if row.folder: q else: r0.h div 2)), scPinned, i, row.depth, line = rect(ln.x, r0.y - dp(2), ln.w, ln.h))
        if row.folder:
          addSpot(rect(r0.x, r0.y + q, r0.w, r0.h - 2 * q), scPinned, i + 1, row.depth + 1, folder = row.id)
          if row.open: addSpot(rect(r0.x, r0.y + r0.h - q, r0.w, q), scPinned, i + 1, row.depth + 1, line = rect(ln.x + dp(18), r0.y + r0.h, ln.w - dp(18), ln.h))
          else: addSpot(rect(r0.x, r0.y + r0.h - q, r0.w, q), scPinned, blockEnd(sp.pinned, i), row.depth, line = rect(ln.x, r0.y + r0.h, ln.w, ln.h))
        else: addSpot(rect(r0.x, r0.y + r0.h div 2, r0.w, r0.h - r0.h div 2), scPinned, i + 1, row.depth, line = rect(ln.x, r0.y + r0.h, ln.w, ln.h))
      space(gap)
    if sp.pinned.len == 0 and not sp.folded and mine:
      let r = place(0, dp(46), fill = true)
      let on = drag.on and dropOn.sec == scPinned and dropOn.r.w > 0
      roundRect(rect(r.x + dp(2), r.y + dp(2), r.w - dp(4), r.h - dp(4)), dpf(12), if on: withAlpha(pal.accent, 50) else: onGround(10))
      say(r.x + dp(12), midY(r, style(size = 0.9)), tr("Drag tabs here to keep them"), withAlpha(pal.soft, 190), style(size = 0.9), w = r.w - dp(24), align = 1)
      addSpot(r, scPinned, 0, 0, line = Rect())
    # the line between what is kept and today's: clears them
    block:
      let r = place(0, dp(26), fill = true)
      let words = tr("Clear")
      let st = style(size = 0.86)
      let some = sp.today.len > 0 and mine
      let cw = if some: textWidth(words, st) + dp(22) else: 0
      let lr = mir(rect(r.x + dp(10), r.y + r.h div 2, r.w - dp(20) - cw, max(1, dp(1))), r)
      fill(lr, withAlpha(pal.ink, 34))
      if some:
        let cr = mir(rect(r.x + r.w - cw - dp(4), r.y, cw, r.h), r)
        let h = control(idOfLabel("qaws", "clear"), cr, arButton, "Clear Today's Tabs", focusable = false)
        say(cr.x, midY(cr, st), words, if h.hover or h.down: pal.ink else: pal.soft, st, w = cr.w, align = 1)
        if h.clicked: clearTabs()
      if mine: addSpot(r, scToday, 0, 0, line = rect(r.x + dp(10), r.y + r.h, r.w - dp(20), dp(2)))
    # a new tab
    block:
      let r = place(0, H, fill = true)
      let h = control(idOfLabel("qaws:newtab", $sp.id), r, arButton, "New Tab", focusable = false)
      if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(12), onGround(if pressSeen(h): 26 else: 15))
      icon("plus", mir(rect(r.x + dp(11), r.y, dp(18), r.h), r).x + dp(9), r.y + r.h div 2, dp(18), pal.soft)
      let room = r.w - dp(50)
      say(r.x + dp(39), midY(r), tr("New Tab"), pal.soft, w = room)
      if h.clicked: startBar()
      space(gap)
    done.setLen(0)
    for i in 0 ..< sp.today.len:
      let row = sp.today[i]
      if row.id in done: continue
      let r0 = place(0, H, fill = true)
      let s = m.splitOf(row.id)
      if s >= 0:
        done.add m.splits[s].panes
        splitRow(m.splits[s].panes, r0, space)
      else: drawTab(r0, row, scToday, sp.active == row.id and onTop == pnNone, false)
      if row.id == sp.active: seen(r0)
      if mine:
        let ln = rect(r0.x + dp(10), r0.y - dp(2), r0.w - dp(20), dp(2))
        addSpot(rect(r0.x, r0.y, r0.w, r0.h div 2), scToday, i, 0, line = ln)
        addSpot(rect(r0.x, r0.y + r0.h div 2, r0.w, r0.h - r0.h div 2), scToday, i + 1, 0, line = rect(ln.x, r0.y + r0.h, ln.w, ln.h))
      space(gap)
    # (the empty place under them: a double press there is a new tab, a swipe the next space)
    let left = max(dp(60), area.h - (layoutY() - y0) - dp(6))
    let r = place(0, min(left, area.h), fill = true)
    let h = interact(idOfLabel("qaws:empty", $sp.id), r, focusable = false, sideways = true)
    if h.sideways and m.spaces.len > 1: (swiping = true; swipeDx = h.dx)
    if h.swiped in {sdLeft, sdRight}: swipeFrom = if h.swiped == sdLeft: 1 else: -1
    if h.clicked and ui.clicks == 2: startBar()
    if mine: addSpot(r, scToday, sp.today.len, 0, line = Rect())
  endScroll()
  discard popFrame()
  ui.m.gap = gapWas

proc favorites(area: Rect): int =
  ## The favorites' tiles, up to four across; the height they take.
  let p = m.cur.profile
  var l: seq[int]
  for i in 0 ..< m.favs.len:
    if m.favs[i].profile == p: l.add i
  let gap = dp(8)
  if l.len == 0:
    if not drag.on: return 0
    let r = rect(area.x, area.y, area.w, dp(48))
    roundRect(r, dpf(14), if dropOn.sec == scFavorites and dropOn.r.w > 0: withAlpha(pal.accent, 60) else: onGround(14))
    icon("star", r.x + r.w div 2, r.y + r.h div 2, dp(18), pal.soft)
    addSpot(r, scFavorites, 0, 0)
    return r.h
  var cols = clamp((area.w + gap) div (dp(48) + gap), 1, if area.w > dp(430): 8 else: 4)
  let rows = (l.len + cols - 1) div cols
  while cols > 1 and (l.len + cols - 2) div (cols - 1) <= rows: dec cols
  let w = (area.w - (cols - 1) * gap) div cols
  let h = dp(48)
  for k, i in l:
    let row = m.favs[i].row
    let r = mir(rect(area.x + (k mod cols) * (w + gap), area.y + (k div cols) * (h + gap), w, h), area)
    withId(row.id):
      let id = idOf("fav")
      let hit = interact(id, r, focusable = false, sideways = true)
      accessNode(arButton, row.label, id = id, r = r)
      if hit.hover and canHover(): ui.tip = row.label
      let on = m.cur.active == row.id and onTop == pnNone
      let hot = animated(if hit.hover and canHover(): 1.0 else: 0.0, 110)
      roundRect(r, dpf(14), if on: pal.active else: onGround(17 + int(12 * hot) + (if pressSeen(hit): 14 else: 0)))
      let l0 = live(row.id)
      let awake = l0 != nil and l0.started and not l0.asleep
      let s = dp(22)
      if on and l0 != nil and l0.loading: spin(r.x + r.w div 2, r.y + r.h div 2, dp(20), pal.accent)
      else: drawRowIcon(row, rect(r.x + (r.w - s) div 2, r.y + (r.h - s) div 2, s, s))
      if awake and not on: disc(float(r.x + r.w div 2), float(r.y + r.h - dp(6)), dpf(1.8), withAlpha(pal.ink, 120))
      let n = if prefs.counts and row.name.len == 0: countIn(row.title) else: 0
      if n > 0: badge(n, r.x + r.w - dp(3), r.y + dp(3))
      if press(row.id, r, hit, false):
        show(row.id)
        sideFloat = false
    addSpot(rect(r.x, r.y, r.w div 2, r.h), scFavorites, (i), 0, line = rect(r.x - dp(5), r.y + dp(6), dp(2), r.h - dp(12)))
    addSpot(rect(r.x + r.w div 2, r.y, r.w - r.w div 2, r.h), scFavorites, (i + 1), 0, line = rect(r.x + r.w + dp(3), r.y + dp(6), dp(2), r.h - dp(12)))
  rows * h + (rows - 1) * gap

proc addressPill(r: Rect) =
  ## The page's address: pressed, it is changed; its site's card and its link at its end.
  let a = activeId()
  let u = if onTop == pnNone: rowUrl(a) else: ""
  let l = live(a)
  let id = idOfLabel("qaws", "address")
  let h = control(id, r, arButton, if u.len > 0: shown(u) else: "Search or enter an address", focusable = false)
  roundRect(r, dpf(12), onGround(if h.down: 34 elif h.hover and canHover(): 27 else: 19))
  let b = dp(30)
  var room = r.w - dp(24)
  var over = false
  if u.len > 0:
    let c2 = mir(rect(r.x + r.w - b - dp(4), r.y + (r.h - b) div 2, b, b), r)
    let c1 = mir(rect(r.x + r.w - 2 * b - dp(4), r.y + (r.h - b) div 2, b, b), r)
    over = mouseIn(c1) or mouseIn(c2)
    if iconButton("link", "link", "Copy Link", c1, size = 16, radius = 8).clicked: copyLink(a)
    if iconButton("site", "sliders-horizontal", "This Site", c2, size = 16, radius = 8, on = siteCard).clicked: siteCard = not siteCard
    room -= 2 * b
    # (side by side with others: which of them this is, and what can be done with the split)
    let sp = m.splitOf(a)
    if sp >= 0:
      let c0 = mir(rect(r.x + r.w - 3 * b - dp(4), r.y + (r.h - b) div 2, b, b), r)
      over = over or mouseIn(c0)
      if iconButton("splitchip", (if m.splits[sp].down: "rows-2" else: "columns-2"), "Split View", c0, ink = pal.accent, size = 17, radius = 8, on = true).clicked:
        openPopupMenu("qaws:split", c0.x, r.y + r.h)
      room -= b
    let bad = l != nil and l.security in {seOpen, seBroken} and u.startsWith("http")
    let ix = if bad: dp(22) else: 0
    if bad: icon("lock-open", mir(rect(r.x + dp(10), r.y, dp(16), r.h), r).x + dp(8), r.y + r.h div 2, dp(15), badColor())
    let h0 = placeOf(u)
    let words = if u.startsWith("moz-extension:"): tr("Add-on") elif h0.len > 0: h0 else: u
    say(r.x + dp(12) + ix, midY(r), endOf(words, room - ix, TextStyle()), pal.ink, w = room - ix)
  else:
    icon("search", mir(rect(r.x + dp(11), r.y, dp(16), r.h), r).x + dp(8), r.y + r.h div 2, dp(16), pal.soft)
    room -= dp(24)
    say(r.x + dp(36), midY(r), tr("Search or enter an address"), pal.soft, w = room)
  if l != nil and l.loading and onTop == pnNone:
    let p = animated(float(max(8, l.progress)) / 100, 300)
    let w = int(float(r.w - dp(20)) * p)
    roundRect(mir(rect(r.x + dp(10), r.y + r.h - dp(4), w, dp(2)), r), dpf(1), pal.accent)
  if h.clicked and not over: startBar(u, if u.len > 0: a else: 0)

proc nowPlaying(area: Rect): int =
  ## What plays out of sight: its name, pause, next. The height it takes.
  let id = playing()
  if id == 0 or (id in panes() and onTop == pnNone) or not m.has(id): return 0
  let l = live(id)
  let r = rect(area.x, area.y + area.h - dp(56), area.w, dp(56))
  roundRect(r, dpf(14), onGround(20))
  let h = interact(idOfLabel("qaws", "playing"), r, focusable = false)
  let s = dp(36)
  let ir = mir(rect(r.x + dp(10), r.y + dp(10), s, s), r)
  if l.media.art.len > 0:
    let b = pictureBitmap(l.media.art, s, s)
    if b != nil: drawBitmap(ir, b, dpf(8)) else: roundRect(ir, dpf(8), onGround(24))
  else:
    withRow(m, id, row): drawSite(row.url, row.icon, inset(ir, dp(6)))
  let b = dp(32)
  let c1 = mir(rect(r.x + r.w - (if l.media.next: 2 else: 1) * b - dp(8), r.y + (r.h - b) div 2, b, b), r)
  if iconButton("pp", if l.media.playing: "pause" else: "play", if l.media.playing: "Pause" else: "Play", c1, size = 17).clicked:
    tell(id, "media", if l.media.playing: "pause" else: "play")
  var used = b
  if l.media.next:
    used += b
    let c2 = mir(rect(r.x + r.w - b - dp(8), r.y + (r.h - b) div 2, b, b), r)
    if iconButton("nx", if arabic: "skip-back" else: "skip-forward", "Next", c2, size = 17).clicked: tell(id, "media", "next")
  let room = r.w - s - used - dp(34)
  let x = r.x + s + dp(20)
  let st = style(size = 0.86)
  say(x, r.y + dp(10), if l.media.title.len > 0: l.media.title else: rowTitle(id), pal.ink, style(bold = true, size = 0.93), w = room)
  say(x, r.y + dp(10) + lineHeight(style(size = 0.93)), if l.media.artist.len > 0: l.media.artist else: hostOf(rowUrl(id)), pal.soft, st, w = room)
  if h.clicked: show(id)
  r.h + dp(8)

const StripHigh = 50                ## the spaces with their names, above the foot (design pixels)

proc namesNow(high: int): bool = prefs.spaceNames and m.spaces.len > 1 and high >= dp(470)
  ## Whether the spaces stand with their names in a row of their own: where there is height for it.

proc spaceStrip(r: Rect) =
  ## The spaces, each its icon and its name: pressed, it is gone to; held, what can be done with it; a tab
  ## dragged onto one goes there. More of them than there is room for: those around the one shown.
  dockSpots.setLen(0)
  let n = m.spaces.len
  let cw0 = clamp(r.w div n, dp(54), dp(104))
  let fit = max(1, min(n, r.w div cw0))
  let cw = min(r.w div fit, dp(104))
  let first = if n > fit: clamp(m.at - fit div 2, 0, n - fit) else: 0
  let x0 = r.x + (r.w - fit * cw) div 2
  # (what marks the one shown slides from one to the next)
  let k0 = m.at - first
  let drawn = if swipeDx != 0 and m.spaces.len > 1: float(abs(swipeDx)) / float(max(1, r.w)) else: 0.0
  let toward = m.at + (if swipeDx < 0: 1 else: -1) - first
  var at = float(k0)
  if drawn > 0 and toward in 0 ..< fit: at += (float(toward) - at) * clamp(drawn, 0, 1)
  elif prefs.motion: at = animated(at, 200, "qaws:strip")
  let mr = rtl(rect(x0 + int(at * float(cw)) + dp(2), r.y, cw - dp(4), r.h), r)
  roundRect(mr, dpf(13), withAlpha(pal.accent, if pal.dark: 62 else: 38))
  for k in 0 ..< fit:
    let i = first + k
    let c = mir(rect(x0 + k * cw, r.y, cw, r.h), r)
    dockSpots.add c
    let s = m.spaces[i]
    withId(s.id):
      let h = control(idOf("dock"), c, arTab, s.name, focusable = false, chosen = i == m.at)
      let on = i == m.at
      let to = drag.on and dropSpace == i
      if to: roundRect(inset(c, dp(2)), dpf(13), withAlpha(pal.accent, 90))
      elif not on and (pressSeen(h) or (h.hover and canHover())): roundRect(inset(c, dp(2)), dpf(13), onGround(if pressSeen(h): 28 else: 13))
      let ink = if on: pal.ink else: pal.soft
      drawSpaceIcon(s, c.x + c.w div 2, c.y + dp(17), dp(18), ink)
      let st = style(bold = on, size = 0.74)
      say(c.x + dp(4), c.y + dp(29), s.name, ink, st, w = c.w - dp(8), align = 1)
      if h.clicked: goSpace(i)
      if h.held:
        haptic(hTap)
        menuSpace = i
        openPopupMenu("qaws:space", c.x, c.y)

proc dock(r: Rect; spaces = true) =
  ## The foot: the library, the spaces -- `spaces`: they have no row of their own --, what can be made.
  let b = dp(36)
  let lr = mir(rect(r.x, r.y + (r.h - b) div 2, b, b), r)
  if iconButton("library", "archive", "Library", lr, ink = pal.soft, on = onTop == pnLibrary).clicked:
    if onTop == pnLibrary: onTop = pnNone else: openLib(libTab)
  let gr = mir(rect(r.x + b, r.y + (r.h - b) div 2, b, b), r)
  if iconButton("gear", "settings", "Settings", gr, ink = pal.soft, on = onTop == pnSettings).clicked:
    onTop = if onTop == pnSettings: pnNone else: pnSettings
    sideFloat = false
  if renewing in {rsFound, rsReady}: disc(float(gr.x + gr.w) - dpf(8), float(gr.y) + dpf(8), dpf(4), pal.accent)
  let pr = mir(rect(r.x + r.w - b, r.y + (r.h - b) div 2, b, b), r)
  if iconButton("make", "plus", "New", pr, ink = pal.soft).clicked: openPopupMenu("qaws:make", pr.x, pr.y)
  # (the downloads: always there where there is room, else once there is one)
  let shown3 = not spaces or downs.len > 0
  if shown3: downsButton("downs", mir(rect(r.x + 2 * b, r.y + (r.h - b) div 2, b, b), r))
  if not spaces: return
  # the spaces, as many as fit; the rest in the menu
  dockSpots.setLen(0)
  let lead = if shown3: 3 * b else: 2 * b
  let room = r.w - lead - b - dp(8)
  let cell = clamp(room div max(1, m.spaces.len), dp(22), dp(34))
  let fit = max(1, room div cell)
  var first = 0
  if m.spaces.len > fit: first = clamp(m.at - fit div 2, 0, m.spaces.len - fit)
  let shownN = min(fit, m.spaces.len)
  let x0 = r.x + lead + dp(4) + (room - shownN * cell) div 2
  for k in 0 ..< shownN:
    let i = first + k
    let cr = mir(rect(x0 + k * cell, r.y + (r.h - b) div 2, cell, b), r)
    dockSpots.add cr
    let s = m.spaces[i]
    withId(s.id):
      let h = control(idOf("dock"), cr, arTab, s.name, focusable = false, chosen = i == m.at)
      if h.hover and canHover(): ui.tip = s.name
      let on = i == m.at
      let to = drag.on and dropSpace == i
      if to or on or pressSeen(h): roundRect(inset(cr, dp(2)), dpf(10), if to: withAlpha(pal.accent, 70) else: onGround(if pressSeen(h): 30 else: 18))
      drawSpaceIcon(s, cr.x + cr.w div 2, cr.y + cr.h div 2, dp(17), if on: pal.ink else: withAlpha(pal.soft, 150))
      if h.clicked: goSpace(i)
      if h.held:
        menuSpace = i
        openPopupMenu("qaws:space", cr.x, cr.y)

proc findDrop() =
  ## (where the row dragged would go now)
  dropOn = Spot()
  dropSpace = -1
  dropSide = 0
  for i, r in dockSpots:
    if mouseIn(r): dropSpace = i
  if dropSpace >= 0: return
  let folder = block:
    var f = false
    withRow(m, drag.id, r): f = r.folder
    f
  if pageDrop.w > 0 and mouseIn(pageDrop) and not (sheetAt.w > 0 and over(sheetAt)) and not folder:
    if activeId() == 0 or drag.id in panes(): dropSide = 0
    else:
      let fx = float(ui.mx - pageDrop.x) / float(pageDrop.w)
      let fy = float(ui.my - pageDrop.y) / float(pageDrop.h)
      dropSide = if fy < 0.22 and fx > 0.25 and fx < 0.75: 3 elif fy > 0.78 and fx > 0.25 and fx < 0.75: 4
                 elif fx < 0.5: 1 else: 2
    return
  for s in spots:
    if mouseIn(s.r) and not (folder and s.sec != scPinned):
      dropOn = s
      return

proc chosenRows(): seq[Row] =
  for f in m.favs:
    if f.row.id in chosen: result.add f.row
  for s in m.spaces:
    for r in s.pinned & s.today:
      if r.id in chosen and not r.folder: result.add r

proc doneChoosing() =
  choosing = false
  chosen.clear()

proc moveChosen(sec: Section; space: int; folder = "") =
  ## All the tabs chosen moved: to today's or the kept ones of a space, or into a new folder there.
  let l = chosenRows()
  if l.len == 0: return
  undoPoint("Move")
  var at = 0
  var deep = 0
  if folder.len > 0:
    let f = m.addFolder(space, folder)
    withRow(m, f, r): r.open = true
    at = m.find(f).i + 1
    deep = 1
  elif sec == scPinned: at = m.spaces[space].pinned.len
  for x in l:
    m.leaveSplit(x.id)
    let was = m.find(x.id).space
    m.move(x.id, (if folder.len > 0: scPinned else: sec), space, at, deep)
    if folder.len > 0 or sec == scPinned: at = m.find(x.id).i + 1
    if was >= 0 and was != space and m.spaces[was].active == x.id: m.spaces[was].active = 0
  doneChoosing()
  tell2(trn(l.len, "{n} tab moved", "{n} tabs moved"), proc () = undoSide())
  changed()

proc shareRows*(l: seq[Row]; name = "") =
  ## Tabs given away as a list: their names and addresses.
  var t = if name.len > 0: name & "\n\n" else: ""
  for r in l:
    let u = if r.url.len > 0: r.url else: r.home
    if not r.folder and u.len > 0: t.add r.label & "\n" & u & "\n\n"
  discard share(text = t.strip)

proc chooseBar(r: Rect) =
  ## What can be done with the tabs chosen, over the sidebar's foot.
  roundRect(r, dpf(14), onGround(18))
  let st = style(bold = true, size = 0.92)
  let n = chosen.len
  let nr = rtl(rect(r.x + dp(12), r.y, dp(74), r.h), r)
  say(nr.x, midY(nr, st), if n == 0 and r.w > dp(310): tr("Choose") else: $n, pal.ink, st, w = nr.w)
  let b = dp(36)
  var x = r.x + r.w - dp(6)
  var did = ""
  var moveAt = Rect()
  template btn(key, glyph, tip: string; on: bool) =
    x -= b
    let q = rtl(rect(x, r.y + (r.h - b) div 2, b, b), r)
    if key == "move": moveAt = q
    if iconButton("choose" & key, glyph, tip, q, ink = pal.ink, enabled = on, size = 17).clicked: did = key
  btn("x", "x", "Done", true)
  btn("close", "archive", "Close Tabs", n > 0)
  btn("share", "share-2", "Share as a List", n > 0)
  if r.w > dp(262): btn("split", "columns-2", "Split View", n in 2 .. 4)
  btn("folder", "folder-plus", "New Folder With Them", n > 0)
  btn("move", "layers", "Move to Space", n > 0)
  case did
  of "x": doneChoosing()
  of "close":
    undoPoint("Close Tabs")
    for x in chosenRows(): closeRow(x.id, quiet = true)
    tell2(trn(n, "{n} tab closed", "{n} tabs closed"), proc () = undoSide())
    doneChoosing()
  of "share":
    shareRows(chosenRows())
    doneChoosing()
  of "split":
    let l = chosenRows()
    doneChoosing()
    show(l[0].id)
    for k in 1 .. l.high: askSplit(l[k - 1].id, l[k].id)
  of "folder": moveChosen(scPinned, m.at, tr("New Folder"))
  of "move": openPopupMenu("qaws:choose", moveAt.x, moveAt.y)
  else: discard

proc endDrag() =
  let id = drag.id
  drag = Drag()
  if id in chosen and chosen.len > 1 and (dropSpace in 0 .. m.spaces.high or (dropOn.r.w > 0 and dropSide == 0 and dropOn.sec != scFavorites)):
    # (one of several chosen: they all go)
    if dropSpace >= 0: moveChosen(m.find(id).section, dropSpace) else: moveChosen(dropOn.sec, m.at)
    dropSide = 0
    dropSpace = -1
    dropOn = Spot()
    return
  if dropSpace >= 0 or dropSide > 0 or dropOn.r.w > 0: undoPoint("Move")
  if dropSpace >= 0 and dropSpace < m.spaces.len:
    let w = m.find(id)
    if w.i >= 0 and (w.section == scFavorites or w.space != dropSpace):
      m.move(id, if w.section == scToday: scToday else: scPinned, dropSpace, 0)
      if m.spaces[w.space].active == id: m.spaces[w.space].active = 0
      tell2(tr("Moved to") & " " & m.spaces[dropSpace].name)
      changed()
  elif dropSide > 0: askSplit(activeId(), id, before = dropSide in {1, 3}, down = dropSide in {3, 4})
  elif dropOn.r.w > 0:
    m.leaveSplit(id)
    m.move(id, dropOn.sec, m.at, dropOn.at, dropOn.depth)
    if dropOn.folder > 0:
      withRow(m, dropOn.folder, f): f.open = true
    tell(id, "holdout", if dropOn.sec != scToday and prefs.peek: siteOf(hostOf(rowUrl(id))) else: "")
    haptic(hTap)
    changed()
  dropSide = 0
  dropSpace = -1
  dropOn = Spot()

proc drawDrag*() =
  ## The row under the finger, over everything.
  if not drag.on: return
  drag.x = ui.mx
  drag.y = ui.my
  keepPress()
  findDrop()
  if keyHit(KeyEsc):
    drag = Drag()
    return
  pushLayer(LayerTip)
  if dropOn.line.w > 0: roundRect(dropOn.line, dpf(1), pal.accent)
  if dropSide > 0:
    let p = pageDrop
    let r = case dropSide
            of 1: rect(p.x, p.y, p.w div 2, p.h)
            of 2: rect(p.x + p.w div 2, p.y, p.w - p.w div 2, p.h)
            of 3: rect(p.x, p.y, p.w, p.h div 2)
            else: rect(p.x, p.y + p.h div 2, p.w, p.h - p.h div 2)
    roundRect(inset(r, dp(10)), dpf(16), withAlpha(pal.accent, 70))
    let st = style(bold = true, size = 1.2)
    let s = tr("Open Side by Side")
    text(r.x + (r.w - textWidth(s, st)) div 2, midY(r, st), s, pal.onAccent, st)
  withRow(m, drag.id, row):
    let w = dp(220)
    let r = rect(drag.x - drag.dx, drag.y - drag.dy, w, rowH())
    floating(r, 12, pal.active)
    let ir = mir(rect(r.x + dp(11), r.y + (r.h - dp(18)) div 2, dp(18), dp(18)), r)
    if row.folder: icon("folder", ir.x + dp(9), ir.y + dp(9), dp(18), pal.ink)
    else: drawRowIcon(row, ir)
    say(ir.x + dp(28), midY(r), row.label, pal.activeInk, w = w - dp(50))
  popLayer()
  if not ui.mouseDown: endDrag()
  wakeIn(16)

proc sideWants*(w: int): int =
  ## How high the sidebar would be, `w` wide, with everything in it to be seen.
  let sp = m.cur
  var favs, n = 0
  for f in m.favs:
    if f.profile == sp.profile: inc favs
  if favs > 0: result += (favs + 3) div 4 * dp(56) + dp(6)
  for i in 0 ..< sp.pinned.len:
    if not hidden(sp.pinned, i) and not sp.folded: inc n
  if sp.pinned.len == 0: result += dp(4)
  n += sp.today.len + 1
  if choosing: result += dp(52)
  result += dp(42) + (if prefs.tools.len > 0: dp(38) else: 0) + dp(34 + 26 + 4) + max(n, 1) * (rowH() + dp(2)) + dp(74) + dp(46)
  if prefs.spaceNames and m.spaces.len > 1: result += dp(StripHigh + 4)
  let p = playing()
  if p != 0 and not (p in panes() and onTop == pnNone): result += dp(64)

proc drawSide*(r: Rect; float0 = false; bare = false) =
  ## The sidebar in `r`. `bare`: without the page's buttons and its address, which stand over it already.
  let pad = dp(10)
  let x = r.x + pad
  let w = r.w - 2 * pad
  var y = r.y + dp(6)
  let a = activeId()
  let l = live(a)
  # its own row: put away, and the page's back, forward, reload
  let b = dp(36)
  let top = rect(x, y, w, b)
  if not bare:
    if phoneNow:
      if iconButton("side", if float0: "chevron-down" else: "layout-grid", if float0: "Close" else: "Every Space at Once", mir(rect(x, y, b, b), top), ink = pal.soft).clicked:
        if float0: sideFloat = false else: act(acSpaces)
    elif iconButton("side", (if prefs.right != arabic: "panel-right" else: "panel-left"), (if float0 and not narrowNow: "Keep the Sidebar" else: "Put the Sidebar Away"), mir(rect(x, y, b, b), top), ink = pal.soft).clicked: act(acSide)
    if iconButton("sidenotes", "notebook-pen", "Notes", mir(rect(x + b + dp(2), y, b, b), top), ink = if noteHere() > 0: pal.accent else: pal.soft, on = noteSide or onTop == pnNote).clicked: act(acNotes)
    let can = l != nil and onTop == pnNone
    if iconButton("reload", if can and l.loading: "x" else: "rotate-cw", if can and l.loading: "Stop" else: "Reload",
                  mir(rect(x + w - b, y, b, b), top), ink = pal.soft, enabled = a > 0).clicked:
      if l != nil and l.loading: tell(a, "halt") else: act(acReload)
    let fw = iconButton("fwd", if arabic: "arrow-left" else: "arrow-right", "Forward", mir(rect(x + w - 2 * b, y, b, b), top), ink = pal.soft, enabled = can and l.canForward)
    if fw.clicked: act(acForward)
    let bk = iconButton("back", if arabic: "arrow-right" else: "arrow-left", "Back", mir(rect(x + w - 3 * b, y, b, b), top), ink = pal.soft, enabled = (can and l.canBack) or onTop != pnNone)
    if bk.held and can: openPast(a, x + w - 3 * b, y + b)
    elif bk.clicked: act(acBack)
    y += b + dp(6)
  # (a phone has it on its bar)
  if not phoneNow and not bare:
    addressPill(rect(x, y, w, dp(42)))
    y += dp(42) + dp(10)
  # the page's buttons the person keeps at hand
  if prefs.tools.len > 0:
    let tr0 = rect(x, y - dp(4), w, dp(36))
    var n = 0
    for (kind, name, glyph) in PageTools:
      if name in prefs.tools: inc n
    let step = min(dp(42), w div max(1, n))
    var i = 0
    for (kind, name, glyph) in PageTools:
      if name notin prefs.tools: continue
      if iconButton("stool" & name, glyph, name, mir(rect(x + i * step, tr0.y, min(step, dp(36)), dp(36)), tr0), ink = pal.soft, enabled = a > 0 or kind in {acNotes, acSpaces}).clicked: act(kind)
      inc i
    y += dp(38)
  spotsNext.setLen(0)
  let fh = favorites(rect(x, y, w, 0))
  if fh > 0: y += fh + dp(6)
  let dockH = dp(46)
  let named = namesNow(r.h)
  var foot = r.y + r.h - dockH - (if named: dp(StripHigh + 4) else: 0)
  if choosing:
    foot -= dp(52)
    chooseBar(rect(x, foot + dp(2), w, dp(46)))
  let ph = nowPlaying(rect(x, y, w, foot - y))
  foot -= ph
  # the space's list -- and, drawn in by a finger, the next one's
  let area = rect(r.x + dp(6), y, r.w - dp(12), foot - y)
  if not swiping and swipeFrom == 0: swipeDx = 0
  let dir = 1
  let toward = m.at + (if swipeDx * dir < 0: 1 else: -1)
  pushClip(rect(r.x, area.y, r.w, area.h))
  if swipeDx != 0 and toward in 0 .. m.spaces.high:
    list(rect(area.x + swipeDx, area.y, area.w, area.h), m.at)
    list(rect(area.x + swipeDx + (if swipeDx < 0: r.w else: -r.w), area.y, area.w, area.h), toward)
  else:
    # (the new space's list comes in from its side)
    let t = if prefs.motion: clamp(float(ui.now - wentAt) / 200, 0, 1) else: 1.0
    let off = int(float(r.w) * 0.35 * (1 - t) * (1 - t)) * wentWay
    if t < 1: wakeIn(16)
    list(rect(area.x + off + (if swipeDx != 0: swipeDx div 4 else: 0), area.y, area.w, area.h), m.at)
  popClip()
  swap(spots, spotsNext)
  if named: spaceStrip(rect(x, r.y + r.h - dockH - dp(StripHigh + 2), w, dp(StripHigh)))
  dock(rect(x, r.y + r.h - dockH, w, dockH - dp(4)), spaces = not named)
  holdFrame()
  if swipeFrom != 0:
    let t = m.at + swipeFrom * dir
    if t in 0 .. m.spaces.high:
      wentAt = ui.now
      wentWay = if swipeFrom * dir > 0: dir else: -dir
      goSpace(t)
    elif t > m.spaces.high and m.spaces[m.at].today.len + m.spaces[m.at].pinned.len > 0:
      tell2("Another space?", proc () = act(acNewSpace), "New Space")
    swipeFrom = 0
    swipeDx = 0
  if not ui.mouseDown: swipeDx = 0
  swiping = false

var railFor = 0                     ## (the tab the icons were last scrolled to)

const RailW* = 56                   ## the sidebar put away: its icons alone, this wide (design pixels)

proc drawRail*(r: Rect) =
  ## The sidebar put away, not gone: its button where it was, the tabs as their icons, the spaces.
  let b = dp(40)
  let x = r.x + (r.w - b) div 2
  var y = r.y + dp(6)
  let a = activeId()
  template cell(): Rect = (let q = rect(x, y, b, b); y += b + dp(2); q)
  if iconButton("side", if prefs.right != arabic: "panel-right" else: "panel-left", "Show the Sidebar", cell(), ink = pal.soft).clicked: act(acSide)
  if iconButton("railnew", "plus", "New Tab", cell(), ink = pal.soft).clicked: startBar()
  let dockH = (if downs.len > 0: 5 else: 4) * (b + dp(2)) + dp(4)
  let foot = r.y + r.h - dockH
  # its tabs: favorites, kept, today's -- a line between
  let area = rect(r.x, y + dp(4), r.w, foot - y - dp(8))
  let gapWas = ui.m.gap
  ui.m.gap = 0
  pushFrame(area)
  beginScroll(area.h, "qaws:rail", framed = false)
  template tab(row0: Row; sec: Section) =
    block:
      let row = row0
      let q0 = place(0, b + dp(2), fill = true)
      let q = rect(x, q0.y, b, b)
      if row.id == a and railFor != a:
        railFor = a
        bringIntoSight(q0)
      withId(row.id):
        let id = idOf("rail")
        let h = interact(id, q, focusable = false)
        accessNode(arListItem, row.label, id = id, r = q, states = (if row.id == a: {asSelected} else: {}))
        if h.hover and canHover(): ui.tip = row.label
        let on = row.id in panes() and onTop == pnNone
        if on: roundRect(q, dpf(12), pal.active)
        elif pressSeen(h) or (h.hover and canHover()): roundRect(q, dpf(12), onGround(if pressSeen(h): 26 else: 15))
        let l = live(row.id)
        let awake = l != nil and l.started and not l.asleep
        let s = dp(20)
        if on and l != nil and l.loading: spin(q.x + b div 2, q.y + b div 2, dp(19), pal.accent)
        else: drawRowIcon(row, rect(q.x + (b - s) div 2, q.y + (b - s) div 2, s, s), dim = sec != scToday and not awake)
        if l != nil and l.media.playing: disc(float(q.x + b) - dpf(8), float(q.y) + dpf(8), dpf(4), pal.accent)
        if h.held:
          menuId = row.id
          openPopupMenu("qaws:row", ui.mx, ui.my)
        elif h.clicked: show(row.id)
  template line() =
    block:
      let q = place(0, dp(10), fill = true)
      fill(rect(q.x + dp(16), q.y + dp(5), q.w - dp(32), max(1, dp(1))), withAlpha(pal.ink, 40))
  var some = false
  for f in m.favs:
    if f.profile == m.cur.profile:
      tab(f.row, scFavorites)
      some = true
  if some: line()
  some = false
  for i in 0 ..< m.cur.pinned.len:
    if not m.cur.pinned[i].folder and not hidden(m.cur.pinned, i):
      tab(m.cur.pinned[i], scPinned)
      some = true
  if some: line()
  for row in m.cur.today: tab(row, scToday)
  endScroll()
  discard popFrame()
  ui.m.gap = gapWas
  # its foot: the space, the library, the settings
  y = foot + dp(4)
  let sr = cell()
  let sh = control(idOfLabel("qaws", "railspace"), sr, arButton, m.cur.name, focusable = false)
  if sh.hover and canHover(): ui.tip = m.cur.name
  if sh.down or (sh.hover and canHover()): roundRect(sr, dpf(10), onGround(if sh.down: 26 else: 15))
  drawSpaceIcon(m.cur, sr.x + b div 2, sr.y + b div 2, dp(19), pal.ink)
  if sh.held:
    menuSpace = m.at
    openPopupMenu("qaws:space", sr.x, sr.y)
  elif sh.clicked: openPopupMenu("qaws:goto", sr.x + b, sr.y)
  if iconButton("railnotes", "notebook-pen", "Notes", cell(), ink = if noteHere() > 0: pal.accent else: pal.soft, on = noteSide or onTop == pnNote).clicked: act(acNotes)
  if downs.len > 0: downsButton("raildowns", cell())
  if iconButton("raillib", "archive", "Library", cell(), ink = pal.soft, on = onTop == pnLibrary).clicked:
    if onTop == pnLibrary: onTop = pnNone else: openLib(libTab)
  if iconButton("railgear", "settings", "Settings", cell(), ink = pal.soft, on = onTop == pnSettings).clicked:
    onTop = if onTop == pnSettings: pnNone else: pnSettings

proc swipePart*(): (float, int) =
  ## (how far a finger has drawn the next space in, and which)
  if swipeDx == 0: return (0.0, -1)
  let dir = 1
  (clamp(float(abs(swipeDx)) / float(max(1, dp(prefs.sideW))), 0, 1), m.at + (if swipeDx * dir < 0: 1 else: -1))

proc keysFor(k: string): string = (if phoneNow: "" else: k)
  ## (a phone's menu says no shortcuts: there is no keyboard to press them on)

proc sideMenus*() =
  ## The menus of rows, spaces and "New".
  popupMenu "qaws:row":
    let id = menuId
    let w = m.find(id)
    if w.i >= 0:
      let row = m.row(w)
      if row.folder:
        if menuItem("Rename"): startRename(id)
        if menuItem("Change Icon..."): iconFor = id
        if row.feed.len > 0:
          if menuItem("Get the Newest Now"):
            m.row(w).open = true
            refreshFeed(id)
          if menuItem("Stop Following"):
            m.row(w).feed = ""
            changed()
        if menuItem("New Folder Inside"):
          startRename(m.addFolder(w.space, tr("New Folder"), at = w.i + 1, depth = min(5, row.depth + 1)))
          m.spaces[w.space].pinned[w.i].open = true
        if menuItem("Open All"): openFolder(id)
        if menuItem("Share as a List"): shareRows(m.spaces[w.space].pinned[w.i + 1 ..< blockEnd(m.spaces[w.space].pinned, w.i)], row.label)
        menuSeparator()
        if menuItem("Delete Folder"): dropRow(id)
      else:
        if w.section == scToday:
          if menuItem("Pin Tab"): pin(id)
        else:
          if menuItem("Unpin Tab"): pin(id)
        if menuItem(if w.section == scFavorites: "Remove from Favorites" else: "Add to Favorites"): favorite(id)
        if menuItem("Rename"): startRename(id)
        if menuItem("Change Icon..."): iconFor = id
        submenu "Move to Space":
          for i in 0 ..< m.spaces.len:
            if i != w.space or w.section == scFavorites:
              if menuItem(m.spaces[i].name):
                undoPoint("Move")
                m.move(id, if w.section == scToday: scToday else: scPinned, i, 0)
                changed()
        menuSeparator()
        if activeId() > 0 and id notin panes():
          if menuItem("Open Side by Side"): askSplit(activeId(), id)
        if m.splitOf(id) >= 0:
          if menuItem("Leave the Split"):
            m.leaveSplit(id)
            changed()
        if menuItem("Duplicate Tab"): newTab(row.url, under = id)
        if menuItem("Copy Link"): copyLink(id)
        if menuItem("Keep Awake", checked = row.awake): keepAwake(id)
        if menuItem("Choose Several Tabs"):
          choosing = true
          chosen.incl id
        if prefs.syncOn and others.len > 0 and not privateRow(id):
          submenu "Send Tab to a Device":
            for d in others:
              if menuItem(d.name):
                let l0 = live(id)
                sendTab(d, rowUrl(id), rowTitle(id), if l0 != nil: l0.far else: 0.0)
                tell2(tr("Sent to") & " " & d.name)
        if w.section != scToday and row.home != row.url and row.url.len > 0:
          if menuItem("Back to Its Pinned Page"):
            m.row(w).url = row.home
            if live(id) != nil: go(id, row.home)
            changed()
          if menuItem("Pin This Page Instead"):
            m.row(w).home = row.url
            changed()
        menuSeparator()
        if w.section == scToday:
          if menuItem("Close Tab"): closeRow(id)
          if menuItem("Close Tabs Below"):
            let l = m.spaces[w.space].today
            undoPoint("Close Tabs Below")
            for k in countdown(l.high, w.i + 1): closeRow(l[k].id, quiet = true)
        else:
          if live(id) != nil and menuItem("Let Go of the Page"): closeRow(id)
          if menuItem("Delete"): dropRow(id)
  popupMenu "qaws:space":
    let i = clamp(menuSpace, 0, m.spaces.high)
    if menuItem("Name, Icon and Color..."):
      goSpace(i)
      spaceEdit = i
    if menuItem("New Folder"):
      goSpace(i)
      startRename(m.addFolder(i, tr("New Folder")))
      changed()
    if menuItem("Move Earlier", enabled = i > 0):
      m.moveSpace(i, i - 1)
      changed()
    if menuItem("Move Later", enabled = i < m.spaces.high):
      m.moveSpace(i, i + 1)
      changed()
    menuSeparator()
    if menuItem("Tidy Today's Tabs", enabled = m.spaces[i].today.len > 1):
      goSpace(i)
      tidyTabs()
    if menuItem("Clear Today's Tabs", enabled = m.spaces[i].today.len > 0):
      goSpace(i)
      clearTabs()
    if not m.spaces[i].private:
      submenu "Archive Its Tabs After":
        for (h, words) in [(-1, "As in the Settings"), (0, "Never"), (12, "12 h"), (24, "1 day"), (168, "7 days"), (720, "30 days")]:
          if menuItem(words, checked = m.spaces[i].keeps == h):
            m.spaces[i].keeps = h
            changed()
      menuSeparator()
      if menuItem("Share as a List"): shareRows(m.spaces[i].pinned & m.spaces[i].today, m.spaces[i].name)
      if menuItem("As a File...") and onGive != nil: onGive(i)
      menuSeparator()
    if menuItem(if m.spaces[i].private: "Close Private Space" else: "Delete Space", enabled = m.spaces.len > 1): dropSpaceAt(i)
  popupMenu "qaws:choose":
    for i in 0 ..< m.spaces.len:
      if menuItem(m.spaces[i].name): moveChosen(scToday, i)
    menuSeparator()
    if menuItem("Pin Here"): moveChosen(scPinned, m.at)
  popupMenu "qaws:split":
    let sp = m.splitOf(activeId())
    if sp >= 0:
      if menuItem("Next Page of the Split", (if phoneNow: "" else: "F6")): act(acNextPane)
      if menuItem("Swap the Pages"):
        reverse(m.splits[sp].panes)
        reverse(m.splits[sp].parts)
        changed()
      if menuItem(if m.splits[sp].down: "Side by Side" else: "One Over the Other"):
        m.splits[sp].down = not m.splits[sp].down
        changed()
      if menuItem("The Same Size"):
        for p in m.splits[sp].parts.mitems: p = 1.0 / float(m.splits[sp].parts.len)
        changed()
      menuSeparator()
      if menuItem("Leave the Split"): act(acUnsplit)
  popupMenu "qaws:goto":
    for i in 0 ..< m.spaces.len:
      if menuItem(m.spaces[i].name, checked = i == m.at): goSpace(i)
    menuSeparator()
    if menuItem("Every Space at Once"): act(acSpaces)
    if menuItem("New Space"): act(acNewSpace)
  popupMenu "qaws:make":
    if menuItem("New Tab", keysFor("Ctrl+T")): act(acNewTab)
    if menuItem("New Private Tab", keysFor("Ctrl+Shift+N")): act(acPrivate)
    menuSeparator()
    if menuItem("New Space"): act(acNewSpace)
    if menuItem("New Folder"): startRename(m.addFolder(m.at, tr("New Folder")))
    if menuItem("New Live Folder"): act(acLive)
    if menuItem("New Note"): act(acNewNote)
    if menuItem("New Easel"): act(acEasel)
    menuSeparator()
    if canUndoSide() and menuItem("Undo in the Sidebar"): act(acUndo)
    if menuItem("Choose Several Tabs"): act(acSelect)
    if prefs.syncOn and menuItem("Tabs on Your Other Devices"): act(acDevices)
    if menuItem("What Is Awake"): act(acAwake)
    menuSeparator()
    if menuItem("Add-ons"): act(acAddons)
    if menuItem("Settings", keysFor("Ctrl+,")): act(acSettings)
