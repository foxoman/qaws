## Qaws' model: spaces, favorites, pinned tabs in folders, today's tabs, splits, the archive -- plain
## values, no drawing and no engine in it (tests/test_model.nim runs it alone) -- and how it is kept.
##
## A section is one flat list in reading order, a row's `depth` how deep in folders it is: moving,
## folding and drawing walk it once, and nothing points at anything else but by its id.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, os, strutils, times, sequtils, sets]

type
  RowId* = int                  ## a row's own number, never used twice
  Section* = enum
    scFavorites              ## tiles at the top, one set for each profile
    scPinned                 ## kept until the person closes them, in folders
    scToday                  ## archived by themselves after a while
  Row* = object
    ## A tab, or a folder.
    id*: RowId
    folder*: bool
    open*: bool              ## (a folder) shown open
    depth*: int
    name*: string            ## the person's own name for it ("": the page's title)
    title*: string           ## the page's
    home*: string            ## (pinned) the address it is pinned at
    url*: string             ## the page it shows now
    icon*: string            ## the address of the site's icon
    used*: int64             ## when it was last looked at (seconds)
    zoom*: int               ## in percent (0: 100)
    desktop*: bool
  Split* = object
    ## Tabs shown side by side: two to four.
    id*: RowId
    panes*: seq[RowId]
    parts*: seq[float]       ## each one's share of the room
    down*: bool              ## one over another
  Space* = object
    id*: RowId
    name*, icon*: string     ## its icon: an emoji or a glyph's name
    hue*: int                ## its color, 0 to 359 (-1: gray)
    depthOfColor*: int       ## how much of it, 0 to 100
    profile*: string         ## its cookies and sign-ins ("": the first profile's)
    pinned*, today*: seq[Row]
    active*: RowId              ## the tab shown (0: none)
    folded*: bool            ## its pinned tabs folded away
    private*: bool           ## nothing of it kept
  Archived* = object
    row*: Row
    space*: RowId
    at*: int64
    auto*: bool              ## by itself (else the person closed it)
  Fav* = object
    row*: Row
    profile*: string
  Route* = object
    ## Links of a site always opened in a space.
    site*: string
    space*: RowId
  Style* = object
    ## A site's own style (Arc's Boosts).
    site*: string
    on*: bool
    dark*: bool              ## its colors turned dark
    hue*: int                ## a tint over it (-1: none)
    gray*: int               ## its color taken away, 0 to 100
    font*: string
    size*: int               ## its text's size in percent (0: its own)
    hidden*: seq[string]     ## parts taken off the page
    css*, js*: string
  Note* = object
    id*: RowId
    title*, text*: string
    at*: int64
  Model* = object
    spaces*: seq[Space]
    favs*: seq[Fav]
    splits*: seq[Split]
    archive*: seq[Archived]
    routes*: seq[Route]
    styles*: seq[Style]
    notes*: seq[Note]
    at*: int                 ## the space shown
    nextId*: RowId

const
  ArchiveMost* = 2000
  HuesOfSpaces* = [214, 28, 146, 268, 346, 190, 46, 316]

proc nowSec*(): int64 = getTime().toUnix

proc newId*(m: var Model): RowId =
  inc m.nextId
  m.nextId

proc newSpace*(m: var Model; name, icon: string; hue: int; profile = ""): int {.discardable.} =
  m.spaces.add Space(id: m.newId, name: name, icon: icon, hue: hue, depthOfColor: 50, profile: profile)
  m.spaces.high

proc start*(): Model =
  ## The model of a first run: one space.
  result = Model()
  discard result.newSpace("Home", "home", HuesOfSpaces[0])

template cur*(m: Model): untyped = m.spaces[m.at]

# ---- finding --------------------------------------------------------------------------------------

type Where* = object
  ## Where a row is (`space` its space's index, for a favorite the one shown; `i` -1: nowhere).
  section*: Section
  space*, i*: int

proc find*(m: Model; id: RowId): Where =
  if id > 0:
    for s in 0 ..< m.spaces.len:
      for i in 0 ..< m.spaces[s].today.len:
        if m.spaces[s].today[i].id == id: return Where(section: scToday, space: s, i: i)
      for i in 0 ..< m.spaces[s].pinned.len:
        if m.spaces[s].pinned[i].id == id: return Where(section: scPinned, space: s, i: i)
    for i in 0 ..< m.favs.len:
      if m.favs[i].row.id == id: return Where(section: scFavorites, space: m.at, i: i)
  Where(i: -1)

