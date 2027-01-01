## Data model: spaces, favorites, pinned tabs and folders, today's tabs, splits and the archive, plus how it is saved.
## Plain values only, no UI and no engine code, so tests/test_model.nim can run it alone.
##
## A section is one flat list in display order and `depth` is the folder level of a row. Moving, folding and drawing are
## a single pass, and rows refer to each other only by id.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strbasics, algorithm, json, os, strutils, times, sequtils, sets]
from retroui/wholefile import writeWhole

type
  RowId* = int                  ## unique row id, never reused
  Section* = enum
    scFavorites              ## tiles at the top, one set per profile
    scPinned                 ## stay until the user closes them, can be in folders
    scToday                  ## archived automatically after a while
  Row* = object
    ## A tab or a folder.
    id*: RowId
    folder*: bool
    open*: bool              ## folder: expanded
    depth*: int
    name*: string            ## custom name set by the user (empty = page title)
    title*: string           ## page title
    home*: string            ## pinned tab: its home URL
    url*: string             ## current URL
    icon*: string            ## favicon URL
    used*: int64             ## last used, unix seconds
    zoom*: int               ## percent (0 = 100)
    glyph*: string           ## custom icon: an app glyph or an emoji
    feed*: string            ## live folder: feed URL
    fed*: int64              ## live folder: last refresh
    desktop*: bool
    awake*: bool             ## never put to sleep automatically
    mark*: string            ## live folder item status: open, draft, merged, closed
  Split* = object
    ## Two to four tabs shown side by side.
    id*: RowId
    panes*: seq[RowId]
    parts*: seq[float]       ## size ratio of each pane
    down*: bool              ## stacked vertically
  Space* = object
    id*: RowId
    name*, icon*: string     ## icon: emoji or glyph name
    hue*: int                ## color hue 0 to 359 (-1 = gray)
    depthOfColor*: int       ## color strength 0 to 100
    more*: seq[int]          ## one or two extra hues for a gradient
    source*: int             ## color source: 0 app setting, 1 own, 2 page, 3 wallpaper, 4 none
    tone*: int               ## 0 app setting, 1 always light, 2 always dark
    profile*: string         ## cookie profile (empty = default)
    pinned*, today*: seq[Row]
    active*: RowId              ## active tab (0 = none)
    folded*: bool            ## pinned section collapsed
    private*: bool           ## nothing is saved
    keeps*: int = -1         ## hours before today's tabs are archived (-1 = app setting, 0 = never)
  Archived* = object
    row*: Row
    space*: RowId
    at*: int64
    auto*: bool              ## archived automatically (false = closed by the user)
  Fav* = object
    row*: Row
    profile*: string
  Route* = object
    ## Link routing rule: which space (or window) opens links that match a site or a URL pattern.
    site*: string            ## "example.com", "example.com/team" or part of a URL
    space*: RowId
    how*: int                ## match type for `site`: 0 site or URL prefix, 1 contains, 2 exact
    to*: int                 ## target: 0 `space`, 1 last used space, 2 quick window, 3 new tab here
    off*: bool
  Style* = object
    ## Per-site style, like Arc's Boosts.
    site*: string
    on*: bool
    dark*: bool              ## force dark colors
    hue*: int                ## tint hue (-1 = none)
    gray*: int               ## desaturation 0 to 100
    font*: string
    size*: int               ## text size in percent (0 = site default)
    hidden*: seq[string]     ## hidden elements (selectors)
    css*, js*: string
    flat*: bool              ## no canvas shadows (they are slow in this engine)
  Note* = object
    id*: RowId
    title*, text*: string    ## plain text, used for search, the list and sharing
    html*: string            ## formatted text (empty = plain text only)
    url*, site*: string      ## linked page URL (empty = none) and its title
    pics*: seq[string]       ## image files
    pinned*: bool
    at*: int64
  Easel* = object
    ## A drawing. Its content is stored in a separate file.
    id*: RowId
    title*: string
    at*: int64
  Later* = object
    ## Reading list entry. The saved article is in a separate file.
    id*: RowId
    url*, title*, site*: string
    words*: int
    at*: int64
    space*: RowId            ## space it was saved in
    seen*, rtl*: bool
  Model* = object
    spaces*: seq[Space]
    favs*: seq[Fav]
    splits*: seq[Split]
    archive*: seq[Archived]
    routes*: seq[Route]
    styles*: seq[Style]
    notes*: seq[Note]
    easels*: seq[Easel]
    later*: seq[Later]
    at*: int                 ## index of the current space
    nextId*: RowId

const
  ArchiveMost* = 2000
  HuesOfSpaces* = [214, 28, 146, 268, 346, 190, 46, 316]

proc nowSec*(): int64 = getTime().toUnix

proc newId*(m: var Model): RowId =
  inc m.nextId
  m.nextId

