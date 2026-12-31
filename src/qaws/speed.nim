## How fast Qaws is on this device, in numbers: how it began, how soon a tab is there, how smoothly a page
## goes by, what it holds in memory -- each with a word for whether that is good, and what would make it
## better. Taken here, told nobody; a text of it to copy.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, algorithm, math, os]
import retroui, retroui/[system, device, allow, gpubackend, memwatch]
import model, omni, engine, state, look, acts

type
  Verdict = enum vNone, vGood, vFair, vSlow
  Process = tuple[name: string, mb: int]
  Start = object                    ## one start of the app, in ms since its process began
    version: string
    first: bool                     ## (the first one of a version: the engine makes itself ready anew)
    asked, answered, seen: int

var
  bornAt = high(int)                ## (`ui.now` when the app's process began)
  windowAt, engineAt, askedAt, seenAt = 0      ## since then, in ms (0: it has not)
  answeredAt = 0                    ## (... the first page's site answered)
  starts: seq[Start]                ## the last ones, this one first
  ofVersion = false                 # (the first start of this version)
  firstTab = 0                      # (the tab the app opened with)
  processes: seq[Process]
  probe = 0                         # (the test page's tab; 0: no test)
  probeAt = 0
  probed: JsonNode
  shownFps, topFps = 0
  memoryAsked = -100_000
  unseen = 0                        # (processes there are, that Android does not say the size of)
  freeMb, allMb = 0                 # (the device's own memory)
  slid: tuple[n, late, ms: int]     # (pages gone by under a finger: pictures, late ones, how long)

proc startsFile(): string = dataDir() / "starts.json"

proc keepStart() =
  ## (this start among the last ten)
  try: starts = parseJson(readFile(startsFile())).to(seq[Start])
  except CatchableError: starts = @[]
  starts.insert(Start(version: Version, first: ofVersion, asked: askedAt, answered: answeredAt, seen: seenAt), 0)
  if starts.len > 10: starts.setLen(10)
  try: writeWhole(startsFile(), $(%starts), sync = false)
  except CatchableError: discard

proc windowCame*(tab: int) =
  ## The first frame: how long after the process began. `tab`: what will be opened.
  let since = try: parseInt(ask("clock")) except ValueError: 0
  bornAt = ui.now - since
  windowAt = since
  firstTab = tab
  ofVersion = prefs.lastVersion != Version

proc startTold*(event: string; id: int; url: string) =
  ## (the engine said something, while the app is still beginning)
  if seenAt > 0: return
  let t = ui.now - bornAt
  case event
  of "ready": (if engineAt == 0: engineAt = t)
  of "start": (if askedAt == 0 and url.startsWith("http"): askedAt = t)
  of "paint":
    if askedAt > 0 and id == firstTab:
      seenAt = t
      keepStart()
  else: discard

proc tookTold*(id, answer: int) =
  ## (how long the first page's site took to answer: told once the page is all there)
  if id != firstTab or askedAt == 0 or answeredAt > 0 or answer <= 0: return
  answeredAt = askedAt + answer
  if seenAt == 0 or starts.len == 0: return
  starts[0].answered = answeredAt
  try: writeWhole(startsFile(), $(%starts), sync = false)
  except CatchableError: discard

proc middle(l: seq[int]): int =
  if l.len == 0: return 0
  let s = l.sorted
  s[s.len div 2]

proc total(): int =
  for p in processes: result += p.mb

proc rates() =
  try:
    let f = parseJson(ask("device"))
    shownFps = f{"rate"}.getInt
    topFps = f{"top"}.getInt
    slid = (f{"slid"}.getInt, f{"slidLate"}.getInt, f{"slidMs"}.getInt)
  except CatchableError: discard

proc askMemory() =
  if ui.now - memoryAsked < 4000: return
  memoryAsked = ui.now
  ask("memory")

proc memoryTold*(j: JsonNode) =
  processes.setLen(0)
  unseen = 0
  for x in j{"list"}.getElems:
    if x{"mb"}.getInt > 0: processes.add (x{"name"}.getStr, x{"mb"}.getInt) else: inc unseen
  (freeMb, allMb) = (j{"free"}.getInt, j{"all"}.getInt)
  processes.sort(proc (a, b: Process): int = b.mb - a.mb)

proc endProbe*() =
  if probe == 0: return
  closeTab(probe)
  probe = 0

