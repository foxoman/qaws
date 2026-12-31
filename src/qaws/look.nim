## The app's look: Harmony, flat -- one plain color for the window, made from the space's own, white
## or near-black cards on it, a hue to choose with. System fonts; the only light and shadow are under
## what floats.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[math, tables, os, strutils, hashes, json, times, base64]
import retroui, retroui/[motion, jobs, imaging, picture]
from retroui/uirelays/screen import getWindowLayout
from retroui/platform import systemText
from retroui/system import systemLanguage
import model, state, omni, answers, icons, engine
export icons

proc hsl*(h, s, l: float): Color =
  let c = (1 - abs(2 * l - 1)) * clamp(s, 0, 1)
  let hh = (h mod 360) / 60
  let x = c * (1 - abs(hh mod 2 - 1))
  let m = l - c / 2
  let (r, g, b) = if hh < 1: (c, x, 0.0) elif hh < 2: (x, c, 0.0) elif hh < 3: (0.0, c, x)
                  elif hh < 4: (0.0, x, c) elif hh < 5: (x, 0.0, c) else: (c, 0.0, x)
  template v(q: float): int = clamp(int(round((q + m) * 255)), 0, 255)
  color(v(r), v(g), v(b))

proc luma*(c: Color): float =
  proc f(v: uint8): float =
    let x = float(v) / 255
    if x <= 0.03928: x / 12.92 else: pow((x + 0.055) / 1.055, 2.4)
  0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)

proc contrast*(a, b: Color): float =
  let (x, y) = (luma(a), luma(b))
  (max(x, y) + 0.05) / (min(x, y) + 0.05)

proc hslOf*(c: Color): (float, float, float) =
  ## A color's hue (0 to 360), how much of it, how light it is (0 to 1 each).
  let (r, g, b) = (float(c.r) / 255, float(c.g) / 255, float(c.b) / 255)
  let (hi, lo) = (max(r, max(g, b)), min(r, min(g, b)))
  let l = (hi + lo) / 2
  let d = hi - lo
  if d < 0.004: return (0.0, 0.0, l)
  let s = d / (1 - abs(2 * l - 1))
  var h = if hi == r: (g - b) / d elif hi == g: (b - r) / d + 2 else: (r - g) / d + 4
  h = h * 60
  if h < 0: h += 360
  (h, clamp(s, 0, 1), l)

type Palette* = object
  ## A space's colors.
  dark*: bool
  ground*, card*, ink*, soft*, accent*, onAccent*, active*, activeInk*: Color
  next*, last*: Color              ## (more than one color: the ground runs from `ground` to these; no alpha: it does not)

proc paletteOf*(hue, much: int; dark, private: bool): Palette =
  ## The colors of a space of this hue, `much` (0 to 100) of it. Its accent reads on its ground and
  ## under white words; its ink reads on it.
  let k = float(much) / 100
  let gray = hue < 0 or private
  let h = if private: 262.0 elif gray: 220.0 else: float(hue)
  result.dark = dark or private
  let s = if private: 0.16 elif gray: 0.05 else: 1.0
  if result.dark:
    result.ground = hsl(h, s * (0.14 + 0.30 * k), 0.105 + 0.055 * k)
    result.card = hsl(h, s * 0.10, 0.155)
    result.ink = color(238, 239, 243)
    result.active = hsl(h, s * (0.12 + 0.2 * k), 0.255 + 0.03 * k)
  else:
    result.ground = hsl(h, s * (0.42 + 0.38 * k), 0.945 - 0.115 * k)
    result.card = color(255, 255, 255)
    result.ink = hsl(h, s * 0.30, 0.13)
    result.active = color(255, 255, 255)
  result.activeInk = result.ink
  result.soft = mixColor(result.ground, result.ink, if result.dark: 0.62 else: 0.66)
  # (the accent: made darker, or lighter, until it reads)
  var l = if result.dark: 0.62 else: 0.46
  let sa = if gray: (if private: 0.35 else: 0.10) else: 0.78
  result.accent = hsl(h, sa, l)
  while contrast(result.accent, result.ground) < 4.5 and l > 0.08 and l < 0.92:
    l += (if result.dark: 0.02 else: -0.02)
    result.accent = hsl(h, sa, l)
  result.onAccent = if contrast(result.accent, color(255, 255, 255)) >= 4.0: color(255, 255, 255) else: color(16, 17, 22)