proc newSpace*(m: var Model; name, icon: string; hue: int; profile = ""): int {.discardable.} =
  ## Adds a space at the end, but before the private one, which stays the last. Returns its index.
  result = m.spaces.len
  if result > 0 and m.spaces[^1].private:
    dec result
    if m.at >= result: inc m.at
  m.spaces.insert(Space(id: m.newId, name: name, icon: icon, hue: hue, depthOfColor: 50, profile: profile), result)

func openSpaces*(m: Model): int =
  ## Number of spaces without the private one.
  for s in m.spaces:
    if not s.private: inc result

proc inRow*(m: Model; fit: int; pin: bool; l: var seq[int]) =
  ## Indexes of the spaces to show in a row with room for `fit`: the ones around the current space. With `pin` the private
  ## space is always the last of them.
  l.setLen(0)
  let n = m.spaces.len
  if n <= fit:
    for i in 0 ..< n: l.add i
    return
  var own = -1
  if pin and fit > 1:
    for i, s in m.spaces:
      if s.private: own = i
  # the others, with the current one in the middle
  let room = if own >= 0: fit - 1 else: fit
  let rest = if own >= 0: n - 1 else: n
  var at = m.at
  if own >= 0 and at >= own: dec at
  let first = clamp(at - room div 2, 0, max(0, rest - room))
  for k in first ..< min(rest, first + room): l.add(if own >= 0 and k >= own: k + 1 else: k)
  if own >= 0: l.add own

func mayDrop*(m: Model; i: int): bool =
  ## False for the last normal space: after a restart nothing would be left.
  i in 0 .. m.spaces.high and (m.spaces[i].private or m.openSpaces > 1)

func bare*(m: Model; i: int): bool =
  ## True if space `i` has no tabs, folders or favorites of its own.
  let s = m.spaces[i]
  result = s.pinned.len == 0 and s.today.len == 0
  if result and s.private:
    for f in m.favs:
      if f.profile == s.profile: return false

proc start*(): Model =
  ## Model for the first run: one space.
  result = Model()
  discard result.newSpace("Home", "home", HuesOfSpaces[0])

template cur*(m: Model): untyped = m.spaces[m.at]

func ofPrivate*(f: Fav): bool =
  ## True for favorites of a private space (profile "private" + space id). They are not saved.
  const mark = "private"
  f.profile.len > mark.len and f.profile.startsWith(mark) and f.profile[mark.len] in Digits

# ---- lookup ---------------------------------------------------------------------------------------

type Where* = object
  ## Position of a row. `space` is the space index (current one for favorites), `i` is -1 if not found.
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
  ## Runs `body` with row `id` as `r` if it exists.
  block:
    let where0 = m.find(id)
    if where0.i >= 0:
      let p0 = addr m.row(where0)
      template r: untyped {.inject.} = p0[]
      body

proc label*(r: Row): string =
  ## Display name of a row: custom name, page title, then site.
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
  ## Index after row `i` and its children.
  result = i + 1
  while result < rows.len and rows[result].depth > rows[i].depth: inc result

proc hidden*(rows: openArray[Row]; i: int): bool =
  ## True if row `i` is inside a collapsed folder.
  var d = rows[i].depth
  var k = i - 1
  while k >= 0 and d > 0:
    if rows[k].depth < d:
      if rows[k].folder and not rows[k].open: return true
      d = rows[k].depth
    dec k

# ---- tabs -----------------------------------------------------------------------------------------

proc addTab*(m: var Model; url: string; title = ""; space = -1; front = true; under: RowId = 0): RowId =
  ## Adds a new tab to today, at the top or right after its opener `under`.
  result = m.newId
  let s = if space in 0 .. m.spaces.high: space else: m.at
  var at = 0
  if under > 0:
    let w = m.find(under)
    if w.i >= 0 and w.section == scToday and w.space == s: at = w.i + 1
  m.spaces[s].today.insert(Row(id: result, url: url, title: title, used: nowSec()), at)
  if front: m.spaces[s].active = result

proc splitOf*(m: Model; id: RowId): int =
  ## Index of the split that contains tab `id` (-1 = none).
  for i in 0 ..< m.splits.len:
    if id in m.splits[i].panes: return i
  -1

proc leaveSplit*(m: var Model; id: RowId) =
  ## Removes tab `id` from its split. A split with one tab left is deleted.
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
  ## Removes the row at `w` with its children and returns them.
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
  ## Tabs of a space in display order, used by Ctrl+Tab.
  let p = m.spaces[space].profile
  for f in m.favs:
    if f.profile == p: result.add f.row.id
  for i in 0 ..< m.spaces[space].pinned.len:
    if not m.spaces[space].pinned[i].folder and not hidden(m.spaces[space].pinned, i):
      result.add m.spaces[space].pinned[i].id
  for r in m.spaces[space].today:
    if not r.folder: result.add r.id