proc probeTold*(id: int; title: string): bool =
  ## Whether a title was the test page's: what it found.
  if id == 0 or id != probe: return
  if title.startsWith("qaws-speed "):
    try: probed = parseJson(title[11 .. ^1])
    except CatchableError: discard
    endProbe()
    memoryAsked = -100_000
    askMemory()
    haptic(hTap)
  true

proc probing*(): bool = probe != 0

proc probeBegin() =
  probed = nil
  rates()
  probe = -900_000
  probeAt = ui.now
  openTab(probe, "resource://android/assets/qaws/speed.html" & (when defined(qawsLog): "#little" else: ""), desktop = false)
  setActive(probe, true, front = true)

# ---- in words ------------------------------------------------------------------------------------------

proc grade(v, good, fair: float): Verdict = (if v <= 0: vNone elif v <= good: vGood elif v <= fair: vFair else: vSlow)

proc rateNow(): float =
  ## (the frames a second a page went by with)
  let u = if probed == nil: 0.0 else: probed{"usual"}.getFloat
  if u > 0: 1000 / u else: 0.0

proc lateShare(): float =
  let n = if probed == nil: 0 else: probed{"frames"}.getInt
  if n > 0: float(probed{"late"}.getInt) * 100 / float(n) else: 0.0

proc speedText*(): string =
  ## The numbers as a text, for the diagnostics: nothing of what was looked at is in it.
  template put(name, v: string) = result.add name & ": " & v & "\n"
  result = "Speed\n"
  put("Start", "window " & $windowAt & " ms, engine " & $engineAt & ", first page asked " & $askedAt &
      (if answeredAt > 0: ", answered " & $answeredAt else: "") & ", seen " & $seenAt & (if ofVersion: " (the first of this version)" else: ""))
  if starts.len > 1:
    var l: seq[string]
    for i in 1 .. starts.high: l.add $starts[i].asked & "/" & $starts[i].seen & (if starts[i].first: " (first of " & starts[i].version & ")" else: "")
    put("Starts before", l.join(", "))
  put("Tabs gone to", "awake " & $middle(switches) & " ms (" & $switches.len & "), asleep " & $middle(wakes) & " ms (" & $wakes.len & ")")
  var a, s, d: seq[int]
  for x in loads: (a.add x.answer; s.add x.seen; d.add x.done)
  put("Pages", "answered " & $middle(a) & " ms, seen " & $middle(s) & ", all there " & $middle(d) & " (" & $loads.len & ")")
  if probed != nil:
    put("Scrolled by a script", formatFloat(rateNow(), ffDecimal, 0) & " frames a second, " & $probed{"late"}.getInt & " of " & $probed{"frames"}.getInt &
        " late, the longest " & $probed{"worst"}.getFloat & " ms; the screen " & $shownFps & " of " & $topFps & " Hz")
    put("Work", "scripts " & $probed{"js"}.getInt & " ms, layout " & $probed{"layout"}.getInt & " ms")
  if slid.n > 60:
    put("Scrolled by a finger", $(slid.n * 1000 div max(1, slid.ms)) & " frames a second, " & $slid.late & " of " & $slid.n & " late")
  if processes.len > 0:
    var l: seq[string]
    for p in processes: l.add p.name & " " & $p.mb
    put("Memory", $total() & " MB: " & l.join(", ") & (if unseen > 0: "; " & $unseen & " more processes Android does not measure" else: "") &
        (if allMb > 0: "; the device has " & $freeMb & " of " & $allMb & " MB free" else: ""))

type Advice = tuple[text, press: string; what: int]

proc advice(): seq[Advice] =
  ## What would make it faster, as things are set now.
  let drawn = gpuDescription().toLowerAscii
  if "swiftshader" in drawn or "llvmpipe" in drawn or "software" in drawn:
    result.add ("The processor draws, not the graphics chip. Try the other choice.", "", 0)
  if not prefs.smooth and topFps > shownFps: result.add ("The screen can refresh faster than it does now.", "Fastest Screen Rate", 1)
  let slow = (probed != nil and probed{"late"}.getInt * 4 > max(40, probed{"frames"}.getInt)) or (slid.n > 200 and slid.late * 4 > slid.n)
  if not prefs.less and slow: result.add ("Pages come late to the screen as they scroll. With fewer points each is ready sooner.", "Smoother Pages", 8)
  if not prefs.touch: result.add ("Touches take the slower way to the page.", "Direct Touch", 2)
  if prefs.helpers == 1: result.add ("Pages are prepared for a screen reader all the time.", "Only When One Is On", 3)
  if not prefs.ads: result.add ("Ads and trackers are loaded with every page.", "Keep Ads Out", 4)
  if not prefs.ahead: result.add ("Links are looked up only after you press them.", "Look Up Links Ahead", 5)
  var on = 0
  for a in addons:
    if a.on: inc on
  if on > 3: result.add ("More than three add-ons are on. Each takes some time on every page.", "See the Add-ons", 6)
  let gb = float(deviceMemory()) / 1e9
  if gb > 0 and gb < 5 and prefs.power == 2: result.add ("The engine is set to use more memory than this device can spare.", "Balanced", 7)
  if gb > 7 and prefs.power == 0: result.add ("This device has memory to spare, but the engine is set to use little.", "Balanced", 7)

