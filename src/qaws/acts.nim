## What can be done, by whatever asked for it -- a press, a key, the command bar, a page, an add-on:
## tabs opened and closed, spaces, splits, the peek, the reader; and what the engine says taken in.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, tables, strutils, times, sets, hashes, math, os, uri, algorithm]
import retroui, retroui/[jobs, system, device, allow, mediasession, memwatch, notify]
import model, omni, answers, engine, state, look, devices

type
  Peek* = object
    ## A page looked at over the others.
    open*: bool
    id*: int                 ## its tab's (a number under 0: no row's)
    url*, title*, icon*: string
    from0*: int              ## the tab it was opened from
    whole*: bool
    quick*: bool             ## a link of another app's (Arc's Little Arc)
    at*: int
  MenuOn* = object
    id*, x*, y*, kind*: int
    link*, text*, src*, alt*: string
  Sel* = object
    on*: bool
    id*: int
    r*: Rect
    text*: string
    can*: seq[string]
    editable*: bool
    goes*: bool                    ## the page says they are no longer chosen, but their buttons are being pressed
  Offer* = object
    ## A kept sign-in that fits the field being written in: offered in a small bar over the page's foot. It asks
    ## for nothing -- the page keeps the keyboard, and what is typed is typed.
    on*: bool
    id*, tab*: int                 ## what the engine is answered by; whose page it is
    users*: seq[string]
    places*: bool                  ## (they are addresses)
    at*, goneAt*: int              ## since when; when the engine took it back (0: it has not)
  ReaderPage* = object
    title*, by*, site*, html*, url*: string
    words*: int
    rtl*, busy*: bool

const PullFar* = 88                 ## how far down a page is drawn to load again (design pixels)

var
  pictured*: HashSet[int]          ## tabs whose kept picture is a newer one than was read
  pulledAt* = -10_000
  peeked*: Peek
  pageMenu*: MenuOn                ## the page's menu asked for (a link's, a picture's)
  sel*: Sel                        ## words chosen in a page
  selBar*: Rect                    ## ... and where their buttons are
  loginsChanged*: bool             ## the kept sign-ins are not as they were read
  offer*: Offer
  offerBar*: Rect                  ## where the offer is ("" while none is shown)
  offerShut*: seq[int]             ## tabs whose offer was closed: none more till another page is there
  reader*: ReaderPage
  extPopup*: tuple[id: int, ext: string, at: int]     ## an add-on's popup (id under 0; 0: none)
  pip*: tuple[id: int, w, h: int]  ## the tab whose video is in the small window, and its shape (id 0: none)
  pipR*: Rect
  popAsked*: tuple[id, at: int]    ## a tab asked for its video, not yet answered: kept on the screen till then
  finding*: bool
  findText*: string
  barOpen*: bool                   ## the command bar
  barText*: string
  barFor*: int                     ## it changes this tab's address (0: a new tab)
  barFresh*: bool
  welcomeAt*: int
  styleFor*: string                ## the site whose own style is being made ("": none)
  zapping*: bool
  noteId*: int                     ## the note open (0: their list)
  noteSide*: bool                  ## the notes are beside the page
  noteFocus*: bool                 ## the note opened now is to be written in at once
  notePicture*: string             ## (that picture's file, come)
  noteSnap*: int                   ## a picture of the page was asked for, for this note
  noteAdds*: seq[tuple[id: int; text, url, title: string]]    ## words of a page's to go into a note (0: a new one)
  spaceEdit*: int = -1             ## the space whose name and color are being changed
  onTold*: proc (event: string; id: int; j: JsonNode): bool   ## (what the speed test listens to; true: that was all)
  onOpenDown*: proc (d: Down)      ## a downloaded file opened (getlist.nim)
  toastUndo*: proc ()              ## what "Undo" does, while its toast shows
  toastText*: string
  toastTill*: int
  toastDo*: string
  langs*: seq[(string, string)]
  nextOdd = 0                      ## (numbers for tabs that are no row's: under 0)
  quickLinks*: seq[string]
  closedStack*: seq[int]           ## (the archive's newest are the last closed)
  emptied: Table[int, int]         ## a window a tab opened that showed nothing itself, and that tab: it goes as the window has its page
  openers: Table[int, int]         ## the tab each one came out of: closed, it is shown again
  textFor*: int
  sideFloat*: bool                 ## the sidebar over the page, while it is away
  narrowNow*: bool                 ## no room for the sidebar beside the page
  phoneNow*: bool                  ## a phone's window: one page as wide as it, a bar at the thumb
  bookNow*: bool                   ## a folding phone held as a book: a half for the page, a half beside it
  deskNow*: bool                   ## ... half open on a table: the page above, what is pressed below
  railNow*: bool                   ## the sidebar's icons stand beside the page
  sheetAt*: Rect                   ## where the sidebar lies over the page now
  pageFoot*: int                   ## how much of the page's foot the phone's bar covers now
  footNow*: int                    ## how high the phone's bar stands in the window now, over a page or under one
  onShape*: proc () {.nimcall.}   ## the screen is another one, or set larger or smaller
  charge: Battery                  ## (the battery, as last told; `chargeCame`: it is to be looked at)
  chargeCame: bool
  noteCame: bool                   ## (the notes were beside the page, until there was no room)
  siteCard*: bool                  ## the site's own card (its lock, its settings)
  spaceCame*: int                  ## (`ui.now` the space on the screen was gone to)
  pull*: tuple[id, by: int; go: bool]   ## the page drawn down at its top, how far (the screen's pixels); far enough

proc odd(): int =
  dec nextOdd
  nextOdd

var busyAsks: seq[tuple[id, at: int]]        # (pages whose script goes on and on: asked whether it is to stop)

proc busyTend*() =
  ## (nothing said for a while: it goes on)
  while busyAsks.len > 0 and ui.now - busyAsks[0].at > 7000:
    answer(busyAsks[0].id, %*{"ok": false})
    busyAsks.delete(0)
  if busyAsks.len > 0: wakeIn(7100)

proc tell2*(text: string; undo: proc () = nil; name = "Undo") =
  ## Said at the foot of the window for a while, with what can be done about it.
  toastText = tr(text)
  toastUndo = undo
  toastDo = name
  # (long enough to be read: the longer the words, the longer)
  toastTill = ui.now + (if undo != nil: 6000 else: 3200) + clamp(toastText.len - 40, 0, 80) * 40
  ui.redraw = true

proc activeId*(): int = m.cur.active

proc panes*(): seq[int] =
  ## The tabs on the screen: the active one's split, or it alone.
  let a = activeId()
  if a == 0: return
  let s = m.splitOf(a)
  if s >= 0: m.splits[s].panes else: @[a]

proc rowUrl*(id: int): string =
  withRow(m, id, r): return (if r.url.len > 0: r.url else: r.home)
  if id == peeked.id: peeked.url else: ""

proc rowTitle*(id: int): string =
  withRow(m, id, r): return r.label
  if id == peeked.id: (if peeked.title.len > 0: peeked.title else: hostOf(peeked.url)) else: ""

proc privateRow*(id: int): bool =
  let w = m.find(id)
  w.i >= 0 and (if w.section == scFavorites: m.favs[w.i].ofPrivate else: m.spaces[w.space].private)

proc spaceOf(id: int): int =
  let w = m.find(id)
  if w.i < 0 or w.section == scFavorites: m.at else: w.space

proc zoomOf*(id: int): int =
  ## How large the page of tab `id` is to be: as its site is, or as the tab itself in a private space.
  let h = hostOf(rowUrl(id))
  if h.len > 0 and not privateRow(id): return siteZoom(h)
  result = 100
  withRow(m, id, r): (if r.zoom > 0: result = r.zoom)

proc undress(id: int) =
  ## The picture kept of tab `id`'s page over its place, read off the frame.
  if not prefs.pictures: return
  let f = pictureFile(id)
  var j: Job[Bitmap]
  j = job(proc (): Bitmap {.gcsafe.} =
    {.cast(gcsafe).}: (if fileExists(f): loadPicture(f) else: nil),
    onDone = proc () =
      if j.value != nil and prefs.pictures: dressed(id, j.value)
      j = nil)

proc pictureFor(id: int; private: bool): string =
  ## (where the engine's side keeps how the page of tab `id` looks)
  if prefs.pictures and not private: pictureFile(id) else: ""

proc wake*(id: int) =
  ## Tab `id` opened in the engine, or woken where it was.
  let l = live(id)
  if l != nil and l.started and not l.asleep: return
  let s = m.spaces[spaceOf(id)]
  withRow(m, id, r):
    let u = if r.url.len > 0: r.url else: r.home
    if u.len == 0: return
    let st = if l == nil and not s.private: stateKept(id) else: ""
    openTab(id, u, profile = s.profile, private = s.private, desktop = r.desktop,
            shield = hostOf(u) notin prefs.spared, zoom = zoomOf(id), state = st,
            picture = pictureFor(id, s.private))
    if not s.private: undress(id)

proc bring(id: int; there = false) =
  ## Tab `id` woken if it sleeps, its picture over it till it is there. `there`: it is on the screen already.
  let up = live(id)
  if up != nil and up.started and not up.asleep:
    lookAt(id, there)
    if not there and up.painted and up.bare and not privateRow(id): undress(id)
  else:
    wake(id)
    lookAt(id, false)

proc keepsPicture(id: int) =
  ## (a tab the engine made itself: its page is kept as it looks too)
  let f = pictureFor(id, privateRow(id))
  if f.len > 0: tell(id, "picture", f)

proc picturesTold*() =
  ## (the setting changed: the tabs that are open told whether theirs is kept)
  for id in lives.keys: tell(id, "picture", pictureFor(id, privateRow(id)))

proc endPip*() =
  ## The video back in its page.
  if pip.id == 0: return
  layOver(pip.id, false)
  tell(pip.id, "pop", "0")
  pip = (0, 0, 0)
  ui.redraw = true

# ---- the tabs as they were gone to ------------------------------------------------------------------

type Shown = tuple[id, space: int]      # (a tab gone to, and the space it was gone to in)

var
  recentTabs: seq[Shown]           # (the tabs gone to, the last one first)
  trail: seq[Shown]                  # (... in the order they were, for back and forward through them)
  trailAt = -1
  trailing = false
  whySlept*: Table[int, string]    ## why a tab was put to sleep, for the list of what is awake

proc noteShown(id, space: int) =
  let x: Shown = (id, space)
  let i = recentTabs.find(x)
  if i == 0: return
  if i > 0: recentTabs.delete(i)
  recentTabs.insert(x, 0)
  if recentTabs.len > 60: recentTabs.setLen(60)
  if trailing: return
  if trailAt < trail.high: trail.setLen(trailAt + 1)
  trail.add x
  if trail.len > 100: trail.delete(0)
  trailAt = trail.high

proc elsewhere(x: Shown): bool =
  ## A tab gone to that is gone, or another space's own affair: one of its tabs, or a favorite as it was opened there.
  let w = m.find(x.id)
  if w.i < 0: return true
  if w.section != scFavorites: return hiddenHere(w.space)
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].id == x.space: return hiddenHere(i)
  prefs.ownPast

proc recentNow*(most: int): seq[int] =
  ## The tabs last used, the one on the screen first; after a start, by when they were last looked at.
  if activeId() > 0: result.add activeId()
  for x in recentTabs:
    if x.id notin result and result.len < most and not elsewhere(x): result.add x.id
  if result.len >= most: return
  var l: seq[(int64, int)]
  template more(r: Row) =
    if not r.folder and r.used > 0 and r.id notin result: l.add (-r.used, r.id)
  for k, s in m.spaces:
    if hiddenHere(k): continue
    for r in s.today: more(r)
    for r in s.pinned: more(r)
  # (a favorite does not say in which space it was used)
  if not prefs.ownPast or m.spaces.len < 2:
    for f in m.favs: more(f.row)
  l.sort()
  for (_, id) in l:
    if result.len < most: result.add id

proc sheltered*(i: int): bool
  ## (below: a private space that is locked)

proc show*(id: int) =
  ## Tab `id` on the screen.
  if id <= 0: return
  let onScreen = onTop == pnNone and id in panes()
  let w = m.find(id)
  if w.i < 0: return
  if w.section != scFavorites and sheltered(w.space): return
  let was = activeId()
  if was > 0 and was != id:
    # (looked at until now: the one a start opened on, too)
    withRow(m, was, r): r.used = nowSec()
    if recentTabs.len == 0: noteShown(was, m.cur.id)
  noteShown(id, if w.section == scFavorites: m.cur.id else: m.spaces[w.space].id)
  # (a video that plays goes on in the small window as its tab is left; back in its tab, it is the page's)
  let l = live(was)
  if was > 0 and was != id and pip.id == 0 and popAsked.id == 0 and prefs.follow and l != nil and l.media.playing and
     not l.full and id notin panes():
    popAsked = (was, ui.now)
    tell(was, "pop", "1", "1")
  if pip.id == id: endPip()
  if w.section != scFavorites: m.at = w.space
  if m.cur.active != id: sel.on = false
  m.cur.active = id
  withRow(m, id, r): r.used = nowSec()
  onTop = pnNone
  siteCard = false
  lastFocus = id
  bring(id, onScreen and was == id)
  changed()

proc popped(id: int; w, h: int; auto: bool) =
  ## Tab `id`'s video is alone in its page: the page drawn in the small window.
  if popAsked.id != id or not m.has(id): return
  popAsked = (0, 0)
  if auto and id in panes():               # (its tab is on the screen again)
    tell(id, "pop", "0")
    return
  pip = (id, (if w > 0: w else: 16), (if h > 0: h else: 9))
  pipR.w = 0
  ui.redraw = true

proc settle*() =
  ## (once a frame: a page that never answered is not kept working for it)
  if popAsked.id == 0: return
  const Wait = when defined(qawsLog): 60_000 else: 5000      # (an emulator is slow)
  if ui.now - popAsked.at > Wait: popAsked = (0, 0)
  else: wakeIn(Wait - (ui.now - popAsked.at) + 1)

# ---- a page begun before it is asked for ------------------------------------------------------------