proc nextAfter(m: Model; space: int; gone: RowId): RowId =
  ## Tab to activate after `gone` closes: next in today, else previous, else none.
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
  if m.archive.len > ArchiveMost:
    # Trim the oldest from the space with the most entries, so a busy space does not push out the others.
    var n: seq[(RowId, int)]
    for a in m.archive:
      block one:
        for x in n.mitems:
          if x[0] == a.space: (inc x[1]; break one)
        n.add (a.space, 1)
    var top = n[0]
    for x in n:
      if x[1] > top[1]: top = x
    for i in countdown(m.archive.high, 0):
      if m.archive[i].space == top[0]:
        m.archive.delete(i)
        break

proc close*(m: var Model; id: RowId; auto = false): bool {.discardable.} =
  ## Closes tab `id`. A today tab goes to the archive. A pinned tab or favorite keeps its row and is only unloaded, and
  ## it opens at its home URL next time. Returns true if the row was removed.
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
  ## Deletes a pinned tab, favorite or folder with its children.
  let w = m.find(id)
  if w.i < 0: return
  let sid = m.spaces[w.space].id
  for r in m.take(w):
    m.leaveSplit(r.id)
    for k in 0 ..< m.spaces.len:
      if m.spaces[k].active == r.id: m.spaces[k].active = 0
    m.keepArchived(r, sid, false)

proc move*(m: var Model; id: RowId; to: Section; space, at: int; depth = 0) =
  ## Moves row `id` with its children before row `at` of a section (its length = end). A tab that gets pinned uses its
  ## current page as home, a tab moved back to today has no home.
  let w = m.find(id)
  if w.i < 0 or space notin 0 .. m.spaces.high: return
  if to == scFavorites and m.row(w).folder: return
  var at = at
  # a folder cannot go into itself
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
      # today has no folders, so only the tabs inside are moved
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
  ## Puts tab `b` next to tab `a` (on the left with `before`), up to four in one split.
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
  # keep split tabs next to each other in the list
  let (wa, wb) = (m.find(a), m.find(b))
  if wa.section == scToday and wb.section == scToday and wa.space == wb.space:
    m.move(b, scToday, wa.space, if before: wa.i else: wa.i + 1)
  true

proc sweep*(m: var Model; after: int64; awake: HashSet[RowId]): seq[RowId] {.discardable.} =
  ## Archives today's tabs that were not used for `after` seconds (0 = never). Skips tabs that are playing, visible or
  ## kept awake. A space can override the time. Returns the archived tabs.
  let t = nowSec()
  for s in 0 ..< m.spaces.len:
    let most = if m.spaces[s].keeps >= 0: int64(m.spaces[s].keeps) * 3600 else: after
    if most <= 0: continue
    var gone: seq[RowId]
    for r in m.spaces[s].today:
      if r.id != m.spaces[s].active and r.id notin awake and not r.awake and t - r.used > most and m.splitOf(r.id) < 0:
        gone.add r.id
    for id in gone: m.close(id, auto = true)
    result.add gone

proc clearToday*(m: var Model; space: int): seq[RowId] =
  ## Closes all of today's tabs except the active one.
  for r in m.spaces[space].today:
    if r.id != m.spaces[space].active: result.add r.id
  for id in result: m.close(id)

proc restore*(m: var Model; i: int): RowId =
  ## Restores archive entry `i` to today's tabs of its space and activates it.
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

proc restoreRow*(m: var Model; id: RowId): RowId =
  ## Restores tab `id` from the archive by id. Returns 0 if it is not there.
  for i in 0 ..< m.archive.len:
    if m.archive[i].row.id == id: return m.restore(i)

proc dropSpace*(m: var Model; i: int): seq[RowId] =
  ## Deletes a space with its tabs, the last normal space cannot be deleted. Returns the removed ids.
  if not m.mayDrop(i) or m.spaces.len < 2: return
  for r in m.spaces[i].pinned & m.spaces[i].today:
    m.leaveSplit(r.id)
    result.add r.id
    if not m.spaces[i].private: m.keepArchived(r, m.spaces[i].id, false)
  let id = m.spaces[i].id
  if m.spaces[i].private:
    let its = m.spaces[i].profile
    for f in m.favs:
      if f.profile == its: (m.leaveSplit(f.row.id); result.add f.row.id)
    m.favs.keepItIf(it.profile != its)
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
  ## Space the user chose for links of a site (-1 = not set).
  for r in m.routes:
    if r.site.len > 0 and r.how == 0 and r.to == 0 and not r.off and (host == r.site or host.endsWith("." & r.site)):
      for i in 0 ..< m.spaces.len:
        if m.spaces[i].id == r.space: return i
  -1

proc bareUrl*(url: string): string =
  ## Normalize a URL for the rules: no "https://", no "www.", lower case host.
  let i = url.find("://")
  result = if i >= 0: url[i + 3 .. ^1] else: url
  let e = result.find({'/', '?', '#'})
  let host = (if e < 0: result else: result[0 ..< e]).toLowerAscii
  result = (if host.startsWith("www."): host[4 .. ^1] else: host) & (if e < 0: "" else: result[e .. ^1])