proc paletteOn*(ground: Color; accent: Color; much: int): Palette =
  ## The colors round a ground taken from elsewhere -- a page, the wallpaper --: `much` (0 to 100) of it,
  ## the rest a quiet gray as light as it is. Its words read on it, its accent too.
  let (h, s, l) = hslOf(ground)
  let k = float(much) / 100
  let dark = luma(ground) < 0.30
  result.dark = dark
  # (between bright and dark no ink reads well, and a loud color all round a page tires: it is quieted)
  let sat = min(s, if dark: 0.55 else: 0.70) * k
  let light = if dark: clamp(l, 0.055, 0.24) else: clamp(l, 0.80, 0.965)
  result.ground = hsl(h, sat, light)
  result.ink = if dark: color(240, 241, 245) else: hsl(h, min(0.3, sat), 0.12)
  result.card = if dark: hsl(h, sat * 0.4, min(0.20, light + 0.045)) else: color(255, 255, 255)
  result.active = if dark: hsl(h, sat * 0.6, light + 0.13) elif light > 0.93: hsl(h, sat, light - 0.085) else: color(255, 255, 255)
  result.activeInk = result.ink
  result.soft = mixColor(result.ground, result.ink, 0.66)
  let (ah, asat, _) = hslOf(accent)
  var al = if dark: 0.64 else: 0.44
  let sa = if asat < 0.12: 0.0 else: clamp(asat, 0.45, 0.85)
  let ah0 = if asat < 0.12: h else: ah
  result.accent = hsl(ah0, sa, al)
  while contrast(result.accent, result.ground) < 4.5 and al > 0.06 and al < 0.94:
    al += (if dark: 0.02 else: -0.02)
    result.accent = hsl(ah0, sa, al)
  result.onAccent = if contrast(result.accent, color(255, 255, 255)) >= 4.0: color(255, 255, 255) else: color(16, 17, 22)

proc larger*(text, short: int): tuple[all: float, text: int] =
  ## The person's text at `text` percent of the usual, in a window whose shorter side is `short` points: how much larger
  ## everything is made for it, rows, icons and buttons, and what is left for the letters alone. A little more is taken by
  ## the letters: there is room for it. A phone has none to give: it keeps 330 points across, and letters half as large
  ## again at most, or its lists would be the first letters of names.
  result.all = clamp(min(float(text) / 115, float(short) / 330), 1.0, 2.0)
  result.text = clamp(int(float(text) / result.all + 0.5), 50, 150)

var textTried* = 0              ## (a text size to try the screens at, in percent, in place of the system's)

proc fineUnit*(): tuple[zoom, scale, text: int] =
  ## What everything is laid out and scrolled in: whole units of two of the screen's points at most, the sizes made up
  ## for in percent. By itself the kit takes four on a phone's fine screen, and a page drawn along slowly shivered.
  ## (0, 0: as the kit has it, which is as fine.)
  let l = getWindowLayout()
  let s = l.uiScale
  let g = larger((if textTried > 0: textTried else: systemText), if s > 0: min(l.width, l.height) * 100 div s else: 1000)
  if s >= 250: (2, int(float(s div 2) * g.all + 0.5), g.text)
  elif g.all > 1: (0, int(100 * g.all + 0.5), g.text)
  else: (0, 0, g.text)

var unitNow*: tuple[zoom, scale, text: int]

proc fitUnit*() =
  ## ... on the screen the window is on now: a folding phone has two, and one may be set larger.
  let u = fineUnit()
  if u.text != textScale(): setTextScale(u.text)
  if u == unitNow: return
  unitNow = u
  setUiScale(if u.scale > 0: u.scale else: 100)
  setZoom(u.zoom)
  ui.redraw = true

proc isDark*(): bool =
  if prefs.theme == 1: return false
  if prefs.theme == 2: return true
  systemDarkMode()

var
  pal*: Palette                    ## the colors now
  palTo: Palette                   ## ... on the way to these
  palFrom: Palette
  palAt = -10_000
  palKey = Hash(0)