proc row*(m: var Model; w: Where): var Row =
  case w.section
  of scFavorites: result = m.favs[w.i].row
  of scPinned: result = m.spaces[w.space].pinned[w.i]
  of scToday: result = m.spaces[w.space].today[w.i]

proc has*(m: Model; id: RowId): bool = m.find(id).i >= 0

template withRow*(m: var Model; id: RowId; r, body: untyped) =
  ## `body` with the row `id` as `r`, when it is there.
  block:
    let where0 = m.find(id)
    if where0.i >= 0:
      let p0 = addr m.row(where0)
      template r: untyped {.inject.} = p0[]
      body

proc label*(r: Row): string =
  ## What a row is called: the person's name, the page's title, its site.
  if r.name.len > 0: r.name
  elif r.title.len > 0: r.title
  else:
    var u = if r.url.len > 0: r.url else: r.home
    let a = u.find("://")
    if a >= 0: u = u[a + 3 .. ^1]
    let b = u.find('/')
    if b > 0: u = u[0 ..< b]
    if u.startsWith("www."): u[4 .. ^1] else: u

proc blockEnd*(rows: openArray[Row]; i: int): int =
  ## The first row after row `i` and what is in it.
  result = i + 1
  while result < rows.len and rows[result].depth > rows[i].depth: inc result

proc hidden*(rows: openArray[Row]; i: int): bool =
  ## Row `i` is in a folder that is closed.
  var d = rows[i].depth
  var k = i - 1
  while k >= 0 and d > 0:
    if rows[k].depth < d:
      if rows[k].folder and not rows[k].open: return true
      d = rows[k].depth
    dec k

# ---- tabs -----------------------------------------------------------------------------------------

proc addTab*(m: var Model; url: string; title = ""; space = -1; front = true; under: RowId = 0): RowId =
  ## A tab of today's, first in the list -- or right after `under`, the one it came from.
  result = m.newId
  let s = if space in 0 .. m.spaces.high: space else: m.at
  var at = 0
  if under > 0:
    let w = m.find(under)
    if w.i >= 0 and w.section == scToday and w.space == s: at = w.i + 1
  m.spaces[s].today.insert(Row(id: result, url: url, title: title, used: nowSec()), at)
  if front: m.spaces[s].active = result

proc splitOf*(m: Model; id: RowId): int =
  ## The split tab `id` is in, its index (-1: none).
  for i in 0 ..< m.splits.len:
    if id in m.splits[i].panes: return i
  -1

proc leaveSplit*(m: var Model; id: RowId) =
  ## Tab `id` out of its split; one tab left is no split.
  let s = m.splitOf(id)
  if s < 0: return
  let k = m.splits[s].panes.find(id)
  m.splits[s].panes.delete(k)
  let part = m.splits[s].parts[k]
  m.splits[s].parts.delete(k)
  if m.splits[s].panes.len < 2: m.splits.delete(s)
  else:
    for p in m.splits[s].parts.mitems: p = p / (1.0 - part)

proc take(m: var Model; w: Where): seq[Row] =
  ## The row at `w` -- with what is in it -- out of its list.
  case w.section
  of scFavorites:
    result = @[m.favs[w.i].row]
    m.favs.delete(w.i)
  of scPinned, scToday:
    template l: untyped =
      (if w.section == scPinned: m.spaces[w.space].pinned else: m.spaces[w.space].today)
    let e = blockEnd(l, w.i)
    result = l[w.i ..< e]
    if w.section == scPinned: m.spaces[w.space].pinned.delete(w.i .. e - 1)
    else: m.spaces[w.space].today.delete(w.i .. e - 1)

proc order*(m: Model; space: int): seq[RowId] =
  ## The tabs of a space as they are seen, top to bottom (Ctrl+Tab's order).
  let p = m.spaces[space].profile
  for f in m.favs:
    if f.profile == p: result.add f.row.id
  for i in 0 ..< m.spaces[space].pinned.len:
    if not m.spaces[space].pinned[i].folder and not hidden(m.spaces[space].pinned, i):
      result.add m.spaces[space].pinned[i].id
  for r in m.spaces[space].today:
    if not r.folder: result.add r.id

