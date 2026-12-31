## An easel: a sheet to draw on -- a pen, a marker, lines, arrows, boxes, words, a picture of a page --
## kept as what was drawn, not as pixels, so it stays sharp and small. A pen's pressure makes its line
## thicker.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, math, os, times, strutils]
import retroui, retroui/[system, device, picture, imaging, jobs, systemfiles]
import model, state, look, acts, keeping

type
  MarkKind = enum mkPen, mkMarker, mkLine, mkArrow, mkBox, mkOval, mkText, mkPicture
  Pt = tuple[x, y, p: float32]             ## in thousandths of the sheet's width; how hard it was pressed
  Mark = object
    kind: MarkKind
    ink: int                               ## Inks' index
    size: float32
    pts: seq[Pt]
    text: string                           ## its words; a picture's file

const Inks = [(24, 26, 32), (226, 54, 54), (240, 140, 20), (242, 196, 24), (36, 158, 84), (28, 100, 226), (132, 70, 214), (255, 255, 255)]

var
  marks, undone: seq[Mark]
  version = 0                              ## (what is drawn has changed: its picture is made again)
  openId = 0
  dirtyAt = 0
  tool = 0                                 ## 0 pen, 1 marker, 2 rubber, 3 line, 4 arrow, 5 box, 6 oval, 7 words
  ink0 = 0
  size0 = 1
  now0: Mark
  drawing0 = false
  wordsOpen = false
  words = ""
  wordsAt: Pt

proc folder(): string = dataDir() / "easels"
proc fileOf(id: int): string = folder() / $id & ".json"

proc toText(l: seq[Mark]): string =
  var a = newJArray()
  for m0 in l:
    var p = newJArray()
    for q in m0.pts: p.add %[round(float(q.x) * 10).int, round(float(q.y) * 10).int, round(float(q.p) * 100).int]
    a.add %*{"k": ord(m0.kind), "c": m0.ink, "s": m0.size, "p": p, "t": m0.text}
  $a

proc marksOf(text: string): seq[Mark] =
  try:
    for x in parseJson(text).getElems:
      var m0 = Mark(kind: MarkKind(clamp(x{"k"}.getInt, 0, ord(high(MarkKind)))), ink: clamp(x{"c"}.getInt, 0, Inks.high), size: x{"s"}.getFloat.float32, text: x{"t"}.getStr)
      for q in x{"p"}.getElems: m0.pts.add (float32(q{0}.getInt) / 10, float32(q{1}.getInt) / 10, float32(q{2}.getInt) / 100)
      if m0.pts.len > 0: result.add m0
  except CatchableError: discard

proc save0() =
  if openId == 0 or dirtyAt == 0: return
  dirtyAt = 0
  let (f, t, n) = (fileOf(openId), marks.toText, nextNumber())
  discard job(proc (): bool {.gcsafe.} = keepWhole(f, t, n), key = "easel:" & f)

proc touched() =
  inc version
  dirtyAt = max(1, ui.now)
  if easelAt in 0 .. m.easels.high: m.easels[easelAt].at = nowSec()
  changed()

proc put(m0: Mark) =
  marks.add m0
  undone.setLen(0)
  touched()

proc dropEasel*(i: int) =
  ## Out of the list; its files go as Qaws next begins (`sweepEasels`).
  if i notin 0 .. m.easels.high: return
  if openId == m.easels[i].id: openId = 0
  m.easels.delete(i)
  changed()

proc sweepEasels*() =
  ## Drawings that are in no list any more, here or in a copy of the last days, taken away.
  var has: seq[int]
  for e in m.easels: has.add e.id
  let (dir, kept) = (folder(), modelFile())
  discard job(proc (): bool {.gcsafe.} =
    try:
      var gone: seq[(string, int)]
      for k, f in walkDir(dir):
        var n = 0
        let name = f.extractFilename
        while n < name.len and name[n] in Digits: inc n
        if n in 1 .. 9 and parseInt(name[0 ..< n]) notin has: gone.add (f, parseInt(name[0 ..< n]))
      if gone.len > 0:
        for d in daysOf(kept):
          for e in fromText(readFile(d.file)).easels: has.add e.id
        for (f, id) in gone:
          if id notin has: removeFile(f)
    except CatchableError: discard
    true)