var
  wallColors*: seq[Color]          ## the wallpaper's colors, the main one first (none: the tablet does not tell)
  wallAsked* = false
  pageTone*: Color                 ## the color at the top of the page on the screen (no alpha: none is)

proc hexColor*(s: string): Color =
  if s.len != 6: return Color()
  try: color(parseHexInt(s[0 .. 1]), parseHexInt(s[2 .. 3]), parseHexInt(s[4 .. 5])) except ValueError: Color()

proc askWallpaper*() =
  ## The wallpaper's colors asked for (again when it changes).
  wallAsked = true
  wallColors.setLen(0)
  when defined(android):
    try:
      for x in parseJson(ask("wallpaper")){"colors"}.getElems:
        let c = hexColor(x.getStr)
        if c.a > 0: wallColors.add c
    except CatchableError: discard
  else: wallColors = @[color(196, 122, 78), color(38, 84, 110), color(232, 206, 170)]

proc sourceOf*(s: Space): int =
  ## Where a space's color comes from now: 1 itself, 2 the page, 3 the wallpaper, 4 nowhere.
  if s.private: 1 elif s.source > 0: s.source else: clamp(prefs.colorFrom, 0, 3) + 1

proc darkOf(s: Space): bool =
  if s.tone == 1: false elif s.tone == 2: true else: isDark()

proc spacePalette*(i: int): Palette =
  let s = m.spaces[i]
  let dark = darkOf(s)
  result = paletteOf(s.hue, s.depthOfColor, dark, s.private)
  case sourceOf(s)
  of 2:
    if pageTone.a > 0 and i == m.at:
      let (_, sat, _) = hslOf(pageTone)
      return paletteOn(pageTone, if sat > 0.18: pageTone else: result.accent, 60 + s.depthOfColor * 40 div 100)
  of 3:
    if not wallAsked: askWallpaper()
    if wallColors.len > 0:
      # (the wallpaper's hue, as light or dark as the app is: a photograph's own lightness is anything)
      let (h, sat, _) = hslOf(wallColors[0])
      var a = wallColors[0]
      for c in wallColors:
        if hslOf(c)[1] > hslOf(a)[1] + 0.15: a = c
      let g = if dark: hsl(h, sat, 0.13) else: hsl(h, max(sat, 0.25), 0.88)
      return paletteOn(g, a, 30 + s.depthOfColor * 70 div 100)
  of 4: result = paletteOf(-1, 0, dark, s.private)
  else:
    if s.more.len > 0 and s.hue >= 0 and not s.private:
      result.next = paletteOf(s.more[0], s.depthOfColor, dark, false).ground
      if s.more.len > 1: result.last = paletteOf(s.more[1], s.depthOfColor, dark, false).ground

proc blend(a, b: Palette; t: float): Palette =
  if t >= 1: return b
  result.dark = if t < 0.5: a.dark else: b.dark
  result.ground = mixColor(a.ground, b.ground, t)
  result.card = mixColor(a.card, b.card, t)
  result.ink = mixColor(a.ink, b.ink, t)
  result.soft = mixColor(a.soft, b.soft, t)
  result.accent = mixColor(a.accent, b.accent, t)
  result.onAccent = mixColor(a.onAccent, b.onAccent, t)
  result.active = mixColor(a.active, b.active, t)
  result.activeInk = mixColor(a.activeInk, b.activeInk, t)
  # (one color on its way to several: they come out of it)
  template several(x: untyped) =
    if a.x.a > 0 or b.x.a > 0: result.x = mixColor(if a.x.a > 0: a.x else: a.ground, if b.x.a > 0: b.x else: b.ground, t)
  several(next)
  several(last)

proc themeOf*(p: Palette): Theme =
  ## The kit's own controls in these colors.
  result = if p.dark: HarmonyDark else: HarmonyLight
  result.window = p.card
  result.text = p.ink
  result.field = if p.dark: mixColor(p.card, color(255, 255, 255), 0.05) else: color(255, 255, 255)
  result.fieldText = p.ink
  result.face = mixColor(p.card, p.ink, if p.dark: 0.12 else: 0.07)
  result.face2 = result.field
  result.select = p.accent
  result.selectText = p.onAccent
  result.link = p.accent
  result.accent = p.accent
  result.accentText = p.onAccent
  result.hover = mixColor(p.card, p.accent, 0.12)
  result.gray = mixColor(p.card, p.ink, 0.45)
  result.line = mixColor(p.card, p.ink, if p.dark: 0.14 else: 0.09)
  result.edge = mixColor(p.card, p.ink, 0.18)
  result.scroll = p.card
  result.tip = p.card
  result.tipText = p.ink