proc follow(what: int) =
  case what
  of 1: prefs.smooth = true
  of 2: prefs.touch = true
  of 3: prefs.helpers = 0
  of 4:
    prefs.ads = true
    tellBlock()
  of 5: prefs.ahead = true
  of 6: onTop = pnAddons
  of 7:
    prefs.power = 1
    prefs.sleep = -1
    prefs.awake = 0
  of 8: prefs.less = true
  else: discard
  prefsChanged()
  tellEngine(isDark())

proc tile(r: Rect; name, big, unit, small: string; v: Verdict) =
  roundRect(r, dpf(16), onGround(if pal.dark: 16 else: 11))
  let st = style(size = 0.84)
  # (a long name set a little smaller, before it is cut)
  let ns = style(size = 0.84 * clamp(float(r.w - dp(52)) / float(max(1, textWidth(tr(name), st))), 0.8, 1.0))
  say(r.x + dp(16), r.y + dp(12), tr(name), pal.soft, ns, w = r.w - dp(50))
  let tone = case v
             of vGood: color(38, 160, 88)
             of vFair: color(222, 150, 30)
             of vSlow: color(214, 66, 54)
             of vNone: withAlpha(pal.soft, 90)
  let dr = rtl(rect(r.x + r.w - dp(30), r.y + dp(14), dp(12), dp(12)), r)
  disc(float(dr.x) + dpf(6), float(dr.y) + dpf(6), dpf(5), tone)
  let bs = style(bold = true, size = 1.75)
  let bw = textWidth(big, bs)
  say(r.x + dp(16), r.y + dp(32), big, pal.ink, bs, w = r.w - dp(20))
  if big != "–": say(r.x + dp(16) + bw + dp(6), r.y + dp(32) + lineHeight(bs) - lineHeight(st) - dp(4), tr(unit), pal.soft, st, w = max(0, r.w - bw - dp(30)))
  say(r.x + dp(16), r.y + r.h - lineHeight(st) - dp(11), small, pal.soft, style(size = 0.78), w = r.w - dp(26))

proc sec(ms: int): string = (if ms <= 0: "–" elif ms < 950: $ms else: formatFloat(float(ms) / 1000, ffDecimal, 1))
proc secUnit(ms: int): string = (if ms < 950: "ms" else: "s")

proc drawProbe*(r: Rect) =
  ## The test as it runs: its page, scrolled by itself, and what it is under it.
  let l = live(probe)
  let bh = dp(64)
  if l == nil or ui.now - probeAt > (when defined(qawsLog): 240_000 else: 40_000):
    endProbe()
    tell2("The test did not finish")
    return
  drawPage(probe, rect(r.x, r.y, r.w, r.h - bh), false)
  if not l.painted: fill(rect(r.x, r.y, r.w, r.h - bh), pal.card)
  let b = rect(r.x, r.y + r.h - bh, r.w, bh)
  fill(b, pal.card)
  # (nothing of the app's moves meanwhile: its frames would be counted in the page's)
  icon("gauge", rtl(rect(b.x + dp(16), b.y, dp(28), b.h), b).x + dp(14), b.y + bh div 2, dp(22), pal.accent)
  say(b.x + dp(58), midY(b), tr("Measuring. Please leave the screen alone for about ten seconds."), pal.ink, w = b.w - dp(170))
  let qr = rtl(rect(b.x + b.w - dp(100), b.y + dp(12), dp(88), dp(40)), b)
  let h = control(idOfLabel("qaws", "probestop"), qr, arButton, "Stop", focusable = false)
  roundRect(qr, dpf(12), onGround(if h.down: 34 else: 18))
  say(qr.x, midY(qr), tr("Stop"), pal.ink, w = qr.w, align = 1)
  wakeIn(500)
  if h.clicked: endProbe()