proc nextAfter(m: Model; space: int; gone: RowId): RowId =
  ## The tab shown once `gone` closes: the next of today's, else the one before, else none.
  let t = m.spaces[space].today
  for i in 0 ..< t.len:
    if t[i].id == gone:
      if i + 1 < t.len: return t[i + 1].id
      if i > 0: return t[i - 1].id
      return 0
  0

proc keepArchived(m: var Model; r: sink Row; space: RowId; auto: bool) =
  if r.folder or r.url.len == 0 or r.url.startsWith("about:"): return
  m.archive.insert(Archived(row: r, space: space, at: nowSec(), auto: auto), 0)
  if m.archive.len > ArchiveMost: m.archive.setLen(ArchiveMost)

proc close*(m: var Model; id: RowId; auto = false): bool {.discardable.} =
  ## Tab `id` closed: one of today's goes to the archive; a pinned one, a favorite, stays where it
  ## is, let go of (its home comes back when it is next opened). True when its row is gone.
  let w = m.find(id)
  if w.i < 0: return
  let sp = m.splitOf(id)
  var next: RowId = 0
  if sp >= 0:
    for p in m.splits[sp].panes:
      if p != id: next = p
  let s = w.space
  if w.section == scToday:
    if m.spaces[s].active == id: m.spaces[s].active = if next > 0: next else: m.nextAfter(s, id)
    m.leaveSplit(id)
    let rows = m.take(w)
    for r in rows:
      if not m.spaces[s].private: m.keepArchived(r, m.spaces[s].id, auto)
    return true
  m.leaveSplit(id)
  for k in 0 ..< m.spaces.len:
    if m.spaces[k].active == id: m.spaces[k].active = next
  withRow(m, id, r):
    if r.home.len > 0: r.url = r.home

proc drop*(m: var Model; id: RowId) =
  ## A row -- a pinned tab, a favorite, a folder with what is in it -- taken away for good.
  let w = m.find(id)
  if w.i < 0: return
  let sid = m.spaces[w.space].id
  for r in m.take(w):
    m.leaveSplit(r.id)
    for k in 0 ..< m.spaces.len:
      if m.spaces[k].active == r.id: m.spaces[k].active = 0
    m.keepArchived(r, sid, false)

proc move*(m: var Model; id: RowId; to: Section; space, at: int; depth = 0) =
  ## Row `id`, with what is in it, before row `at` of a section (its length: at the end). A tab pinned
  ## keeps the page it shows as its home; one brought back to today's has none.
  let w = m.find(id)
  if w.i < 0 or space notin 0 .. m.spaces.high: return
  if to == scFavorites and m.row(w).folder: return
  var at = at
  # (a folder is not put in itself)
  if w.section == to and to != scFavorites and w.space == space:
    let l = if to == scPinned: m.spaces[space].pinned else: m.spaces[space].today
    let e = blockEnd(l, w.i)
    if at > w.i and at < e: return
    if at >= e: at -= e - w.i
  elif w.section == scFavorites and to == scFavorites and at > w.i: dec at
  var rows = m.take(w)
  let base = rows[0].depth
  for r in rows.mitems:
    r.depth = clamp(r.depth - base + (if to == scPinned: depth else: 0), 0, 5)
    if r.folder: continue
    if to == scToday: r.home = ""
    elif r.home.len == 0: r.home = r.url
    if to == scToday and r.used == 0: r.used = nowSec()
  if w.section != to or w.space != space:
    for r in rows:
      for k in 0 ..< m.spaces.len:
        if k != space and m.spaces[k].active == r.id: m.spaces[k].active = 0
  case to
  of scFavorites:
    let p = m.spaces[space].profile
    m.favs.insert(Fav(row: rows[0], profile: p), clamp(at, 0, m.favs.len))
  of scPinned:
    at = clamp(at, 0, m.spaces[space].pinned.len)
    m.spaces[space].pinned.insert(rows, at)
  of scToday:
    if rows[0].folder:
      # (today's has no folders: what was in it, alone)
      var flat: seq[Row]
      for r in rows:
        if not r.folder: flat.add r
      rows = flat
      for r in rows.mitems: r.depth = 0
    m.spaces[space].today.insert(rows, clamp(at, 0, m.spaces[space].today.len))

proc addFolder*(m: var Model; space: int; name: string; at = 0; depth = 0): RowId =
  result = m.newId
  let l = m.spaces[space].pinned.len
  m.spaces[space].pinned.insert(Row(id: result, folder: true, open: true, name: name, depth: depth), clamp(at, 0, l))