var ahead: tuple[id: int; url, profile: string; at: int]

proc dropAhead*() =
  ## The page begun while an address was typed is not the one that was gone to.
  if ahead.id == 0: return
  closeTab(ahead.id)
  ahead = (0, "", "", 0)

proc loadAhead*(url: string) =
  ## `url` begun out of sight: gone to in a moment, it is there. One at a time, never for a private space, and
  ## not where data costs or memory is short.
  if ahead.id != 0:
    if ahead.url == url: return
    dropAhead()
  if not prefs.early or prefs.power == 0 or prefs.autoplay == 0 or m.cur.private or smallScreen and deviceMemory() in 1'i64 .. 3_000_000_000'i64 or
     memoryPressure() != mpNone or metered(): return
  let n = odd()
  openTab(n, url, profile = m.cur.profile, desktop = computerNow(), shield = hostOf(url) notin prefs.spared)
  ahead = (n, url, m.cur.profile, ui.now)

proc ownAhead(id: int; url: string; s: Space): bool =
  ## Row `id` is of the page begun already: its session is given to it, with what it said meanwhile.
  if ahead.id == 0 or ahead.url != url or ahead.profile != s.profile or s.private: return
  let l = live(ahead.id)
  if l == nil or l.gone: return
  hand(ahead.id, id)
  ahead = (0, "", "", 0)
  let x = live(id)
  withRow(m, id, r):
    if x.url.startsWith("http"): r.url = x.url
    if x.title.len > 0: r.title = x.title
    if x.icon.len > 0: r.icon = x.icon
    if x.url.startsWith("http"): visited(r.url, r.title, s.id)
  tell(id, "picture", pictureFor(id, false))
  tell(id, "tell", """{"t":"look"}""")
  true

proc throughTabs*(d: int) =
  ## The tab one was in before this one (-1), or after it (1): as Back and Forward, but through the tabs.
  proc passed(x: Shown): bool = x.id == activeId() or elsewhere(x)
  var i = trailAt + d
  while i in 0 .. trail.high and passed(trail[i]): i += d
  if i notin 0 .. trail.high:
    tell2(if d < 0: "This is the first tab you were in" else: "This is the last tab you were in")
    return
  trailAt = i
  trailing = true
  show(trail[i].id)
  trailing = false

# ---- what was done to the sidebar, undone --------------------------------------------------------------

type Before = object
  name: string
  spaces: seq[Space]
  favs: seq[Fav]
  splits: seq[Split]
  at: int

var befores: seq[Before]

proc undoPoint*(name: string) =
  ## The sidebar as it is now kept, before `name` changes it.
  befores.add Before(name: name, spaces: m.spaces, favs: m.favs, splits: m.splits, at: m.at)
  if befores.len > 24: befores.delete(0)

proc canUndoSide*(): bool = befores.len > 0

proc undoSide*() =
  ## The last thing done to the sidebar taken back: a tab moved, closed, renamed, a folder deleted. What was
  ## opened since stays.
  if befores.len == 0:
    tell2("Nothing to undo")
    return
  let b = befores.pop
  let shown = activeId()
  var had, there: HashSet[int]         # (the rows of then; the spaces of then)
  for x in b.spaces:
    there.incl x.id
    for l in [x.pinned, x.today]:
      for r in l: had.incl r.id
  for f in b.favs: had.incl f.row.id
  # (what each tab shows now is newer than what was kept; how a space looks now is as the person has it)
  var now: Table[int, Row]
  for x in m.spaces:
    for l in [x.pinned, x.today]:
      for r in l: now[r.id] = r
  for f in m.favs: now[f.row.id] = f.row
  template fresh(r: var Row) =
    if now.hasKey(r.id):
      let n = now[r.id]
      (r.url, r.title, r.icon, r.used) = (n.url, n.title, n.icon, n.used)
  var here: HashSet[int]
  for x in m.spaces.mitems:
    here.incl x.id
    if x.id notin there: continue
    var late: seq[Row]                 # (tabs opened since stay)
    for l in [x.today, x.pinned]:
      for r in l:
        if r.id notin had and not r.folder: late.add r
    for y in b.spaces:
      if y.id != x.id: continue
      x.pinned = y.pinned
      x.today = y.today
    for k in countdown(late.high, 0):
      late[k].depth = 0
      x.today.insert(late[k], 0)
  # (a space deleted since is there again -- a private one never)
  for k, y in b.spaces:
    if y.id notin here and not y.private: m.spaces.insert(y, min(k, m.spaces.len))
  m.favs = b.favs
  m.splits = b.splits
  for x in m.spaces.mitems:
    for r in x.pinned.mitems: fresh(r)
    for r in x.today.mitems: fresh(r)
  for f in m.favs.mitems: fresh(f.row)
  for x in m.spaces.mitems:
    if x.active > 0 and not m.has(x.active): x.active = 0
  # (what was archived by it is a tab again)
  for i in countdown(min(60, m.archive.high), 0):
    if m.has(m.archive[i].row.id): m.archive.delete(i)
  for k, x in m.spaces:
    if k < b.spaces.len and x.id == b.spaces[clamp(b.at, 0, b.spaces.high)].id: m.at = k
  m.at = clamp(m.at, 0, m.spaces.high)
  if m.has(shown): show(shown)
  elif activeId() > 0: wake(activeId())
  tell2(tr("Undone:") & " " & tr(b.name))
  changed()

proc newTab*(url: string; space = -1; front = true; under = 0): int {.discardable.} =
  let s = if space >= 0: space else: m.at
  result = m.addTab(url, space = s, front = front, under = under)
  withRow(m, result, r): r.desktop = computerNow()
  if under > 0: openers[result] = under
  if front:
    discard ownAhead(result, url, m.spaces[s])
    show(result)
  else:
    # (behind: opened all the same, so it is there when it is wanted)
    let sp = m.spaces[s]
    openTab(result, url, profile = sp.profile, private = sp.private, desktop = computerNow(), shield = hostOf(url) notin prefs.spared,
            picture = pictureFor(result, sp.private))
    setActive(result, false)
  changed()

proc openHere*(url: string) =
  ## `url` in the tab on the screen, or a new one.
  let a = activeId()
  if a > 0 and onTop == pnNone:
    withRow(m, a, r): r.url = url
    let l = live(a)
    if l == nil or l.asleep or not l.started: wake(a) else: go(a, url)
    changed()
  else: newTab(url)

proc comeBack*(id: int) =
  ## Tab `id`, closed a moment ago, opened again in its space.
  let n = m.restoreRow(id)
  if n > 0: show(n)

proc comeBack*(ids: seq[int]) =
  ## ... and several, in the places they had; the space and the tab on the screen stay there.
  let (was, space) = (activeId(), m.cur.id)
  for k in countdown(ids.high, 0): discard m.restoreRow(ids[k])
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].id == space: m.at = i
  if was > 0 and m.has(was): show(was)
  elif activeId() > 0: show(activeId())
  changed()

proc closeRow*(id: int; quiet = false; kept = true) =
  ## Tab `id` closed (a pinned one let go of, its row kept). `kept` off: it was never a page, and is not in the archive.
  let w = m.find(id)
  if w.i < 0: return
  let today = w.section == scToday
  if not quiet: undoPoint("Close Tab")
  if pip.id == id: pip = (0, 0, 0)
  let back = if activeId() == id: openers.getOrDefault(id) else: 0
  openers.del id
  closeTab(id)
  forgetState(id)
  m.close(id)
  if not kept and m.archive.len > 0 and m.archive[0].row.id == id: m.archive.delete(0)
  # (a tab a link or a page opened: back to where it came from)
  if back > 0 and m.find(back).i >= 0 and (m.find(back).section == scFavorites or m.find(back).space == m.at): show(back)
  elif activeId() > 0: wake(activeId())
  if today and not quiet and m.archive.len > 0 and m.archive[0].row.id == id:
    tell2("Tab closed", proc () = comeBack(id))
  changed()

proc reopen*() =
  ## The tab closed last in this space, back.
  for i in 0 ..< m.archive.len:
    if not m.archive[i].auto and inSpace(m.archive[i].space):
      show(m.restore(i))
      return
  tell2(if prefs.ownPast and m.spaces.len > 1: "Nothing was closed in this space" else: "Nothing was closed")

proc dropRow*(id: int) =
  undoPoint("Delete")
  for r in [id]:
    let w = m.find(r)
    if w.i < 0: continue
    if w.section != scFavorites:
      let l = if w.section == scPinned: m.spaces[w.space].pinned else: m.spaces[w.space].today
      for k in w.i ..< blockEnd(l, w.i):
        closeTab(l[k].id)
        forgetState(l[k].id)
    else:
      closeTab(r)
      forgetState(r)
  m.drop(id)
  changed()

proc pin*(id: int) =
  ## Tab `id` pinned, or taken back to today's.
  let w = m.find(id)
  if w.i < 0: return
  undoPoint("Pin Tab")
  if w.section == scToday: m.move(id, scPinned, w.space, m.spaces[w.space].pinned.len)
  else: m.move(id, scToday, m.at, 0)
  tell(id, "holdout", (if w.section == scToday and prefs.peek: siteOf(hostOf(rowUrl(id))) else: ""))
  changed()

proc favorite*(id: int) =
  let w = m.find(id)
  if w.i < 0: return
  undoPoint("Add to Favorites")
  if w.section == scFavorites: m.move(id, scPinned, m.at, 0)
  else: m.move(id, scFavorites, m.at, m.favs.len)
  changed()

# ---- a private space behind the device's lock -----------------------------------------------------------

var
  lockedPrivate* = true            ## (till it is opened once with the finger, the face or the code)
  lockWants = -1                   # (the space that waits for it)
  lockAsked = false

proc sheltered*(i: int): bool =
  ## Whether space `i` cannot be shown before the person says who they are: asked for now.
  if i notin 0 .. m.spaces.high or not m.spaces[i].private or not prefs.lockPrivate or not lockedPrivate or not canUnlock(): return false
  lockWants = m.spaces[i].id
  if not lockAsked:
    askUnlock(tr("Open your private space"))
    lockAsked = true
  true

proc behindLock*(i: int): bool =
  ## Space `i` is a private one, and shut now: nothing of it is shown.
  i in 0 .. m.spaces.high and m.spaces[i].private and prefs.lockPrivate and lockedPrivate and canUnlock()

proc goSpace*(i: int)

proc lockTend*() =
  ## (once a frame: the answer to it)
  if not lockAsked: return
  case unlockAnswer()
  of laOk:
    lockAsked = false
    lockedPrivate = false
    for i in 0 ..< m.spaces.len:
      if m.spaces[i].id == lockWants: goSpace(i)
  of laFailed: lockAsked = false
  else: wakeIn(200)

proc lockNow*() =
  ## The app went away: a private space is behind the lock again, and out of sight.
  if not prefs.lockPrivate or not canUnlock(): return
  lockedPrivate = true
  if m.cur.private:
    for i in 0 ..< m.spaces.len:
      if not m.spaces[i].private:
        m.at = i
        break

proc goSpace*(i: int) =
  ## Another space on the screen, at the tab it was left at.
  if i notin 0 .. m.spaces.high or i == m.at: return
  if sheltered(i): return
  m.at = i
  spaceCame = ui.now
  sel.on = false
  siteCard = false
  if onTop notin [pnSettings, pnLibrary, pnAddons]: onTop = pnNone
  let a = activeId()
  if a > 0:
    if not m.has(a): m.cur.active = 0
    else: bring(a)
  haptic(hTap)
  changed()

proc newPrivate*() =
  ## The private space: made when it is wanted, gone with its last tab.
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].private:
      goSpace(i)
      barOpen = true
      barFresh = true
      barText = ""
      barFor = 0
      return
  lockedPrivate = false
  let i = m.newSpace(tr("Private"), "venetian-mask", -1)
  m.spaces[i].private = true
  m.spaces[i].profile = "private" & $m.spaces[i].id
  goSpace(i)
  barOpen = true
  barFresh = true
  barText = ""
  barFor = 0

proc dropSpaceAt*(i: int) =
  if m.spaces.len < 2: return
  let private = m.spaces[i].private
  let prof = m.spaces[i].profile
  if not private: undoPoint("Delete Space")
  for id in m.dropSpace(i):
    closeTab(id)
    forgetState(id)
  if private: ask("clearprofile", prof)
  if activeId() > 0: wake(activeId())
  changed()

proc askSplit*(a, b: int; before = false; down = false) =
  if m.join(a, b, before, down):
    for p in panes(): wake(p)
    changed()
  else: tell2("A split holds four tabs at most")

proc splitWith*(down = false) =
  ## The tab on the screen beside the one looked at before it.
  let a = activeId()
  if a == 0: return
  var best = 0
  var at = 0'i64
  for r in m.cur.today:
    if r.id != a and r.used > at and r.id notin panes(): (best, at) = (r.id, r.used)
  if best == 0:
    for r in m.cur.pinned:
      if not r.folder and r.id != a and r.used >= at and r.id notin panes(): (best, at) = (r.id, r.used)
  if best == 0: tell2("Open another tab first")
  else: askSplit(a, best, down = down)

proc closePeek*() =
  if not peeked.open: return
  closeTab(peeked.id)
  peeked = Peek()
  ui.redraw = true

proc openPeek*(url: string; from0 = 0; quick = false) =
  ## A page looked at over the others, before it is a tab -- or never one.
  closePeek()
  let id = odd()
  let s = m.cur
  openTab(id, url, profile = s.profile, private = s.private, desktop = computerNow(), shield = hostOf(url) notin prefs.spared)
  peeked = Peek(open: true, id: id, url: url, from0: from0, quick: quick, at: ui.now)
  ui.redraw = true