proc paint*(drag = 0.0; toward = -1) =
  ## The colors of this frame: the space's, eased from the last one's; while a finger draws the next
  ## space in, `drag` (0 to 1) of the way to its.
  let want = spacePalette(m.at)
  let k = hash(want.ground) !& hash(want.accent) !& hash(want.dark) !& hash(want.card) !& hash(want.next) !& hash(want.last) !& hash(want.active)
  if k != palKey:
    palFrom = if palKey == Hash(0): want else: pal
    palTo = want
    palKey = k
    palAt = ui.now
  var t = clamp(float(ui.now - palAt) / 220, 0, 1)
  if not prefs.motion: t = 1
  if t < 1: wakeIn(16)
  pal = blend(palFrom, palTo, t * (2 - t))
  if toward in 0 .. m.spaces.high and drag > 0: pal = blend(pal, spacePalette(toward), drag)
  ui.theme = themeOf(pal)

proc groundAt*(y: int): Color =
  ## The window's color at the height `y`: one, or on the way from one to the next.
  if pal.next.a == 0: return pal.ground
  let t = clamp(float(y) / float(max(1, ui.h)), 0, 1)
  if pal.last.a == 0: mixColor(pal.ground, pal.next, t)
  elif t < 0.5: mixColor(pal.ground, pal.next, t * 2)
  else: mixColor(pal.next, pal.last, t * 2 - 1)

proc drawGround*(r: Rect) =
  ## The window's ground in `r`, wherever it lies: its colors run down the whole window.
  if pal.next.a == 0:
    fill(r, pal.ground)
    return
  let mid = ui.h div 2
  template part(y0, y1: int) =
    if y1 > y0: gradientFill(rect(r.x, y0, r.w, y1 - y0), groundAt(y0), groundAt(y1))
  if pal.last.a == 0 or r.y >= mid or r.y + r.h <= mid: part(r.y, r.y + r.h)
  else:
    part(r.y, mid)
    part(mid, r.y + r.h)

proc onGround*(a: int): Color {.inline.} = withAlpha(pal.ink, a)
  ## A veil of the ink over the window: a row under the pointer, a tile.

# ---- words ----------------------------------------------------------------------------------------

proc say*(x, y: int; s: string; c: Color; st = TextStyle(); w = 0; align = 0) =
  ## `s` from `x` -- cut to `w` when it is longer; `align` 1: its middle in `w`, 2: at `w`'s end. In
  ## a right to left interface `x` and `w` are the same place, read from its right.
  if s.len == 0: return
  template go(t: string) =
    let tw = textWidth(t, st)
    var a = align
    let px = if w <= 0: x elif a == 1: x + (w - tw) div 2 elif a == 2: x + w - tw else: x
    text(px, y, t, c, st)
  if w > 0: go(elided(s, w, st)) else: go(s)

proc linesOf*(s: string; w: int; st = TextStyle(); most = 3): seq[string] =
  ## `s` in lines no wider than `w`, broken between words; what is over `most` of them stays in the last.
  for word in s.split(' '):
    if result.len > 0 and (result.len == most or textWidth(result[^1] & " " & word, st) <= w): result[^1].add " " & word
    else: result.add word

proc twoLines*(s: string; w: int; st: TextStyle): (string, string) =
  ## `s` on one line, or broken between two of its words where that is too narrow.
  if textWidth(s, st) <= w: return (s, "")
  var at = -1
  for i, c in s:
    if c == ' ':
      if at >= 0 and textWidth(s[0 ..< i], st) > w: break
      at = i
  if at <= 0: (s, "") else: (s[0 ..< at], s[at + 1 .. ^1])

