## The command bar: one field for an address, a search, an open tab, a page seen before, or anything
## the browser does -- found together, the likeliest first.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, sets, math, hashes, times]
import retroui, retroui/[jobs, system, device, allow]
import model, omni, engine, state, look, acts

var
  found: seq[Found]
  foundFor = "\0"
  foundOf = 0
  pick = 0
  hints: seq[string]
  hintsFor = ""
  hintJob: Job[HttpResponse]
  typed = false               ## (something was typed since it opened)

proc askHints(q: string) =
  ## The search engine's suggestions, asked a moment after the typing stops; nothing of a private
  ## space's is sent.
  if m.cur.private or q.len < 2: return
  if prefs.ahead:
    # (the connection made while the rest is typed: the page begins sooner)
    let to = if looksLikeUrl(q): toUrl(q) else: go(q, prefs.engine, prefs.ownSearch)
    let h = hostOf(to)
    if h.len > 3 and '.' in h: ask("warm", "https://" & h & "/")
  if not prefs.hints or looksLikeUrl(q): return
  let (e, w) = engineOf(q, prefs.engine)
  let u = Engines[e].hints
  if u.len == 0 or w.len == 0: return
  let asked = q
  var j: Job[HttpResponse]
  j = job(proc (): HttpResponse {.gcsafe.} = httpRequest("GET", searchUrl(Engine(url: u), w), timeoutSec = 6),
    onDone = proc () =
      if j.value.status == 200:
        hints = hintsOf(j.value.body)
        hintsFor = asked
        foundFor = "\0", key = "qaws:hints", debounce = 110)
  hintJob = j