proc join*(m: var Model; a, b: RowId; before = false; down = false): bool {.discardable.} =
  ## Tab `b` beside tab `a` (to its left: `before`); up to four in one split.
  if a == b or not m.has(a) or not m.has(b): return
  m.leaveSplit(b)
  var s = m.splitOf(a)
  if s < 0:
    m.splits.add Split(id: m.newId, panes: @[a], parts: @[1.0], down: down)
    s = m.splits.high
  if m.splits[s].panes.len >= 4: return
  let k = m.splits[s].panes.find(a)
  m.splits[s].panes.insert(b, if before: k else: k + 1)
  let n = m.splits[s].panes.len
  m.splits[s].parts.setLen(n)
  for p in m.splits[s].parts.mitems: p = 1.0 / float(n)
  # (today's tabs of one split stay side by side in the list)
  let (wa, wb) = (m.find(a), m.find(b))
  if wa.section == scToday and wb.section == scToday and wa.space == wb.space:
    m.move(b, scToday, wa.space, if before: wa.i else: wa.i + 1)
  true

proc sweep*(m: var Model; after: int64; awake: HashSet[RowId]): int {.discardable.} =
  ## Today's tabs not looked at for `after` seconds put in the archive (0: never), but those playing
  ## or shown. How many went.
  if after <= 0: return
  let t = nowSec()
  for s in 0 ..< m.spaces.len:
    var gone: seq[RowId]
    for r in m.spaces[s].today:
      if r.id != m.spaces[s].active and r.id notin awake and t - r.used > after and m.splitOf(r.id) < 0:
        gone.add r.id
    for id in gone:
      m.close(id, auto = true)
      inc result

proc clearToday*(m: var Model; space: int): seq[RowId] =
  ## All of today's tabs closed but the one shown.
  for r in m.spaces[space].today:
    if r.id != m.spaces[space].active: result.add r.id
  for id in result: m.close(id)

proc restore*(m: var Model; i: int): RowId =
  ## The archive's `i` back among today's tabs of its space, shown.
  if i notin 0 .. m.archive.high: return 0
  let a = m.archive[i]
  m.archive.delete(i)
  var s = m.at
  for k in 0 ..< m.spaces.len:
    if m.spaces[k].id == a.space: s = k
  m.at = s
  result = m.addTab(a.row.url, a.row.title, s)
  withRow(m, result, r):
    r.icon = a.row.icon
    r.name = a.row.name

proc dropSpace*(m: var Model; i: int): seq[RowId] =
  ## A space taken away with its tabs (the last one stays); the ids it had.
  if m.spaces.len < 2 or i notin 0 .. m.spaces.high: return
  for r in m.spaces[i].pinned & m.spaces[i].today:
    m.leaveSplit(r.id)
    result.add r.id
    if not m.spaces[i].private: m.keepArchived(r, m.spaces[i].id, false)
  let id = m.spaces[i].id
  m.spaces.delete(i)
  m.routes.keepItIf(it.space != id)
  if m.at >= m.spaces.len or m.at > i: m.at = max(0, m.at - 1)

proc moveSpace*(m: var Model; a, b: int) =
  if a notin 0 .. m.spaces.high or b notin 0 .. m.spaces.high or a == b: return
  let shown = m.cur.id
  let s = m.spaces[a]
  m.spaces.delete(a)
  m.spaces.insert(s, b)
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].id == shown: m.at = i

proc spaceFor*(m: Model; host: string): int =
  ## The space the person wants a site's links in (-1: none said).
  for r in m.routes:
    if r.site.len > 0 and (host == r.site or host.endsWith("." & r.site)):
      for i in 0 ..< m.spaces.len:
        if m.spaces[i].id == r.space: return i
  -1

# ---- kept -----------------------------------------------------------------------------------------

proc `%`(r: Row): JsonNode =
  result = %*{"id": r.id}
  if r.folder: result["folder"] = %true
  if r.open: result["open"] = %true
  if r.depth > 0: result["depth"] = %r.depth
  if r.name.len > 0: result["name"] = %r.name
  if r.title.len > 0: result["title"] = %r.title
  if r.home.len > 0: result["home"] = %r.home
  if r.url.len > 0: result["url"] = %r.url
  if r.icon.len > 0: result["icon"] = %r.icon
  if r.used > 0: result["used"] = %r.used
  if r.zoom > 0 and r.zoom != 100: result["zoom"] = %r.zoom
  if r.desktop: result["desktop"] = %true