proc endOf*(s: string; w: int; st: TextStyle): string =
  ## A site's name, or as much of its end as there is room for: whose it is stands there, and one made to be cut
  ## (accounts.bank.com.other.net) is not taken for another. Words -- what was looked for -- are as they are.
  # (no site's name is longer than 253 letters; what stands in its place, a picture written out as an address, may be
  # millions, and each was measured)
  if ' ' in s: return s
  if s.len > 400: return endOf(s[ends(s, 300) .. ^1], w, st)
  if textWidth(s, st) <= w: return s
  var i = 1
  while i < s.high - 3 and (ord(s[i]) in 0x80 .. 0xBF or textWidth("…" & s[i .. ^1], st) > w): inc i
  "…" & s[i .. ^1]

proc buttonsRow*(names: varargs[string]): seq[int] =
  ## The widths of a row of these buttons: beside each other, or where that is too narrow two in a line, or one.
  var (all, most) = (0, 0)
  for n in names:
    let w = textWidth(tr(n), style(bold = true)) + dp(24)
    all += w + dp(8)
    most = max(most, w)
  let room = cellRoom()
  if all <= room:
    for n in names: result.add 0
    result.add -1
  elif 2 * most + dp(8) <= room: result = @[-1, -1]
  else: result = @[-1]

proc choices*(names: openArray[string]; v: var int; w: int): bool =
  ## A few choices beside each other, or in a list where they are too long for that.
  var all = 0
  for n in names: all += textWidth(n, style(bold = true)) + dp(20)
  if all <= w: segmented(names, v, w = w) else: combo(names, v, w = w)

proc twoHigh*(): int = max(dp(58), dp(10) + FontH + dp(2) + lineHeight(style(size = 0.88)) + dp(9))
  ## A row with a name and a smaller line under it: 58 points, or as many as the person's letters need.

proc midY*(r: Rect; st = TextStyle()): int {.inline.} = r.y + (r.h - lineHeight(st)) div 2

template rtl*(r, whole: Rect): Rect = r
  ## `r` at `whole`'s start. (Arabic: the kit mirrors all that is drawn, and the pointer with it.)

proc phoneWindow*(): bool = ui.w < dp(600) or ui.h < dp(480)

proc over*(r: Rect): bool {.inline.} = r.contains(point(ui.mx, ui.my))
  ## The pointer is at `r`, whatever else lies there.

proc shadow*(r: Rect; radius: float; much = 1.0) =
  ## The one shadow: under what floats.
  let k = if pal.dark: 0.5 else: 0.2
  softRoundRect(rect(r.x, r.y + dp(6), r.w, r.h), radius, dpf(26), color(0, 0, 0, int(255 * k * much)))
  softRoundRect(rect(r.x, r.y + dp(1), r.w, r.h), radius, dpf(4), color(0, 0, 0, int(255 * k * 0.6 * much)))

proc floating*(r: Rect; radius = 16.0; face = Color()) =
  ## A card over the page.
  let rad = dpf(radius)
  shadow(r, rad)
  roundRect(r, rad, if face.a > 0: face else: pal.card)

proc sheet*(r: Rect; radius = 22.0; face = Color()) =
  ## A card that stands on the window's foot, a phone's: its lower corners are under the edge.
  let rad = dpf(radius)
  shadow(r, rad)
  roundRect(rect(r.x, r.y, r.w, r.h + int(rad) + dp(4)), rad, if face.a > 0: face else: pal.card)

proc grip*(key: string; r: Rect; by: var int; held: var bool; high = 0): bool =
  ## The line at a sheet's top (`r`: the sheet; `high`: how far down it can be taken by): drawn down, the
  ## sheet comes with the finger (`by`); let go far enough, it goes -- true --, else it is back in its place.
  let h = interact(idOfLabel("qaws:grip", key), rect(r.x, r.y, r.w, max(high, dp(24))), focusable = false, drags = true)
  roundRect(rect(r.x + (r.w - dp(38)) div 2, r.y + dp(8), dp(38), dp(4)), dpf(2), withAlpha(pal.ink, if h.down: 130 else: 64))
  if h.dragging:
    held = true
    by = max(0, h.y - h.startY)
  elif held:
    held = false
    result = by > min(dp(110), r.h div 4)
  elif by > 0:
    by = if by < dp(3) or not prefs.motion: 0 else: by * 60 div 100
    wakeIn(16)