proc fitsRule*(r: Route; url: string): bool =
  if r.site.strip.len == 0 or r.off: return
  let (u, p) = (bareUrl(url), bareUrl(r.site.strip))
  case r.how
  of 1: r.site.strip.toLowerAscii in url.toLowerAscii
  of 2: u.strip(leading = false, chars = {'/'}) == p.strip(leading = false, chars = {'/'})
  else:
    # Prefix match on whole path parts: "example.com/team" matches "/team" but not "/teams".
    let host = p.split('/', 1)[0]
    let at = u.split({'/', '?', '#'}, 1)[0]
    if at != host and not at.endsWith("." & host): return
    let path = p[host.len .. ^1].strip(leading = false, chars = {'/'})
    if path.len == 0: return true
    let rest = u[at.len .. ^1]
    rest.startsWith(path) and (rest.len == path.len or rest[path.len] in {'/', '?', '#'})

proc ruleFor*(m: Model; url: string): int =
  ## First rule that matches a link (-1 = none). Rules for a deleted space are skipped.
  for i, r in m.routes:
    if not r.fitsRule(url): continue
    if r.to == 0:
      var there = false
      for s in m.spaces:
        if s.id == r.space: there = true
      if not there: continue
    return i
  -1

# ---- live folders ---------------------------------------------------------------------------------

type FeedItem* = tuple[title, url: string]

proc plain(s: string): string =
  ## Feed text without HTML tags.
  var t = s.strip
  if t.startsWith("<![CDATA["):
    t = t[9 .. ^1]
    let e = t.rfind("]]>")
    if e >= 0: t.setLen(e)
  t = t.multiReplace(("&lt;", "<"), ("&gt;", ">"))
  var tag = false
  for c in t:
    if c == '<': tag = true
    elif c == '>' and tag: tag = false
    elif not tag: result.add (if c in {'\n', '\r', '\t'}: ' ' else: c)
  result = result.multiReplace(("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"), ("&#8217;", "\u2019"), ("&#8216;", "\u2018"),
                               ("&#8220;", "\u201c"), ("&#8221;", "\u201d"), ("&#8211;", "\u2013"), ("&#8212;", "\u2014"), ("&nbsp;", " "),
                               ("&#160;", " "), ("&amp;", "&")).splitWhitespace.join(" ")

proc feedOf*(text: string; most = 12): seq[FeedItem] =
  ## Newest items of an RSS or Atom feed.
  let low = text.toLowerAscii
  let word = if low.contains("<entry"): "entry" else: "item"
  var at = 0
  template part(b, name: string): string =
    # text between <name ...> and </name>
    var got = ""
    let l = b.toLowerAscii
    var i = l.find("<" & name)
    while i >= 0 and i + name.len + 1 < l.len and l[i + name.len + 1] notin {'>', ' ', '\n', '\t', '/'}: i = l.find("<" & name, i + 1)
    if i >= 0:
      let a = l.find('>', i)
      let z = if a >= 0: l.find("</" & name, a) else: -1
      if a >= 0 and z > a: got = b[a + 1 ..< z]
    got
  while result.len < most:
    let a = block:
      var i = low.find("<" & word, at)
      while i >= 0 and i + word.len + 1 < low.len and low[i + word.len + 1] notin {'>', ' ', '\n', '\t', '\r'}: i = low.find("<" & word, i + 1)
      i
    if a < 0: break
    let z = low.find("</" & word, a)
    if z < 0: break
    at = z + 1
    let b = text[a ..< z]
    var url = part(b, "link").plain
    if url.len == 0:
      # Atom link: <link rel="alternate" href="...">
      let l = b.toLowerAscii
      var i = l.find("<link")
      while i >= 0:
        let e = l.find('>', i)
        if e < 0: break
        let t = b[i ..< e]
        let h = t.toLowerAscii.find("href=")
        if h >= 0 and h + 6 < t.len and ("rel=" notin t or "alternate" in t):
          let q = t[h + 5]
          let f = t.find(q, h + 6)
          if f > h:
            url = t[h + 6 ..< f].multiReplace(("&amp;", "&"))
            break
        i = l.find("<link", e)
    if url.len == 0: url = part(b, "guid").plain
    let title = part(b, "title").plain
    if url.startsWith("http") and title.len > 0: result.add (title, url)

type ForgeItem* = tuple[title, url, mark: string]