proc keepPeek*(space = -1; split = false) =
  ## The peek made a tab, its page as it is.
  if not peeked.open: return
  var s = if space >= 0: space else: m.at
  let u = peeked.url
  if space < 0 and peeked.quick:
    # (kept from another app's link: where its rule says, else in the space used last)
    let r = m.ruleFor(u)
    if r >= 0 and m.routes[r].to == 0:
      for i in 0 ..< m.spaces.len:
        if m.spaces[i].id == m.routes[r].space: s = i
  let t = peeked.title
  let l = lives.getOrDefault(peeked.id)
  let p = peeked
  let id = m.addTab(u, t, space = s, front = not split, under = p.from0)
  if m.spaces[s].profile == m.cur.profile:
    # (its session goes with it: nothing loads again)
    layOver(p.id, false)
    lives.del p.id
    lives[id] = l
    keyIds[l.key] = id
  else: closeTab(p.id)
  withRow(m, id, r): (r.icon = p.icon; r.desktop = computerNow())
  peeked = Peek()
  if split and p.from0 > 0: askSplit(p.from0, id)
  else: show(id)
  changed()

proc spaceUsedLast*(): int =
  ## The space whose tabs were looked at last, a private one left out.
  result = m.at
  var at = 0'i64
  for i, s in m.spaces:
    if s.private: continue
    for l in [s.today, s.pinned]:
      for r in l:
        if r.used > at: (at, result) = (r.used, i)

proc openLink*(url: string; quick = false) =
  ## A link from outside the pages: to the space its site is kept in, else where the person wants
  ## other apps' links.
  let u = toUrl(url)
  let r = m.ruleFor(u)
  if r >= 0:
    let x = m.routes[r]
    var at = m.at
    case x.to
    of 0:
      for i in 0 ..< m.spaces.len:
        if m.spaces[i].id == x.space: at = i
    of 1: at = spaceUsedLast()
    of 2:
      openPeek(u, quick = true)
      return
    else: discard
    m.at = at
    newTab(u, space = at)
  elif quick and prefs.links == 0: openPeek(u, quick = true)
  else: newTab(u)

proc openSite*(url: string) =
  ## The icon of a site on the device's home screen: to its tab where one is open -- that page, else the one of the
  ## same site last looked at --, or a new one.
  let host = hostOf(url)
  var best = 0
  var most = -1'i64
  proc see(r: Row) =
    if r.folder or hostOf(r.url) != host: return
    let n = r.used + (if r.url == url: int64.high div 2 else: 0)
    if n > most: (most = n; best = r.id)
  for f in m.favs: see(f.row)
  for s in m.spaces:
    if s.private: continue
    for r in s.pinned: see(r)
    for r in s.today: see(r)
  if best > 0: show(best) else: newTab(url)

proc startBar*(text = ""; forTab = 0) =
  barOpen = true
  barFresh = true
  barText = text
  barFor = forTab
  if forTab > 0:
    # (a page of answers: its words are changed, not its long address)
    let w = searched(text)
    if w.len > 0: barText = w
  sideFloat = false
  sel.on = false
  takeKeys()

var
  sitePerms*: tuple[id: int; l: seq[tuple[what, third: string; on: bool]]]   ## what the site on that tab was allowed, or refused
  refusedSaid: HashSet[string]
  easelAt*: int = -1               ## the easel open (its index)
  easelPicture*: string            ## a picture to be put on it as it opens
  captureAsked*: bool              ## a picture of the page was asked for, to draw on
  liveAsk*: bool                   ## the address of a new live folder is being asked for
  iconFor*: int                    ## the row whose icon is being chosen

  partOn*: bool                    ## a part of the page is a picture now: what to do with it is asked
  partFile*: string
  partSize*: (int, int)
  partAsked*: int
  partWords*: bool                 ## (it is a picture of words chosen on the page)

proc partPath*(): string = dataDir() / "part.png"

proc capturePath*(): string = dataDir() / "capture.jpg"

proc startEasel*(i = -1; picture = "") =
  if i < 0:
    m.easels.insert(Easel(id: m.newId, at: nowSec()), 0)
    easelAt = 0
    changed()
  else: easelAt = i
  easelPicture = picture
  onTop = pnEasel

proc startReader*() =
  let a = activeId()
  if a == 0: return
  reader = ReaderPage(busy: true, url: rowUrl(a))
  onTop = pnReader
  tell(a, "tell", """{"t":"reader"}""")

proc zoomSaid(id, z: int) =
  ## The page of tab `id` made that large, if it is not.
  let l = live(id)
  if l == nil or l.zoom == z or (l.zoom == 0 and z == 100): return
  l.zoom = z
  tell(id, "set", "zoom", $(z / 100))

proc zoomBy*(d: int; exact = 0) =
  ## The page larger or smaller: its whole site, on every tab, now and the next time. (In a private space this tab alone.)
  let a = activeId()
  let z0 = zoomOf(a)
  let z = if exact > 0: exact else: clamp(((z0 + 5) div 10) * 10 + d, 30, 300)
  let h = hostOf(rowUrl(a))
  if h.len == 0 or privateRow(a):
    withRow(m, a, r): r.zoom = z
    zoomSaid(a, z)
  else:
    keepZoom(h, z)
    withRow(m, a, r): r.zoom = 0
    var ids: seq[int]
    for id in lives.keys: ids.add id
    for id in ids:
      if hostOf(rowUrl(id)) == h and not privateRow(id): zoomSaid(id, z)
  tell2(tr("Zoom") & " " & $z & "%")
  changed()

proc setDesktop*(id: int; on: bool) =
  ## The site on tab `id` told this is a computer, or a tablet: now and from now on.
  let h = hostOf(rowUrl(id))
  if h.len == 0: return
  let who = seenWhat(h)
  if who != SeenOwn and computer(who) != on:
    # (told another browser: that one's, on a computer or on a phone)
    prefs.seenBy.setSeen(siteOf(h), (case who
      of SeenChrome, SeenEdge: SeenChromePhone
      of SeenChromePhone: SeenChrome
      of SeenSafari: SeenSafariPhone
      of SeenSafariPhone: SeenSafari
      else: SeenOwn), prefs.seen)
    tellNames()
  setAsComputer(h, on)
  prefsChanged()
  tellEngine(isDark())
  tell(id, "set", "desktop", if on: "1" else: "0")

proc isDesktop*(id: int): bool =
  let h = hostOf(rowUrl(id))
  let who = seenWhat(h)
  if who in [SeenOwn, SeenWords]: asComputer(h) else: computer(who)

var
  seenOn*: bool                    ## the card that says what browser a site is told
  renamed = 0                      # (the tab whose site was told another browser: to be loaded again)
  renamedAt = 0

proc setSeen*(id, who: int) =
  ## The site on tab `id` told that this is browser `who`, now and from now on.
  let h = hostOf(rowUrl(id))
  if h.len == 0: return
  prefs.seenBy.setSeen(siteOf(h), who, prefs.seen)
  refusedSaid.incl "unliked " & siteOf(h)          # (chosen: not offered again)
  prefsChanged()
  tellEngine(isDark())
  tellNames()
  # (loaded again once the page's own side is ready for it: "named")
  renamed = id
  renamedAt = ui.now
  wakeIn(1600)

proc reloadNamed(late = false) =
  if renamed == 0 or (late and ui.now - renamedAt < 1500): return
  tell(renamed, "set", "name", "")
  renamed = 0

proc spare*(host: string; on: bool) =
  ## A site's ads and trackers let be, or kept out again.
  let i = prefs.spared.find(host)
  if on and i < 0: prefs.spared.add host
  elif not on and i >= 0: prefs.spared.delete(i)
  tellBlock()
  let a = activeId()
  if a > 0 and hostOf(rowUrl(a)) == host: tell(a, "set", "shield", if on: "0" else: "1")
  prefsChanged()

proc styleOf*(site: string): int =
  for i in 0 ..< m.styles.len:
    if m.styles[i].site == site: return i
  m.styles.add Style(site: site, on: true, hue: -1)
  m.styles.high

proc startStyle*() =
  ## The site's own style made over its page.
  let h = hostOf(rowUrl(activeId()))
  if h.len == 0: return
  styleFor = h
  discard styleOf(h)
  siteCard = false

proc tryStyle*() =
  let i = styleOf(styleFor)
  tell(activeId(), "tell", $(%*{"t": "try", "css": dragStyle(m.styles[i])}))
  changed()

proc endStyle*() =
  if styleFor.len == 0: return
  if zapping:
    zapping = false
    tell(activeId(), "tell", """{"t":"zap","on":false}""")
  let i = styleOf(styleFor)
  if dragStyle(m.styles[i]).len == 0 and m.styles[i].js.len == 0 and m.styles[i].on: m.styles.delete(i)
  tellStyles()
  styleFor = ""
  changed()

proc openFar*(url: string; far = 0.0) =
  ## A page that is open on another device, where it is read there.
  let id = newTab(url)
  if far > 0.03: tell(id, "tell", $(%*{"t": "farto", "f": far}))

proc copyLink*(id: int) =
  putClipboardText(rowUrl(id))
  tell2("Link copied")

proc doPip*() =
  ## The page's video in a small window over everything -- or back.
  let a = activeId()
  if pip.id != 0: endPip()
  elif a > 0:
    popAsked = (a, ui.now)
    tell(a, "pop", "1", "0")

# ---- pages kept to read later -------------------------------------------------------------------------

var laterFor = 0                   ## (the tab whose article was asked for, to be kept)

proc laterFile*(id: int): string = dataDir() / "later" / $id & ".html"

proc readLater*() =
  ## The page on the screen kept whole, to be read any time, with no network.
  let a = activeId()
  if a == 0 or not rowUrl(a).startsWith("http"): return
  for x in m.later:
    if x.url == rowUrl(a) and inSpace(x.space):
      tell2("It is in your reading list already")
      return
  laterFor = a
  tell(a, "tell", """{"t":"reader"}""")

proc keepLater(id: int; j: JsonNode) =
  let html = j{"html"}.getStr
  # (of a private space nothing is kept but what one asks for: that goes to the space one was in before it)
  let private = privateRow(id)
  let e = Later(id: m.newId, url: rowUrl(id), title: j{"title"}.getStr, site: j{"site"}.getStr, words: (if html.len < 200: 0 else: j{"words"}.getInt),
                at: nowSec(), space: m.spaces[if private: spaceUsedLast() else: spaceOf(id)].id, rtl: j{"rtl"}.getBool)
  if html.len >= 200:
    let f = laterFile(e.id)
    discard job(proc (): bool {.gcsafe.} =
      try: keep(f, html)
      except CatchableError: discard
      true)
  m.later.insert(e, 0)
  changed()
  tell2("Kept to read later", proc () = (onTop = pnLibrary; libTab = ltLater; libAll = private), "Show")

proc openLater*(i: int) =
  if i notin 0 .. m.later.high: return
  let e = m.later[i]
  m.later[i].seen = true
  changed()
  let html = try: readFile(laterFile(e.id)) except CatchableError: ""
  if html.len == 0:
    newTab(e.url)
    return
  reader = ReaderPage(title: e.title, site: e.site, html: html, url: e.url, words: e.words, rtl: e.rtl)
  onTop = pnReader

proc dropLater*(i: int) =
  if i notin 0 .. m.later.high: return
  try: removeFile(laterFile(m.later[i].id))
  except CatchableError: discard
  m.later.delete(i)
  changed()

# ---- a page asked about ------------------------------------------------------------------------------

const Helpers* = [("ChatGPT", "https://chatgpt.com/?q=%s"), ("Claude", "https://claude.ai/new?q=%s"), ("Perplexity", "https://www.perplexity.ai/search?q=%s"),
                  ("Google AI", "https://www.google.com/search?udm=50&q=%s"), ("Copilot", "https://copilot.microsoft.com/?q=%s")]

proc askUrl*(words: string): string =
  ## Where the assistant the person chose answers `words`.
  Helpers[clamp(prefs.helper, 0, Helpers.high)][1].replace("%s", encodeUrl(words, usePlus = false))

proc askAbout*(words = "") =
  ## The assistant the person uses asked about this page, or the words chosen on it, beside it. Only the
  ## page's address and those words go to it, and only now.
  let a = activeId()
  if a == 0: return
  let u = rowUrl(a)
  let lang = if arabic: " Answer in Arabic." else: ""
  let q = if words.strip.len > 0: "Explain this, from " & u & ": \"" & words.strip[0 ..< min(1500, words.strip.len)] & "\"" & lang
          else: "Summarize this page in a few points, then tell me what matters most: " & u & lang
  let id = newTab(askUrl(q), front = false, under = a)
  askSplit(a, id)
  m.cur.active = id
  changed()

# ---- live folders --------------------------------------------------------------------------------------

var feedsAsked: HashSet[int]

proc refreshFeed*(folder: int; url = ""; tries = 0) =
  ## A live folder's newest pages fetched; the address of a site is as good as its feed's.
  if folder in feedsAsked and tries == 0: return
  var u = url
  withRow(m, folder, r): (if u.len == 0: u = r.feed)
  if u.len == 0: return
  feedsAsked.incl folder
  var j: Job[HttpResponse]
  let at = u
  let forge = forgeAt(u)             # (a project's page at GitHub or GitLab: its requests, its issues, and how each stands)
  let ask0 = if forge.len > 0: forge else: at
  j = job(proc (): HttpResponse {.gcsafe.} =
      try: httpRequest("GET", ask0, [("User-Agent", "Qaws"), ("Accept", "application/json, application/atom+xml, application/rss+xml, text/html, */*")], timeoutSec = 15) except CatchableError: HttpResponse(),
    onDone = proc () =
      feedsAsked.excl folder
      if not m.has(folder): return
      var items: seq[FeedItem]
      var marks: Table[string, string]
      if j.value.status == 200:
        if forge.len > 0 and not forge.endsWith(".atom"):
          for x in forgeOf(j.value.body):
            items.add (x.title, x.url)
            marks[x.url] = x.mark
        else: items = feedOf(j.value.body, 12)
      if items.len > 0:
        for id in m.fill(folder, items):
          closeTab(id)
          forgetState(id)
        withRow(m, folder, r):
          r.feed = at
          r.fed = nowSec()
        if marks.len > 0:
          let w = m.find(folder)
          for k in w.i + 1 ..< blockEnd(m.spaces[w.space].pinned, w.i): m.spaces[w.space].pinned[k].mark = marks.getOrDefault(m.spaces[w.space].pinned[k].home)
        changed()
      elif tries == 0 and j.value.status == 200 and feedIn(j.value.body, at).len > 0: refreshFeed(folder, feedIn(j.value.body, at), 1)
      else:
        withRow(m, folder, r):
          if r.fed == 0: tell2(if j.value.status in [403, 429]: "That site asks to wait a while" elif j.value.status == 404: "There is nothing at that address" else: "No feed was found at that address")
          r.fed = nowSec())