type Press* = tuple[clicked, hot, down, held: bool]

proc drawMark*(cx, cy, size: float; c: Color) =
  ## Qaws's own mark: a drawn bow, its arrow up (tools/appicon.py draws the app's icon the same).
  let u = size / 100
  let y = cy + 20 * u
  arc(cx, y, 40 * u, PI * 1.07, PI * 1.93, 11 * u, c)
  template stroke(x1, y1, x2, y2, w: float) =
    thickLine(x1, y1, x2, y2, w, c)
    disc(x1, y1, w / 2, c)
    disc(x2, y2, w / 2, c)
  # (the string, drawn back to the arrow's end)
  let ex = 34 * u
  let ey = y - 7.6 * u
  stroke(cx - ex, ey, cx, y + 20 * u, 3.4 * u)
  stroke(cx + ex, ey, cx, y + 20 * u, 3.4 * u)
  # (the arrow)
  stroke(cx, y + 20 * u, cx, y - 54 * u, 6 * u)
  stroke(cx, y - 54 * u, cx - 11 * u, y - 43 * u, 6 * u)
  stroke(cx, y - 54 * u, cx + 11 * u, y - 43 * u, 6 * u)

proc spin*(cx, cy, size: int; c: Color) =
  ## Something is on its way: a turning arc, a step every tenth of a second -- a page loading has the
  ## graphics card and the processor to itself, not a wheel at 120 frames a second.
  let r = float(size) / 2
  let w = max(1.6, r * 0.2)
  let a = if prefs.motion: float(ui.now div 100 mod 12) * PI / 6 else: 0.0
  ring(float(cx), float(cy), r, w, withAlpha(c, max(2, int(c.a) div 5)))
  arc(float(cx), float(cy), r, a, a + PI * 0.6, w, c)
  if prefs.motion: wakeIn(100 - ui.now mod 100)

const PressWait = 90               ## (ms; Android's own lists wait as long)

proc pressYoung*(): bool =
  ## A finger that came down a moment ago, and may be about to scroll.
  let since = heldFor()
  result = finger() and ui.mouseDown and since < PressWait
  if result: wakeIn(PressWait - since)

proc pressSeen*(h: Hit): bool = h.down and not pressYoung()
  ## What lies in a list shows that it is pressed once the finger rests on it. Shown at once, each scroll began with
  ## a row that lit up and went out again.

proc iconButton*(key, glyph, tip: string; r: Rect; ink = Color(); on = false; enabled = true; size = 18; radius = 10.0): Press {.discardable.} =
  ## A button that is an icon: its veil under the pointer, its name for a screen reader and as a tip.
  let id = idOfLabel("icon:", key)
  let h = control(id, r, arButton, tip, enabled = enabled, focusable = false)
  if h.hover and canHover() and tip.len > 0: ui.tip = tr(tip)
  let c = if ink.a > 0: ink else: pal.ink
  let a = animated(if not enabled: 0.0 elif h.down: 1.0 elif h.hover or on: 0.6 else: 0.0, 120, key)
  if a > 0.02: roundRect(r, dpf(radius), withAlpha(c, int(34 * a)))
  icon(glyph, r.x + r.w div 2, r.y + r.h div 2, dp(size), if enabled: c else: withAlpha(c, 82))
  (h.clicked, h.hover, h.down, h.held)

# ---- a site's icon --------------------------------------------------------------------------------

type SiteIcon = object
  pic: Bitmap
  asked: bool

var
  siteIcons: Table[string, SiteIcon]        # (by the icon's address)
  iconJobs = 0

