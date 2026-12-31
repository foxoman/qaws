## The start page: what stands where a page would, while no tab is open -- the space one is in, the field,
## the sites one is often at, the pages to carry on with, what was kept to read and what was closed last.
## And how a tab's page looked when it was last seen, for its card here and among the tabs last used.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, tables, sets, algorithm, os]
import retroui, retroui/[jobs, system, device, allow]
import model, omni, engine, state, look, acts, devices

type
  Site = tuple[host, url, title, icon: string; score: float]
  Shot = object
    pic: Bitmap
    asked: bool

var
  sites: seq[Site]
  sitesOf = (0, -1, "", 0'i64)      # (what they were worked out from: the space, the visits, the first one, the hour)
  goOn: seq[int]                    # (the tabs to carry on with)
  shots: Table[int, Shot]
  siteMenu = ""                     # (the site whose menu is open)

proc shotOf*(id: int): Bitmap =
  ## The page of tab `id` as it was last seen (nil: not read yet, none, or a private one): read off the frame.
  if privateRow(id) or not prefs.pictures: return nil
  if id in pictured:
    pictured.excl id
    shots.del id
  if shots.hasKey(id): return shots[id].pic
  if shots.len > 24: shots.clear()
  shots[id] = Shot(asked: true)
  let f = pictureFile(id)
  var j: Job[Bitmap]
  j = job(proc (): Bitmap {.gcsafe.} =
    {.cast(gcsafe).}: (if fileExists(f): loadPicture(f, 560, 560) else: nil),
    onDone = proc () =
      if j.value != nil and shots.hasKey(id):
        shots[id].pic = j.value
        ui.redraw = true
      j = nil)

proc offHere(host: string): string = host & " " & $m.cur.id
  ## A site taken off this space's start page, as `prefs.startOff` has it (a site alone: off every one).

proc oftenAt() =
  ## The sites one is most at: how often, and how lately.
  let now = nowSec()
  let key = ((if prefs.ownPast: m.cur.id else: -1), history.len, (if history.len > 0: history[0].url else: ""), now div 3600)
  if key == sitesOf: return
  sitesOf = key
  var by: OrderedTable[string, Site]
  var most: Table[string, int]
  for v in history:
    if not inSpace(v.space): continue
    let h = hostOf(v.url)
    if h.len < 3 or not v.url.startsWith("http") or h in prefs.startOff or offHere(h) in prefs.startOff: continue
    let days = float(now - v.at) / 86400
    let s = float(min(v.count, 40)) / (1 + days / 6)
    if not by.hasKey(h): by[h] = (h, "https://" & h & "/", h, "", 0.0)
    by[h].score += s
    # (the page of it one goes to most stands for it, when that is where one always goes)
    if v.count > most.getOrDefault(h) and v.url.len < 60 and '?' notin v.url:
      most[h] = v.count
      by[h].url = v.url
  sites.setLen(0)
  for s in by.values: sites.add s
  sites.sort(proc (a, b: Site): int = cmp(b.score, a.score))
  if sites.len > 8: sites.setLen(8)
  # (their icons, from the tabs that are of them)
  template look0(r: Row) =
    if r.icon.len > 0:
      let h = hostOf(if r.url.len > 0: r.url else: r.home)
      for s in sites.mitems:
        if s.host == h and s.icon.len == 0: s.icon = r.icon
  for f in m.favs: look0(f.row)
  for s in m.spaces:
    if s.private: continue
    for r in s.pinned: look0(r)
    for r in s.today: look0(r)
  for a in m.archive: look0(a.row)

proc carryOn(most: int) =
  ## The tabs looked at last: this space's (and where it has none and the spaces share their past, every space's).
  goOn.setLen(0)
  var l: seq[(int64, int)]
  for pass in 0 .. (if prefs.ownPast: 0 else: 1):
    for k, s in m.spaces:
      if s.private or (pass == 0) != (k == m.at): continue
      for r in s.pinned & s.today:
        if not r.folder and r.used > 0 and r.url.startsWith("http"): l.add (-r.used, r.id)
    if l.len > 0: break
  l.sort()
  for i in 0 ..< min(most, l.len): goOn.add l[i][1]

proc siteName(host: string; w: int): (string, TextStyle) =
  ## A site's name in its place: whole, else without its ending (docs.example), else in smaller letters.
  var name = if host.startsWith("www."): host[4 .. ^1] else: host
  let st = style(size = 0.76)
  if textWidth(name, st) <= w: return (name, st)
  let site = siteOf(name)
  let dot = site.find('.')
  if dot > 0 and not name.allCharsInSet({'0'..'9', '.', ':'}): name.setLen(name.len - site.len + dot)
  if textWidth(name, st) <= w: (name, st) else: (name, style(size = 0.68))

proc title1(x, y, w: int; s: string): int =
  ## A part's name; how high it is.
  let st = style(bold = true, size = 0.92)
  say(x, y, tr(s), pal.soft, st, w = w)
  lineHeight(st) + dp(9)

proc startPage*(r: Rect) =
  ## No tab on the screen.
  roundRect(r, dpf(12), withAlpha(pal.card, if pal.dark: 120 else: 150))
  let private = m.cur.private
  let full = prefs.startSites and not private and r.h > dp(330)
  let cw = min(dp(760), r.w - dp(if phoneNow: 32 else: 56))
  if full: oftenAt()
  let wide = cw >= dp(560)
  if full: carryOn(if wide: 4 else: 2)
  var reads: seq[int]
  if full:
    for i, x in m.later:
      if not x.seen and reads.len < 3 and inSpace(x.space): reads.add i
  var shut: seq[int]
  if full:
    for i, a in m.archive:
      if shut.len < 3 and not a.auto and inSpace(a.space) and a.row.url.startsWith("http"): shut.add i
  # (what is open on the person's other devices: the last ones looked at there)
  var far: seq[(int, int)]
  if full and prefs.syncOn:
    syncSoon()
    for i, d in others:
      for k in 0 ..< min(3, d.tabs.len):
        if far.len < 4: far.add (i, k)
  let bare = not full or (sites.len == 0 and goOn.len == 0 and reads.len == 0 and shut.len == 0 and far.len == 0)
  let st = addr state(idOfLabel("qaws", "startpage"))
  let area = rect(r.x + (r.w - cw) div 2, r.y, cw, r.h)
  pushFrame(area)
  beginScroll(r.h, "qaws:start", framed = false)
  let y0 = layoutY()
  # (in the middle while it fits, from the top when it does not)
  let high = max(st.aux, dp(120))
  discard place(0, max(dp(if phoneNow: 22 else: 34), min((r.h - high) div 2 - dp(20), dp(if bare: 9999 else: 110))), fill = true)
  let from0 = layoutY()
  # the space
  let head = style(bold = true, size = 1.5)
  let hr = place(0, lineHeight(head) + dp(14), fill = true)
  let hw = min(textWidth(m.cur.name, head), hr.w - dp(40))
  let hx = hr.x + (hr.w - hw - dp(34)) div 2
  let hm = rtl(rect(hx, hr.y, hw + dp(34), hr.h), hr)
  drawSpaceIcon(m.cur, rtl(rect(hm.x, hm.y, dp(24), hm.h), hm).x + dp(12), hr.y + lineHeight(head) div 2, dp(23), pal.accent)
  say(hm.x + dp(34), hr.y, m.cur.name, pal.ink, head, w = hw + dp(4))
  # the field
  let fr0 = place(0, dp(56), fill = true)
  let fw = min(fr0.w, dp(560))
  let pr = rect(fr0.x + (fr0.w - fw) div 2, fr0.y, fw, dp(54))
  let h = control(idOfLabel("qaws", "nothing"), pr, arButton, "Search or enter an address", focusable = false)
  roundRect(pr, dpf(17), if pressSeen(h): mixColor(pal.card, pal.ink, 0.10) else: pal.card)
  icon("search", rtl(rect(pr.x + dp(18), pr.y, dp(20), pr.h), pr).x + dp(10), pr.y + pr.h div 2, dp(19), pal.soft)
  say(pr.x + dp(50), midY(pr), tr("Search or enter an address"), pal.soft, w = pr.w - dp(66))
  if h.clicked: startBar()
  if private:
    let nr = place(0, dp(64), fill = true)
    say(nr.x, nr.y + dp(20), tr("Nothing from this space is kept after you close it"), pal.soft, w = nr.w, align = 1)
  var goto0 = 0
  var url0 = ""
  var back0 = -1
  var farUrl = ""
  var farAt = 0.0
  if full and sites.len > 0:
    discard place(0, dp(22), fill = true)
    let cols = if cw >= dp(730): 8 elif wide: 6 else: 4
    let n = min(sites.len, cols * 2)
    let rows = (n + cols - 1) div cols
    let sr = place(0, rows * dp(84), fill = true)
    let step = sr.w div cols
    # (a row that is not full stands in the middle)
    for i in 0 ..< n:
      let inRow = min(cols, n - i div cols * cols)
      let x = sr.x + (sr.w - inRow * step) div 2 + (i mod cols) * step
      let c = rtl(rect(x, sr.y + (i div cols) * dp(84), step, dp(80)), sr)
      let s = sites[i]
      withId(s.host):
        let id = idOf("site")
        let hh = control(id, c, arButton, s.host, focusable = false)
        let b = dp(52)
        let br = rect(c.x + (c.w - b) div 2, c.y, b, b)
        roundRect(br, dpf(16), if pressSeen(hh): mixColor(pal.card, pal.ink, 0.12) elif hh.hover and canHover(): mixColor(pal.card, pal.ink, 0.05) else: pal.card)
        drawSite(s.url, s.icon, inset(br, dp(13)))
        let (name, ns) = siteName(s.host, c.w - dp(2))
        say(c.x + dp(1), c.y + b + dp(6), name, pal.soft, ns, w = c.w - dp(2), align = 1)
        if hh.held:
          haptic(hTap)
          siteMenu = s.host
          openPopupMenu("qaws:startsite", ui.mx, ui.my)
        elif hh.clicked: url0 = s.url
  if goOn.len > 0:
    let t = place(0, dp(46), fill = true)
    discard title1(t.x, t.y + dp(18), t.w, "Continue")
    let gap = dp(12)
    let cols = if wide: 4 else: 2
    let w = (t.w - gap * (cols - 1)) div cols
    let ph = w * 10 div 16
    let y2 = max(dp(25), dp(8) + lineHeight(style(size = 0.88)))
    let high = ph + max(dp(48), y2 + lineHeight(style(size = 0.76)) + dp(8))
    let cr = place(0, high + dp(4), fill = true)
    for k, id in goOn:
      let c = rtl(rect(cr.x + k * (w + gap), cr.y, w, high), cr)
      withRow(m, id, row):
        withId(id):
          let hid = idOf("goon")
          let hh = control(hid, c, arButton, row.label, focusable = false)
          let q = rect(c.x, c.y, w, ph)
          let b = shotOf(id)
          roundRect(q, dpf(13), pal.card)
          if b != nil and b.w > 0:
            beginMask(q, dpf(13))
            drawBitmap(rect(q.x, q.y, q.w, max(q.h, q.w * b.h div b.w)), b)
            endMask()
          else: drawSite(row.url, row.icon, rect(q.x + (q.w - dp(30)) div 2, q.y + (q.h - dp(30)) div 2, dp(30), dp(30)))
          if pressSeen(hh) or (hh.hover and canHover()): roundRect(q, dpf(13), withAlpha(pal.ink, if pressSeen(hh): 40 else: 16))
          say(c.x + dp(3), c.y + ph + dp(6), row.label, pal.ink, style(size = 0.88), w = w - dp(6))
          let w0 = m.find(id)
          let under = hostOf(row.url) & (if w0.space != m.at and w0.space in 0 .. m.spaces.high: " · " & m.spaces[w0.space].name else: "")
          say(c.x + dp(3), c.y + ph + y2, under, pal.soft, style(size = 0.76), w = w - dp(6))
          if hh.clicked: goto0 = id
  # what was kept to read, what was closed: beside each other where there is room
  proc rowOf0(q: Rect; key, title, detail, url, icon0, glyph: string): bool =
    let hh = control(idOfLabel("qaws:startrow", key), q, arListItem, title, detail, focusable = false)
    if pressSeen(hh) or (hh.hover and canHover()): roundRect(q, dpf(11), onGround(if pressSeen(hh): 26 else: 12))
    let ir = rtl(rect(q.x + dp(8), q.y + (q.h - dp(18)) div 2, dp(18), dp(18)), q)
    if glyph.len > 0: icon(glyph, ir.x + dp(9), ir.y + dp(9), dp(18), pal.soft) else: drawSite(url, icon0, ir)
    let dw = min(textWidth(detail, style(size = 0.8)), q.w div 3)
    say(q.x + dp(36), midY(q), title, pal.ink, w = q.w - dp(56) - dw)
    say(q.x + q.w - dw - dp(8), midY(q, style(size = 0.8)), detail, pal.soft, style(size = 0.8), w = dw + dp(2))
    hh.clicked
  if far.len > 0:
    let rh = dp(42)
    let br = place(0, dp(46) + far.len * rh + dp(4), fill = true)
    discard title1(br.x, br.y + dp(16), br.w, "On Your Other Devices")
    for k, (i, t) in far:
      let x = others[i].tabs[t]
      if rowOf0(rect(br.x, br.y + dp(42) + k * rh, br.w, rh - dp(2)), "f" & $k, (if x.title.len > 0: x.title else: shown(x.url)), others[i].name, x.url, "", ""): (farUrl, farAt) = (x.url, x.far)
  if reads.len > 0 or shut.len > 0:
    let both = reads.len > 0 and shut.len > 0
    let two = both and wide
    let rh = dp(42)
    let tall = if two: dp(46) + max(reads.len, shut.len) * rh
               else: (if reads.len > 0: dp(46) + reads.len * rh else: 0) + (if shut.len > 0: dp(46) + shut.len * rh else: 0)
    let br = place(0, tall + dp(6), fill = true)
    let gap = dp(24)
    let w = if two: (br.w - gap) div 2 else: br.w
    var y = br.y
    if reads.len > 0:
      let c = rtl(rect(br.x, br.y, w, tall), br)
      discard title1(c.x, c.y + dp(16), c.w, "Read Later")
      for k, i in reads:
        let x = m.later[i]
        if rowOf0(rect(c.x, c.y + dp(42) + k * rh, c.w, rh - dp(2)), "r" & $x.id, x.title, hostOf(x.url), x.url, "", "book-open"): url0 = x.url
      y += dp(46) + reads.len * rh
    if shut.len > 0:
      let c = if two: rtl(rect(br.x + w + gap, br.y, w, tall), br) else: rect(br.x, y, w, tall)
      discard title1(c.x, c.y + dp(16), c.w, "Recently Closed")
      for k, i in shut:
        let a = m.archive[i]
        if rowOf0(rect(c.x, c.y + dp(42) + k * rh, c.w, rh - dp(2)), "c" & $a.row.id, a.row.label, ago(a.at), a.row.url, a.row.icon, ""): back0 = i
  let used = layoutY() - from0
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  discard y0
  discard place(0, dp(24), fill = true)
  endScroll()
  discard popFrame()
  popupMenu "qaws:startsite":
    if menuItem("Open in a New Tab"): newTab("https://" & siteMenu & "/", front = false)
    if menuItem("Remove From This Page"):
      prefs.startOff.add(if prefs.ownPast: offHere(siteMenu) else: siteMenu)
      sitesOf = (0, -1, "", 0'i64)
      prefsChanged()
  if goto0 > 0: show(goto0)
  elif farUrl.len > 0: openFar(farUrl, farAt)
  elif url0.len > 0: newTab(url0)
  elif back0 >= 0 and back0 < m.archive.len: show(m.restore(back0))
  # (no page, no bar over it: the sidebar's way back is here)
  if not railNow and not phoneNow and (narrowNow or not prefs.side):
    if iconButton("nside", (if prefs.right != arabic: "panel-right" else: "panel-left"), "Show the Sidebar", rect(r.x + dp(6), r.y + dp(4), dp(36), dp(36)), ink = pal.soft).clicked: act(acSide)