proc newLive*(address: string) =
  ## A live folder: the newest pages of a site, always there.
  let u = toUrl(address)
  if hostOf(u).len == 0: return
  let forge = forgeAt(u)
  let id = m.addFolder(m.at, if forge.len > 0: u.split("://")[^1].split({'?', '#'}, 1)[0].split('/')[2] & (if "/issues" in forge: " " & tr("Issues") elif ".atom" in forge: " " & tr("Releases") else: " " & tr("Requests")) else: siteOf(hostOf(u)))
  withRow(m, id, r):
    r.feed = u
    r.open = true
  changed()
  refreshFeed(id)

proc openFolder*(id: int) =
  ## A folder's tabs opened: the first few now -- a page each at once would only be slower --, the rest as each
  ## is gone to.
  let w = m.find(id)
  if w.i < 0 or w.section != scPinned: return
  var n, left = 0
  m.spaces[w.space].pinned[w.i].open = true
  for k in w.i + 1 ..< blockEnd(m.spaces[w.space].pinned, w.i):
    let r = m.spaces[w.space].pinned[k]
    if r.folder: continue
    if n < 5: (wake(r.id); setActive(r.id, false); inc n) else: inc left
  if left > 0: tell2(trn(left, "{n} more opens when you go to it", "{n} more open when you go to them"))
  changed()

proc tidyTabs*() =
  ## Today's tabs put by their sites, the ones open twice closed.
  undoPoint("Tidy Today's Tabs")
  let was = m.cur.today
  let (same) = m.tidy(m.at)
  for id in same: closeRow(id, quiet = true)
  changed()
  let sp = m.cur.id
  tell2(if same.len > 0: trn(same.len, "Tidy. {n} tab open twice closed", "Tidy. {n} tabs open twice closed") else: tr("Tidy: each site's tabs together"), proc () =
    for i in 0 ..< m.spaces.len:
      if m.spaces[i].id == sp and same.len == 0: m.spaces[i].today = was
    if same.len > 0: comeBack(same)
    changed())

proc noteOf*(id: int): int =
  ## Where note `id` is in the model's list; -1: it is not there.
  for i, n in m.notes:
    if n.id == id: return i
  -1

proc samePage*(a, b: string): bool =
  ## Two addresses of one page (what follows a `#` is a place in it).
  proc bare(u: string): string =
    let i = u.find('#')
    result = if i < 0: u else: u[0 ..< i]
    if result.endsWith("/"): result.setLen(result.len - 1)
  a.len > 0 and bare(a) == bare(b)

proc noteHere*(): int =
  ## The newest note about the page on the screen (its id; 0: none).
  let u = rowUrl(activeId())
  var at = 0'i64
  for n in m.notes:
    if n.at >= at and samePage(n.url, u): (at = n.at; result = n.id)

proc newNote*(): int =
  ## An empty note, about the page on the screen (none of a private space's: its address is not kept).
  var n = Note(id: m.newId, at: nowSec())
  let a = activeId()
  if a > 0 and not privateRow(a) and rowUrl(a).startsWith("http"): (n.url = rowUrl(a); n.site = rowTitle(a))
  m.notes.insert(n, 0)
  changed()
  n.id

proc openNotes*(id = 0) =
  ## Note `id` (0: their list) beside the page where there is room for both, else in its place.
  if noteId > 0 and noteId != id and beforeKeep != nil: beforeKeep()
  noteId = id
  sideFloat = false
  if (narrowNow and not bookNow) or activeId() == 0 or onTop == pnNote:
    onTop = pnNote
    noteSide = false
  else:
    onTop = pnNone
    noteSide = true

proc notesFit*(room: bool) =
  ## The window made smaller -- a folding phone shut --, the notes beside the page take its place; made
  ## larger again, they go back beside it. The note stays the one it was, and what is written in it.
  if not room and noteSide:
    noteSide = false
    noteCame = true
    onTop = pnNote
  elif room and noteCame:
    noteCame = false
    if onTop == pnNote and activeId() > 0:
      onTop = pnNone
      noteSide = true
  elif onTop != pnNote: noteCame = false

proc startNote*(i = -1) =
  ## The model's note `i`, or a new one, open to be written in.
  if i < 0:
    openNotes(newNote())
    noteFocus = true
  elif i in 0 .. m.notes.high: openNotes(m.notes[i].id)

proc toggleNotes*() =
  ## The notes beside the page, or away: the one about this page, else the last one open, else their list.
  if noteSide or onTop == pnNote:
    noteSide = false
    if onTop == pnNote: onTop = pnNone
    if beforeKeep != nil: beforeKeep()
  else:
    let here = noteHere()
    openNotes(if here > 0: here elif noteOf(noteId) >= 0: noteId else: 0)

proc addToNote*(text: string) =
  ## Words chosen on a page into a note: the one open, the one about this page, else a new one.
  let a = activeId()
  let here = noteHere()
  let to = if (noteSide or onTop == pnNote) and noteOf(noteId) >= 0: noteId elif here > 0: here else: 0
  let secret = privateRow(a)
  noteAdds.add (to, text.strip, (if secret: "" else: rowUrl(a)), (if secret: "" else: rowTitle(a)))
  if not noteSide and onTop != pnNote: tell2("Added to your notes", proc () = openNotes(noteHere()), "Show")
  ui.redraw = true

proc clearTabs*() =
  undoPoint("Clear Today's Tabs")
  let ids = m.clearToday(m.at)
  if ids.len == 0: return
  for id in ids:
    closeTab(id)
    forgetState(id)
  let n = ids.len
  tell2(trn(n, "{n} tab archived", "{n} tabs archived"), proc () =
    comeBack(ids))
  changed()

proc freeMemory*(but: HashSet[int]): int {.discardable.} =
  ## Every tab out of sight that plays nothing put to sleep.
  var l: seq[int]
  for id, x in lives:
    if id > 0 and x.started and not x.asleep and id notin but and not x.media.playing: l.add id
  for id in l:
    keepState(id)
    sleepTab(id)
    whySlept[id] = "You freed memory"
    inc result

proc restTabs*() =
  ## The app going away: of the tabs out of sight only the last ones looked at stay awake -- none where
  ## memory is short, two else, all of them set to Fastest. With less to hold, Android is slower to end the
  ## whole app, and one comes back to it as it was.
  if prefs.power == 2: return
  let stay = if prefs.power == 0 or deviceMemory() in 1'i64 .. 5_000_000_000'i64: 0 else: 2
  let shown = panes()
  var awake: seq[(int, int)]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing: awake.add (-l.shownAt, id)
  awake.sort()
  for i in stay ..< awake.len:
    var held = false
    withRow(m, awake[i][1], r): held = r.awake
    if held: continue
    keepState(awake[i][1])
    sleepTab(awake[i][1])
    whySlept[awake[i][1]] = "Qaws was left"

# ---- the actions, by name ---------------------------------------------------------------------------

type ActKind* = enum
  acNewTab, acPrivate, acReopen, acClose, acPin, acFavorite, acReload, acHardReload, acBack, acForward, acSide, acSplit,
  acSplitDown, acUnsplit, acReader, acFind, acDesktop, acTranslate, acPip, acShot, acPdf, acPrint, acShare, acCopy, acStyle,
  acBlock, acArchive, acHistory, acDownloads, acNotes, acNewNote, acAddons, acGetAddons, acSettings, acNewSpace, acNewFolder,
  acClear, acSleepAll, acDuplicate, acDark, acFull, acZoomIn, acZoomOut, acZoomReset, acPasswords, acDefault, acTop,
  acLater, acLaterList, acAsk, acTidy, acSpaces, acEasel, acEasels, acLive, acSource, acCapture, acSpeed, acTips, acNextPane,
  acRecents, acTabBack, acTabForward, acUndo, acAwake, acRules, acDevices, acSendTo, acOutline, acMarkdown, acLinkMd, acPart, acRepair, acSeen,
  acDarkSites, acPlaying, acPauseAll, acGiveSpace, acPasteLinks, acSelect, acDev, acCompact, acKeepAwake, acHear, acCheckSignIn,
  acScan, acQr, acHome, acFilms, acPlaces, acBring

type Act* = tuple[kind: ActKind, name, icon, keys, also: string]

const Acts*: seq[Act] = @[
  (acNewTab, "New Tab", "plus", "Ctrl+T", "open"), (acPrivate, "New Private Tab", "venetian-mask", "Ctrl+Shift+N", "incognito space window hidden"),
  (acReopen, "Reopen Closed Tab", "undo-2", "Ctrl+Shift+T", "restore undo"), (acClose, "Close Tab", "x", "Ctrl+W", ""),
  (acPin, "Pin Tab", "pin", "Ctrl+D", "unpin"), (acFavorite, "Add to Favorites", "star", "", "remove"),
  (acDuplicate, "Duplicate Tab", "copy", "", ""), (acReload, "Reload", "rotate-cw", "Ctrl+R", "refresh"),
  (acHardReload, "Reload Without the Cache", "rotate-cw", "Ctrl+Shift+R", "force refresh"),
  (acSide, "Show or Hide the Sidebar", "panel-left", "Ctrl+S", "compact mode"),
  (acSplit, "Split View", "columns-2", "Ctrl+\\", "side by side"), (acSplitDown, "Split View, One Over the Other", "rows-2", "Ctrl+Shift+\\", ""),
  (acUnsplit, "Leave the Split", "maximize-2", "", ""), (acNextPane, "Next Page of the Split", "columns-2", "F6", "pane focus other side"), (acReader, "Reader", "book-open", "Ctrl+Alt+R", "read article"),
  (acFind, "Find on Page", "search", "Ctrl+F", ""), (acDesktop, "Desktop Site", "monitor", "Ctrl+Shift+D", "mobile tablet"),
  (acTranslate, "Translate Page", "languages", "", "language arabic english"), (acPip, "Video in a Small Window", "picture-in-picture-2", "", "pip"),
  (acShot, "Screenshot of the Whole Page", "camera", "Ctrl+Shift+E", "capture picture"), (acPdf, "Save as PDF", "file-text", "", ""),
  (acPrint, "Print", "printer", "Ctrl+P", ""), (acShare, "Share", "share-2", "", "send"), (acCopy, "Copy Link", "link", "Ctrl+Shift+C", "url address"),
  (acStyle, "This Site's Own Style", "paintbrush", "", "boost theme css dark zap"), (acBlock, "Ads on This Site", "shield", "", "blocker allow"),
  (acTop, "Back to the Top", "chevron-up", "", "scroll"), (acZoomIn, "Zoom In", "plus", "Ctrl+=", "larger"),
  (acZoomOut, "Zoom Out", "search", "Ctrl+-", "smaller"), (acZoomReset, "Zoom to 100%", "search", "Ctrl+0", ""),
  (acArchive, "Archive", "archive", "", "closed tabs"), (acHistory, "History", "history", "Ctrl+H", ""),
  (acDownloads, "Downloads", "download", "Ctrl+J", "files"), (acPasswords, "Passwords", "key-round", "", "logins"),
  (acNotes, "Notes", "notebook-pen", "Ctrl+Shift+S", "beside page write"), (acNewNote, "New Note", "square-pen", "Ctrl+Alt+N", "write"),
  (acAddons, "Add-ons", "puzzle", "", "extensions"), (acGetAddons, "Get Add-ons", "puzzle", "", "extensions store ublock mozilla"),
  (acNewSpace, "New Space", "layers", "", ""), (acNewFolder, "New Folder", "folder-plus", "", ""),
  (acClear, "Clear Today's Tabs", "archive", "", "close all"), (acSleepAll, "Free Memory", "moon", "", "sleep tabs"),
  (acDark, "Light or Dark", "sun", "", "theme night mode"), (acFull, "Full Screen", "maximize-2", "F11", ""),
  (acSpaces, "Every Space at Once", "layout-grid", "Ctrl+Shift+A", "overview all tabs"), (acTidy, "Tidy Today's Tabs", "layers", "", "sort group duplicates"),
  (acLater, "Read Later", "coffee", "Ctrl+Shift+L", "save offline reading list"), (acLaterList, "Reading List", "book-open", "", "later saved offline"),
  (acAsk, "Ask About This Page", "sparkles", "Ctrl+Shift+K", "ai chatgpt claude summarize"), (acLive, "New Live Folder", "newspaper", "", "rss feed news"),
  (acEasel, "New Easel", "palette", "", "draw sketch whiteboard board"), (acEasels, "Easels", "palette", "", "drawings"),
  (acCapture, "Capture to an Easel", "camera", "", "screenshot draw annotate"), (acSource, "Page Source", "code", "", "html view"),
  (acSpeed, "Speed Test", "gauge", "", "fast slow memory benchmark measure"), (acTips, "Tips and Gestures", "sparkles", "", "help how gestures"),
  (acRecents, "Recent Tabs", "history", "Ctrl+Alt+Tab", "switcher last used switch"), (acTabBack, "Tab You Were In Before", "undo-2", "Ctrl+Alt+Up", "previous back through tabs"),
  (acTabForward, "Tab You Were In After", "corner-down-left", "Ctrl+Alt+Down", "next forward through tabs"), (acUndo, "Undo in the Sidebar", "undo-2", "", "back move close rename"),
  (acAwake, "What Is Awake", "battery-charging", "", "task manager memory sleep tabs"), (acRules, "Rules for Links", "route", "", "air traffic control space routing"),
  (acDevices, "Tabs on Your Other Devices", "smartphone", "", "sync phone tablet handoff send"), (acSendTo, "Send Tab to a Device", "send", "", "sync phone tablet"),
  (acOutline, "Page's Contents", "list", "", "outline headings table of contents jump"), (acMarkdown, "Copy Page as Markdown", "clipboard-list", "", "text article"),
  (acLinkMd, "Copy Link as Markdown", "link", "", "url title"), (acPart, "Picture of a Part", "scan", "", "capture crop region screenshot"),
  (acRepair, "Repair This Site", "wrench", "", "fix broken reload reset clear"),
  (acSeen, "Open as Another Browser...", "globe", "", "user agent chrome edge safari firefox identity unsupported not supported browser"), (acDarkSites, "Dark for Every Site", "moon", "", "adaptive night mode force"),
  (acPlaying, "What Is Playing", "volume-2", "", "media sound tabs music"), (acPauseAll, "Pause Everything", "pause", "", "stop media mute sound"),
  (acGiveSpace, "This Space as a File...", "share-2", "", "export share space"), (acPasteLinks, "Open Links From the Clipboard", "clipboard-paste", "", "import list urls"),
  (acSelect, "Choose Several Tabs", "check-check", "", "select multiple move close share"), (acDev, "For Developers", "code", "", "user scripts terminal command qaws mcp"),
  (acCompact, "Closer Rows in the Sidebar", "rows-3", "", "compact density"), (acKeepAwake, "Keep This Tab Awake", "coffee", "", "never sleep"), (acHear, "Search by Voice", "mic", "", "speak dictate microphone"),
  (acCheckSignIn, "Sign In to This Network", "wifi", "", "captive portal hotel wifi login"),
  (acScan, "Scan a QR Code", "scan-qr-code", "", "camera barcode reader"), (acQr, "Show as QR Code", "qr-code", "", "send to phone page link code"),
  (acHome, "Add to Home Screen", "house-plus", "", "shortcut install web app pwa icon"), (acFilms, "Video on This Device", "monitor-play", "", "drm hdcp widevine codec h264 check test protected film"),
  (acPlaces, "Addresses", "contact", "", "autofill form name phone"),
  (acBring, "Bring Passwords...", "key-round", "", "import csv chrome firefox edge bitwarden logins"),
  (acDefault, "Make Qaws the Default Browser", "check", "", ""), (acSettings, "Settings", "settings", "Ctrl+,", "preferences options")]