proc speedPage*(r: Rect) =
  ## The numbers, in `r` (a page's inside).
  askMemory()
  if topFps == 0: rates()
  pushFrame(r)
  beginScroll(r.h, "qaws:speed", framed = false)
  let w = min(r.w, dp(760))
  pushFrame(rect(layoutX(), layoutY(), w, 0))
  paragraph("Measured on this device and sent to nobody. The first numbers come from your own browsing. The test adds how smoothly a page scrolls.", color = pal.soft)
  space(dp(6))
  let cols = if w >= dp(560): 3 else: 2
  let gap = dp(10)
  let tw = (w - gap * (cols - 1)) div cols
  let th = dp(112)
  var tiles: seq[tuple[name, big, unit, small: string, v: Verdict]]
  let first = if seenAt > 0: seenAt else: engineAt
  tiles.add ("Start to First Page", sec(first), secUnit(first), tr("Window") & " " & sec(windowAt) & " " & tr(secUnit(windowAt)), grade(float(first), 2500, 5000))
  let (sw, wk) = (middle(switches), middle(wakes))
  tiles.add ("Switching Tabs", sec(sw), secUnit(sw), (if wk > 0: tr("Asleep") & " " & sec(wk) & " " & tr(secUnit(wk)) else: tr("Browse a little first")), grade(float(sw), 120, 300))
  var seen: seq[int]
  for x in loads: seen.add x.seen
  tiles.add ("Page Appears", sec(middle(seen)), secUnit(middle(seen)), (if loads.len > 0: tr("The last") & " " & $loads.len else: tr("Browse a little first")), grade(float(middle(seen)), 1500, 3000))
  let fps = rateNow()
  tiles.add ("Scrolling", (if fps > 0: $int(round(fps)) else: "–"), "frames a second",
             (if fps > 0: formatFloat(lateShare(), ffDecimal, 1) & "% " & tr("late") & ", " & tr("screen") & " " & $shownFps & " Hz" else: tr("Not measured yet")),
             (if fps <= 0: vNone elif lateShare() < 3 and fps > 55: vGood elif lateShare() < 10 and fps > 40: vFair else: vSlow))
  let mb = total()
  tiles.add ("Memory", (if mb > 0: $mb else: "–"), "MB", (if processes.len > 0: trn(processes.len, "{n} process", "{n} processes") & ", " & trn(lives.len, "{n} tab open", "{n} tabs open") else: ""),
             grade(float(mb), 700, 1200))
  let js = if probed == nil: 0 else: probed{"js"}.getInt
  tiles.add ("Scripts and Layout", (if js > 0: $(js + probed{"layout"}.getInt) else: "–"), "ms", (if js > 0: tr("Less is faster") else: tr("Not measured yet")), grade(float(js), 500, 1200))
  let rows = (tiles.len + cols - 1) div cols
  let g = place(0, rows * (th + gap), fill = true)
  for i, t in tiles:
    tile(rtl(rect(g.x + (i mod cols) * (tw + gap), g.y + (i div cols) * (th + gap), tw, th), rect(g.x, g.y, w, g.h)), t.name, t.big, t.unit, t.small, t.v)
  space(dp(2))
  row([-1, -1]):
    if button(if probed == nil: "Start the Test" else: "Test Again", accent = true, h = dp(46)): probeBegin()
    if button("Copy the Numbers", h = dp(46)):
      putClipboardText("Qaws " & Version & ", " & deviceName() & "\n" & speedText())
      tell2("Copied")
  let l = advice()
  if l.len > 0:
    space(dp(8))
    tableGroup "What Would Help":
      for a in l:
        if a.press.len > 0:
          if tableRow(tr(a.press), subtitle = tr(a.text), lines = 4, accessory = taChevron, key = "advice" & $a.what).clicked: follow(a.what)
        else: (discard tableRow(tr("Draw With"), subtitle = tr(a.text), lines = 4, key = "advice" & $a.what))
  elif probed != nil:
    space(dp(8))
    paragraph("Everything that makes Qaws faster is already on.", color = pal.soft)
  if processes.len > 0:
    space(dp(4))
    tableGroup("Memory, by Process", "Web pages may use more than one process. Each includes its share of the memory they have in common."):
      for i, p in processes: (discard tableRow(tr(p.name), detail = $p.mb & " MB", key = "proc" & $i))
  space(dp(20))
  discard popFrame()
  endScroll()
  discard popFrame()