proc forgeAt*(url: string): string =
  ## Converts a GitHub or GitLab issues / pull requests page to its API URL (empty = not one).
  let u = bareUrl(url)
  let p = u.split({'?', '#'}, 1)[0].strip(chars = {'/'}).split('/')
  template bad(s: string): bool = s.len == 0 or not s.allCharsInSet({'a'..'z', 'A'..'Z', '0'..'9', '-', '_', '.'})
  if p.len >= 3 and p[0] == "github.com" and p[1] notin ["features", "topics", "orgs", "settings", "marketplace"]:
    if bad(p[1]) or bad(p[2]): return
    let of0 = "https://api.github.com/repos/" & p[1] & "/" & p[2]
    if p.len == 3 or p[3] in ["pulls", "pull"]: return of0 & "/pulls?state=all&sort=updated&direction=desc&per_page=15"
    if p[3] == "issues": return of0 & "/issues?state=open&sort=updated&per_page=30"
    if p[3] == "releases": return "https://github.com/" & p[1] & "/" & p[2] & "/releases.atom"
  elif p.len >= 3 and p[0] == "gitlab.com":
    var name: seq[string]
    var what = "merge_requests"
    for x in p[1 .. ^1]:
      if x == "-": continue
      if x in ["merge_requests", "issues"]: (what = x; break)
      if bad(x): return
      name.add x
    if name.len >= 2: return "https://gitlab.com/api/v4/projects/" & name.join("%2F") & "/" & what & "?state=opened&order_by=updated_at&per_page=20"

proc forgeOf*(text: string; most = 15): seq[ForgeItem] =
  ## Issues or pull requests with their status: open, draft, merged, closed.
  try:
    let j = parseJson(text)
    for x in j.getElems:
      let u = if x.hasKey("html_url"): x{"html_url"}.getStr else: x{"web_url"}.getStr
      if not u.startsWith("https://") or result.len >= most: continue
      # the GitHub issues API also returns pull requests
      if "/issues?" notin u and x.hasKey("pull_request"): continue
      let st = x{"state"}.getStr
      let mark = if x{"merged_at"}.getStr.len > 0 or st == "merged": "merged" elif x{"draft"}.getBool: "draft" elif st in ["open", "opened"]: "open" else: "closed"
      let n = if x.hasKey("number"): x{"number"}.getInt else: x{"iid"}.getInt
      result.add ("#" & $n & " " & x{"title"}.getStr, u, mark)
  except CatchableError: discard

proc countIn*(title: string): int =
  ## Unread count from a page title: "(3) Inbox", "Inbox (12) - me", "[2] Chat" (0 = none).
  for i, c in title:
    if c notin {'(', '['} or (i > 0 and title[i - 1] != ' '): continue
    var n = 0
    var k = i + 1
    while k < title.len and title[k] in {'0'..'9'} and k - i < 5: (n = n * 10 + ord(title[k]) - 48; inc k)
    if k < title.len and title[k] == '+': inc k
    if k > i + 1 and k < title.len and title[k] in {')', ']'} and n > 0 and n < 10_000:
      # skip years like "Dune (2021)"
      if n in 1900 .. 2099 and i > 0: return 0
      return n

proc feedIn*(html, base: string): string =
  ## Feed URL declared by a page: <link type="application/rss+xml" href=...> (empty = none).
  let low = html.toLowerAscii
  var i = low.find("<link")
  while i >= 0:
    let e = low.find('>', i)
    if e < 0: return
    let t = low[i ..< e]
    if "application/rss+xml" in t or "application/atom+xml" in t:
      let h = t.find("href=")
      if h >= 0 and h + 6 < t.len:
        let q = t[h + 5]
        let f = t.find(q, h + 6)
        if f > h:
          var u = html[i + h + 6 ..< i + f].multiReplace(("&amp;", "&"))
          let s = base.find("://")
          let root = if s > 0: (let x = base.find('/', s + 3); if x > 0: base[0 ..< x] else: base) else: base
          if u.startsWith("//"): u = "https:" & u
          elif u.startsWith("/"): u = root & u
          elif not u.startsWith("http"): u = root & "/" & u
          return u
    i = low.find("<link", e)

proc fill*(m: var Model; folder: RowId; items: openArray[FeedItem]): seq[RowId] {.discardable.} =
  ## Updates the items of a live folder. Existing items keep their rows, old ones are removed.
  let w = m.find(folder)
  if w.i < 0 or w.section != scPinned: return
  let depth = m.spaces[w.space].pinned[w.i].depth
  let e = blockEnd(m.spaces[w.space].pinned, w.i)
  var had: seq[Row]
  for k in w.i + 1 ..< e: had.add m.spaces[w.space].pinned[k]
  var now: seq[Row]
  for (t, u) in items:
    var found = false
    for r in had.mitems:
      if r.home == u:
        r.title = t
        now.add r
        r.home = ""
        found = true
        break
    if not found: now.add Row(id: m.newId, title: t, home: u, url: u, depth: depth + 1)
  for r in had:
    if r.home.len > 0: result.add r.id
  var l = m.spaces[w.space].pinned
  if e > w.i + 1: l.delete(w.i + 1 .. e - 1)
  l.insert(now, w.i + 1)
  l[w.i].fed = nowSec()
  m.spaces[w.space].pinned = l
  if m.spaces[w.space].active in result: m.spaces[w.space].active = 0