const PageTools*: seq[tuple[kind: ActKind; name, icon: string]] = @[
  ## What can be done with a page, a press each: the site card's tiles (`CardTools` of them), and what the person
  ## may keep at hand.
  (acReader, "Reader", "book-open"), (acNotes, "Notes", "notebook-pen"), (acLater, "Later", "coffee"), (acAsk, "Ask", "sparkles"),
  (acCapture, "Draw", "pen"), (acPip, "Small Video", "picture-in-picture-2"), (acShot, "Picture", "camera"), (acShare, "Share", "share-2"),
  (acFind, "Find", "search"), (acPdf, "PDF", "file-text"), (acPrint, "Print", "printer"), (acSource, "Source", "code"),
  (acOutline, "Contents", "list"), (acPart, "Part", "scan"), (acMarkdown, "Markdown", "clipboard-list"), (acSendTo, "Send", "send"),
  (acQr, "QR Code", "qr-code"), (acHome, "To Home", "house-plus"), (acSplit, "Split View", "columns-2"), (acFull, "Full Screen", "maximize-2"),
  # (these for the buttons at hand alone)
  (acTranslate, "Translate Page", "languages"), (acDesktop, "Desktop Site", "monitor"), (acSpaces, "Every Space", "layout-grid")]

const CardTools* = 20

proc openLib*(t: LibTab) =
  if t == ltNotes:
    # (the notes have a page of their own)
    noteSide = false
    noteId = 0
    onTop = pnNote
    return
  libTab = t
  libAll = false
  onTop = pnLibrary
  sideFloat = false

var
  fullWindow*: bool
  switchOn*: bool                  ## the recent tabs are shown to choose from
  recentAt*: int                   ## ... the one chosen (its place)
  switchPressed*: int              ## `ui.now` a key last moved it (0: opened to be pressed on)
  switchHeld*: bool                ## ... and that key came here, not to a page: Ctrl let go of is seen here
  choosing*: bool                  ## several tabs are being chosen in the sidebar
  chosen*: HashSet[int]
  outlineOn*: bool                 ## the page's headings are shown
  headings*: seq[tuple[text: string; level, at: int]]
  outlineFor*: int
  outlineHere*: int                ## the one that is being read
  repairOn*: bool                  ## the card that mends a site
  scanOn*: bool                    ## the camera reads a code (codes.nim)
  scanned*: string                 ## ... what it read
  qrOn*: bool                      ## a page's address is shown as one
  filmOn*: bool                    ## "Video on This Device" (films.nim)
  bringOn*: bool                   ## passwords from another browser (bring.nim)
  onBring*: proc (event: string; j: JsonNode)
  keptPart*: int                   ## what is kept for forms: 0 the passwords, 1 the addresses
  placesChanged*: bool             ## the kept addresses are not as they were read
  sendAsk*: bool                   ## which device a tab goes to is being asked
  onGive*: proc (i: int)           ## (a space as a file: moves.nim)
  onLinks*: proc (text: string): int
  onHear*: proc ()

type FilmCheck* = object
  ## What this device can play, as it was found (films.nim).
  at*: int                         ## `ui.now` it was asked (0: never)
  told*: bool                      ## the device has said its part
  codecs*: seq[tuple[name: string; has: int]]    ## 2: by a chip of its own, 1: by the processor, 0: not
  version*, level*, hdcp*: string
  film*, key*: int                 ## a film really decoded, a key really asked for: 0 not yet, 1 yes, -1 no
  filmWhy*, keyWhy*: string

var filmCheck*: FilmCheck

proc switchStep*(d: int) =
  ## Ctrl+Tab: the next of the tabs last used, shown as long as Ctrl is held.
  let n = recentNow(8).len
  if n < 2: return
  if not switchOn:
    switchOn = true
    recentAt = 0
  recentAt = floorMod(recentAt + d, n)
  switchPressed = max(1, ui.now)
  switchHeld = ui.keyUsed and CtrlPressed in ui.mods
  ui.redraw = true

proc switchGo*() =
  ## ... and let go: that one.
  if not switchOn: return
  let l = recentNow(8)
  switchOn = false
  if recentAt in 0 .. l.high: show(l[recentAt])

proc pauseAll*() =
  var n = 0
  for id, l in lives:
    if l.media.playing:
      tell(id, "media", "pause")
      inc n
  tell2(if n == 0: tr("Nothing plays now") else: trn(n, "{n} tab paused", "{n} tabs paused"))

type Film* = object
  ## A tab's film, as its page says it.
  rate*, at*, long*: float
  live*, has*, words*: bool        ## (it has subtitles; they are shown)
  since*: int                      ## (when this was so)
  asked*: int

var
  playingOn*: bool                 ## the list of what plays is open
  films*: Table[int, Film]
  owed*: Table[int, proc (j: JsonNode)]   ## what waits for a page's answer (the `qaws` command's)

proc filmNow*(id: int): Film =
  ## Tab `id`'s film as it last was, asked of again when that was a while ago.
  if not films.hasKey(id): films[id] = Film(rate: 1)
  if ui.now - films[id].asked > 5000 or films[id].asked == 0:
    films[id].asked = max(1, ui.now)
    tell(id, "tell", """{"t":"film","do":"look"}""")
  films[id]

proc film*(id: int; what = "look"; to = "") =
  ## Tab `id`'s film: how it is, or told to go faster, back a little, show its words.
  tell(id, "tell", $(%*{"t": "film", "do": what, "to": to}))

proc tellDark*() =
  ## Which light pages are made dark, told to the page's script (`content.js`).
  ask("inject.set", $(%*{"t": "set", "dark": prefs.darkSites and isDark() and prefs.pageDark != 1, "light": prefs.lightSites, "far": prefs.progress,
                         "shorts": prefs.ytShorts, "next": prefs.ytNext, "talk": prefs.ytTalk, "amp": prefs.ampOff, "meets": prefs.meets}))

proc keepAwake*(id: int) =
  ## Tab `id` never put to sleep by itself -- or as the others again.
  withRow(m, id, r):
    r.awake = not r.awake
    tell2(if r.awake: "This tab stays awake" else: "This tab sleeps like the others")
    changed()

var portalAt = -10_000_000

proc checkSignIn*(asked = false) =
  ## A hotel's or an airport's Wi-Fi that wants to be signed in to: its page opened. (An address with nothing
  ## on it, over plain http: such a network answers it with its own page.)
  if not asked and ui.now - portalAt < 60_000: return
  portalAt = ui.now
  var j: Job[HttpResponse]
  j = job(proc (): HttpResponse {.gcsafe.} =
      try: httpRequest("GET", "http://detectportal.firefox.com/success.txt?ipv4", timeoutSec = 8) except CatchableError: HttpResponse(),
    onDone = proc () =
      let r = j.value
      if r.status == 200 and r.body.strip == "success":
        if asked: tell2("This network needs no sign-in: you are online")
      elif r.status == 0:
        if asked: tell2("You are offline")
      else:
        tell2("This Wi-Fi asks you to sign in", proc () = newTab("http://detectportal.firefox.com/canonical.html"), "Sign In")
        if asked: newTab("http://detectportal.firefox.com/canonical.html"))

proc act*(k: ActKind) =
  let a = activeId()
  case k
  of acNewTab: startBar()
  of acPrivate: newPrivate()
  of acReopen: reopen()
  of acClose:
    if peeked.open: closePeek()
    elif onTop != pnNone: onTop = pnNone
    elif a > 0: closeRow(a)
  of acPin: pin(a)
  of acFavorite: favorite(a)
  of acReload: tell(a, "reload", "0")
  of acHardReload: tell(a, "reload", "1")
  of acBack:
    let l = live(a)
    if onTop != pnNone: onTop = pnNone
    elif l != nil and l.canBack: tell(a, "back")
  of acForward: tell(a, "forward")
  of acSide:
    siteCard = false
    if narrowNow: sideFloat = not sideFloat
    else:
      # (beside the page, or away: one press each way)
      prefs.side = not prefs.side
      sideFloat = false
      if not prefs.side and prefs.away == 1 and not prefs.saidSide:
        prefs.saidSide = true
        tell2("Its button is at the page's upper corner now, or draw it in from the edge", proc () = act(acSide), "Bring It Back")
      prefsChanged()
  of acSplit: splitWith()
  of acSplitDown: splitWith(down = true)
  of acUnsplit:
    m.leaveSplit(a)
    changed()
  of acReader: startReader()
  of acFind:
    if a > 0:
      finding = true
      takeKeys()
  of acDesktop:
    if a > 0:
      setDesktop(a, not isDesktop(a))
      tell2(if isDesktop(a): "This site sees a computer" elif smallScreen: "This site sees a phone" else: "This site sees a tablet")
  of acTranslate:
    siteCard = true
    if langs.len == 0: ask("langs")
  of acPip: doPip()
  of acShot: tell(a, "shot")
  of acPdf: tell(a, "pdf", rowTitle(a))
  of acPrint: tell(a, "print", rowTitle(a))
  of acShare:
    if a > 0: discard share(text = rowTitle(a), url = rowUrl(a))
  of acCopy:
    if a > 0: copyLink(a)
  of acStyle: startStyle()
  of acBlock:
    let h = hostOf(rowUrl(a))
    if h.len > 0:
      spare(h, h notin prefs.spared)
      tell2(if h in prefs.spared: tr("Ads are let be on") & " " & h else: tr("Ads are kept out of") & " " & h)
  of acArchive: openLib(ltArchive)
  of acHistory: openLib(ltHistory)
  of acDownloads: openLib(ltDownloads)
  of acNotes: toggleNotes()
  of acPasswords:
    keptPart = 0
    openLib(ltPasswords)
  of acNewNote: startNote()
  of acAddons:
    onTop = pnAddons
    ask("ext.list")
  of acGetAddons: newTab("https://addons.mozilla.org/" & (if arabic: "ar" else: "en-US") & "/android/")
  of acSettings: onTop = pnSettings
  of acNewSpace:
    let i = m.newSpace(tr("Space") & " " & $(m.spaces.len + 1), "circle", HuesOfSpaces[m.spaces.len mod HuesOfSpaces.len])
    goSpace(i)
    spaceEdit = i
  of acNewFolder:
    discard m.addFolder(m.at, tr("New Folder"))
    changed()
  of acClear: clearTabs()
  of acSleepAll:
    let n = freeMemory(panes().toHashSet)
    tell2(if n == 0: tr("Every tab out of sight is asleep already") else: trn(n, "{n} tab put to sleep", "{n} tabs put to sleep"))
  of acDuplicate:
    if a > 0: newTab(rowUrl(a), under = a)
  of acDark:
    prefs.theme = if isDark(): 1 else: 2
    tellEngine(isDark())
    prefsChanged()
  of acFull:
    fullWindow = not fullWindow                  # (the frame puts the system's bars away for it)
  of acZoomIn: zoomBy(10)
  of acZoomOut: zoomBy(-10)
  of acZoomReset: zoomBy(0, 100)
  of acDefault: ask("default")
  of acLater: readLater()
  of acLaterList: openLib(ltLater)
  of acAsk: askAbout(if sel.on: sel.text else: "")
  of acTidy: tidyTabs()
  of acSpaces: onTop = if onTop == pnSpaces: pnNone else: pnSpaces
  of acEasel: startEasel()
  of acEasels: openLib(ltEasels)
  of acCapture:
    if a > 0:
      captureAsked = true
      tell(a, "snap", capturePath(), "1600")
  of acLive: liveAsk = true
  of acNextPane:
    let ps = panes()
    if ps.len > 1:
      m.cur.active = ps[(ps.find(activeId()) + 1) mod ps.len]
      lastFocus = 0                       # (the keys go with it)
      changed()
  of acSpeed: onTop = pnSpeed
  of acTips: onTop = pnTips
  of acSource: tell(a, "source")
  of acRecents:
    if not switchOn and recentNow(8).len < 2:
      tell2("Open another tab first")
      return
    switchOn = not switchOn
    recentAt = min(1, recentNow(8).high)
    switchPressed = 0
  of acTabBack: throughTabs(-1)
  of acTabForward: throughTabs(1)
  of acUndo: undoSide()
  of acAwake: onTop = pnAwake
  of acRules: onTop = pnRules
  of acDevices: onTop = pnDevices
  of acDev: onTop = pnDev
  of acSendTo:
    if not prefs.syncOn: onTop = pnDevices
    elif a > 0 and not privateRow(a):
      syncSoon()
      sendAsk = true
  of acOutline:
    if a > 0:
      outlineOn = not outlineOn
      headings.setLen(0)
      outlineFor = a
      if outlineOn: tell(a, "tell", """{"t":"outline"}""")
  of acMarkdown: tell(a, "tell", """{"t":"markdown"}""")
  of acLinkMd:
    if a > 0:
      putClipboardText("[" & rowTitle(a).multiReplace(("[", "("), ("]", ")")) & "](" & rowUrl(a) & ")")
      tell2("Link copied")
  of acPart:
    if a > 0:
      siteCard = false
      tell(a, "tell", $(%*{"t": "part", "words": tr("Draw round a part, or press a block")}))
  of acRepair:
    if a > 0: repairOn = true
  of acSeen:
    if a > 0: seenOn = true
  of acDarkSites:
    prefs.darkSites = not prefs.darkSites
    prefsChanged()
    tellDark()
    tell2(if prefs.darkSites: "Light sites turn dark while Qaws is dark" else: "Every site has its own colors")
  of acPlaying: playingOn = true
  of acPauseAll: pauseAll()
  of acGiveSpace:
    if onGive != nil: onGive(m.at)
  of acPasteLinks:
    let n = if onLinks != nil: onLinks(getClipboardText()) else: 0
    if n == 0: tell2("There are no links on the clipboard") elif n > 1: tell2(trn(n, "{n} link in a folder of its own", "{n} links in a folder of their own"))
  of acSelect:
    choosing = not choosing
    chosen.clear()
    if choosing and (narrowNow or not prefs.side): sideFloat = true
  of acCompact:
    prefs.compact = not prefs.compact
    prefsChanged()
  of acKeepAwake: keepAwake(a)
  of acHear:
    startBar()
    if onHear != nil: onHear()
  of acCheckSignIn: checkSignIn(asked = true)
  of acScan:
    scanned = ""
    scanOn = true
  of acQr:
    if a > 0 and hostOf(rowUrl(a)).len > 0: qrOn = true
  of acHome:
    if a > 0 and hostOf(rowUrl(a)).len > 0:
      if hasEngine and ask("homes").len == 0: tell2("This home screen takes no icons from apps")
      else: tell(a, "tell", """{"t":"home"}""")
  of acFilms: filmOn = true
  of acBring: bringOn = true
  of acPlaces:
    keptPart = 1
    openLib(ltPasswords)
  of acTop: tell(a, "tell", """{"t":"top"}""")

