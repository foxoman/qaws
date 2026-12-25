## The app's look: Harmony, flat -- one plain color for the window, made from the space's own, white
## or near-black cards on it, a hue to choose with. System fonts; the only light and shadow are under
## what floats.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[math, tables, os, strutils, hashes]
import retroui, retroui/[motion, jobs, imaging]
import model, state, omni, icons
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

type Palette* = object
  ## A space's colors.
  dark*: bool
  ground*, card*, ink*, soft*, accent*, onAccent*, active*, activeInk*: Color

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

proc isDark*(): bool =
  if prefs.theme == 1: false elif prefs.theme == 2: true else: systemDarkMode()

var
  pal*: Palette                    ## the colors now
  palTo: Palette                   ## ... on the way to these
  palFrom: Palette
  palAt = -10_000
  palKey = Hash(0)

proc spacePalette*(i: int): Palette =
  let s = m.spaces[i]
  paletteOf(s.hue, s.depthOfColor, isDark(), s.private)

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
  let k = hash(want.ground) !& hash(want.accent) !& hash(want.dark) !& hash(want.card)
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

proc midY*(r: Rect; st = TextStyle()): int {.inline.} = r.y + (r.h - lineHeight(st)) div 2

template rtl*(r, whole: Rect): Rect = r
  ## `r` at `whole`'s start. (Arabic: the kit mirrors all that is drawn, and the pointer with it.)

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

proc siteIcon*(url: string): Bitmap =
  ## The picture at `url` (nil: not here yet, or none): from the device when it was seen before, else
  ## fetched once, off the frame.
  if url.len == 0 or not url.startsWith("http"): return nil
  if siteIcons.hasKey(url): return siteIcons[url].pic
  if iconJobs >= 6:
    wakeIn(200)
    return nil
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
        writeFile(path, data)
      {.cast(gcsafe).}: pictureFromBytes(data, 96, 96)
    except CatchableError: nil,
    onDone = proc () =
      dec iconJobs
      siteIcons[u].pic = j.value
      ui.redraw = true)

proc letterColor(host: string): Color =
  let h = float(uint32(hash(siteOf(host))) mod 360)
  if pal.dark: hsl(h, 0.42, 0.44) else: hsl(h, 0.52, 0.48)

proc drawSite*(url, icon: string; r: Rect; dim = false) =
  ## A site's icon in `r`: its own, or its first letter on a color of its own.
  let b = siteIcon(icon)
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

const SpaceIcons* = ["house", "briefcase", "heart", "star", "code", "book-open", "graduation-cap", "music", "film", "gamepad-2",
  "plane", "car", "shopping-bag", "utensils", "coffee", "dumbbell", "leaf", "flame", "moon", "sun", "newspaper", "camera",
  "palette", "rocket", "cat", "calendar", "mail", "globe", "layers", "circle"]

proc drawSpaceIcon*(s: Space; cx, cy, size: int; c: Color) =
  ## A space's icon: one of the app's, or an emoji of the person's.
  let n = if s.private: "venetian-mask" elif s.icon == "home" or s.icon.len == 0: "house" else: s.icon
  if iconIndex(n) >= 0: icon(n, cx, cy, size, c)
  else:
    let st = style(size = float(size) / float(FontH) * 0.92)
    text(cx - textWidth(n, st) div 2, cy - lineHeight(st) div 2, n, c, st)