proc gather(q: string) =
  ## What answers `q`.
  found.setLen(0)
  let t = epochTime().int64
  let words = q.strip
  let empty = words.len == 0
  var had: HashSet[string]
  if not empty:
    let sum = calc(words)
    if sum.len > 0: found.add Found(kind: fkCalc, title: sum, detail: words, score: 200)
    let url = looksLikeUrl(words)
    let (e, w) = engineOf(words, prefs.engine)
    let (qu, qw) = quickTo(words, prefs.quick)
    if qu.len > 0: found.add Found(kind: fkGo, title: qw, detail: qu, score: 160)
    if not url and words.len >= 12 and ' ' in words and (words.endsWith("?") or words.endsWith("؟")):
      # (a question: a helper may answer it better than a list of pages)
      found.add Found(kind: fkGo, title: tr("Ask") & " " & Helpers[clamp(prefs.helper, 0, Helpers.high)][0], detail: askUrl(words), score: 30)
    if url: found.add Found(kind: fkGo, title: shown(toUrl(words)), detail: toUrl(words), score: 120)
    found.add Found(kind: fkSearch, title: w, detail: Engines[e].name, id: e, score: if url: 7.0 elif w != words: 100.0 else: 40.0)
  # the tabs open, every space's
  template tab(r: Row; s: int; k: FoundKind; bonus: float) =
    if not r.folder and not (s == m.at and r.id == activeId() and empty):
      let f = max(fits(words, r.label), fits(words, shown(r.url)) * 0.9)
      if f > 0:
        let u = if r.url.len > 0: r.url else: r.home
        found.add Found(kind: k, title: r.label, detail: (if s != m.at and s >= 0: m.spaces[s].name else: shown(u)), icon: r.icon, id: r.id,
          score: f * 6 + bonus + recent(r.used, t, 2) + picks.known(words, u) + (if s == m.at: 1.0 else: 0.0))
        had.incl u
  for f in m.favs: tab(f.row, -1, fkFav, 3.0)
  for s in 0 ..< m.spaces.len:
    if m.spaces[s].private and s != m.at: continue
    for r in m.spaces[s].today: tab(r, s, fkTab, 3.2)
    for r in m.spaces[s].pinned: tab(r, s, fkPinned, 2.4)
  if not empty:
    # the pages seen
    var n = 0
    for v in history:
      if n > 240: break
      if v.url in had: continue
      let f = max(fits(words, v.title), fits(words, shown(v.url)))
      if f > 0:
        inc n
        found.add Found(kind: fkHistory, title: (if v.title.len > 0: v.title else: shown(v.url)), detail: v.url,
          score: f * 3.2 + recent(v.at, t, v.count) * 2.2 + picks.known(words, v.url) - (if v.url.len > 90: 2.0 else: 0.0))
    # what the browser does
    for i, a in Acts:
      let f = max(fits(words, tr(a.name)), max(fits(words, a.name), fits(words, a.also) * 0.8))
      if f > 0: found.add Found(kind: fkAction, title: a.name, detail: a.keys, icon: a.icon, id: i, score: f * 4.6 + picks.known(words, "act:" & a.name) +
        # (its name begun: that is what is meant, before a search for the word)
        (if words.len >= 4 and (a.name.toLowerAscii.startsWith(words.toLowerAscii) or tr(a.name).startsWith(words)): 110.0 else: 0.0))
    for i in 0 ..< m.spaces.len:
      let f = fits(words, m.spaces[i].name)
      if f > 0 and i != m.at: found.add Found(kind: fkSpace, title: m.spaces[i].name, id: i, score: f * 5)
    for i, x in m.notes:
      let f = fits(words, x.title)
      if f > 0: found.add Found(kind: fkNote, title: (if x.title.len > 0: x.title else: tr("Note")), id: i, score: f * 4)
    var k = 0
    for i, a in m.archive:
      if k >= 40: break
      if a.row.url in had: continue
      let f = fits(words, a.row.label)
      if f > 0:
        inc k
        found.add Found(kind: fkArchive, title: a.row.label, detail: shown(a.row.url), icon: a.row.icon, id: i, score: f * 2.4)
    if hintsFor == words:
      for i, h in hints:
        if h.toLowerAscii != words.toLowerAscii: found.add Found(kind: fkHint, title: h, score: 13.0 - float(i) * 0.8)
  else:
    for i in [acSettings, acAddons, acNewSpace]:
      for k, a in Acts:
        if a.kind == i: found.add Found(kind: fkAction, title: a.name, detail: a.keys, icon: a.icon, id: k, score: 0.2)
  found.rank(if fingers(): 7 else: 8)

proc take(f: Found; behind: bool) =
  let q = barText.strip
  let a = barFor
  barOpen = false
  template to(u: string) =
    if a > 0 and not behind:
      withRow(m, a, r): r.url = u
      let l = live(a)
      show(a)
      if l != nil and l.started and not l.asleep: go(a, u)
      changed()
    else: newTab(u, front = not behind)
  dirtyHistory = max(1, ui.now)
  case f.kind
  of fkGo: to(f.detail)
  of fkSearch: to(if prefs.ownSearch.len > 0 and f.id == prefs.engine: go(q, prefs.engine, prefs.ownSearch) else: searchUrl(Engines[f.id], f.title))
  of fkHint: to(searchUrl(Engines[prefs.engine], f.title))
  of fkTab, fkFav, fkPinned:
    picks.learn(q, rowUrl(f.id))
    show(f.id)
  of fkHistory:
    picks.learn(q, f.detail)
    to(f.detail)
  of fkArchive: show(m.restore(f.id))
  of fkAction:
    picks.learn(q, "act:" & f.title)
    act(Acts[f.id].kind)
  of fkSpace: goSpace(f.id)
  of fkNote: startNote(f.id)
  of fkCalc:
    putClipboardText(f.title)
    tell2("Copied")