proc nextTab*(d: int) =
  let l = m.order(m.at)
  if l.len == 0: return
  let i = l.find(activeId())
  show(l[if i < 0: 0 else: floorMod(i + d, l.len)])

proc doKey*(name: string): bool =
  ## A shortcut pressed -- in the app, or kept from a page.
  result = true
  for x in Acts:
    if x.keys == name:
      act(x.kind)
      return
  case name
  of "Ctrl+L", "Ctrl+K":
    let a = activeId()
    if name == "Ctrl+L" and a > 0 and onTop == pnNone: startBar(rowUrl(a), a) else: startBar()
  of "Ctrl+O":
    if peeked.open: keepPeek()
  of "F9": act(acSide)
  of "F6": act(acNextPane)
  of "F5": act(acReload)
  of "F3": act(acFind)
  of "Ctrl+Tab": (if prefs.recents == 0: switchStep(1) else: nextTab(1))
  of "Ctrl+Shift+Tab": (if prefs.recents == 0: switchStep(-1) else: nextTab(-1))
  of "CtrlUp": (if switchOn and switchPressed > 0: switchGo())
  of "Alt+Left": act(if arabic: acForward else: acBack)
  of "Alt+Right": act(if arabic: acBack else: acForward)
  of "Ctrl+Alt+Left": goSpace(m.at - (if arabic: -1 else: 1))
  of "Ctrl+Alt+Right": goSpace(m.at + (if arabic: -1 else: 1))
  else:
    if name.startsWith("Ctrl+") and name.len == 6 and name[5] in {'1'..'9'}: goSpace(ord(name[5]) - ord('1'))
    elif name.startsWith("Alt+") and name.len == 5 and name[4] in {'1'..'9'}:
      let l = m.order(m.at)
      let i = ord(name[4]) - ord('1')
      if i < l.len: show(l[i])
    else: result = false

var
  hushed: Table[string, int]       # whose messages are not shown any more, the tab and the site it is on; and how
                                   # often it was loaded again by the person till then
  bombs: Table[int, tuple[times, at: int]]   # how many a tab showed, each right after the one before

proc hushKey(id: int): string = $id & " " & hostOf(if id == peeked.id and peeked.open: peeked.url else: rowUrl(id))

proc pesters*(id: int): bool = bombs.getOrDefault(id).times >= 3
  ## Tab `id` put up three messages, one on the heels of the other.

proc answered*(id: int) =
  ## (a message of tab `id` was closed: the next one soon after it counts)
  if bombs.hasKey(id): bombs[id].at = ui.now

proc hush*(id: int) =
  ## No more messages of the page on tab `id`, till the person loads it again or it is on another site: it is told each
  ## time that nobody pressed OK.
  let l = live(id)
  hushed[hushKey(id)] = if l == nil: 0 else: l.again
  bombs.del id
  for i in countdown(asks.high, 0):
    if asks[i].id > 0 and asks[i].kind in ["alert", "confirm", "text", "leave", "popup", "redirect"] and tabOf(asks[i].j{"k"}.getStr) == id:
      answer(asks[i].id, %*{"ok": asks[i].kind == "leave", "yes": asks[i].kind == "leave"})
      asks.delete(i)
  tell2("This page's messages are off till you load it again")

proc quieted(id: int; kind: string; n: int): bool =
  ## The question `n` of the page on tab `id` answered for the person, who has had enough of them.
  if kind notin ["alert", "confirm", "text", "leave", "popup", "redirect"]: return
  let l = if hushed.len > 0: live(id) else: nil
  if l != nil and hushed.getOrDefault(hushKey(id), -1) == l.again:
    # (it may be left, it opens nothing, it hears no yes)
    answer(n, %*{"ok": kind != "alert" and kind != "text", "yes": kind == "leave"})
    return true
  if kind in ["alert", "confirm", "text"]:
    let b = bombs.getOrDefault(id)
    bombs[id] = ((if b.times > 0 and ui.now - b.at < 5000: b.times + 1 else: 1), ui.now)

proc goBack*(): bool =
  ## The system's Back: what is open over the page closed first, then the page before, then the tab
  ## this one came from. False when there is nowhere left to go.
  result = true
  let a = activeId()
  let l = live(a)
  if switchOn: switchOn = false
  elif barOpen: barOpen = false
  elif asks.len > 0:
    let q = asks[0]
    if q.id > 0:
      answered(tabOf(q.j{"k"}.getStr))
      answer(q.id, %*{"ok": false})
    asks.delete(0)
  elif siteCard: siteCard = false
  elif playingOn: playingOn = false
  elif outlineOn: outlineOn = false
  elif choosing: (choosing = false; chosen.clear())
  elif extPopup.id != 0:
    closeTab(extPopup.id)
    extPopup = (0, "", 0)
  elif spaceEdit >= 0: spaceEdit = -1
  elif finding:
    finding = false
    tell(a, "find", "", "1")
  elif styleFor.len > 0: endStyle()
  elif ui.focus != 0 and (onTop == pnNote or keyboardRect().h > 0):
    ui.focus = 0                          # (out of what is written in first: a page is not closed from inside a note)
  elif sel.on:
    sel.on = false
    tell(sel.id, "selection", "UNSELECT")
  elif peeked.open:
    let p = live(peeked.id)
    if p != nil and p.canBack: tell(peeked.id, "back") else: closePeek()
  elif sideFloat: sideFloat = false
  elif l != nil and l.full and pip.id != a: tell(a, "exitfull")
  elif onTop == pnNote and noteId > 0:
    if beforeKeep != nil: beforeKeep()
    noteId = 0
  elif onTop != pnNone: onTop = pnNone
  elif l != nil and l.canBack: tell(a, "back")
  elif a > 0 and m.find(a).section == scToday and m.cur.today.len > 1: closeRow(a)
  else: result = false

# ---- what the engine says ---------------------------------------------------------------------------

proc ours(u: string): bool =
  ## (an address that is no page of the web's: an error's own page, a blank one)
  u.len == 0 or u.startsWith("data:text/html") or u == "about:blank"

# ---- the pages a tab was at ------------------------------------------------------------------------------

var past: tuple[id, at: int; l: seq[tuple[n: int; title: string]]]

proc lookPast*(id: int) =
  ## The pages before and after the one tab `id` shows, asked of the engine as a menu of them opens.
  past = (id, 0, @[])
  let l = live(id)
  if l == nil: return
  try:
    let j = parseJson(ask("past", l.key))
    past.at = j{"at"}.getInt
    for x in j{"l"}.getElems:
      let u = x[2].getStr
      if u in ["", "about:blank"] or ours(u): continue
      past.l.add (x[0].getInt, (if x[1].getStr.strip.len > 0: x[1].getStr.strip else: shown(u)))
  except CatchableError: discard

proc pastCount*(): int = past.l.len

proc pastItems*(most = 7) =
  ## In a menu: the pages before this one, the nearest first, and those one came back from.
  var n = 0
  template item(x: tuple[n: int; title: string]) =
    withId(x.n):
      if menuItem(elided(x.title.replace("&", "&&"), min(dp(280), ui.w - dp(120)))): tell(past.id, "goto", $x.n)
    inc n
  for i in countdown(past.l.high, 0):
    if past.l[i].n < past.at and n < most: item(past.l[i])
  let before = n
  for x in past.l:
    if x.n > past.at and n < before + 3:
      if n == before and before > 0: menuSeparator()
      item(x)

proc openPast*(id, x, y: int) =
  lookPast(id)
  if past.l.len < 2: return
  haptic(hTap)
  openPopupMenu("qaws:past", x, y)

proc pastMenu*() =
  popupMenu "qaws:past": pastItems(10)

var
  mediaTold = ""
  drawnOnce = false              # a page was drawn since Qaws opened
  fellEarly = 0                  # pages that went before that