proc tint(i: int; dark: bool): Color =
  let (r, g, b) = Inks[i]
  if i == 0 and dark: color(238, 239, 243) elif i == 7 and not dark: color(150, 154, 164) else: color(r, g, b)

proc ribbon(m0: Mark; at: Rect; k: float; c: Color) =
  ## A stroke as one shape: its two edges, round at both ends -- so a marker's own crossings are not darker.
  let n = m0.pts.len
  template px(i: int): (float, float) = (float(at.x) + float(m0.pts[i].x) * k, float(at.y) + float(m0.pts[i].y) * k)
  let w0 = float(m0.size) * k
  if n == 1:
    let (x, y) = px(0)
    disc(x, y, w0 / 2, c)
    return
  var left, right: seq[(float, float)]
  for i in 0 ..< n:
    let (x0, y0) = px(max(0, i - 1))
    let (x1, y1) = px(min(n - 1, i + 1))
    let (x, y) = px(i)
    var (dx, dy) = (x1 - x0, y1 - y0)
    let d = max(0.001, hypot(dx, dy))
    dx = dx / d
    dy = dy / d
    let h = w0 / 2 * (if m0.kind == mkPen: 0.45 + 0.75 * float(m0.pts[i].p) else: 1.0)
    if i == 0 or i == n - 1:
      # (a round end)
      let a0 = arctan2(dy, dx) + (if i == 0: PI / 2 else: -PI / 2)
      for q in 0 .. 6:
        let a = a0 + PI * float(q) / 6
        if i == 0: left.add (x + cos(a) * h, y + sin(a) * h) else: right.add (x + cos(a) * h, y + sin(a) * h)
    else:
      left.add (x + dy * h, y - dx * h)
      right.add (x - dy * h, y + dx * h)
  # (once round: out along one edge, back along the other)
  var all: seq[(float, float)]
  for q in left: all.add q
  if n > 1:
    for q in right[right.len - 7 .. ^1]: all.add q
    for i in countdown(right.len - 8, 0): all.add right[i]
  polygon(all, c)

proc drawMark0(m0: Mark; at: Rect; k: float; dark: bool) =
  let c = tint(m0.ink, dark)
  let w = max(1.0, float(m0.size) * k)
  template px(i: int): (float, float) = (float(at.x) + float(m0.pts[i].x) * k, float(at.y) + float(m0.pts[i].y) * k)
  case m0.kind
  of mkPen: ribbon(m0, at, k, c)
  of mkMarker: ribbon(m0, at, k, withAlpha(c, 96))
  of mkLine, mkArrow:
    let (x0, y0) = px(0)
    let (x1, y1) = px(m0.pts.high)
    thickLine(x0, y0, x1, y1, w, c)
    disc(x0, y0, w / 2, c)
    disc(x1, y1, w / 2, c)
    if m0.kind == mkArrow:
      let a = arctan2(y1 - y0, x1 - x0)
      let h = max(w * 4.2, 14 * k)
      for s in [-0.5, 0.5]:
        let (x2, y2) = (x1 - cos(a + s) * h, y1 - sin(a + s) * h)
        thickLine(x1, y1, x2, y2, w, c)
        disc(x2, y2, w / 2, c)
  of mkBox, mkOval:
    let (x0, y0) = px(0)
    let (x1, y1) = px(m0.pts.high)
    let r = rect(int(min(x0, x1)), int(min(y0, y1)), max(2, int(abs(x1 - x0))), max(2, int(abs(y1 - y0))))
    roundFrame(r, (if m0.kind == mkBox: 10 * k else: float(min(r.w, r.h)) / 2), w, c)
  of mkText:
    let (x, y) = px(0)
    let st = style(bold = true, size = float(m0.size) * k * 5.5 / float(FontH))
    var yy = int(y)
    for l in m0.text.splitLines:
      text(int(x), yy, l, c, st)
      yy += lineHeight(st)
  of mkPicture:
    let (x0, y0) = px(0)
    let (x1, y1) = px(m0.pts.high)
    let r = rect(int(x0), int(y0), int(x1 - x0), int(y1 - y0))
    let b = pictureBitmap(m0.text, r.w, r.h)
    if b != nil: drawBitmap(r, b, 8 * k) else: roundRect(r, 8 * k, onGround(20))