proc tidy*(m: var Model; space: int): tuple[same: seq[RowId]] =
  ## Groups today's tabs by site, last used site first. Returns the duplicates so they can be closed.
  var l = m.spaces[space].today
  var sites: seq[(string, int64)]
  proc site(r: Row): string =
    let a = r.url.find("://")
    if a < 0: return r.url
    var h = r.url[a + 3 .. ^1].split({'/', '?', '#'}, 1)[0].toLowerAscii
    if h.startsWith("www."): h = h[4 .. ^1]
    h
  var seen: HashSet[string]
  for r in l:
    let u = r.url.split('#', 1)[0]
    if u.len > 0 and seen.containsOrIncl(u) and r.id != m.spaces[space].active and m.splitOf(r.id) < 0: result.same.add r.id
    let s = site(r)
    var at = -1
    for i, x in sites:
      if x[0] == s: at = i
    if at < 0: sites.add (s, r.used) else: sites[at][1] = max(sites[at][1], r.used)
  proc last(s: string): (int64, int) =
    for i, x in sites:
      if x[0] == s: return (-x[1], i)
  l = l.sortedByIt(last(site(it)))
  m.spaces[space].today = l

# ---- saving ---------------------------------------------------------------------------------------

# Writes JSON text directly. Building a JsonNode tree first was 8x slower and ran twice a second while tabs load.

func put(o: var string; s: string) =
  ## Quotes `s`. Runs without special characters are copied in one go.
  o.add '"'
  var a = 0
  for i in 0 ..< s.len:
    let c = s[i]
    if c >= ' ' and c != '"' and c != '\\': continue
    if i > a: o.add s.toOpenArray(a, i - 1)
    a = i + 1
    case c
    of '"': o.add "\\\""
    of '\\': o.add "\\\\"
    of '\n': o.add "\\n"
    of '\t': o.add "\\t"
    of '\r': o.add "\\r"
    else:
      o.add "\\u00"
      o.add "0123456789abcdef"[ord(c) shr 4]
      o.add "0123456789abcdef"[ord(c) and 15]
  if a < s.len: o.add s.toOpenArray(a, s.len - 1)
  o.add '"'
func put(o: var string; v: bool) = o.add (if v: "true" else: "false")
func put(o: var string; v: SomeInteger) = o.addInt v
func put(o: var string; v: float) = o.addFloat v
func put[T](o: var string; l: seq[T]) =
  o.add '['
  for i, x in l:
    if i > 0: o.add ','
    o.put x
  o.add ']'

template key(o: var string; name: static string) =
  when name.len > 0: o.add (if o[^1] == '{': "\"" & name & "\":" else: ",\"" & name & "\":")
template key[T](o: var string; name: static string; v: T) =
  o.key name
  o.put v

func put(o: var string; r: Row) =
  ## default values are not written
  o.add '{'
  o.key "id", r.id
  if r.folder: o.key "folder", true
  if r.open: o.key "open", true
  if r.depth > 0: o.key "depth", r.depth
  if r.name.len > 0: o.key "name", r.name
  if r.title.len > 0: o.key "title", r.title
  if r.home.len > 0: o.key "home", r.home
  if r.url.len > 0: o.key "url", r.url
  if r.icon.len > 0: o.key "icon", r.icon
  if r.used > 0: o.key "used", r.used
  if r.zoom > 0 and r.zoom != 100: o.key "zoom", r.zoom
  if r.desktop: o.key "desktop", true
  if r.glyph.len > 0: o.key "glyph", r.glyph
  if r.feed.len > 0: o.key "feed", r.feed
  if r.fed > 0: o.key "fed", r.fed
  if r.awake: o.key "awake", true
  if r.mark.len > 0: o.key "mark", r.mark
  o.add '}'