proc rowOf(j: JsonNode): Row =
  Row(id: j{"id"}.getInt, folder: j{"folder"}.getBool, open: j{"open"}.getBool, depth: clamp(j{"depth"}.getInt, 0, 5),
      name: j{"name"}.getStr, title: j{"title"}.getStr, home: j{"home"}.getStr, url: j{"url"}.getStr,
      icon: j{"icon"}.getStr, used: j{"used"}.getBiggestInt, zoom: j{"zoom"}.getInt, desktop: j{"desktop"}.getBool)

proc rows(l: openArray[Row]): JsonNode =
  result = newJArray()
  for r in l: result.add %r

proc rowsOf(j: JsonNode): seq[Row] =
  if j != nil and j.kind == JArray:
    for x in j: result.add rowOf(x)

proc toText*(m: Model): string =
  ## The whole model as JSON -- what a private space holds left out.
  var j = %*{"format": 1, "at": 0, "next": m.nextId}
  var private: HashSet[RowId]
  var spaces = newJArray()
  for i in 0 ..< m.spaces.len:
    let s = m.spaces[i]
    if s.private:
      for r in s.pinned & s.today: private.incl r.id
      continue
    if i == m.at: j["at"] = %spaces.len
    spaces.add %*{"id": s.id, "name": s.name, "icon": s.icon, "hue": s.hue, "much": s.depthOfColor,
                  "profile": s.profile, "active": s.active, "folded": s.folded, "pinned": rows(s.pinned), "today": rows(s.today)}
  j["spaces"] = spaces
  var l = newJArray()
  for f in m.favs: l.add %*{"row": %f.row, "profile": f.profile}
  j["favorites"] = l
  l = newJArray()
  for s in m.splits:
    var mine = true
    for p in s.panes:
      if p in private: mine = false
    if mine: l.add %*{"id": s.id, "panes": s.panes, "parts": s.parts, "down": s.down}
  j["splits"] = l
  l = newJArray()
  for a in m.archive: l.add %*{"row": %a.row, "space": a.space, "at": a.at, "auto": a.auto}
  j["archive"] = l
  l = newJArray()
  for r in m.routes: l.add %*{"site": r.site, "space": r.space}
  j["routes"] = l
  l = newJArray()
  for s in m.styles:
    l.add %*{"site": s.site, "on": s.on, "dark": s.dark, "hue": s.hue, "gray": s.gray, "font": s.font, "size": s.size,
             "hidden": s.hidden, "css": s.css, "js": s.js}
  j["styles"] = l
  l = newJArray()
  for n in m.notes: l.add %*{"id": n.id, "title": n.title, "text": n.text, "at": n.at}
  j["notes"] = l
  $j