proc near(m0: Mark; x, y, tol: float): bool =
  ## The rubber at (x, y) is on this mark.
  case m0.kind
  of mkBox, mkOval, mkPicture:
    let a = m0.pts[0]
    let b = m0.pts[^1]
    let inX = x > min(a.x, b.x) - tol and x < max(a.x, b.x) + tol
    let inY = y > min(a.y, b.y) - tol and y < max(a.y, b.y) + tol
    if m0.kind == mkPicture: return false          # (a page drawn on is not rubbed out by the way)
    inX and inY and (abs(x - a.x) < tol or abs(x - b.x) < tol or abs(y - a.y) < tol or abs(y - b.y) < tol)
  of mkText:
    x > m0.pts[0].x - tol and x < m0.pts[0].x + float(m0.text.len) * m0.size * 3 and y > m0.pts[0].y - tol and y < m0.pts[0].y + m0.size * 8
  else:
    for i in 0 ..< m0.pts.len:
      let a = m0.pts[i]
      let b = m0.pts[min(i + 1, m0.pts.high)]
      let (dx, dy) = (float(b.x - a.x), float(b.y - a.y))
      let l = dx * dx + dy * dy
      let t = if l <= 0: 0.0 else: clamp(((x - a.x) * dx + (y - a.y) * dy) / l, 0, 1)
      if hypot(x - (a.x + t * dx), y - (a.y + t * dy)) < tol + m0.size / 2: return true
    false

proc exportIt(name: string): string =
  ## The sheet as a picture, 1600 across: its file ("" when it could not be).
  var bottom = 560.0
  for m0 in marks:
    for q in m0.pts: bottom = max(bottom, float(q.y) + float(m0.size) * (if m0.kind == mkText: 8 else: 1) + 24)
  let (w, h) = (1600, int(min(4000.0, bottom * 1.6)))
  let b = offscreen(w, h):
    fill(rect(0, 0, w, h), color(255, 255, 255))
    for m0 in marks: drawMark0(m0, rect(0, 0, w, h), 1.6, false)
  let f = dataDir() / (name & ".png")
  if b != nil and b.savePng(f): f else: ""