# clamp bad numbers, otherwise a later sum can overflow
func numbered(j: JsonNode): int = (let n = j.getInt; if n in 1 .. 1 shl 40: n else: 0)
func dated*(j: JsonNode): int64 = clamp(j.getBiggestInt, 0, 1'i64 shl 40)
  ## Reads a saved time in seconds.

proc rowOf(j: JsonNode): Row =
  Row(id: numbered(j{"id"}), folder: j{"folder"}.getBool, open: j{"open"}.getBool, depth: clamp(j{"depth"}.getInt, 0, 5),
      name: j{"name"}.getStr, title: j{"title"}.getStr, home: j{"home"}.getStr, url: j{"url"}.getStr,
      icon: j{"icon"}.getStr, used: dated(j{"used"}), zoom: clamp(j{"zoom"}.getInt, 0, 300), desktop: j{"desktop"}.getBool,
      glyph: j{"glyph"}.getStr, feed: j{"feed"}.getStr, fed: dated(j{"fed"}),
      awake: j{"awake"}.getBool, mark: j{"mark"}.getStr)

proc rowsOf(j: JsonNode): seq[Row] =
  if j != nil and j.kind == JArray:
    for x in j.getElems: result.add rowOf(x)

var lastLong = 4096              # length of the last output, used to preallocate the next one

proc toText*(m: Model): string =
  ## Saves the model as JSON, without private spaces.
  result = newStringOfCap(lastLong + lastLong div 8)
  template o: untyped = result
  template list(name: static string; body: untyped) =
    o.key name
    o.add '['
    body
    o.add ']'
  template each(body: untyped) =
    if o[^1] != '[': o.add ','
    o.add '{'
    body
    o.add '}'
  var private: HashSet[RowId]
  var at, n = 0
  o.add '{'
  o.key "format", 1
  o.key "next", m.nextId
  list "spaces":
    for i, s in m.spaces:
      if s.private:
        for r in s.pinned: private.incl r.id
        for r in s.today: private.incl r.id
        for f in m.favs:
          if f.profile == s.profile: private.incl f.row.id
        continue
      if i == m.at: at = n
      inc n
      each:
        o.key "id", s.id
        o.key "name", s.name
        o.key "icon", s.icon
        o.key "hue", s.hue
        o.key "much", s.depthOfColor
        o.key "more", s.more
        o.key "source", s.source
        o.key "tone", s.tone
        o.key "profile", s.profile
        o.key "active", s.active
        o.key "folded", s.folded
        if s.keeps >= 0: o.key "keeps", s.keeps
        o.key "pinned", s.pinned
        o.key "today", s.today
  o.key "at", at
  list "favorites":
    for f in m.favs:
      if f.ofPrivate: continue
      each:
        o.key "row", f.row
        o.key "profile", f.profile
  list "splits":
    for s in m.splits:
      block one:
        for p in s.panes:
          if p in private: break one
        each:
          o.key "id", s.id
          o.key "panes", s.panes
          o.key "parts", s.parts
          o.key "down", s.down
  list "archive":
    for a in m.archive:
      each:
        o.key "row", a.row
        o.key "space", a.space
        o.key "at", a.at
        o.key "auto", a.auto
  list "routes":
    for r in m.routes:
      each:
        o.key "site", r.site
        o.key "space", r.space
        if r.how > 0: o.key "how", r.how
        if r.to > 0: o.key "to", r.to
        if r.off: o.key "off", true
  list "styles":
    for s in m.styles:
      each:
        o.key "site", s.site
        o.key "on", s.on
        o.key "dark", s.dark
        o.key "hue", s.hue
        o.key "gray", s.gray
        o.key "font", s.font
        o.key "size", s.size
        o.key "hidden", s.hidden
        o.key "css", s.css
        o.key "js", s.js
        o.key "flat", s.flat
  list "notes":
    for n in m.notes:
      each:
        o.key "id", n.id
        o.key "title", n.title
        o.key "text", n.text
        o.key "html", n.html
        o.key "url", n.url
        o.key "site", n.site
        o.key "pics", n.pics
        o.key "pinned", n.pinned
        o.key "at", n.at
  list "easels":
    for e in m.easels:
      each:
        o.key "id", e.id
        o.key "title", e.title
        o.key "at", e.at
  list "later":
    for r in m.later:
      each:
        o.key "id", r.id
        o.key "url", r.url
        o.key "title", r.title
        o.key "site", r.site
        o.key "words", r.words
        o.key "at", r.at
        o.key "space", r.space
        o.key "seen", r.seen
        o.key "rtl", r.rtl
  o.add '}'
  lastLong = result.len

proc fromText*(text: string): Model =
  ## Loads the model from JSON. Invalid parts are skipped, the rest still loads.
  let j = parseJson(text)
  result = Model(nextId: numbered(j{"next"}))
  var seen: HashSet[RowId]
  template fresh(r: var Row): bool =
    # missing or duplicate id: assign a new one
    if r.id <= 0 or r.id in seen: r.id = result.newId
    seen.incl r.id
    result.nextId = max(result.nextId, r.id)
    true
  for s in j{"spaces"}.getElems:
    var x = Space(id: numbered(s{"id"}), name: s{"name"}.getStr, icon: s{"icon"}.getStr, hue: clamp(s{"hue"}.getInt(214), -1, 359),
                  depthOfColor: clamp(s{"much"}.getInt(50), 0, 100), profile: s{"profile"}.getStr,
                  active: numbered(s{"active"}), folded: s{"folded"}.getBool, pinned: rowsOf(s{"pinned"}), today: rowsOf(s{"today"}))
    for h in s{"more"}.getElems:
      if x.more.len < 2: x.more.add clamp(h.getInt, 0, 359)
    x.source = clamp(s{"source"}.getInt, 0, 4)
    x.tone = clamp(s{"tone"}.getInt, 0, 2)
    x.keeps = clamp(s{"keeps"}.getInt(-1), -1, 100_000)
    for r in x.pinned.mitems: discard fresh(r)
    for r in x.today.mitems:
      discard fresh(r)
      r.depth = 0
    if x.id <= 0 or result.spaces.anyIt(it.id == x.id): x.id = result.newId
    result.nextId = max(result.nextId, x.id)
    result.spaces.add x
  for f in j{"favorites"}.getElems:
    var r = rowOf(f{"row"})
    discard fresh(r)
    let x = Fav(row: r, profile: f{"profile"}.getStr)
    # remove private favorites saved by versions before 1.8
    if not x.ofPrivate: result.favs.add x
  for s in j{"splits"}.getElems:
    var x = Split(id: numbered(s{"id"}), down: s{"down"}.getBool)
    for p in s{"panes"}.getElems:
      if p.getInt in seen and p.getInt notin x.panes: x.panes.add p.getInt
    for p in s{"parts"}.getElems: x.parts.add clamp(p.getFloat, 0.05, 0.95)
    if x.panes.len in 2 .. 4:
      if x.parts.len != x.panes.len:
        x.parts.setLen(x.panes.len)
        for p in x.parts.mitems: p = 1.0 / float(x.panes.len)
      result.splits.add x
  for a in j{"archive"}.getElems:
    result.archive.add Archived(row: rowOf(a{"row"}), space: numbered(a{"space"}), at: dated(a{"at"}), auto: a{"auto"}.getBool)
  for r in j{"routes"}.getElems: result.routes.add Route(site: r{"site"}.getStr, space: numbered(r{"space"}),
    how: clamp(r{"how"}.getInt, 0, 2), to: clamp(r{"to"}.getInt, 0, 3), off: r{"off"}.getBool)
  for s in j{"styles"}.getElems:
    var x = Style(site: s{"site"}.getStr, on: s{"on"}.getBool, dark: s{"dark"}.getBool, hue: clamp(s{"hue"}.getInt(-1), -1, 359),
                  gray: clamp(s{"gray"}.getInt, 0, 100), font: s{"font"}.getStr, size: clamp(s{"size"}.getInt, 0, 400), css: s{"css"}.getStr, js: s{"js"}.getStr, flat: s{"flat"}.getBool)
    for h in s{"hidden"}.getElems: x.hidden.add h.getStr
    result.styles.add x
  for n in j{"notes"}.getElems:
    var x = Note(id: numbered(n{"id"}), title: n{"title"}.getStr, text: n{"text"}.getStr, html: n{"html"}.getStr, url: n{"url"}.getStr,
                 site: n{"site"}.getStr, pinned: n{"pinned"}.getBool, at: dated(n{"at"}))
    for p in n{"pics"}.getElems: x.pics.add p.getStr
    result.notes.add x
  for e in j{"easels"}.getElems:
    result.easels.add Easel(id: numbered(e{"id"}), title: e{"title"}.getStr, at: dated(e{"at"}))
    result.nextId = max(result.nextId, numbered(e{"id"}))
  for r in j{"later"}.getElems:
    result.later.add Later(id: numbered(r{"id"}), url: r{"url"}.getStr, title: r{"title"}.getStr, site: r{"site"}.getStr, words: clamp(r{"words"}.getInt, 0, 10_000_000),
                           at: dated(r{"at"}), space: numbered(r{"space"}), seen: r{"seen"}.getBool, rtl: r{"rtl"}.getBool)
    result.nextId = max(result.nextId, numbered(r{"id"}))
  if result.spaces.len == 0: discard result.newSpace("Home", "home", HuesOfSpaces[0])
  result.at = clamp(j{"at"}.getInt, 0, result.spaces.high)
  for s in result.spaces.mitems:
    if s.active notin seen: s.active = 0

proc keep*(path, text: string) =
  ## Atomic write for files that can be recreated. User data goes through `keeping.nim`.
  createDir(path.parentDir)
  writeWhole(path, text, sync = false)

# ---- import ---------------------------------------------------------------------------------------

proc unescape(s: string): string =
  s.multiReplace(("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&amp;", "&"))

proc fromBookmarks*(m: var Model; html: string; space: int): int =
  ## Imports a bookmarks HTML file (nested <DL> lists) as pinned tabs in folders. Returns the count.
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
  # skip empty folders
  var k = out0.high
  while k >= 0:
    if out0[k].folder and blockEnd(out0, k) == k + 1: out0.delete(k)
    dec k
  for r in out0.mitems: r.id = m.newId
  m.spaces[space].pinned.add out0

proc fromArc*(m: var Model; text: string): int =
  ## Imports Arc's StorableSidebar.json: spaces with colors, pinned tabs in folders, today's tabs and favorites. Returns
  ## the number of tabs.
  let j = parseJson(text)
  proc pairs2(n: JsonNode): seq[(string, JsonNode)] =
    # Arc stores flat lists: id, object, id, object...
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
  ## Exports the pinned tabs of all spaces as a bookmarks HTML file.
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