proc fromText*(text: string): Model =
  ## The model kept; a part that cannot be right is left out, never the rest with it.
  let j = parseJson(text)
  result = Model(nextId: j{"next"}.getInt)
  var seen: HashSet[RowId]
  template fresh(r: var Row): bool =
    # (an id twice, or none: a new one)
    if r.id <= 0 or r.id in seen: r.id = result.newId
    seen.incl r.id
    result.nextId = max(result.nextId, r.id)
    true
  for s in j{"spaces"}.getElems:
    var x = Space(id: s{"id"}.getInt, name: s{"name"}.getStr, icon: s{"icon"}.getStr, hue: clamp(s{"hue"}.getInt(214), -1, 359),
                  depthOfColor: clamp(s{"much"}.getInt(50), 0, 100), profile: s{"profile"}.getStr,
                  active: s{"active"}.getInt, folded: s{"folded"}.getBool, pinned: rowsOf(s{"pinned"}), today: rowsOf(s{"today"}))
    for r in x.pinned.mitems: discard fresh(r)
    for r in x.today.mitems:
      discard fresh(r)
      r.depth = 0
    if x.id <= 0: x.id = result.newId
    result.nextId = max(result.nextId, x.id)
    result.spaces.add x
  for f in j{"favorites"}.getElems:
    var r = rowOf(f{"row"})
    discard fresh(r)
    result.favs.add Fav(row: r, profile: f{"profile"}.getStr)
  for s in j{"splits"}.getElems:
    var x = Split(id: s{"id"}.getInt, down: s{"down"}.getBool)
    for p in s{"panes"}.getElems:
      if p.getInt in seen and p.getInt notin x.panes: x.panes.add p.getInt
    for p in s{"parts"}.getElems: x.parts.add clamp(p.getFloat, 0.05, 0.95)
    if x.panes.len in 2 .. 4:
      if x.parts.len != x.panes.len:
        x.parts.setLen(x.panes.len)
        for p in x.parts.mitems: p = 1.0 / float(x.panes.len)
      result.splits.add x
  for a in j{"archive"}.getElems:
    result.archive.add Archived(row: rowOf(a{"row"}), space: a{"space"}.getInt, at: a{"at"}.getBiggestInt, auto: a{"auto"}.getBool)
  for r in j{"routes"}.getElems: result.routes.add Route(site: r{"site"}.getStr, space: r{"space"}.getInt)
  for s in j{"styles"}.getElems:
    var x = Style(site: s{"site"}.getStr, on: s{"on"}.getBool, dark: s{"dark"}.getBool, hue: s{"hue"}.getInt(-1),
                  gray: s{"gray"}.getInt, font: s{"font"}.getStr, size: s{"size"}.getInt, css: s{"css"}.getStr, js: s{"js"}.getStr)
    for h in s{"hidden"}.getElems: x.hidden.add h.getStr
    result.styles.add x
  for n in j{"notes"}.getElems:
    result.notes.add Note(id: n{"id"}.getInt, title: n{"title"}.getStr, text: n{"text"}.getStr, at: n{"at"}.getBiggestInt)
  if result.spaces.len == 0: discard result.newSpace("Home", "home", HuesOfSpaces[0])
  result.at = clamp(j{"at"}.getInt, 0, result.spaces.high)
  for s in result.spaces.mitems:
    if s.active notin seen: s.active = 0

proc keep*(path, text: string) =
  ## Written beside and put in its place whole: a crash in the middle leaves the one before.
  createDir(path.parentDir)
  writeFile(path & ".new", text)
  moveFile(path & ".new", path)

proc load*(path: string): Model =
  ## The model at `path`; one that cannot be read is put aside, not written over.
  if not fileExists(path): return start()
  try: fromText(readFile(path))
  except CatchableError:
    try: moveFile(path, path & "." & $nowSec() & ".unread")
    except CatchableError: discard
    start()

# ---- from another browser -------------------------------------------------------------------------

proc unescape(s: string): string =
  s.multiReplace(("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&amp;", "&"))

proc fromBookmarks*(m: var Model; html: string; space: int): int =
  ## A bookmarks file (every browser writes one: nested <DL>s) as pinned tabs in folders; how many.
  var depth = -1
  var i = 0
  var out0: seq[Row]
  proc attr(tag, name: string): string =
    let a = tag.toLowerAscii.find(name & "=\"")
    if a >= 0:
      let b = tag.find('"', a + name.len + 2)
      if b > a: return tag[a + name.len + 2 ..< b]
  while i < html.len:
    let a = html.find('<', i)
    if a < 0: break
    let b = html.find('>', a)
    if b < 0: break
    let tag = html[a + 1 ..< b]
    let low = tag.toLowerAscii
    i = b + 1
    template words(): string =
      let c = html.find('<', i)
      (if c < 0: "" else: unescape(html[i ..< c].strip))
    if low.startsWith("dl"): inc depth
    elif low.startsWith("/dl"): dec depth
    elif low.startsWith("h3"):
      out0.add Row(folder: true, name: words(), depth: clamp(depth, 0, 5))
    elif low.startsWith("a ") or low.startsWith("a\n"):
      let u = unescape(attr(tag, "href"))
      if u.startsWith("http://") or u.startsWith("https://"):
        out0.add Row(url: u, home: u, title: words(), depth: clamp(depth, 0, 5))
        inc result
  # (a folder with nothing in it is not brought)
  var k = out0.high
  while k >= 0:
    if out0[k].folder and blockEnd(out0, k) == k + 1: out0.delete(k)
    dec k
  for r in out0.mitems: r.id = m.newId
  m.spaces[space].pinned.add out0