proc said(event: string; j: JsonNode) =
  let id = tabOf(j{"k"}.getStr)
  if onTold != nil and onTold(event, id, j): return
  if event == "paint": drawnOnce = true
  if id != 0 and id == ahead.id and event in ["ask", "window", "popup", "leaves", "other", "close", "download", "gone", "select", "menu"]:
    # (a page nobody has gone to yet asks for something: it is not what a page begun ahead is for)
    if event == "ask": answer(j{"id"}.getInt, %*{"ok": false})
    let k = j{"key"}.getStr
    if k.len > 0:
      let n = odd()
      adopt(n, k)
      closeTab(n)
    dropAhead()
    return
  case event
  of "wallpaper":
    wallAsked = false
    ui.redraw = true
  of "url":
    let u = j{"url"}.getStr
    if ours(u): return
    if id == peeked.id and peeked.open: peeked.url = u
    withRow(m, id, r):
      if r.url != u:
        r.url = u
        changed()
    # (another site: as large as the person has that one)
    if id > 0 and u.startsWith("http"): zoomSaid(id, zoomOf(id))
    if u notin ["", "about:blank"] and emptied.hasKey(id):
      let e = emptied[id]
      emptied.del id
      let o = live(e)
      if o != nil and o.url in ["", "about:blank"] and not o.canBack:
        closeRow(e, quiet = true, kept = false)
  of "title":
    let t = j{"title"}.getStr
    if id == peeked.id and peeked.open: peeked.title = t
    withRow(m, id, r):
      if t.len > 0 and r.title != t and not ours(r.url):
        r.title = t
        changed()
      if t.len > 0 and not privateRow(id): visited(r.url, t, m.spaces[spaceOf(id)].id)
  of "stop":
    withRow(m, id, r):
      if not privateRow(id):
        if not ours(r.url): visited(r.url, r.title, m.spaces[spaceOf(id)].id)
        keepState(id)
      let w = m.find(id)
      tell(id, "holdout", if w.section != scToday and prefs.peek: siteOf(hostOf(r.url)) else: "")
  of "page":
    case j{"t"}.getStr
    of "icon":
      let u = j{"href"}.getStr
      let hidden = privateRow(id)
      if j{"data"}.getStr.len > 0: keepIcon(u, rowUrl(id), j{"data"}.getStr, toDisk = not hidden)
      if id == peeked.id and peeked.open: peeked.icon = u
      withRow(m, id, r):
        if r.icon != u:
          r.icon = u
          if not hidden: changed()
    of "took":
      let l = live(id)
      if l != nil: l.took = (j{"seen"}.getInt, j{"done"}.getInt, j{"parts"}.getInt)
    of "refused":
      # (a film service that plays nothing in this browser: said once for each way it was tried)
      let k = j{"site"}.getStr & j{"code"}.getStr & $isDesktop(id)
      if k notin refusedSaid and id == activeId():
        refusedSaid.incl k
        asks.add Asked(kind: "refused", j: j, at: ui.now, text: $id)
    of "nofilm":
      # (a protected film that wanted to play and could not: said once for each site)
      let site = siteOf(hostOf(rowUrl(id)))
      let k = "nofilm " & site
      if k notin refusedSaid and id == activeId() and prefs.drm and site != "netflix.com":
        refusedSaid.incl k
        asks.add Asked(kind: "nofilm", j: j, at: ui.now, text: $id)
    of "home":
      if id == activeId(): asks.add Asked(kind: "home", j: j, at: ui.now, text: j{"name"}.getStr, text2: rowUrl(id))
    of "unliked":
      # (a page that says this browser is not one it takes: another is offered, once)
      let k = "unliked " & siteOf(hostOf(rowUrl(id)))
      if k notin refusedSaid and id == activeId() and seenWhat(hostOf(rowUrl(id))) == SeenOwn:
        refusedSaid.incl k
        asks.add Asked(kind: "unliked", j: j, at: ui.now, text: $id)
    of "reader":
      if laterFor == id:
        laterFor = 0
        keepLater(id, j)
      elif onTop == pnReader:
        reader = ReaderPage(title: j{"title"}.getStr, by: j{"by"}.getStr, site: j{"site"}.getStr, html: j{"html"}.getStr,
                            words: j{"words"}.getInt, rtl: j{"rtl"}.getBool, url: rowUrl(id))
        if reader.html.len < 200:
          onTop = pnNone
          tell2("This page has no article to read")
    of "popped":
      if j{"ok"}.getBool: popped(id, j{"w"}.getInt, j{"h"}.getInt, j{"auto"}.getBool)
      else:
        popAsked = (0, 0)
        if not j{"auto"}.getBool: tell2("There is no video to put in a small window here")
    of "far":
      let l = live(id)
      if l != nil:
        l.far = clamp(j{"f"}.getFloat, 0, 1)
        l.long = j{"long"}.getBool
        if outlineOn and outlineFor == id: outlineHere = j{"at"}.getInt(-1)
        ui.redraw = true
    of "outline":
      headings.setLen(0)
      for x in j{"l"}.getElems: headings.add (x{"t"}.getStr, clamp(x{"h"}.getInt, 1, 6), x{"i"}.getInt)
      if headings.len == 0 and outlineOn:
        outlineOn = false
        tell2("This page has no headings")
      ui.redraw = true
    of "markdown":
      let t = j{"text"}.getStr
      if t.len > 400_000:
        # (Android's clipboard takes no more, and says nothing of it)
        tell2("This page is too long for the clipboard")
      elif t.len > 0:
        putClipboardText(t)
        tell2("The page is on the clipboard as Markdown")
      else: tell2("There is no text on this page")
    of "film": films[id] = Film(asked: films.getOrDefault(id).asked, rate: j{"rate"}.getFloat(1), live: j{"live"}.getBool, has: j{"has"}.getBool, words: j{"words"}.getBool, at: j{"at"}.getFloat, long: j{"of"}.getFloat, since: ui.now)
    of "tonote":
      noteAdds.add (0, j{"text"}.getStr, (if privateRow(id): "" else: rowUrl(id)), j{"title"}.getStr)
      tell2("Added to your notes", proc () = openNotes(noteHere()), "Show")
    of "did":
      let n = j{"n"}.getInt
      if owed.hasKey(n):
        let f = owed[n]
        owed.del n
        f(j{"out"})
    of "part":
      # (a part of the page drawn round with a finger: its picture)
      if j{"w"}.getInt > 8 and j{"h"}.getInt > 8:
        let p = spacePalette(m.at)
        proc hex(c: Color): string = toHex(int(c.r), 2) & toHex(int(c.g), 2) & toHex(int(c.b), 2)
        partAsked = ui.now
        partWords = false
        tell(id, "part", $(%*{"x": j{"x"}.getFloat, "y": j{"y"}.getFloat, "w": j{"w"}.getFloat, "h": j{"h"}.getFloat, "vw": j{"vw"}.getFloat, "vh": j{"vh"}.getFloat, "a": hex(p.ground), "b": hex(if p.last.a > 0: p.last else: mixColor(p.ground, p.accent, 0.45)), "file": partPath()}))
    of "finds":
      if prefs.meets and not privateRow(id):
        let u = j{"url"}.getStr
        let h = hostOf(u)
        if "%s" in u and (u.startsWith("https://") or u.startsWith("http://")) and h.len > 0:
          var had = false
          var own: seq[Site2]
          for l in prefs.sites & prefs.quick:
            let s = site2Of(l)
            own.add s
            if hostOf(s.url) == h: had = true
          for s in KnownSites:
            if hostOf(s.url) == h: had = true
          if not had:
            var name = j{"name"}.getStr.strip
            if name.len == 0 or name.len > 40 or name.toLowerAscii in ["search", "site search"]: name = siteOf(h)
            prefs.sites.insert(toLine(Site2(word: wordFor(h, own), name: name.replace("\t", " "), url: u)), 0)
            if prefs.sites.len > 80: prefs.sites.setLen(80)
            prefsChanged()
    of "unpopped":
      if pip.id == id:
        layOver(id, false)
        pip = (0, 0, 0)
    of "zapped":
      if styleFor.len > 0:
        let i = styleOf(styleFor)
        let s = j{"sel"}.getStr
        if s.len > 0 and s notin m.styles[i].hidden:
          m.styles[i].hidden.add s
          tryStyle()
    else: discard
  of "perms":
    sitePerms = (id, @[])
    for x in j{"l"}.getElems:
      if sitePerms.l.len < 12: sitePerms.l.add (x{"what"}.getStr, hostOf(x{"third"}.getStr), x{"on"}.getBool)
  of "look": pictured.incl id
  of "pull":
    # (drawn down at its top: let go far enough down, it loads again)
    let by = j{"by"}.getInt div max(1, pxScale)
    let far = by >= dp(PullFar)
    if far and not pull.go: haptic(hTap)
    if j{"up"}.getBool:
      if j{"done"}.getBool and pull.go and id != 0:
        tell(id, "reload", "0")
        pulledAt = ui.now
      pull = (0, 0, false)
    else: pull = (id, by, far)
  of "shape":
    if onShape != nil: onShape()
  of "battery":
    charge = Battery(level: j{"level"}.getInt, charging: j{"charging"}.getBool)
    chargeCame = true
  of "foot":
    let l = live(id)
    if l != nil and l.footHid == j{"on"}.getBool:
      l.footHid = not l.footHid
      ui.redraw = true
  of "window":
    # (a page's new window: its own session, a tab beside the one that asked)
    let key = j{"key"}.getStr
    let u = j{"url"}.getStr
    let sp = if id > 0: m.find(id).space else: m.at
    var desk = computerNow()
    withRow(m, id, r): desk = r.desktop
    if id == peeked.id and peeked.open:
      # (out of a peek: a tab)
      let n = m.addTab(u, space = m.at)
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      keepsPicture(n)
      show(n)
    else:
      let n = m.addTab(u, space = (if sp >= 0: sp else: m.at), front = true, under = max(0, id))
      # (a PDF sent as a file to keep is shown in a window of its own: a tab opened for nothing else goes)
      let o = live(id)
      let empty = o != nil and o.url in ["", "about:blank"] and rowUrl(id) notin ["", "about:blank"] and not o.canBack and
                  m.find(id).section == scToday
      if id > 0 and not empty: openers[n] = id
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      keepsPicture(n)
      show(n)
      if empty: emptied[n] = id        # (when that window has it: the tab still brings it)
  of "addontab":
    let n = tabOf(j{"key"}.getStr)
    if n > 0 and not j{"front"}.getBool: discard
  of "popup":
    if extPopup.id != 0: closeTab(extPopup.id)
    let n = odd()
    adopt(n, j{"key"}.getStr)
    extPopup = (n, j{"url"}.getStr, ui.now)
  of "close":
    if id == extPopup.id and id != 0:
      closeTab(id)
      extPopup = (0, "", 0)
    elif id == peeked.id and peeked.open: closePeek()
    elif id > 0: closeRow(id, quiet = true)
  of "front":
    if id > 0: show(id)
  of "leaves":
    let u = j{"url"}.getStr
    if id > 0: openPeek(u, from0 = id)
  of "other":
    if j{"tapped"}.getBool:
      asks.add Asked(kind: "app", j: j, at: ui.now)
  of "openurl": newTab(j{"url"}.getStr)
  of "noapp": tell2("No app here opens this")
  of "toobig":
    # (a large picture: its own app shows it better than a tab)
    if id > 0:
      closeRow(id, quiet = true, kept = false)
    ask("dl.open", j{"url"}.getStr, "", "")
  of "menu":
    pageMenu = MenuOn(id: id, x: j{"x"}.getInt, y: j{"y"}.getInt, kind: j{"type"}.getInt, link: j{"link"}.getStr,
                      text: j{"text"}.getStr, src: j{"src"}.getStr, alt: j{"alt"}.getStr)
  of "select":
    var c: seq[string]
    for x in j{"can"}.getElems: c.add x.getStr
    # (a caret put somewhere, nothing chosen and nothing to do with it: no bar for that)
    sel = Sel(on: c.len > 0 and (j{"text"}.getStr.len > 0 or "PASTE" in c or "COPY" in c), id: id, r: rect(j{"x"}.getInt, j{"y"}.getInt, j{"w"}.getInt, j{"h"}.getInt), text: j{"text"}.getStr,
              can: c, editable: (j{"flags"}.getInt and 2) != 0)
  of "pressed":
    # (a page of a split touched: its touches go straight to the engine, which says so -- it is the one in use now)
    if id != activeId() and id in panes():
      m.cur.active = id
      lastFocus = id
      changed()
  of "unselect":
    # (a finger on the buttons right now: they stay till it is lifted, or its press would come to nothing)
    if sel.on and selBar.w > 0 and ui.mouseDown and mouseIn(selBar): sel.goes = true
    else: sel.on = false
  of "ask":
    case j{"kind"}.getStr
    of "picklogin":
      if id in offerShut or (id notin panes() and id != peeked.id) or j{"users"}.getElems.len == 0: answer(j{"id"}.getInt, %*{"ok": false})
      else:
        var l: seq[string]
        for u in j{"users"}.getElems: l.add u.getStr
        if offer.on and offer.goneAt == 0 and offer.id != j{"id"}.getInt: answer(offer.id, %*{"ok": false})
        offer = Offer(on: true, id: j{"id"}.getInt, tab: id, users: l, at: (if offer.on and offer.tab == id: offer.at else: ui.now))
    of "pickplace":
      # (as a kept sign-in is offered, and on a page where that was closed no more)
      if id in offerShut or (id notin panes() and id != peeked.id) or j{"users"}.getElems.len == 0: answer(j{"id"}.getInt, %*{"ok": false})
      else:
        var l: seq[string]
        for u in j{"users"}.getElems: l.add u.getStr
        if offer.on and offer.goneAt == 0 and offer.id != j{"id"}.getInt: answer(offer.id, %*{"ok": false})
        offer = Offer(on: true, places: true, id: j{"id"}.getInt, tab: id, users: l, at: (if offer.on and offer.tab == id: offer.at else: ui.now))
    of "savelogin":
      if hostOf(j{"from"}.getStr) in prefs.neverKeep: answer(j{"id"}.getInt, %*{"ok": false})
      else: asks.add Asked(id: j{"id"}.getInt, kind: "savelogin", j: j, text: j{"user"}.getStr, at: ui.now)
    else:
      if not quieted(id, j{"kind"}.getStr, j{"id"}.getInt):
        asks.add Asked(id: j{"id"}.getInt, kind: j{"kind"}.getStr, j: j, text: j{"value"}.getStr(j{"user"}.getStr), at: ui.now)
  of "unask":
    # (each letter typed makes the engine take its offer back and make it anew: it stands a moment, not to blink)
    if offer.on and offer.id == j{"id"}.getInt: offer.goneAt = ui.now
    for i in 0 ..< asks.len:
      if asks[i].id == j{"id"}.getInt:
        asks.delete(i)
        break
  of "key": discard doKey(j{"name"}.getStr)
  of "start":
    let lf = live(id)
    if lf != nil: (lf.failed = false; lf.far = 0; lf.long = false)
    pageBegins(j{"url"}.getStr)
    if outlineOn and outlineFor == id: outlineOn = false
    let shut = offerShut.find(id)
    if shut >= 0: offerShut.del(shut)
    if offer.on and offer.tab == id: offer.on = false
    if pip.id == id and id != 0:                       # (a new page: its video went with the old)
      layOver(id, false)
      pip = (0, 0, 0)
  of "slow":
    # (a page's script has not let go for a while: it goes on, unless the person has had enough)
    let n = j{"id"}.getInt
    if id notin panes(): answer(n, %*{"ok": false})
    else:
      busyAsks.add (n, ui.now)
      tell2("This page is busy and does not answer", proc () = answer(n, %*{"ok": true}), "Stop It")
  of "gone":
    if pip.id == id:
      layOver(id, false)
      pip = (0, 0, 0)
    # (none was ever drawn, and two have gone already: this device does not let pages run so)
    if not drawnOnce and prefs.locked and j{"how"}.getStr == "crash":
      inc fellEarly
      if fellEarly == 2:
        prefs.locked = false
        prefsChanged()
        tell2("This device does not run pages in locked processes: Qaws uses ordinary ones the next time it opens")
        return
    # (Android took a page's memory, or the page fell. Out of sight it is a tab asleep like any other, and comes back as
    # one goes to it. In sight it is loaded again at once, where it was; one that falls twice within a minute would go on
    # doing so, and waits to be asked)
    let l = live(id)
    if l != nil:
      let again = l.fellAt > 0 and ui.now - l.fellAt < 60_000
      l.fellAt = max(1, ui.now)
      if id notin panes() and id != peeked.id: l.gone = false
      elif not again:
        l.gone = false
        if j{"how"}.getStr == "crash": tell2("This page stopped, and was loaded again")
      ui.redraw = true
  of "filed":
    # (a tab opened for what turned out to be a file: there is no page in it, and it goes)
    let l = live(id)
    if l != nil and l.url in ["", "about:blank"] and m.find(id).section == scToday and not l.canBack:
      closeRow(id, quiet = true, kept = false)
  of "download":
    let n = j{"id"}.getInt
    var at = -1
    for i in 0 ..< downs.len:
      if downs[i].id == n: at = i
    if at < 0:
      var had = -1
      for i, d in downs:
        if d.url == j{"url"}.getStr and d.url.len > 0 and d.state == "done": had = i
      let old = if had >= 0: downs[had] else: Down()
      downs.insert(Down(id: n, at: ui.now, since: ui.now, private: privateRow(activeId())), 0)
      at = 0
      if had >= 0: tell2("You downloaded this before. It comes once more", proc () = onOpenDown(old), "Open That One")
      else: tell2(tr("Downloading") & " " & j{"name"}.getStr, proc () = openLib(ltDownloads), "Show")
    template d: untyped = downs[at]
    d.name = j{"name"}.getStr
    d.url = j{"url"}.getStr
    d.mime = j{"mime"}.getStr
    d.size = j{"size"}.getBiggestInt
    let got = j{"got"}.getBiggestInt
    if got != d.got: d.heard = ui.now
    d.got = got
    d.uri = j{"uri"}.getStr
    let before = d.state
    d.state = j{"state"}.getStr
    d.parts = j{"parts"}.getBool
    if ui.now - d.since > 700:
      let s = float(d.got - d.was) / (float(ui.now - d.since) / 1000)
      d.speed = if d.speed <= 0: s else: d.speed * 0.6 + s * 0.4
      d.was = d.got
      d.since = ui.now
    if d.state != "going" or before != "going" or ui.now - downsKept > 4000:
      dirtyDowns = max(1, ui.now)
      downsKept = ui.now
    if d.state == "failed":
      let why = j{"why"}.getStr
      if why.len > 0 and why != "null": troubles.add "download: " & why
    if d.state == "done":
      d.when0 = nowSec()
      downsNew = onTop != pnLibrary or libTab != ltDownloads
    if d.state == "done" and ui.paused: discard notify(tr("Downloaded"), d.name, tag = "download")
    if d.state == "done":
      let x = d
      tell2(tr("Downloaded") & " " & d.name, proc () = onOpenDown(x), "Open")
    elif d.state == "failed": tell2(tr("Not downloaded:") & " " & d.name, proc () = openLib(ltDownloads), "Show")
  of "downlost":
    for i in 0 ..< downs.len:
      if downs[i].id == j{"id"}.getInt:
        downs.delete(i)
        break
  of "filegone":
    for d in downs.mitems:
      if d.uri == j{"uri"}.getStr: d.state = "missing"
    dirtyDowns = max(1, ui.now)
    tell2("The file was moved or deleted")
  of "nofolder": tell2("No file manager here can open the folder")
  of "installthere": tell2("Install it from the folder")
  of "allowinstall": tell2("Allow Qaws to install apps, then press the file again")
  of "snap":
    if noteSnap > 0:
      noteAdds.add (noteSnap, "", "", "")
      notePicture = j{"path"}.getStr
      noteSnap = 0
    elif captureAsked:
      captureAsked = false
      startEasel(picture = j{"path"}.getStr)
  of "keyup": discard doKey("CtrlUp")
  of "parted":
    partFile = j{"path"}.getStr
    partSize = (j{"w"}.getInt, j{"h"}.getInt)
    partOn = partFile.len > 0
  of "netback":
    # (the network is there again: the pages that could not come are asked for again)
    for x in panes():
      let l = live(x)
      if l != nil and l.failed: tell(x, "reload", "0")
  of "nettrouble": checkSignIn()
  of "error":
    let l = live(id)
    if l != nil: l.failed = true
    if id in panes(): checkSignIn()
  of "shot":
    let u = j{"uri"}.getStr
    tell2("Screenshot saved in Pictures", proc () = ask("dl.open", u, "image/png"), "Open")
  of "addons":
    addons.setLen(0)
    for x in j{"list"}.getElems:
      var a = Addon(id: x{"id"}.getStr, name: x{"name"}.getStr, version: x{"version"}.getStr, about: x{"about"}.getStr, by: x{"by"}.getStr,
                    options: x{"options"}.getStr, icon: x{"icon"}.getStr, page: x{"page"}.getStr, on: x{"on"}.getBool,
                    private: x{"private"}.getBool, inTab: x{"intab"}.getBool)
      for p in x{"perms"}.getElems: a.perms.add p.getStr
      for p in x{"sites"}.getElems: a.sites.add p.getStr
      addons.add a
    var gone: seq[string]
    for k in buttons.keys:
      var here = false
      for a in addons:
        if a.id == k and a.on: here = true
      if not here: gone.add k
    for k in gone: buttons.del k
    # (add-ons run in a process of their own, which is there only for them: settled as the engine starts)
    if prefs.addonsIn != (addons.len > 0):
      prefs.addonsIn = addons.len > 0
      prefsChanged()
      tellEngine(isDark())
  of "addon":
    case j{"did"}.getStr
    of "in": 
      if j{"name"}.getStr != "Qaws": tell2(j{"name"}.getStr & " " & tr("is in"))
    of "out": tell2(j{"name"}.getStr & " " & tr("was taken out"))
    of "updated": tell2(j{"name"}.getStr & " " & tr("was updated"))
    of "newest": tell2("It is the newest already")
    of "stopped": tell2("Add-ons stopped working", proc () = ask("ext.restart"), "Start again")
    of "failed":
      let c = j{"code"}.getInt
      if c != -100:
        tell2(case c
              of -1: "The add-on did not download"
              of -3: "The add-on's file is damaged"
              of -5: "Only add-ons signed by Mozilla can be put in"
              of -10, -14: "Mozilla blocked this add-on"
              of -11: "This add-on is not made for Android"
              else: "The add-on was not put in")
    else: discard
  of "button":
    let k = j{"k"}.getStr
    let e = j{"id"}.getStr
    if k.len == 0 or tabOf(k) == activeId():
      var b = buttons.getOrDefault(e)
      b.title = j{"title"}.getStr
      b.badge = j{"badge"}.getStr
      let c = cast[uint32](j{"back"}.getBiggestInt and 0xFFFFFFFF)
      b.back = color(int((c shr 16) and 255), int((c shr 8) and 255), int(c and 255), int(c shr 24))
      b.on = j{"on"}.getBool
      buttons[e] = b
  of "buttonicon":
    let e = j{"id"}.getStr
    var b = buttons.getOrDefault(e)
    b.icon = j{"path"}.getStr
    b.on = b.on or not buttons.hasKey(e)
    buttons[e] = b
  of "addonicon":
    for a in addons.mitems:
      if a.id == j{"id"}.getStr: a.icon = j{"path"}.getStr
  of "langs":
    langs.setLen(0)
    for x in j{"to"}.getElems: langs.add (x{0}.getStr, x{1}.getStr)
  of "translated":
    if not j{"ok"}.getBool: tell2("This page could not be translated")
  of "logins":
    loginsChanged = true
    let s = j{"saved"}.getStr
    if s.len > 0: tell2(tr("Password kept for") & " " & hostOf(s))
  of "places":
    placesChanged = true
    if j{"saved"}.getBool: tell2("Address kept")
  of "homeput":
    if not j{"ok"}.getBool: tell2("This home screen takes no icons from apps")
  of "brought", "broughtin":
    if onBring != nil: onBring(event, j)
  of "reads": directTouch = prefs.touch or j{"on"}.getBool
  of "filmdevice":
    filmCheck.told = true
    filmCheck.codecs.setLen(0)
    for c in j{"codecs"}.getElems: filmCheck.codecs.add (c{"name"}.getStr, c{"has"}.getInt)
    filmCheck.version = j{"version"}.getStr
    filmCheck.level = j{"level"}.getStr
    filmCheck.hdcp = j{"hdcp"}.getStr
  of "notify":
    let n = j{"id"}.getInt
    if n > 0: discard notify(j{"title"}.getStr, j{"text"}.getStr & "\n" & hostOf(j{"from"}.getStr), tag = "web:" & $n)
  of "cleared": tell2("Cleared")
  of "back":
    if j{"t"}.getStr == "hosts": sendHosts()
    elif j{"t"}.getStr == "named": reloadNamed()
    elif j{"t"}.getStr == "tried":
      let ok = if j{"ok"}.getBool: 1 else: -1
      if j{"what"}.getStr == "film": (filmCheck.film = ok; filmCheck.filmWhy = j{"why"}.getStr)
      else: (filmCheck.key = ok; filmCheck.keyWhy = j{"why"}.getStr)
    elif j{"t"}.getStr == "badrules": troubles.add "rules: " & j{"why"}.getStr
    elif j{"t"}.getStr == "badstyle": troubles.add "style " & j{"site"}.getStr & ": " & j{"why"}.getStr
  of "trouble":
    troubles.add j{"where"}.getStr & ": " & j{"what"}.getStr
    if troubles.len > 60: troubles.delete(0)
  of "kept":
    let h = j{"host"}.getStr
    for i, l in lives.mpairs:
      let u = if i > 0: rowUrl(i) elif i == peeked.id: peeked.url else: ""
      if (l.shownAt == 0 or ui.now - l.shownAt < 5000 or l.loading) and u.len > 0 and hostOf(u).endsWith(h.replace("www.", "")):
        l.kept += j{"n"}.getInt
  else: discard