proc iconPath(url: string): string = dataDir() / "icons" / toHex(hash(url).uint64 and 0xFFFFFFFFFFFF'u64) & ".bin"

var
  hostIcons: Table[string, string]          # (a site's icon by its host, for lists that know only its address)
  hostsRead = false

proc hostsPath(): string = dataDir() / "icons" / "hosts.txt"

proc readHosts() =
  hostsRead = true
  try:
    var n = 0
    for l in lines(hostsPath()):
      let at = l.find('\t')
      if at > 0: hostIcons[l[0 ..< at]] = l[at + 1 .. ^1]
      inc n
    if n > 2 * hostIcons.len + 200:
      # (written a line at a time: put together once it has grown)
      var all = ""
      for h, u in hostIcons: all.add h & "\t" & u & "\n"
      writeWhole(hostsPath(), all, sync = false)
  except CatchableError: discard

proc keepIcon*(url, page, data: string; toDisk = true) =
  ## The icon at `url` as the engine drew it (`data`: a PNG, in base 64), for the site of `page`: shown from now
  ## on, and kept on the device (not a private space's).
  let at = data.find(',')
  if at < 0: return
  let host = hostOf(page)
  if not hostsRead: readHosts()
  let new = toDisk and host.len > 0 and hostIcons.getOrDefault(host) != url
  if new: hostIcons[host] = url
  let (path, hosts, u) = (iconPath(url), hostsPath(), url)
  let text = data[at + 1 .. ^1]
  var j: Job[Bitmap]
  j = job(proc (): Bitmap {.gcsafe.} =
    try:
      let png = decode(text)
      if toDisk:
        createDir(path.parentDir)
        writeWhole(path, png, sync = false)
        if new:
          let f = open(hosts, fmAppend)
          f.write(host & "\t" & u & "\n")
          f.close()
      {.cast(gcsafe).}: pictureFromBytes(png, 96, 96)
    except CatchableError: nil,
    onDone = proc () =
      if j.value != nil:
        siteIcons[u] = SiteIcon(pic: j.value, asked: true)
        ui.redraw = true
      j = nil)

proc siteIcon*(url: string): Bitmap =
  ## The picture at `url` (nil: not here yet, or none): from the device when it was seen before, else
  ## fetched once, off the frame.
  if url.len == 0 or not url.startsWith("http"): return nil
  if siteIcons.hasKey(url): return siteIcons[url].pic
  if iconJobs >= 6:
    wakeIn(200)
    return nil
  if siteIcons.len > 500: siteIcons.clear()          # (they are on the device: read again as they are seen)
  siteIcons[url] = SiteIcon(asked: true)
  inc iconJobs
  let path = iconPath(url)
  var j: Job[Bitmap]
  let u = url
  j = job(proc (): Bitmap {.gcsafe.} =
    try:
      var data = ""
      if fileExists(path): data = readFile(path)
      else:
        let r = httpRequest("GET", u, timeoutSec = 12)
        if r.status != 200 or r.body.len == 0 or r.body.len > 1_500_000: return nil
        data = r.body
        createDir(path.parentDir)
        writeWhole(path, data, sync = false)
      {.cast(gcsafe).}: pictureFromBytes(data, 96, 96)
    except CatchableError: nil,
    onDone = proc () =
      dec iconJobs
      siteIcons[u].pic = j.value
      ui.redraw = true)

proc letterColor(host: string): Color =
  let h = float(uint32(hash(siteOf(host))) mod 360)
  if pal.dark: hsl(h, 0.42, 0.44) else: hsl(h, 0.52, 0.48)

proc placeOf*(url: string): string =
  ## Where a page is, in words: its site, or this device.
  ## On a search engine's page of answers, what was looked for.
  if url.startsWith("content:"): return tr("On this device")
  result = searched(url)
  if result.len == 0: result = hostOf(url)

proc drawSite*(url, icon: string; r: Rect; dim = false) =
  ## A site's icon in `r`: its own, or its first letter on a color of its own.
  if not hostsRead: readHosts()
  var b = siteIcon(icon)
  if b == nil and hostIcons.len > 0:
    let known = hostIcons.getOrDefault(hostOf(url))
    if known.len > 0 and known != icon: b = siteIcon(known)
  if b != nil:
    if dim: drawBitmapFaded(r, b, 110, dpf(3))
    else: drawBitmap(r, b, dpf(3))
    return
  let h = hostOf(url)
  if h.len == 0:
    icons.icon((if url.startsWith("moz-extension:"): "puzzle" elif url.len == 0 or url == "about:blank": "plus" else: "globe"),
         r.x + r.w div 2, r.y + r.h div 2, r.w, withAlpha(pal.ink, if dim: 90 else: 170))
    return
  let c = letterColor(h)
  roundRect(r, dpf(4), if dim: withAlpha(c, 120) else: c)
  let s = siteOf(h)
  let l = if s.len > 0: ($s[0]).toUpperAscii else: "?"
  let st = style(bold = true, size = float(r.h) * 0.62 / float(FontH) * 1.25)
  text(r.x + (r.w - textWidth(l, st)) div 2, r.y + (r.h - lineHeight(st)) div 2, l, color(255, 255, 255), st)

const PhotoMark* = "photo:"          ## (an icon that is a photo of the person's: this, then its file's name)

proc photoDir*(): string = dataDir() / "spaces"

proc isPhoto*(icon: string): bool = icon.startsWith(PhotoMark)

proc drawPhoto*(icon: string; cx, cy, size: int; c: Color; radius = 0.5) =
  ## The photo of `icon`, `size` wide, round (`radius`: of its width); as faint as `c` is.
  let r = rect(cx - size div 2, cy - size div 2, size, size)
  let b = pictureBitmap(photoDir() / icon[PhotoMark.len .. ^1], size, size)
  let rad = float(size) * radius
  if b == nil: roundRect(r, rad, withAlpha(pal.ink, 26))
  else: drawBitmap(r, b, rad)
  if c.a < 255: roundRect(r, rad, withAlpha(pal.ground, (255 - int(c.a)) * 2 div 3))

proc drawGlyph*(glyph: string; cx, cy, size: int; c: Color) =
  ## One of the app's icons by its name, or an emoji.
  if isPhoto(glyph): drawPhoto(glyph, cx, cy, size + dp(2), c, 0.28)
  elif iconIndex(glyph) >= 0: icon(glyph, cx, cy, size, c)
  else:
    let st = style(size = float(size) / float(FontH) * 0.92)
    text(cx - textWidth(glyph, st) div 2, cy - lineHeight(st) div 2, glyph, c, st)

proc drawRowIcon*(row: Row; r: Rect; dim = false) =
  ## A tab's icon: the person's own for it, else its site's.
  if row.glyph.len > 0: drawGlyph(row.glyph, r.x + r.w div 2, r.y + r.h div 2, r.w, withAlpha(pal.ink, if dim: 130 else: 255))
  else: drawSite(if row.url.len > 0: row.url else: row.home, row.icon, r, dim)

const SpaceIcons* = ["house", "briefcase", "heart", "star", "code", "book-open", "graduation-cap", "music", "film", "gamepad-2",
  "plane", "car", "shopping-bag", "utensils", "coffee", "dumbbell", "leaf", "flame", "moon", "sun", "newspaper", "camera",
  "palette", "rocket", "cat", "calendar", "mail", "globe", "layers", "circle"]

proc drawSpaceIcon*(s: Space; cx, cy, size: int; c: Color) =
  ## A space's icon: one of the app's, a photo or an emoji of the person's.
  let n = if s.private: "venetian-mask" elif s.icon == "home" or s.icon.len == 0: "house" else: s.icon
  if isPhoto(n): drawPhoto(n, cx, cy, size + dp(6), c)
  elif iconIndex(n) >= 0: icon(n, cx, cy, size, c)
  else:
    let st = style(size = float(size) / float(FontH) * 0.92)
    text(cx - textWidth(n, st) div 2, cy - lineHeight(st) div 2, n, c, st)

proc ago*(at: int64): string =
  ## How long ago, in a word.
  let s = nowSec() - at
  if s < 60: tr("now")
  elif s < 3600: $(s div 60) & " " & tr("min")
  elif s < 86400: $(s div 3600) & " " & tr("h")
  elif s < 86400 * 7: $(s div 86400) & " " & tr("d")
  else: fromUnix(at).local.format("yyyy-MM-dd")

template dialogRoom*(body: untyped) =
  ## A phone's dialogs are pages: with room at their edges, which a bare window has none of.
  let padWas = ui.m.pad
  if phoneWindow(): ui.m.pad = dp(16)
  body
  ui.m.pad = padWas

template aboveKeys*(body: untyped) =
  ## A menu that opens in here opens over the on-screen keyboard: the kit takes the window's whole height for
  ## its room, and half of a text box's menu -- Paste with it -- was behind the keys.
  block:
    let was = ui.h
    if ui.popup != 0:
      let kb = keyboardRect()
      if kb.h > 0: ui.h = kb.y
    body
    ui.h = was