proc fromArc*(m: var Model; text: string): int =
  ## Arc's own sidebar (its StorableSidebar.json): its spaces with their colors, pinned tabs in
  ## folders, today's tabs and its favorites. How many tabs came.
  let j = parseJson(text)
  proc pairs2(n: JsonNode): seq[(string, JsonNode)] =
    # (its lists are flat: an id, its object, an id...)
    if n == nil or n.kind != JArray: return
    var id = ""
    for x in n:
      if x.kind == JString: id = x.getStr
      elif x.kind == JObject:
        result.add ((if id.len > 0: id else: x{"id"}.getStr), x)
        id = ""
  var items, spaces: seq[(string, JsonNode)]
  var tops: seq[string]
  for c in j{"sidebar", "containers"}.getElems:
    if c{"items"} != nil: items.add pairs2(c{"items"})
    if c{"spaces"} != nil: spaces.add pairs2(c{"spaces"})
    for t in c{"topAppsContainerIDs"}.getElems:
      if t.kind == JString: tops.add t.getStr
  proc item(id: string): JsonNode =
    for (k, v) in items:
      if k == id: return v
  var brought = 0
  proc walk(m: var Model; id: string; depth: int; into: var seq[Row]; level = 0) =
    let it = item(id)
    if it == nil or level > 12: return
    for c in it{"childrenIds"}.getElems:
      let k = item(c.getStr)
      if k == nil: continue
      let tab = k{"data", "tab"}
      if tab != nil:
        let u = tab{"savedURL"}.getStr
        if u.startsWith("http"):
          into.add Row(id: m.newId, url: u, home: u, title: tab{"savedTitle"}.getStr, name: k{"title"}.getStr,
                       depth: clamp(depth, 0, 5), used: nowSec())
          inc brought
      elif k{"data", "list"} != nil or k{"childrenIds"}.getElems.len > 0:
        into.add Row(id: m.newId, folder: true, name: (if k{"title"}.getStr.len > 0: k{"title"}.getStr else: "Folder"),
                     depth: clamp(depth, 0, 5))
        m.walk(c.getStr, depth + 1, into, level + 1)
  for (sid, s) in spaces:
    let n = m.newSpace(s{"title"}.getStr("Space"), "", HuesOfSpaces[m.spaces.len mod HuesOfSpaces.len])
    let ic = s{"customInfo", "iconType"}
    if ic != nil:
      let e = ic{"emoji_v2"}.getStr
      m.spaces[n].icon = if e.len > 0: e else: "circle"
    let ids = s{"containerIDs"}.getElems
    for i in 0 ..< ids.len - 1:
      if ids[i].getStr == "pinned": m.walk(ids[i + 1].getStr, 0, m.spaces[n].pinned)
      elif ids[i].getStr == "unpinned":
        var flat: seq[Row]
        m.walk(ids[i + 1].getStr, 0, flat)
        for r in flat:
          if not r.folder:
            var x = r
            x.home = ""
            x.depth = 0
            m.spaces[n].today.add x
  for t in tops:
    var l: seq[Row]
    m.walk(t, 0, l)
    for r in l:
      if not r.folder:
        var x = r
        x.depth = 0
        m.favs.add Fav(row: x, profile: "")
  brought

proc toBookmarks*(m: Model): string =
  ## Every space's pinned tabs as a bookmarks file other browsers read.
  proc esc(s: string): string = s.multiReplace(("&", "&amp;"), ("<", "&lt;"), (">", "&gt;"), ("\"", "&quot;"))
  result = "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<META HTTP-EQUIV=\"Content-Type\" CONTENT=\"text/html; charset=UTF-8\">\n" &
           "<TITLE>Bookmarks</TITLE>\n<H1>Bookmarks</H1>\n<DL><p>\n"
  for s in m.spaces:
    if s.private: continue
    result.add "<DT><H3>" & esc(s.name) & "</H3>\n<DL><p>\n"
    var depth = 0
    for r in s.pinned:
      while depth > r.depth:
        result.add "</DL><p>\n"
        dec depth
      if r.folder:
        result.add "<DT><H3>" & esc(r.label) & "</H3>\n<DL><p>\n"
        inc depth
      else:
        result.add "<DT><A HREF=\"" & esc(if r.home.len > 0: r.home else: r.url) & "\">" & esc(r.label) & "</A>\n"
    while depth > 0:
      result.add "</DL><p>\n"
      dec depth
    result.add "</DL><p>\n"
  result.add "</DL><p>\n"