proc easelPanel*(r: Rect) =
  if easelAt notin 0 .. m.easels.high:
    onTop = pnLibrary
    return
  let id = m.easels[easelAt].id
  if openId != id:
    save0()
    openId = id
    marks = try: marksOf(readFile(fileOf(id))) except CatchableError: @[]
    undone.setLen(0)
    drawing0 = false
    inc version
  if easelPicture.len > 0:
    # (a picture of a page: at the sheet's top, as wide as leaves room beside it)
    let from0 = easelPicture
    easelPicture = ""
    let to = folder() / $id & "-" & $marks.len & ".jpg"
    try:
      createDir(folder())
      moveFully(from0, to)
      let b = pictureFromBytes(readFile(to), 2000, 2000)
      if b != nil and b.w > 0:
        let w = 760'f32
        put(Mark(kind: mkPicture, size: 1, text: to, pts: @[(120'f32, 40'f32, 1'f32), (120 + w, 40 + w * float32(b.h) / float32(b.w), 1'f32)]))
        if m.easels[easelAt].title.len == 0: m.easels[easelAt].title = rowTitle(activeId())
        tool = 0
        ink0 = 1
    except CatchableError as e: tell2(tr("Not kept:") & " " & e.msg)
  let dark = pal.dark
  roundRect(r, dpf(12), pal.card)
  # (a phone: what is drawn with stands under the sheet, in two rows)
  let tight = r.w < dp(800)
  let feet = if tight: dp(96) else: 0
  let sheet = rect(r.x, r.y + dp(56), r.w, r.h - dp(56) - feet)
  let k = float(sheet.w) / 1000
  # what is drawn: kept as it was while nothing of it changes
  pushClip(sheet)
  memo("qaws:easel", (version, sheet.x, sheet.y, sheet.w, sheet.h, dark)):
    # (dots to draw by)
    let step = max(8, int(25 * k))
    var y = sheet.y + step
    while y < sheet.y + sheet.h:
      var x = sheet.x + step
      while x < sheet.x + sheet.w:
        fill(rect(x, y, max(1, dp(1)), max(1, dp(1))), withAlpha(pal.ink, 40))
        x += step
      y += step
    for m0 in marks: drawMark0(m0, sheet, k, dark)
  let h = interact(idOfLabel("qaws", "sheet"), sheet, focusable = false, drags = true)
  accessNode(arImage, "Easel", id = idOfLabel("qaws", "sheet"), r = sheet)
  let here: Pt = (float32(float(ui.mx - sheet.x) / k), float32(float(ui.my - sheet.y) / k), float32(clamp(ui.pressure, 0.05, 1.0)))
  const kinds = [mkPen, mkMarker, mkPen, mkLine, mkArrow, mkBox, mkOval, mkText]
  const sizes = [[2.2, 4.0, 8.0], [12.0, 20.0, 34.0], [10.0, 18.0, 34.0], [2.2, 4.0, 8.0], [2.2, 4.0, 8.0], [2.2, 4.0, 8.0], [2.2, 4.0, 8.0], [3.6, 5.4, 9.0]]
  let size = float32(sizes[tool][size0])
  if ui.pressed and mouseIn(sheet) and canInput() and not drawing0:
    if tool == 7:
      wordsAt = here
      words = ""
      wordsOpen = true
    else:
      drawing0 = true
      now0 = Mark(kind: kinds[tool], ink: ink0, size: size, pts: @[here])
  if drawing0:
    keepPress()
    if tool == 2:
      for i in countdown(marks.high, 0):
        if near(marks[i], float(here.x), float(here.y), float(size) / 2):
          undone.setLen(0)
          marks.delete(i)
          touched()
    else:
      let l = now0.pts[^1]
      if hypot(here.x - l.x, here.y - l.y) * k > 1.6:
        if now0.kind in {mkPen, mkMarker}:
          # (half way to the finger each time: a hand's shake is smoothed, its corners stay)
          now0.pts.add ((l.x + here.x * 3) / 4, (l.y + here.y * 3) / 4, (l.p + here.p) / 2)
        else: now0.pts = @[now0.pts[0], here]
      drawMark0(now0, sheet, k, dark)
    if not ui.mouseDown:
      drawing0 = false
      if tool != 2 and (now0.kind in {mkPen, mkMarker} or now0.pts.len > 1): put(now0)
      ui.redraw = true
  popClip()
  discard h
  # the tools
  let bar = rect(r.x + dp(8), r.y + dp(6), r.w - dp(16), dp(44))
  var x = bar.x
  let b = dp(40)
  template at0(): Rect = (let q = rect(x, bar.y + dp(2), b, b); x += b + dp(2); q)
  if iconButton("ezback", if arabic: "arrow-right" else: "arrow-left", "Back", at0(), ink = pal.soft).clicked:
    save0()
    onTop = pnNone
  x += dp(6)
  const tools = [("pen", "Pen"), ("highlighter", "Marker"), ("eraser", "Rubber"), ("minus", "Line"), ("move-up-right", "Arrow"), ("square", "Box"), ("circle", "Oval"), ("type", "Words")]
  let low = rect(r.x + dp(8), r.y + r.h - feet, r.w - dp(16), feet)
  if tight: fill(rect(r.x, low.y, r.w, max(1, dp(1))), withAlpha(pal.ink, 26))
  for i, (g, n) in tools:
    let q = if tight: rect(low.x + i * low.w div tools.len + (low.w div tools.len - b) div 2, low.y + dp(6), b, b) else: at0()
    if tool == i: roundRect(q, dpf(10), withAlpha(pal.accent, if pal.dark: 80 else: 44))
    if iconButton("ez" & g, g, n, q, ink = if tool == i: pal.accent else: pal.ink).clicked: tool = i
  x += dp(8)
  let inkW = if tight: (low.w - 3 * dp(34) - dp(6)) div Inks.len else: dp(32)
  if tight: x = low.x
  for i in 0 .. Inks.high:
    let q = rect(x + (inkW - dp(32)) div 2, (if tight: low.y + dp(55) else: bar.y + dp(8)), dp(28), dp(28))
    x += inkW
    let hit = control(idOfLabel("qaws:ink", $i), rect(q.x, q.y - dp(4), min(inkW, dp(32)), dp(36)), arRadioButton, "Color", focusable = false, checked = ink0 == i)
    if ink0 == i: ring(float(q.x) + dpf(14), float(q.y) + dpf(14), dpf(14), dpf(2.4), pal.accent)
    disc(float(q.x) + dpf(14), float(q.y) + dpf(14), dpf(9.5), tint(i, dark))
    if hit.clicked:
      ink0 = i
      if tool == 2: tool = 0
  x += dp(4)
  for i in 0 .. 2:
    let q = rect(x, (if tight: low.y + dp(51) else: bar.y + dp(4)), dp(34), dp(36))
    x += dp(34)
    let hit = control(idOfLabel("qaws:size", $i), q, arRadioButton, "Thickness", focusable = false, checked = size0 == i)
    if size0 == i: roundRect(q, dpf(10), onGround(24))
    disc(float(q.x) + dpf(17), float(q.y) + dpf(18), dpf([2.4, 4.4, 7.4][i]), pal.ink)
    if hit.clicked: size0 = i
  var e = bar.x + bar.w
  template atE(): Rect = (e -= b; rect(e, bar.y + dp(2), b, b))
  if iconButton("ezshare", "share-2", "Share", atE(), ink = pal.soft, enabled = marks.len > 0).clicked:
    let f = exportIt("easel")
    if f.len > 0: discard share(files = [f], title = m.easels[easelAt].title)
  if iconButton("ezsave", "download", "Save as a Picture", atE(), ink = pal.soft, enabled = marks.len > 0).clicked:
    let f = exportIt("easel")
    if f.len > 0 and copyToShared(f, name = "Qaws easel " & getTime().local.format("yyyy-MM-dd HH.mm") & ".png").len > 0: tell2("Saved in Pictures")
    else: tell2("The picture could not be saved")
  if iconButton("ezredo", "redo-2", "Redo", atE(), ink = pal.soft, enabled = undone.len > 0).clicked or keyHit(KeyY) and CtrlPressed in ui.mods and undone.len > 0:
    marks.add undone.pop()
    touched()
  if iconButton("ezundo", "undo-2", "Undo", atE(), ink = pal.soft, enabled = marks.len > 0).clicked or keyHit(KeyZ) and CtrlPressed in ui.mods and marks.len > 0:
    undone.add marks.pop()
    touched()
  dialog(wordsOpen, "Words", 420):
    discard editArea(words, lines = 3)
    row:
      spring()
      if button("Cancel"): wordsOpen = false
      if button("Put", isDefault = true, accent = true):
        wordsOpen = false
        if words.strip.len > 0: put(Mark(kind: mkText, ink: ink0, size: size, pts: @[wordsAt], text: words.strip))
  if dirtyAt > 0:
    if ui.now - dirtyAt > 1200: save0() else: wakeIn(1300)

proc easelGone*() =
  ## (left: what was drawn is kept now)
  if dirtyAt > 0: save0()

proc easelKept*() =
  ## (the app put away: kept here and now, it may never come back)
  if openId == 0 or dirtyAt == 0: return
  dirtyAt = 0
  discard keepWhole(fileOf(openId), marks.toText, nextNumber())