proc hookEngine*() = onSay = said

# ---- what plays --------------------------------------------------------------------------------------

proc playing*(): int =
  ## The tab that plays, or that played last (0: none).
  for id, l in lives:
    if l.media.playing: return id
  for id, l in lives:
    if l.media.here and l.media.title.len > 0: return id

proc tellMedia*() =
  ## The system's own controls -- the notification, a headset's buttons -- kept with what plays.
  let id = playing()
  if id == 0:
    if mediaTold.len > 0:
      mediaTold = ""
      endNowPlaying()
    return
  let l = live(id)
  mediaTold = l.key
  var at = l.media.at + (if l.media.playing: float(ui.now - l.media.since) / 1000 else: 0)
  # (a sound that goes round again: never past its end, which would be news at every frame)
  if l.media.duration > 0: at = min(at, l.media.duration)
  setNowPlaying(NowPlaying(title: (if l.media.title.len > 0: l.media.title else: rowTitle(id)),
    artist: (if l.media.artist.len > 0: l.media.artist else: hostOf(rowUrl(id))), album: l.media.album, artPath: l.media.art,
    playing: l.media.playing, positionMs: int(at * 1000), durationMs: (if l.media.duration > 0 and l.media.duration < 1e7: int(l.media.duration * 1000) else: 0),
    canNext: l.media.next, canPrevious: l.media.prev, canSeek: l.media.seek))
  for k in mediaKeys():
    when defined(qawsLog): echo "QAWS media key ", k.key
    case k.key
    of mkPlayPause: tell(id, "media", if l.media.playing: "pause" else: "play")
    of mkPlay: tell(id, "media", "play")
    of mkPause: tell(id, "media", "pause")
    of mkStop: tell(id, "media", "pause")
    of mkNext: tell(id, "media", "next")
    of mkPrevious: tell(id, "media", "prev")
    of mkSeekTo: tell(id, "media", "seek", $(k.ms / 1000))
    of mkSeekBy: tell(id, "media", "seek", $(at + k.ms / 1000))
    of mkRaise: show(id)

# ---- now and then -------------------------------------------------------------------------------------

var
  tendedAt = 0
  sweptAt = -10_000_000
  powerAt = -10_000_000

proc powerTend() =
  ## (asked each half minute: under a fifth of the battery, and not on its cable)
  if ui.now - powerAt >= 30_000:
    powerAt = ui.now
    if prefs.saver != 0: chargeCame = true
    else:
      when defined(android): ask("battery")      # (its answer is an event)
      else:
        charge = battery()
        chargeCame = true
  if not chargeCame: return
  chargeCame = false
  let now = prefs.saver == 1 or (prefs.saver == 0 and charge.level in 1 .. 20 and not charge.charging)
  if now == lowPower: return
  lowPower = now
  tellEngine(isDark())
  if now and prefs.saver == 0: tell2("The battery is low: Qaws does less in the background")

proc awakeMost*(): int =
  ## How many tabs may be awake: what the person said, else by the device's memory.
  if lowPower: return 3
  if prefs.awake > 0: return prefs.awake
  let gb = int(deviceMemory() div (1024 * 1024 * 1024))
  if gb <= 0: 6 else: clamp(gb, 3, 14)

proc sleepAuto*(): int =
  ## After how many minutes out of sight a tab sleeps, by the device's memory: a tab awake is there at once, and a
  ## tablet with twelve gigabytes has room for that.
  let gb = float(deviceMemory()) / 1_000_000_000
  if gb >= 10: 60 elif gb >= 7: 30 elif gb >= 5: 15 elif gb >= 3.5: 10 else: 5

proc tend*() =
  ## Every few seconds: tabs long out of sight put to sleep, the oldest awake when there are too many,
  ## all of them when the device is short of memory; twice an hour today's old ones archived.
  if ui.now - tendedAt < 5000: return
  tendedAt = ui.now
  wakeIn(30_000)
  powerTend()
  reloadNamed(late = true)
  syncTend()
  let shown = panes().toHashSet
  if memoryPressure() == mpCritical:
    freeMemory(shown)
    return
  var awake: seq[(int, int)]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing and not l.loading:
      var held = false
      withRow(m, id, r): held = r.awake
      if not held: awake.add (l.shownAt, id)
  let after = if prefs.sleep == 0: 0 elif lowPower: 2 elif prefs.sleep > 0: prefs.sleep else: sleepAuto()
  for (at, id) in awake:
    if after > 0 and ui.now - at > after * 60_000:
      keepState(id)
      sleepTab(id)
      whySlept[id] = "Not used for a while"
  let most = awakeMost()
  if awake.len + shown.len > most:
    var oldest = high(int)
    var which = 0
    for (at, id) in awake:
      if at < oldest: (oldest, which) = (at, id)
    if which != 0:
      keepState(which)
      sleepTab(which)
      whySlept[which] = "Others were used after it"
  # (live folders: every half an hour, one at a time)
  if feedsAsked.len == 0 and not ui.paused and not lowPower:
    let t = nowSec()
    for s in m.spaces:
      for r in s.pinned:
        if r.folder and r.feed.len > 0 and t - r.fed > 1800 and feedsAsked.len == 0: refreshFeed(r.id)
  if ui.now - sweptAt > 1_800_000:
    sweptAt = ui.now
    var busy: HashSet[int]
    for id, l in lives:
      if l.media.playing: busy.incl id
    let gone = m.sweep(int64(prefs.archive) * 3600, busy)
    for id in gone:
      closeTab(id)
      forgetState(id)
    if gone.len > 0: changed()