proc drawBar*() =
  ## The command bar over everything, while it is open.
  if not barOpen: return
  let id = idOfLabel("qaws", "bar")
  if barFresh:
    foundFor = "\0"
    pick = 0
    typed = false
    hints.setLen(0)
  let was = ui.curDialog
  ui.curDialog = id
  ui.dialogTopNow = id
  pushLayer(LayerDialog)
  let t = animated(1.0, 140, "qaws:bar:" & $barFor, start = 0)
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 110 else: 56) * t)))
  # (on a phone it stands on the keyboard, the likeliest nearest to it: the thumb is there already)
  let low = phoneNow
  let fh = dp(if low: 60 else: 58)
  let rh = dp(if low: 48 elif fingers(): 50 else: 44)
  let q = barText
  let ask = if typed or barFor == 0: q else: ""       # (an address to change: what is open, till it is changed)
  if ask != foundFor or foundOf != m.spaces.len:
    let keep = if ask == foundFor: pick else: 0
    foundFor = ask
    foundOf = m.spaces.len
    gather(ask)
    pick = keep
  let kb = keyboardRect()
  let w = if low: min(dp(600), ui.w) else: min(dp(700), ui.w - dp(32))
  let bottom = if kb.h > 0: kb.y else: ui.h
  let topY = clamp(ui.h div 7, ui.safe.top + dp(12), dp(150))
  let topY2 = if kb.h > 0: min(topY, ui.safe.top + dp(20)) else: topY
  let foot = if kb.h > 0: 0 else: ui.safe.bottom
  let n = if low: clamp((bottom - ui.safe.top - fh - foot - dp(40)) div rh, 0, found.len)
          else: clamp((bottom - topY2 - fh - dp(20)) div rh, 0, found.len)
  let h = fh + (if n > 0: n * rh + dp(14) else: 0) + (if low: foot else: 0)
  let r = if low: rect((ui.w - w) div 2, bottom - h + int((1 - t) * dpf(24)), w, h)
          else: clearOfFold(rect((ui.w - w) div 2, topY2 + int((1 - t) * dpf(-10)), w, h))
  notePlaced(r)
  if low: sheet(r, 20) else: floating(r, 20)
  let fy = if low: r.y + r.h - foot - fh else: r.y
  if accessOn: accessBegin(arDialog, "Command bar", r, id, {asModal})
  # the field
  let icoR = rtl(rect(r.x + dp(20), fy, dp(20), fh), r)
  if n > 0 and found[pick].kind in {fkGo, fkHistory, fkTab, fkPinned, fkFav, fkArchive} and typed:
    let f = found[pick]
    drawSite(if f.kind in {fkGo, fkHistory}: f.detail else: rowUrl(f.id), f.icon, rect(icoR.x, fy + (fh - dp(20)) div 2, dp(20), dp(20)))
  else: icon(if barFor > 0: "globe" else: "search", icoR.x + dp(10), fy + fh div 2, dp(20), pal.soft)
  let fx = r.x + dp(48)
  pushFrame(rect(fx, fy + dp(8), r.w - dp(60), 0))
  let bare = ControlStyle(face: paint(pal.card, pal.card), selected: paint(pal.card, pal.card), ink: pal.ink, radius: 10)
  styled(fieldStyle, bare):
    if edit(barText, w = r.w - dp(60), h = fh - dp(16), hint = tr("Search, or enter an address"), style = style(size = if low: 1.08 else: 1.2)):
      typed = true
      pick = 0
      askHints(barText.strip)
  let fid = ui.lastId
  if barFresh:
    barFresh = false
    ui.focus = fid
    var st = state(fid)                         # (an address all chosen: what is typed takes its place)
    st.anchor = 0
    st.caret = barText.len
    state(fid) = st
  elif ui.focus != fid: ui.focus = fid
  discard popFrame()
  if canInput():
    ui.takesEnter = true
    if keyHit(KeyEsc) or backPressed(): barOpen = false
    elif keyHit(if low: KeyUp else: KeyDown) or (ui.key == KeyTab and keyHit(KeyTab)): pick = if n > 0: (pick + 1) mod n else: 0
    elif keyHit(if low: KeyDown else: KeyUp): pick = if n > 0: (pick + n - 1) mod n else: 0
    elif keyHit(KeyEnter):
      if n > 0 and (typed or barText.strip.len == 0 or barFor == 0): take(found[pick], CtrlPressed in ui.mods)
      elif barText.strip.len > 0: take(Found(kind: fkGo, detail: go(barText, prefs.engine, prefs.ownSearch)), false)
      else: barOpen = false
    elif ui.pressed and not mouseIn(r) and takeAnyPress(): barOpen = false
  # what is found
  if n > 0: fill(rect(r.x + dp(14), (if low: fy else: r.y + fh), r.w - dp(28), max(1, dp(1))), withAlpha(pal.ink, 22))
  var y = if low: fy - dp(7) - rh else: r.y + fh + dp(7)
  for k in 0 ..< n:
    if not barOpen: break
    let f = found[k]
    let rr = rect(r.x + dp(8), y, r.w - dp(16), rh - dp(2))
    let hit = interact(accessSubId(id, k), rr, focusable = false)
    if hit.hover and canHover() and ui.mouseMoved: pick = k
    let on = k == pick
    if on: roundRect(rr, dpf(12), pal.accent)
    elif hit.down: roundRect(rr, dpf(12), onGround(18))
    let ink = if on: pal.onAccent else: pal.ink
    let dim = if on: withAlpha(pal.onAccent, 190) else: pal.soft
    let ir = rtl(rect(rr.x + dp(12), rr.y + (rr.h - dp(18)) div 2, dp(18), dp(18)), rr)
    template sign(s: string) = icon(s, ir.x + dp(9), ir.y + dp(9), dp(18), ink)
    case f.kind
    of fkGo: sign("globe")
    of fkSearch, fkHint: sign("search")
    of fkCalc: sign("copy")
    of fkAction: sign(f.icon)
    of fkSpace: drawSpaceIcon(m.spaces[clamp(f.id, 0, m.spaces.high)], ir.x + dp(9), ir.y + dp(9), dp(18), ink)
    of fkNote: sign("notebook-pen")
    of fkHistory: drawSite(f.detail, "", ir)
    of fkArchive: drawSite("https://" & f.detail, f.icon, ir)
    else: drawSite(rowUrl(f.id), f.icon, ir)
    let small = style(size = 0.9)
    let kind = case f.kind
               of fkTab, fkPinned, fkFav: tr("Switch to Tab")
               of fkSearch: tr("Search") & " " & f.detail
               of fkAction: (if phoneNow: "" else: f.detail)
               of fkSpace: tr("Space")
               of fkArchive: tr("Archive")
               of fkHistory: ""
               of fkCalc: tr("Copy")
               of fkNote: tr("Note")
               else: ""
    let kw = if kind.len > 0: textWidth(kind, small) + dp(18) else: dp(10)
    let room = rr.w - dp(42) - kw
    let title = if f.kind == fkAction: tr(f.title) else: f.title
    let tw = min(room, textWidth(title))
    let x0 = rr.x + dp(42)
    say(x0, midY(rr), title, ink, w = room)
    let more = case f.kind
               of fkHistory: shown(f.detail)
               of fkTab, fkPinned, fkFav, fkArchive: f.detail
               else: ""
    if more.len > 0 and room - tw > dp(60):
      let mr = room - tw - dp(12)
      say(x0 + tw + dp(12), midY(rr, small), more, dim, small, w = mr)
    if kind.len > 0: say(rr.x + rr.w - kw, midY(rr, small), kind, dim, small, w = kw - dp(10), align = 2)
    if accessOn: accessNode(arListItem, title, kind, id = accessSubId(id, k), r = rr, states = (if on: {asSelected} else: {}))
    if hit.clicked: take(f, false)
    elif hit.held: take(f, true)
    y += (if low: -rh else: rh)
  if accessOn: accessEnd()
  popLayer()
  ui.curDialog = was
  if not barOpen: ui.redraw = true
