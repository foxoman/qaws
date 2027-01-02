## App actions, shared by buttons, shortcuts, the command bar, pages and add-ons: opening and closing tabs, spaces,
## splits, peek, reader. Also handles the events from the engine.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, tables, strutils, times, sets, hashes, math, os, uri, algorithm]
import retroui, retroui/[jobs, system, device, allow, mediasession, memwatch, notify]
import model, omni, answers, engine, state, look, devices, contacts, memsteps

type
  Peek* = object
    ## Peek: a page shown over the others.
    open*: bool
    id*: int                 ## tab id, negative because it has no row yet
    url*, title*, icon*: string
    from0*: int              ## the tab it was opened from
    whole*: bool
    quick*: bool             ## link from another app, like Arc's Little Arc
    private*: bool           ## opened in a private space
    zoom*: int               ## zoom of a private page, which is not saved
    over*: tuple[panel: typeof(pnNone), space: RowId, tab: int]   ## what was in front when it opened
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
    goes*: bool                    ## the page cleared the selection, but its toolbar is being pressed
  Offer* = object
    ## A saved login that matches the focused field, offered in a small bar at the bottom of the page. It does not take
    ## the keyboard focus.
    on*: bool
    id*, tab*: int                 ## prompt id for the answer, and the tab it belongs to
    users*: seq[string]
    places*: bool                  ## addresses instead of logins
    at*, goneAt*: int              ## shown at, and dismissed by the engine at (0 = not yet)
  ReaderPage* = object
    title*, by*, site*, html*, url*: string
    words*: int
    rtl*, busy*: bool
    since*: int                    ## `ui.now` of the request, while `busy`

const PullFar* = 88                 ## pull to refresh distance in design pixels

var
  pictured*: HashSet[int]          ## tabs with a newer snapshot than the one loaded
  pulledAt* = -10_000
  peeked*: Peek
  pageMenu*: MenuOn                ## context menu request for a link or an image
  sel*: Sel                        ## text selected on a page
  selBar*: Rect                    ## position of the selection toolbar
  loginsChanged*: bool             ## saved logins changed, reload the list
  offer*: Offer
  offerBar*: Rect                  ## position of the login bar (empty = hidden)
  offerShut*: seq[int]             ## tabs where the user closed the login bar, until the next page
  reader*: ReaderPage
  extPopup*: tuple[id: int, ext: string, at: int]     ## add-on popup (negative id, 0 = none)
  pip*: tuple[id: int, w, h: int]  ## tab whose video is in picture in picture, with its size (id 0 = none)
  pipR*: Rect
  popAsked*: tuple[id, at: int]    ## tab asked to start picture in picture, kept visible until it answers
  finding*: bool
  findText*: string
  barOpen*: bool                   ## command bar
  barText*: string
  barFor*: int                     ## edits the URL of this tab (0 = new tab)
  barFresh*: bool
  welcomeAt*: int
  styleFor*: string                ## site whose style is being edited (empty = none)
  zapping*: bool
  noteId*: int                     ## open note (0 = list)
  noteSide*: bool                  ## notes are docked next to the page
  noteFocus*: bool                 ## focus the editor of the opened note
  notePicture*: string             ## image file for the note, once it is ready
  noteSnap*: int                   ## note waiting for a page screenshot
  noteAdds*: seq[tuple[id: int; text, url, title: string]]    ## page text to add to a note (0 = new note)
  spaceEdit*: int = -1             ## space being edited
  onTold*: proc (event: string; id: int; j: JsonNode): bool   ## event hook for the speed test, returns true if it
                                                              ## handled the event
  onOpenDown*: proc (d: Down)      ## opens a downloaded file (getlist.nim)
  toastUndo*: proc ()              ## Undo action of the current toast
  toastText*: string
  toastTill*: int
  toastDo*: string
  langs*: seq[(string, string)]
  nextOdd = 0                      ## next negative id, for tabs without a row
  quickLinks*: seq[string]
  closedStack*: seq[int]           ## last closed tabs, these are also the newest in the archive
  emptied: Table[int, int]         ## empty opener tabs, closed once the window they opened has its page
  openers: Table[int, int]         ## opener of each tab, activated again when the tab closes
  textFor*: int
  sideFloat*: bool                 ## the hidden sidebar is open over the page
  narrowNow*: bool                 ## window too narrow for a docked sidebar
  phoneNow*: bool                  ## phone layout: full width page and a bottom bar
  bookNow*: bool                   ## foldable half open like a book: page on one half, panel on the other
  deskNow*: bool                   ## foldable half open on a table: page on top, controls below
  railNow*: bool                   ## the icon rail is visible
  sheetAt*: Rect                   ## position of the floating sidebar
  pageFoot*: int                   ## height of the page area covered by the phone's bottom bar
  footNow*: int                    ## visible height of the phone's bottom bar
  onShape*: proc () {.nimcall.}   ## screen changed: rotation, folding or text size
  charge: Battery                  ## last known battery state, `chargeCame` = new value to handle
  chargeCame: bool
  noteCame: bool                   ## notes were docked before the window got too narrow
  siteCard*: bool                  ## site card (lock icon and site settings)
  downsOpen*: bool                 ## the small downloads list
  downsFor*: int                   ## tab it was opened on, it closes when another tab is selected
  spaceCame*: int                  ## `ui.now` of the last space switch
  pull*: tuple[id, by: int; go: bool]   ## pull to refresh: distance in pixels, and true once it is far enough

var
  reportNow*: Problem              ## the problem report the user is writing
  reportFacts* = true              ## include the diagnostics
  keysUsed* = 0                    ## shortcuts used since the start
  memStep*: MemStep                ## what memory allows now, see memsteps.nim
  tendSoon = false                 ## run `tend` in this frame
  memCalm = 0                      ## `ui.now` of the last time it was short
  trimmed: tuple[level, at: int]   ## last signal from Android
  reportSent* = 0                  ## `ui.now` when the form was opened, 0 = not yet

proc openReport() =
  ## The text stays for ten minutes after the form was opened, in case the sign-in or the network failed.
  if reportSent > 0 and ui.now - reportSent > 600_000:
    reportNow = Problem()
    reportFacts = true
    reportSent = 0
  reportNow.facts = ""                       # the page reads them again
  onTop = pnReport

proc odd(): int =
  dec nextOdd
  nextOdd

var busyAsks: seq[tuple[id, at: int]]        # pages with a script that hangs, waiting for the user to stop it or not

proc busyTend*() =
  ## no answer for a while: let it continue
  while busyAsks.len > 0 and ui.now - busyAsks[0].at > 7000:
    answer(busyAsks[0].id, %*{"ok": false})
    busyAsks.delete(0)
  if busyAsks.len > 0: wakeIn(7100)

proc tell2*(text: string; undo: proc () = nil; name = "Undo") =
  ## Shows a toast with an optional action button.
  toastText = tr(text)
  toastUndo = undo
  toastDo = name
  # longer text stays longer
  toastTill = ui.now + (if undo != nil: 6000 else: 3200) + clamp(toastText.len - 40, 0, 80) * 40
  ui.redraw = true

proc activeId*(): int = m.cur.active

proc panes*(): seq[int] =
  ## Visible tabs: the active tab or its split.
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
  ## True if tab `id`, or the peek with that id, belongs to a private space.
  let w = m.find(id)
  if w.i < 0: id != 0 and id == peeked.id and peeked.private
  elif w.section == scFavorites: m.favs[w.i].ofPrivate
  else: m.spaces[w.space].private

proc pageNow*(): int =
  ## The page in front: the peek, else the active tab.
  if peeked.open: peeked.id else: activeId()

proc closePeek*() =
  if not peeked.open: return
  closeTab(peeked.id)
  peeked = Peek()
  ui.redraw = true

proc spaceOf(id: int): int =
  let w = m.find(id)
  if w.i < 0 or w.section == scFavorites: m.at else: w.space

proc zoomOf*(id: int): int =
  ## Zoom of tab `id`: from its site, or from the tab itself in a private space.
  let h = hostOf(rowUrl(id))
  if h.len > 0 and not privateRow(id): return siteZoom(h)
  result = 100
  if id == peeked.id and peeked.zoom > 0: result = peeked.zoom
  withRow(m, id, r): (if r.zoom > 0: result = r.zoom)

proc undress(id: int) =
  ## Draws the snapshot of tab `id` in its place. It is loaded on a worker thread.
  if not prefs.pictures: return
  let f = pictureFile(id)
  var j: Job[Bitmap]
  j = job(proc (): Bitmap {.gcsafe.} =
    {.cast(gcsafe).}: (if fileExists(f): loadPicture(f) else: nil),
    onDone = proc () =
      if j.value != nil and prefs.pictures: dressed(id, j.value)
      j = nil)

proc pictureFor(id: int; private: bool): string =
  ## Snapshot file that the Java side writes for tab `id`.
  if prefs.pictures and not private: pictureFile(id) else: ""

proc wake*(id: int) =
  ## Opens tab `id` in the engine, or restores it if it was asleep.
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
  ## Wakes tab `id` if needed and shows its snapshot until the page is ready. `there` = already visible.
  let up = live(id)
  if up != nil and up.started and not up.asleep:
    lookAt(id, there)
    if not there and up.painted and up.bare and not privateRow(id): undress(id)
  else:
    wake(id)
    lookAt(id, false)

proc keepsPicture(id: int) =
  ## tab created by the engine: enable snapshots for it too
  let f = pictureFor(id, privateRow(id))
  if f.len > 0: tell(id, "picture", f)

proc picturesTold*() =
  ## setting changed: update all open tabs
  for id in lives.keys: tell(id, "picture", pictureFor(id, privateRow(id)))

proc endPip*() =
  ## Ends picture in picture, the video goes back to its page.
  if pip.id == 0: return
  layOver(pip.id, false)
  tell(pip.id, "pop", "0")
  pip = (0, 0, 0)
  ui.redraw = true

# ---- tab history (last used order) -------------------------------------------------------------------

type Shown = tuple[id, space: int]      # a visited tab and the space it was visited in

var
  recentTabs: seq[Shown]           # visited tabs, newest first
  trail: seq[Shown]                  # visit order for back and forward between tabs
  trailAt = -1
  trailing = false
  whySlept*: Table[int, string]    ## reason a tab was put to sleep, shown in What Is Awake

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
  ## True if a visited tab is gone or belongs to another space (its own tab, or a favorite opened there).
  let w = m.find(x.id)
  if w.i < 0: return true
  if w.section != scFavorites: return hiddenHere(w.space)
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].id == x.space: return hiddenHere(i)
  prefs.ownPast

proc recentNow*(most: int): seq[int] =
  ## Tabs by last use, the active one first. After a restart it uses the saved times.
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
  # favorites do not store the space they were used in
  if not prefs.ownPast or m.openSpaces < 2 and not m.cur.private:
    for f in m.favs:
      if not f.ofPrivate: more(f.row)
  l.sort()
  for (_, id) in l:
    if result.len < most: result.add id

proc sheltered*(i: int): bool
  ## defined below: locked private space

proc show*(id: int) =
  ## Activates tab `id`.
  if id <= 0: return
  let onScreen = onTop == pnNone and id in panes()
  let w = m.find(id)
  if w.i < 0: return
  if w.section != scFavorites and sheltered(w.space): return
  let was = activeId()
  if was > 0 and was != id:
    # update the last used time of the tab we leave, including the first one after start
    withRow(m, was, r): r.used = nowSec()
    if recentTabs.len == 0: noteShown(was, m.cur.id)
  noteShown(id, if w.section == scFavorites: m.cur.id else: m.spaces[w.space].id)
  # start picture in picture when leaving a playing tab, end it when coming back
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
  ## The video of tab `id` now fills its page, so show the page in the small window.
  if popAsked.id != id or not m.has(id): return
  popAsked = (0, 0)
  if auto and id in panes():               # the user went back to the tab
    tell(id, "pop", "0")
    return
  pip = (id, (if w > 0: w else: 16), (if h > 0: h else: 9))
  pipR.w = 0
  ui.redraw = true

proc settle*() =
  ## called once per frame: stop waiting for a page that never answered
  if popAsked.id == 0: return
  const Wait = when defined(qawsLog): 60_000 else: 5000      # the emulator is slow
  if ui.now - popAsked.at > Wait: popAsked = (0, 0)
  else: wakeIn(Wait - (ui.now - popAsked.at) + 1)

# ---- preloading ---------------------------------------------------------------------------------------

var ahead: tuple[id: int; url, profile: string; at: int]

proc dropAhead*() =
  ## Drops the preloaded page if the user went somewhere else.
  if ahead.id == 0: return
  closeTab(ahead.id)
  ahead = (0, "", "", 0)

proc loadAhead*(url: string) =
  ## Preloads `url` in the background. Only one at a time, and not in private spaces, on metered networks or with low
  ## memory.
  if ahead.id != 0:
    if ahead.url == url: return
    dropAhead()
  if not prefs.early or prefs.power == 0 or prefs.autoplay == 0 or m.cur.private or smallScreen and deviceMemory() in 1'i64 .. 3_000_000_000'i64 or
     memStep != msFine or metered(): return
  let n = odd()
  openTab(n, url, profile = m.cur.profile, desktop = computerNow(), shield = hostOf(url) notin prefs.spared)
  ahead = (n, url, m.cur.profile, ui.now)

proc wakeAhead*(id: int) =
  ## Loads a sleeping tab a little before it is opened: while the finger is still on its row, or the last used tab when
  ## the tab list opens. Never with little memory, on battery saver or on a metered network, and not if pages may play
  ## sound by themselves.
  if id <= 0 or memStep != msFine or lowPower or prefs.power == 0 or prefs.autoplay == 0 or not m.has(id) or
     deviceMemory() in 1'i64 .. 3_000_000_000'i64 or metered(): return
  let l = live(id)
  if l != nil and l.started and not l.asleep: return
  wake(id)
  if live(id) != nil: live(id).shownAt = ui.now       # otherwise it is the oldest one and goes back to sleep

proc ownAhead(id: int; url: string; s: Space): bool =
  ## Uses the preloaded session for row `id`, including the events it already sent.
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
  ## Goes to the previous (-1) or next (1) tab in visit order.
  proc passed(x: Shown): bool = x.id == activeId() or elsewhere(x)
  var i = trailAt + d
  while i in 0 .. trail.high and passed(trail[i]): i += d
  if i notin 0 .. trail.high:
    tell2(if d < 0: "There is no earlier tab" else: "There is no later tab")
    return
  trailAt = i
  trailing = true
  show(trail[i].id)
  trailing = false

# ---- undo for the sidebar -----------------------------------------------------------------------------

type Before = object
  name: string
  spaces: seq[Space]
  favs: seq[Fav]
  splits: seq[Split]
  at: int

var befores: seq[Before]

proc undoPoint*(name: string) =
  ## Saves the sidebar state before action `name`.
  befores.add Before(name: name, spaces: m.spaces, favs: m.favs, splits: m.splits, at: m.at)
  if befores.len > 24: befores.delete(0)

proc canUndoSide*(): bool = befores.len > 0

proc undoSide*() =
  ## Undoes the last sidebar change: move, close, rename or folder delete. Tabs opened since then stay.
  if befores.len == 0:
    tell2("Nothing to undo")
    return
  let b = befores.pop
  let shown = activeId()
  var had, there: HashSet[int]         # row ids and space ids of the saved state
  for x in b.spaces:
    there.incl x.id
    for l in [x.pinned, x.today]:
      for r in l: had.incl r.id
  for f in b.favs: had.incl f.row.id
  # Keep the current page of each tab and the current look of each space, they are newer than the saved state.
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
    var late: seq[Row]                 # keep tabs opened since then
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
  # restore a space deleted since then, but never a private one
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
  # remove restored tabs from the archive
  for i in countdown(min(60, m.archive.high), 0):
    if m.has(m.archive[i].row.id): m.archive.delete(i)
  for k, x in m.spaces:
    if x.id == b.spaces[clamp(b.at, 0, b.spaces.high)].id: m.at = k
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
    # background tab: load it now so it is ready
    let sp = m.spaces[s]
    openTab(result, url, profile = sp.profile, private = sp.private, desktop = computerNow(), shield = hostOf(url) notin prefs.spared,
            picture = pictureFor(result, sp.private))
    setActive(result, false)
  changed()

proc openHere*(url: string) =
  ## Opens `url` in the active tab or in a new one.
  let a = activeId()
  if a > 0 and onTop == pnNone:
    withRow(m, a, r): r.url = url
    let l = live(a)
    if l == nil or l.asleep or not l.started: wake(a) else: go(a, url)
    changed()
  else: newTab(url)

proc comeBack*(id: int) =
  ## Reopens tab `id` in its space.
  let n = m.restoreRow(id)
  if n > 0: show(n)

proc comeBack*(ids: seq[int]) =
  ## Reopens several tabs at their old positions. The active space and tab do not change.
  let (was, space) = (activeId(), m.cur.id)
  for k in countdown(ids.high, 0): discard m.restoreRow(ids[k])
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].id == space: m.at = i
  if was > 0 and m.has(was): show(was)
  elif activeId() > 0: show(activeId())
  changed()

proc closeRow*(id: int; quiet = false; kept = true) =
  ## Closes tab `id`. A pinned tab is only unloaded. With `kept` off it never had a page, so it is not archived.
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
  # opened from a link or a page: go back to the opener
  if back > 0 and m.find(back).i >= 0 and (m.find(back).section == scFavorites or m.find(back).space == m.at): show(back)
  elif activeId() > 0: wake(activeId())
  if today and not quiet and m.archive.len > 0 and m.archive[0].row.id == id:
    tell2("Tab closed", proc () = comeBack(id))
  changed()

proc reopen*() =
  ## Reopens the last closed tab of this space.
  for i in 0 ..< m.archive.len:
    if not m.archive[i].auto and inSpace(m.archive[i].space):
      show(m.restore(i))
      return
  tell2(if prefs.ownPast and m.openSpaces > 1: "No closed tabs in this space" else: "No closed tabs")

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
  ## Pins tab `id`, or moves it back to today.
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

# ---- private space lock --------------------------------------------------------------------------------

var
  lockedPrivate* = true            ## locked until the user unlocks it with fingerprint, face or PIN
  lockWants = -1                   # space waiting for the unlock
  lockAsked = false

proc behindLock*(i: int): bool =
  ## True if space `i` is private and locked, so nothing of it may be shown. An empty one needs no lock.
  i in 0 .. m.spaces.high and m.spaces[i].private and prefs.lockPrivate and lockedPrivate and canUnlock() and not m.bare(i)

proc sheltered*(i: int): bool =
  ## Returns true and asks for the unlock if space `i` is locked.
  if not behindLock(i): return false
  lockWants = m.spaces[i].id
  if not lockAsked:
    askUnlock(tr("Open your private space"))
    lockAsked = true
  true

proc goSpace*(i: int)
proc shutWindows*()

proc lockTend*() =
  ## called once per frame: handle the unlock result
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
  ## App went to the background: lock the private space and switch away from it.
  if not prefs.lockPrivate or not canUnlock(): return
  lockedPrivate = true
  if m.cur.private:
    shutWindows()
    for i in 0 ..< m.spaces.len:
      if not m.spaces[i].private:
        m.at = i
        break

proc goSpace*(i: int) =
  ## Switches to another space and its last active tab.
  if i notin 0 .. m.spaces.high or i == m.at: return
  if sheltered(i): return
  if m.spaces[i].private: lockedPrivate = false       # unlocked, or empty: locked again when the user leaves the app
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

proc privateAt(): int =
  for i in 0 ..< m.spaces.len:
    if m.spaces[i].private: return i
  -1

proc makePrivate(): int =
  result = m.newSpace(tr("Private"), "venetian-mask", -1)
  m.spaces[result].private = true
  m.spaces[result].profile = "private" & $m.spaces[result].id

proc keepPrivate*() =
  ## Called once per frame. With the setting on there is always a private space beside the others. It costs nothing while
  ## it is empty. With the setting off, an empty one goes away when the user leaves it.
  let i = privateAt()
  if prefs.privateHere:
    if i < 0: discard makePrivate()
  elif i >= 0 and i != m.at and not barOpen and m.bare(i): discard m.dropSpace(i)

proc newPrivate*() =
  ## Opens the command bar in the private space, which is created on demand.
  var i = privateAt()
  if i < 0: i = makePrivate()
  goSpace(i)
  if m.at != i: return                       # locked: the unlock dialog is open
  barOpen = true
  barFresh = true
  barText = ""
  barFor = 0

proc dropSpaceAt*(i: int) =
  if not m.mayDrop(i) or m.spaces.len < 2: return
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
  else: tell2("Split view holds up to four tabs")

proc splitWith*(down = false) =
  ## Opens the active tab side by side with the last used one.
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

proc openPeek*(url: string; from0 = 0; quick = false) =
  ## Opens a link in a peek.
  closePeek()
  let id = odd()
  let s = m.cur
  openTab(id, url, profile = s.profile, private = s.private, desktop = computerNow(), shield = hostOf(url) notin prefs.spared)
  peeked = Peek(open: true, id: id, url: url, from0: from0, quick: quick, private: s.private, at: ui.now, over: (onTop, s.id, activeId()))
  ui.redraw = true

proc peekTend*() =
  ## Called once per frame. A tab, a space or a panel that comes to the front takes the place of the peek. It was hidden
  ## behind it before. A tab that only goes away, for example to the archive, changes nothing.
  if not peeked.open: return
  let now = (panel: onTop, space: m.cur.id, tab: activeId())
  if now == peeked.over: return
  let p = peeked
  if now.space == p.over.space and now.tab in [0, p.over.tab] and now.panel in [pnNone, p.over.panel]:
    peeked.over = now
    return
  closePeek()
  if not p.private and p.url.startsWith("http"): tell2("Page closed", proc () = openPeek(p.url, quick = p.quick))

proc keepPeek*(space = -1; split = false) =
  ## Turns the peek into a normal tab.
  if not peeked.open: return
  var s = if space >= 0: space else: m.at
  let u = peeked.url
  if space < 0 and peeked.quick:
    # link from another app: use the routing rule, else the last used space
    let r = m.ruleFor(u)
    if r >= 0 and m.routes[r].to == 0:
      for i in 0 ..< m.spaces.len:
        if m.spaces[i].id == m.routes[r].space: s = i
  let t = peeked.title
  let l = lives.getOrDefault(peeked.id)
  let p = peeked
  let id = m.addTab(u, t, space = s, front = not split, under = p.from0)
  if m.spaces[s].profile == m.cur.profile:
    # the session moves with it, so the page is not loaded again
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
  ## Last used space, private spaces are skipped.
  result = m.at
  var at = 0'i64
  for i, s in m.spaces:
    if s.private: continue
    for l in [s.today, s.pinned]:
      for r in l:
        if r.used > at: (at, result) = (r.used, i)

proc openLink*(url: string; quick = false) =
  ## Opens a link from another app: routing rule first, then the link setting.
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
  ## Home screen shortcut: goes to an open tab with that page, else the last used tab of the same site, else a new tab.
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
    # search results page: edit the search words instead of the long URL
    let w = searched(text)
    if w.len > 0: barText = w
  sideFloat = false
  sel.on = false
  takeKeys()

var
  sitePerms*: tuple[id: int; l: seq[tuple[what, third: string; on: bool]]]   ## permissions the site in that tab has or
                                                                             ## was denied
  refusedSaid: HashSet[string]
  easelAt*: int = -1               ## open drawing (index)
  easelPicture*: string            ## image to place on it when it opens
  captureAsked*: bool              ## waiting for a page screenshot to draw on
  liveAsk*: bool                   ## asking for the URL of a new live folder
  iconFor*: int                    ## row whose icon is being changed

  partOn*: bool                    ## part of the page was captured, ask what to do with it
  partFile*: string
  partSize*: (int, int)
  partAsked*: int
  partWords*: bool                 ## the capture is of selected text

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
  reader = ReaderPage(busy: true, url: rowUrl(a), since: ui.now)
  onTop = pnReader
  tell(a, "tell", """{"t":"reader"}""")

proc zoomSaid(id, z: int) =
  ## Applies a zoom to tab `id` if it changed.
  let l = live(id)
  if l == nil or l.zoom == z or (l.zoom == 0 and z == 100): return
  l.zoom = z
  tell(id, "set", "zoom", $(z / 100))

proc zoomBy*(d: int; exact = 0) =
  ## Changes the zoom of the site in all tabs and saves it. In a private space only this tab changes.
  let a = pageNow()
  let z0 = zoomOf(a)
  let z = if exact > 0: exact else: clamp(((z0 + 5) div 10) * 10 + d, 30, 300)
  let h = hostOf(rowUrl(a))
  if h.len == 0 or privateRow(a):
    withRow(m, a, r): r.zoom = z
    if a == peeked.id: peeked.zoom = z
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
  ## Switches the site of tab `id` between desktop and tablet mode and saves it.
  let h = hostOf(rowUrl(id))
  if h.len == 0: return
  let who = seenWhat(h)
  if who != SeenOwn and computer(who) != on:
    # custom user agent: use its desktop or phone version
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
  seenOn*: bool                    ## the user agent card
  renamed = 0                      # tab to reload after its user agent changed
  renamedAt = 0

proc setSeen*(id, who: int) =
  ## Sets the user agent of the site in tab `id` to `who` and saves it.
  let h = hostOf(rowUrl(id))
  if h.len == 0: return
  prefs.seenBy.setSeen(siteOf(h), who, prefs.seen)
  refusedSaid.incl "unliked " & siteOf(h)          # the user decided, do not suggest it again
  prefsChanged()
  tellEngine(isDark())
  tellNames()
  # reload when the content script is ready, event "named"
  renamed = id
  renamedAt = ui.now
  wakeIn(1600)

proc reloadNamed(late = false) =
  if renamed == 0 or (late and ui.now - renamedAt < 1500): return
  tell(renamed, "set", "name", "")
  renamed = 0

proc spare*(host: string; on: bool) =
  ## Turns ad and tracker blocking on or off for a site.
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
  ## Opens the style editor for the site.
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
  ## Opens a page from another device at the same scroll position.
  let id = newTab(url)
  if far > 0.03: tell(id, "tell", $(%*{"t": "farto", "f": far}))

proc copyLink*(id: int) =
  putClipboardText(rowUrl(id))
  tell2("Link copied")

proc doPip*() =
  ## Picture in picture on or off.
  let a = activeId()
  if pip.id != 0: endPip()
  elif a > 0:
    popAsked = (a, ui.now)
    tell(a, "pop", "1", "0")

# ---- reading list --------------------------------------------------------------------------------------

var laterFor = 0                   ## tab whose article was requested for the reading list

proc laterFile*(id: int): string = dataDir() / "later" / $id & ".html"

proc readLater*() =
  ## Saves the current page for offline reading.
  let a = activeId()
  if a == 0 or not rowUrl(a).startsWith("http"): return
  for x in m.later:
    if x.url == rowUrl(a) and inSpace(x.space):
      tell2("Already in your reading list")
      return
  laterFor = a
  tell(a, "tell", """{"t":"reader"}""")

proc keepLater(id: int; j: JsonNode) =
  let html = j{"html"}.getStr
  # Private space: nothing is saved automatically. This is a manual save, so it goes to the previous space.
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
  tell2("Saved to the reading list", proc () = (onTop = pnLibrary; libTab = ltLater; libAll = private), "Show")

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

# ---- ask about a page ----------------------------------------------------------------------------------

const Helpers* = [("ChatGPT", "https://chatgpt.com/?q=%s"), ("Claude", "https://claude.ai/new?q=%s"), ("Perplexity", "https://www.perplexity.ai/search?q=%s"),
                  ("Google AI", "https://www.google.com/search?udm=50&q=%s"), ("Copilot", "https://copilot.microsoft.com/?q=%s")]

proc askUrl*(words: string): string =
  ## URL of the selected assistant with `words` as the question.
  Helpers[clamp(prefs.helper, 0, Helpers.high)][1].replace("%s", encodeUrl(words, usePlus = false))

proc askAbout*(words = "") =
  ## Opens the selected assistant next to the page and asks about it or the selected text. Only the URL and that text
  ## are sent, and only when the user presses it.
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
  ## Refreshes a live folder. A normal site URL works too, its feed is detected.
  if folder in feedsAsked and tries == 0: return
  var u = url
  withRow(m, folder, r): (if u.len == 0: u = r.feed)
  if u.len == 0: return
  feedsAsked.incl folder
  contacted("live")
  var j: Job[HttpResponse]
  let at = u
  let forge = forgeAt(u)             # GitHub or GitLab project: pull requests or issues with their status
  let ask0 = if forge.len > 0: forge else: at
  j = job(proc (): HttpResponse {.gcsafe.} =
      try: httpRequest("GET", ask0, [("User-Agent", "Qaws"), ("Accept", "application/json, application/atom+xml, application/rss+xml, text/html, */*")], timeoutSec = 15) except CatchableError: HttpResponse(),
    onDone = proc () =
      feedsAsked.excl folder
      if not m.has(folder): return
      var items: seq[FeedItem]
      var marks: Table[string, string]
      if j.value.status == 200 and j.value.body.len <= 5_000_000:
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
          if r.fed == 0: tell2(if j.value.status in [403, 429]: "The site asks to try again later" elif j.value.status == 404: "Nothing was found at this address" else: "No feed was found at this address")
          r.fed = nowSec())

proc newLive*(address: string) =
  ## Creates a live folder for a site or feed.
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
  ## Opens all tabs of a folder. Only the first few load now, the rest load when selected.
  let w = m.find(id)
  if w.i < 0 or w.section != scPinned: return
  var n, left = 0
  m.spaces[w.space].pinned[w.i].open = true
  for k in w.i + 1 ..< blockEnd(m.spaces[w.space].pinned, w.i):
    let r = m.spaces[w.space].pinned[k]
    if r.folder: continue
    if n < 5: (wake(r.id); setActive(r.id, false); inc n) else: inc left
  if left > 0: tell2(trn(left, "{n} more loads when you open it", "{n} more load when you open them"))
  changed()

proc tidyTabs*() =
  ## Groups today's tabs by site and closes duplicates.
  undoPoint("Sort Today's Tabs by Site")
  let was = m.cur.today
  let (same) = m.tidy(m.at)
  for id in same: closeRow(id, quiet = true)
  changed()
  let sp = m.cur.id
  tell2(if same.len > 0: trn(same.len, "Sorted by site. {n} duplicate closed", "Sorted by site. {n} duplicates closed") else: tr("Tabs sorted by site"), proc () =
    for i in 0 ..< m.spaces.len:
      if m.spaces[i].id == sp and same.len == 0: m.spaces[i].today = was
    if same.len > 0: comeBack(same)
    changed())

proc noteOf*(id: int): int =
  ## Index of note `id` (-1 = not found).
  for i, n in m.notes:
    if n.id == id: return i
  -1

proc samePage*(a, b: string): bool =
  ## True if two URLs are the same page, ignoring the `#` part.
  proc bare(u: string): string =
    let i = u.find('#')
    result = if i < 0: u else: u[0 ..< i]
    if result.endsWith("/"): result.setLen(result.len - 1)
  a.len > 0 and bare(a) == bare(b)

proc noteHere*(): int =
  ## Newest note linked to the current page (0 = none).
  let u = rowUrl(activeId())
  var at = 0'i64
  for n in m.notes:
    if n.at >= at and samePage(n.url, u): (at = n.at; result = n.id)

proc newNote*(): int =
  ## New empty note linked to the current page. In a private space the URL is not saved.
  var n = Note(id: m.newId, at: nowSec())
  let a = activeId()
  if a > 0 and not privateRow(a) and rowUrl(a).startsWith("http"): (n.url = rowUrl(a); n.site = rowTitle(a))
  m.notes.insert(n, 0)
  changed()
  n.id

proc openNotes*(id = 0) =
  ## Opens note `id` (0 = list), docked if there is room, else full page.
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
  ## Window got narrower (foldable closed): docked notes become a full page. When it gets wider they are docked again.
  ## The open note and its edits are kept.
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
  ## Opens note `i`, or a new one, for editing.
  if i < 0:
    openNotes(newNote())
    noteFocus = true
  elif i in 0 .. m.notes.high: openNotes(m.notes[i].id)

proc toggleNotes*() =
  ## Shows or hides docked notes: the note for this page, else the last one, else the list.
  if noteSide or onTop == pnNote:
    noteSide = false
    if onTop == pnNote: onTop = pnNone
    if beforeKeep != nil: beforeKeep()
  else:
    let here = noteHere()
    openNotes(if here > 0: here elif noteOf(noteId) >= 0: noteId else: 0)

proc addToNote*(text: string) =
  ## Adds selected page text to the open note, else the note of this page, else a new one.
  let a = pageNow()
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

proc staysAwake*(id: int; l: Live): bool =
  ## True for a tab that must not go to sleep by itself: the user said so, or it has half-written text. Many editors lose
  ## it when the page is loaded again. After 12 hours the text does not count any more.
  if l.typed and ui.now - l.shownAt < 12 * 3_600_000: return true
  withRow(m, id, r): result = r.awake

proc freeMemory*(but: HashSet[int]): int {.discardable.} =
  ## Puts all hidden tabs without media and without half-written text to sleep.
  var l: seq[int]
  for id, x in lives:
    if id > 0 and x.started and not x.asleep and id notin but and not x.media.playing and not x.typed: l.add id
  for id in l:
    keepState(id)
    sleepTab(id)
    whySlept[id] = "Memory was freed"
    inc result

proc restTabs*() =
  ## App goes to the background: keep only the last used hidden tabs awake (0 with low memory, 2 by default, all with
  ## the Fastest setting). With less memory in use Android kills the app less often.
  if prefs.power == 2: return
  let stay = if prefs.power == 0 or deviceMemory() in 1'i64 .. 5_000_000_000'i64: 0 else: 2
  let shown = panes()
  var awake: seq[(int, int)]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing: awake.add (-l.shownAt, id)
  awake.sort()
  for i in stay ..< awake.len:
    if staysAwake(awake[i][1], lives[awake[i][1]]): continue
    keepState(awake[i][1])
    sleepTab(awake[i][1])
    whySlept[awake[i][1]] = "Qaws was in the background"

# ---- action list ---------------------------------------------------------------------------------------

type ActKind* = enum
  acNewTab, acPrivate, acReopen, acClose, acPin, acFavorite, acReload, acHardReload, acBack, acForward, acSide, acSplit,
  acSplitDown, acUnsplit, acReader, acFind, acDesktop, acTranslate, acPip, acShot, acPdf, acPrint, acShare, acCopy, acStyle,
  acBlock, acArchive, acHistory, acDownloads, acNotes, acNewNote, acAddons, acGetAddons, acSettings, acNewSpace, acNewFolder,
  acClear, acSleepAll, acDuplicate, acDark, acFull, acZoomIn, acZoomOut, acZoomReset, acPasswords, acDefault, acTop,
  acLater, acLaterList, acAsk, acTidy, acSpaces, acEasel, acEasels, acLive, acSource, acCapture, acSpeed, acTips, acNextPane,
  acRecents, acTabBack, acTabForward, acUndo, acAwake, acRules, acDevices, acSendTo, acOutline, acMarkdown, acLinkMd, acPart, acRepair, acSeen,
  acDarkSites, acPlaying, acPauseAll, acGiveSpace, acPasteLinks, acSelect, acDev, acCompact, acKeepAwake, acHear, acCheckSignIn,
  acScan, acQr, acHome, acFilms, acPlaces, acBring, acLetters, acContacts, acReport

type Act* = tuple[kind: ActKind, name, icon, keys, also: string]

const Acts*: seq[Act] = @[
  (acNewTab, "New Tab", "plus", "Ctrl+T", "open"), (acPrivate, "New Private Tab", "venetian-mask", "Ctrl+Shift+N", "incognito space window hidden"),
  (acReopen, "Reopen Closed Tab", "undo-2", "Ctrl+Shift+T", "restore undo"), (acClose, "Close Tab", "x", "Ctrl+W", ""),
  (acPin, "Pin Tab", "pin", "Ctrl+D", "unpin"), (acFavorite, "Add to Favorites", "star", "", "remove"),
  (acDuplicate, "Duplicate Tab", "copy", "", ""), (acReload, "Reload", "rotate-cw", "Ctrl+R", "refresh"),
  (acHardReload, "Reload Without Cache", "rotate-cw", "Ctrl+Shift+R", "force refresh"),
  (acSide, "Show or Hide Sidebar", "panel-left", "Ctrl+S", "compact mode"),
  (acSplit, "Split View", "columns-2", "Ctrl+\\", "side by side"), (acSplitDown, "Split View, Stacked", "rows-2", "Ctrl+Shift+\\", ""),
  (acUnsplit, "Leave Split View", "maximize-2", "", ""), (acNextPane, "Next Page in Split View", "columns-2", "F6", "pane focus other side"), (acReader, "Reader", "book-open", "Ctrl+Alt+R", "read article"),
  (acFind, "Find on Page", "search", "Ctrl+F", ""), (acDesktop, "Desktop Site", "monitor", "Ctrl+Shift+D", "mobile tablet"),
  (acTranslate, "Translate Page", "languages", "", "language arabic english"), (acPip, "Picture in Picture", "picture-in-picture-2", "", "pip"),
  (acShot, "Full Page Screenshot", "camera", "Ctrl+Shift+E", "capture picture"), (acPdf, "Save as PDF", "file-text", "", ""),
  (acPrint, "Print", "printer", "Ctrl+P", ""), (acShare, "Share", "share-2", "", "send"), (acCopy, "Copy Link", "link", "Ctrl+Shift+C", "url address"),
  (acStyle, "Style for This Site", "paintbrush", "", "boost theme css dark zap"), (acBlock, "Ad Blocking on This Site", "shield", "", "blocker allow"),
  (acTop, "Scroll to Top", "chevron-up", "", "scroll"), (acZoomIn, "Zoom In", "plus", "Ctrl+=", "larger"),
  (acZoomOut, "Zoom Out", "search", "Ctrl+-", "smaller"), (acZoomReset, "Zoom to 100%", "search", "Ctrl+0", ""),
  (acArchive, "Archive", "archive", "", "closed tabs"), (acHistory, "History", "history", "Ctrl+H", ""),
  (acDownloads, "Downloads", "download", "Ctrl+J", "files"), (acPasswords, "Passwords", "key-round", "", "logins"),
  (acNotes, "Notes", "notebook-pen", "Ctrl+Shift+S", "beside page write"), (acNewNote, "New Note", "square-pen", "Ctrl+Alt+N", "write"),
  (acAddons, "Add-ons", "puzzle", "", "extensions"), (acGetAddons, "Get Add-ons", "puzzle", "", "extensions store ublock mozilla"),
  (acNewSpace, "New Space", "layers", "", ""), (acNewFolder, "New Folder", "folder-plus", "", ""),
  (acClear, "Clear Today's Tabs", "archive", "", "close all"), (acSleepAll, "Free Memory", "moon", "", "sleep tabs"),
  (acDark, "Light or Dark", "sun", "", "theme night mode"), (acFull, "Full Screen", "maximize-2", "F11", ""),
  (acSpaces, "Space Overview", "layout-grid", "Ctrl+Shift+A", "overview all tabs"), (acTidy, "Sort Today's Tabs by Site", "layers", "", "sort group duplicates"),
  (acLater, "Read Later", "coffee", "Ctrl+Shift+L", "save offline reading list"), (acLaterList, "Reading List", "book-open", "", "later saved offline"),
  (acAsk, "Ask About This Page", "sparkles", "Ctrl+Shift+K", "ai chatgpt claude summarize"), (acLive, "New Live Folder", "newspaper", "", "rss feed news"),
  (acEasel, "New Easel", "palette", "", "draw sketch whiteboard board"), (acEasels, "Easels", "palette", "", "drawings"),
  (acCapture, "Capture to an Easel", "camera", "", "screenshot draw annotate"), (acSource, "Page Source", "code", "", "html view"),
  (acSpeed, "Speed Test", "gauge", "", "fast slow memory benchmark measure"), (acTips, "Tips and Gestures", "sparkles", "", "help how gestures"),
  (acRecents, "Recent Tabs", "history", "Ctrl+Alt+Tab", "switcher last used switch"), (acTabBack, "Back to the Previous Tab", "undo-2", "Ctrl+Alt+Up", "previous back through tabs"),
  (acTabForward, "Forward to the Next Tab", "corner-down-left", "Ctrl+Alt+Down", "next forward through tabs"), (acUndo, "Undo Sidebar Change", "undo-2", "", "back move close rename"),
  (acAwake, "Awake Tabs", "battery-charging", "", "task manager memory sleep tabs"), (acRules, "Link Rules", "route", "", "air traffic control space routing"),
  (acDevices, "Tabs on Your Other Devices", "smartphone", "", "sync phone tablet handoff send"), (acSendTo, "Send Tab to a Device", "send", "", "sync phone tablet"),
  (acOutline, "Page Outline", "list", "", "outline headings table of contents jump"), (acMarkdown, "Copy Page as Markdown", "clipboard-list", "", "text article"),
  (acLinkMd, "Copy Link as Markdown", "link", "", "url title"), (acPart, "Area Screenshot", "scan", "", "capture crop region screenshot"),
  (acRepair, "Repair This Site", "wrench", "", "fix broken reload reset clear"),
  (acSeen, "Open as Another Browser...", "globe", "", "user agent chrome edge safari firefox identity unsupported not supported browser"), (acDarkSites, "Dark Mode for All Sites", "moon", "", "adaptive night mode force"),
  (acPlaying, "Now Playing", "volume-2", "", "media sound tabs music"), (acPauseAll, "Pause All", "pause", "", "stop media mute sound"),
  (acGiveSpace, "Export This Space...", "share-2", "", "export share space"), (acPasteLinks, "Open Links From the Clipboard", "clipboard-paste", "", "import list urls"),
  (acSelect, "Select Tabs", "check-check", "", "select multiple move close share"), (acDev, "Developer Tools", "code", "", "user scripts terminal command qaws mcp"),
  (acCompact, "Compact Sidebar", "rows-3", "", "compact density"), (acKeepAwake, "Keep This Tab Awake", "coffee", "", "never sleep"), (acHear, "Voice Search", "mic", "", "speak dictate microphone"),
  (acCheckSignIn, "Sign In to This Network", "wifi", "", "captive portal hotel wifi login"),
  (acScan, "Scan a QR Code", "scan-qr-code", "", "camera barcode reader"), (acQr, "Show as QR Code", "qr-code", "", "send to phone page link code"),
  (acHome, "Add to Home Screen", "house-plus", "", "shortcut install web app pwa icon"), (acFilms, "Video on This Device", "monitor-play", "", "drm hdcp widevine codec h264 check test protected film"),
  (acPlaces, "Addresses", "contact", "", "autofill form name phone"),
  (acBring, "Import Passwords...", "key-round", "", "import csv chrome firefox edge bitwarden logins"),
  (acLetters, "Link Letters", "keyboard", "Alt+F", "open links with the keyboard hints vim follow"),
  (acContacts, "Qaws Connections", "network", "", "servers contacts privacy network who"),
  (acReport, "Report a Problem...", "bug", "", "bug issue github feedback diagnostics crash"),
  (acDefault, "Make Qaws the Default Browser", "check", "", ""), (acSettings, "Settings", "settings", "Ctrl+,", "preferences options")]

const PageTools*: seq[tuple[kind: ActKind; name, icon: string]] = @[
  ## Page actions for the site card (the first `CardTools`) and for the toolbar.
  (acReader, "Reader", "book-open"), (acNotes, "Notes", "notebook-pen"), (acLater, "Later", "coffee"), (acAsk, "Ask", "sparkles"),
  (acCapture, "Draw", "pen"), (acPip, "Small Video", "picture-in-picture-2"), (acShot, "Screenshot", "camera"), (acShare, "Share", "share-2"),
  (acFind, "Find", "search"), (acPdf, "PDF", "file-text"), (acPrint, "Print", "printer"), (acSource, "Source", "code"),
  (acOutline, "Outline", "list"), (acPart, "Area", "scan"), (acMarkdown, "Markdown", "clipboard-list"), (acSendTo, "Send", "send"),
  (acQr, "QR Code", "qr-code"), (acHome, "To Home", "house-plus"), (acSplit, "Split View", "columns-2"), (acFull, "Full Screen", "maximize-2"),
  # toolbar only
  (acTranslate, "Translate Page", "languages"), (acDesktop, "Desktop Site", "monitor"), (acSpaces, "All Spaces", "layout-grid")]

const CardTools* = 20

proc openLib*(t: LibTab) =
  if t == ltNotes:
    # notes have their own panel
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
  switchOn*: bool                  ## tab switcher (Ctrl+Tab) is open
  recentAt*: int                   ## selected entry
  switchPressed*: int              ## `ui.now` of the last key press (0 = opened by touch)
  switchHeld*: bool                ## the key came to the app and not to a page, so Ctrl up is seen here
  choosing*: bool                  ## multi-select mode in the sidebar
  chosen*: HashSet[int]
  outlineOn*: bool                 ## page outline is open
  headings*: seq[tuple[text: string; level, at: int]]
  outlineFor*: int
  outlineHere*: int                ## current heading
  repairOn*: bool                  ## the card with fixes for a broken site
  scanOn*: bool                    ## QR scanner is open (codes.nim)
  scanned*: string                 ## scan result
  qrOn*: bool                      ## QR code of the page URL is shown
  filmOn*: bool                    ## "Video on This Device" (films.nim)
  bringOn*: bool                   ## password import from another browser (bring.nim)
  onBring*: proc (event: string; j: JsonNode)
  keptPart*: int                   ## saved form data tab: 0 passwords, 1 addresses
  placesChanged*: bool             ## saved addresses changed, reload the list
  sendAsk*: bool                   ## choose a device to send the tab to
  onGive*: proc (i: int)           ## export a space to a file (moves.nim)
  onLinks*: proc (text: string): int
  onHear*: proc ()

type FilmCheck* = object
  ## Video support of this device (films.nim).
  at*: int                         ## `ui.now` of the check (0 = never)
  told*: bool                      ## the device answered
  codecs*: seq[tuple[name: string; has: int]]    ## 2 hardware, 1 software, 0 not supported
  version*, level*, hdcp*: string
  film*, key*: int                 ## real decode test and DRM key test: 0 pending, 1 works, -1 failed
  filmWhy*, keyWhy*: string

var filmCheck*: FilmCheck

proc switchStep*(d: int) =
  ## Ctrl+Tab: selects the next recent tab while Ctrl is down.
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
  ## Ctrl released: go to the selected tab.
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
  tell2(if n == 0: tr("Nothing is playing") else: trn(n, "{n} tab paused", "{n} tabs paused"))

type Film* = object
  ## Video state of a tab, reported by its page.
  rate*, at*, long*: float
  live*, has*, words*: bool        ## playing live, has subtitles, subtitles on
  since*: int                      ## time of this state
  asked*: int

var
  playingOn*: bool                 ## the list of playing tabs is open
  films*: Table[int, Film]
  owed*: Table[int, proc (j: JsonNode)]   ## callbacks for page answers, used by the `qaws` command

proc filmNow*(id: int): Film =
  ## Last video state of tab `id`, refreshed if it is old.
  if not films.hasKey(id): films[id] = Film(rate: 1)
  if ui.now - films[id].asked > 5000 or films[id].asked == 0:
    films[id].asked = max(1, ui.now)
    tell(id, "tell", """{"t":"film","do":"look"}""")
  films[id]

proc film*(id: int; what = "look"; to = "") =
  ## Controls the video of tab `id`: speed, seek, subtitles.
  tell(id, "tell", $(%*{"t": "film", "do": what, "to": to}))

proc tellDark*() =
  ## Tells `content.js` which light pages to darken.
  ask("inject.set", $(%*{"t": "set", "dark": prefs.darkSites and isDark() and prefs.pageDark != 1, "light": prefs.lightSites, "far": prefs.progress,
                         "shorts": prefs.ytShorts, "next": prefs.ytNext, "talk": prefs.ytTalk, "amp": prefs.ampOff, "meets": prefs.meets}))

proc keepAwake*(id: int) =
  ## Keeps tab `id` always awake, or not.
  withRow(m, id, r):
    r.awake = not r.awake
    tell2(if r.awake: "This tab stays awake" else: "This tab can sleep again")
    changed()

var portalAt = -10_000_000

proc checkSignIn*(asked = false) =
  ## Opens the login page of a public Wi-Fi network. It loads a plain http URL, which the network redirects to its own
  ## page.
  if not asked and ui.now - portalAt < 60_000: return
  portalAt = ui.now
  contacted("portal")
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

const OfTab = {acPin, acFavorite, acDuplicate, acSplit, acSplitDown, acReader, acFind, acDesktop, acTranslate, acPip, acStyle, acBlock,
  acLater, acAsk, acSource, acCapture, acNotes, acOutline, acMarkdown, acPart, acRepair, acSeen, acHome, acQr, acSendTo, acKeepAwake}
  ## Commands for a page that need it in a tab.

proc act*(k: ActKind) =
  ## Runs a command. Commands for a page work on the one in front: a peek becomes a tab first if the command needs one.
  if peeked.open and k in OfTab: keepPeek()
  let a = activeId()
  let p = pageNow()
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
  of acReload: tell(p, "reload", "0")
  of acHardReload: tell(p, "reload", "1")
  of acBack:
    let l = live(p)
    if onTop != pnNone and not peeked.open: onTop = pnNone
    elif l != nil and l.canBack: tell(p, "back")
  of acForward: tell(p, "forward")
  of acSide:
    siteCard = false
    if narrowNow: sideFloat = not sideFloat
    else:
      # toggle the docked sidebar
      prefs.side = not prefs.side
      sideFloat = false
      if not prefs.side and prefs.away == 1 and not prefs.saidSide:
        prefs.saidSide = true
        tell2("Show it again with the button in the top corner, or swipe from the edge", proc () = act(acSide), "Bring Back")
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
      tell2(if isDesktop(a): "Showing the desktop site" elif smallScreen: "Showing the mobile site" else: "Showing the tablet site")
  of acTranslate:
    siteCard = true
    if langs.len == 0: ask("langs")
  of acPip: doPip()
  of acShot: tell(p, "shot")
  of acPdf: tell(p, "pdf", rowTitle(p))
  of acPrint: tell(p, "print", rowTitle(p))
  of acShare:
    if p != 0: discard share(text = rowTitle(p), url = rowUrl(p))
  of acCopy:
    if p != 0: copyLink(p)
  of acStyle: startStyle()
  of acBlock:
    let h = hostOf(rowUrl(a))
    if h.len > 0:
      spare(h, h notin prefs.spared)
      tell2(if h in prefs.spared: tr("Ads are allowed on") & " " & h else: tr("Ads are blocked on") & " " & h)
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
    let i = m.newSpace(tr("Space") & " " & $(m.openSpaces + 1), "circle", HuesOfSpaces[m.openSpaces mod HuesOfSpaces.len])
    goSpace(i)
    spaceEdit = i
  of acNewFolder:
    discard m.addFolder(m.at, tr("New Folder"))
    changed()
  of acClear: clearTabs()
  of acSleepAll:
    let n = freeMemory(panes().toHashSet)
    tell2(if n == 0: tr("All other tabs are asleep already") else: trn(n, "{n} tab put to sleep", "{n} tabs put to sleep"))
  of acDuplicate:
    if a > 0: newTab(rowUrl(a), under = a)
  of acDark:
    prefs.theme = if isDark(): 1 else: 2
    tellEngine(isDark())
    prefsChanged()
  of acFull:
    fullWindow = not fullWindow                  # the frame code hides the system bars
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
      lastFocus = 0                       # release the keyboard focus too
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
    if p != 0:
      putClipboardText("[" & rowTitle(p).multiReplace(("[", "("), ("]", ")")) & "](" & rowUrl(p) & ")")
      tell2("Link copied")
  of acPart:
    if a > 0:
      siteCard = false
      tell(a, "tell", $(%*{"t": "part", "words": tr("Drag to select an area, or tap an element")}))
  of acRepair:
    if a > 0: repairOn = true
  of acLetters:
    if p != 0 and live(p) != nil and live(p).started:
      siteCard = false
      giveKeys(p)
      tell(p, "letters", "1")
  of acContacts: onTop = pnContacts
  of acReport: openReport()
  of acSeen:
    if a > 0: seenOn = true
  of acDarkSites:
    prefs.darkSites = not prefs.darkSites
    prefsChanged()
    tellDark()
    tell2(if prefs.darkSites: "Light sites are shown in dark mode while Qaws is dark" else: "Sites use their own colors")
  of acPlaying: playingOn = true
  of acPauseAll: pauseAll()
  of acGiveSpace:
    if onGive != nil: onGive(m.at)
  of acPasteLinks:
    let n = if onLinks != nil: onLinks(getClipboardText()) else: 0
    if n == 0: tell2("No links on the clipboard") elif n > 1: tell2(trn(n, "{n} link added in a new folder", "{n} links added in a new folder"))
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
      if hasEngine and ask("homes").len == 0: tell2("This home screen does not support shortcuts")
      else: tell(a, "tell", """{"t":"home"}""")
  of acFilms: filmOn = true
  of acBring: bringOn = true
  of acPlaces:
    keptPart = 1
    openLib(ltPasswords)
  of acTop: tell(p, "tell", """{"t":"top"}""")

proc nextTab*(d: int) =
  let l = m.order(m.at)
  if l.len == 0: return
  let i = l.find(activeId())
  show(l[if i < 0: 0 else: floorMod(i + d, l.len)])

proc doKey*(name: string): bool =
  ## Runs a shortcut, from the app or forwarded by a page.
  result = true
  inc keysUsed
  for x in Acts:
    if x.keys == name:
      act(x.kind)
      return
  case name
  of "Ctrl+L", "Ctrl+K":
    let a = activeId()
    if name == "Ctrl+L" and peeked.open: startBar(peeked.url)
    elif name == "Ctrl+L" and a > 0 and onTop == pnNone: startBar(rowUrl(a), a)
    else: startBar()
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
  hushed: Table[string, int]       # muted pages: tab + host, with the reload count at that time
  bombs: Table[int, tuple[times, at: int]]   # dialogs a tab showed right after each other

proc hushKey(id: int): string = $id & " " & hostOf(if id == peeked.id and peeked.open: peeked.url else: rowUrl(id))

proc pesters*(id: int): bool = bombs.getOrDefault(id).times >= 3
  ## True if tab `id` showed three dialogs in a row.

proc answered*(id: int) =
  ## dialog closed: the next one counts if it comes soon
  if bombs.hasKey(id): bombs[id].at = ui.now

proc hush*(id: int) =
  ## Blocks further dialogs of tab `id` until the user reloads it or it goes to another site. The page gets a cancel
  ## answer.
  let l = live(id)
  hushed[hushKey(id)] = if l == nil: 0 else: l.again
  bombs.del id
  for i in countdown(asks.high, 0):
    if asks[i].id > 0 and asks[i].kind in ["alert", "confirm", "text", "leave", "popup", "redirect"] and tabOf(asks[i].j{"k"}.getStr) == id:
      answer(asks[i].id, %*{"ok": asks[i].kind == "leave", "yes": asks[i].kind == "leave"})
      asks.delete(i)
  tell2("Messages of this page are blocked until you reload it")

proc quieted(id: int; kind: string; n: int): bool =
  ## Answers dialog `n` of a muted page automatically.
  if kind notin ["alert", "confirm", "text", "leave", "popup", "redirect"]: return
  let l = if hushed.len > 0: live(id) else: nil
  if l != nil and hushed.getOrDefault(hushKey(id), -1) == l.again:
    # allow leaving, block popups, answer no
    answer(n, %*{"ok": kind != "alert" and kind != "text", "yes": kind == "leave"})
    return true
  if kind in ["alert", "confirm", "text"]:
    let b = bombs.getOrDefault(id)
    bombs[id] = ((if b.times > 0 and ui.now - b.at < 5000: b.times + 1 else: 1), ui.now)

proc shutWindows*() =
  ## Closes every window that shows something of the page in front, when the private space locks.
  closePeek()
  endStyle()
  for x in [addr barOpen, addr siteCard, addr finding, addr outlineOn, addr qrOn, addr partOn, addr repairOn, addr seenOn, addr sendAsk]: x[] = false
  sel.on = false
  if onTop == pnReader: onTop = pnNone
  for i in countdown(asks.high, 0):
    if asks[i].id > 0 and privateRow(tabOf(asks[i].j{"k"}.getStr)):
      answer(asks[i].id, %*{"ok": false})
      asks.delete(i)

proc goBack*(): bool =
  ## Back button: closes the window in front first, in the order they are drawn, then goes back in the page, then to the
  ## opener tab. Returns false if there is nothing left. tests/windows.nim checks it.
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
  elif downsOpen: downsOpen = false
  elif playingOn: playingOn = false
  elif outlineOn: outlineOn = false
  elif spaceEdit >= 0: spaceEdit = -1
  elif peeked.open and not (sel.on and sel.id == peeked.id):
    let p = live(peeked.id)
    if p != nil and p.canBack: tell(peeked.id, "back") else: closePeek()
  elif siteCard: siteCard = false
  elif choosing: (choosing = false; chosen.clear())
  elif extPopup.id != 0:
    closeTab(extPopup.id)
    extPopup = (0, "", 0)
  elif finding:
    finding = false
    tell(a, "find", "", "1")
  elif styleFor.len > 0: endStyle()
  elif ui.focus != 0 and (onTop == pnNote or keyboardRect().h > 0):
    ui.focus = 0                          # leave the text field first, so Back does not close a page while editing a
                                          # note
  elif sel.on:
    sel.on = false
    tell(sel.id, "selection", "UNSELECT")
  elif sideFloat: sideFloat = false
  elif l != nil and l.full and pip.id != a: tell(a, "exitfull")
  elif onTop == pnNote and noteId > 0:
    if beforeKeep != nil: beforeKeep()
    noteId = 0
  elif onTop != pnNone: onTop = pnNone
  elif l != nil and l.canBack: tell(a, "back")
  elif a > 0 and m.find(a).section == scToday and m.cur.today.len > 1: closeRow(a)
  else: result = false

# ---- engine events -------------------------------------------------------------------------------------

proc ours(u: string): bool =
  ## not a web page: error page or about:blank
  u.len == 0 or u.startsWith("data:text/html") or u == "about:blank"

# ---- back and forward list ------------------------------------------------------------------------------

var past: tuple[id, at: int; l: seq[tuple[n: int; title: string]]]

proc lookPast*(id: int) =
  ## History of tab `id`, requested from the engine when the menu opens.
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
  ## Menu with the previous pages, nearest first, then the forward ones.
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
  drawnOnce = false              # a page was drawn since the app started
  fellEarly = 0                  # page crashes before that

proc said(event: string; j: JsonNode) =
  let id = tabOf(j{"k"}.getStr)
  if onTold != nil and onTold(event, id, j): return
  if event == "paint": drawnOnce = true
  if id != 0 and id == ahead.id and event in ["ask", "window", "popup", "leaves", "other", "close", "download", "gone", "select", "menu"]:
    # a preloaded page may not show prompts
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
    # new site: apply its saved zoom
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
  of "trim":
    trimmed = (j{"level"}.getInt, ui.now)
    tendSoon = true
  of "letterless": tell2("Type the letters on a keyboard. Hold Shift to open in the background")
  of "dropped":
    if j{"large"}.getBool: tell2("These files are too large to drop. Use the upload button of the page")
    elif j{"bad"}.getBool: tell2("The files could not be read")
    elif j{"no"}.getBool: tell2("This place does not take files")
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
      # streaming service that does not work in this browser: explain it once per attempt
      let k = j{"site"}.getStr & j{"code"}.getStr & $isDesktop(id)
      if k notin refusedSaid and id == activeId():
        refusedSaid.incl k
        asks.add Asked(kind: "refused", j: j, at: ui.now, text: $id)
    of "nofilm":
      # DRM video failed to play: explain it once per site
      let site = siteOf(hostOf(rowUrl(id)))
      let k = "nofilm " & site
      if k notin refusedSaid and id == activeId() and prefs.drm and site != "netflix.com":
        refusedSaid.incl k
        asks.add Asked(kind: "nofilm", j: j, at: ui.now, text: $id)
    of "home":
      if id == activeId(): asks.add Asked(kind: "home", j: j, at: ui.now, text: j{"name"}.getStr, text2: rowUrl(id))
    of "unliked":
      # page rejects this browser: suggest another user agent once
      let k = "unliked " & siteOf(hostOf(rowUrl(id)))
      if k notin refusedSaid and id == activeId() and seenWhat(hostOf(rowUrl(id))) == SeenOwn:
        refusedSaid.incl k
        asks.add Asked(kind: "unliked", j: j, at: ui.now, text: $id)
    of "typed":
      if live(id) != nil: live(id).typed = j{"on"}.getBool
    of "silent":
      # this page runs no scripts, for example an error page or a PDF file
      let what = j{"text"}.getStr
      if what == "reader" and laterFor == id: laterFor = 0
      elif what == "reader" and onTop == pnReader: onTop = pnNone
      if what == "outline": outlineOn = false
      if what == "zap": zapping = false
      tell2(if what in ["reader", "outline", "markdown"]: "No article found on this page" else: "This does not work on this page")
    of "reader":
      if laterFor == id:
        laterFor = 0
        keepLater(id, j)
      elif onTop == pnReader:
        reader = ReaderPage(title: j{"title"}.getStr, by: j{"by"}.getStr, site: j{"site"}.getStr, html: j{"html"}.getStr,
                            words: j{"words"}.getInt, rtl: j{"rtl"}.getBool, url: rowUrl(id))
        if reader.html.len < 200:
          onTop = pnNone
          tell2("No article found on this page")
    of "popped":
      if j{"ok"}.getBool: popped(id, j{"w"}.getInt, j{"h"}.getInt, j{"auto"}.getBool)
      else:
        popAsked = (0, 0)
        if not j{"auto"}.getBool: tell2("No video found on this page")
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
    of "letters":
      # Shift with the last letter: open the link in the background
      let u = j{"href"}.getStr
      if u.startsWith("http://") or u.startsWith("https://"):
        newTab(u, front = false, under = max(0, id))
        tell2("Opened in the background")
      elif j{"none"}.getBool: tell2("Nothing to open on this page")
    of "markdown":
      let t = j{"text"}.getStr
      if t.len > 400_000:
        # Android's clipboard limit, it fails silently above it
        tell2("This page is too long for the clipboard")
      elif t.len > 0:
        putClipboardText(t)
        tell2("Page copied as Markdown")
      else: tell2("No text on this page")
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
      # screenshot of the selected area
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
    # pull to refresh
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
    # window.open: new session in a tab next to the opener
    let key = j{"key"}.getStr
    let u = j{"url"}.getStr
    let sp = if id > 0: m.find(id).space else: m.at
    var desk = computerNow()
    withRow(m, id, r): desk = r.desktop
    if id == peeked.id and peeked.open:
      # from a peek: make it a tab
      let n = m.addTab(u, space = m.at)
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      keepsPicture(n)
      show(n)
    else:
      let n = m.addTab(u, space = (if sp >= 0: sp else: m.at), front = true, under = max(0, id))
      # A PDF sent as a download opens in its own window, so close the empty tab that only started it.
      let o = live(id)
      let empty = o != nil and o.url in ["", "about:blank"] and rowUrl(id) notin ["", "about:blank"] and not o.canBack and
                  m.find(id).section == scToday
      if id > 0 and not empty: openers[n] = id
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      keepsPicture(n)
      show(n)
      if empty: emptied[n] = id        # wait until the new window has it, the tab is still loading it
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
  of "noapp": tell2("No app can open this")
  of "toobig":
    # large image: its own app shows it better
    if id > 0:
      closeRow(id, quiet = true, kept = false)
    ask("dl.open", j{"url"}.getStr, "", "")
  of "menu":
    pageMenu = MenuOn(id: id, x: j{"x"}.getInt, y: j{"y"}.getInt, kind: j{"type"}.getInt, link: j{"link"}.getStr,
                      text: j{"text"}.getStr, src: j{"src"}.getStr, alt: j{"alt"}.getStr)
  of "select":
    var c: seq[string]
    for x in j{"can"}.getElems: c.add x.getStr
    # only a cursor, nothing selected: no toolbar
    sel = Sel(on: c.len > 0 and (j{"text"}.getStr.len > 0 or "PASTE" in c or "COPY" in c), id: id, r: rect(j{"x"}.getInt, j{"y"}.getInt, j{"w"}.getInt, j{"h"}.getInt), text: j{"text"}.getStr,
              can: c, editable: (j{"flags"}.getInt and 2) != 0)
  of "pressed":
    # Touches in a split go directly to the engine, so it reports which pane is active.
    if id != activeId() and id in panes():
      m.cur.active = id
      lastFocus = id
      changed()
  of "unselect":
    # finger on the toolbar: keep it until the finger is up, or the press is lost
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
      # show the login offer, unless the user closed it on this page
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
    # The engine dismisses and shows its offer again for every typed letter. Wait a moment so the bar does not flicker.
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
    if pip.id == id and id != 0:                       # new page: its video is gone
      layOver(id, false)
      pip = (0, 0, 0)
  of "slow":
    # script hang: continue, unless the user chose to stop it
    let n = j{"id"}.getInt
    if id notin panes(): answer(n, %*{"ok": false})
    else:
      busyAsks.add (n, ui.now)
      tell2("This page is not responding", proc () = answer(n, %*{"ok": true}), "Stop It")
  of "gone":
    if pip.id == id:
      layOver(id, false)
      pip = (0, 0, 0)
    # no page was ever drawn and two crashed: isolated processes do not work on this device
    if not drawnOnce and prefs.locked and j{"how"}.getStr == "crash":
      inc fellEarly
      if fellEarly == 2:
        prefs.locked = false
        prefsChanged()
        tell2("Isolated processes do not work on this device. Qaws uses normal ones after a restart")
        return
    # The page process was killed or crashed. A hidden tab just becomes a sleeping tab. A visible one is reloaded at the
    # same position, unless it crashed twice within a minute. Then it waits for the user.
    let l = live(id)
    if l != nil:
      let again = l.fellAt > 0 and ui.now - l.fellAt < 60_000
      l.fellAt = max(1, ui.now)
      if id notin panes() and id != peeked.id: l.gone = false
      elif not again:
        l.gone = false
        if j{"how"}.getStr == "crash": tell2("This page crashed and was reloaded")
      ui.redraw = true
  of "filed":
    # the tab only started a download, so close it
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
      downs.insert(Down(id: n, at: ui.now, since: ui.now, private: (if activeId() == 0 or peeked.open: m.cur.private else: privateRow(activeId()))), 0)
      at = 0
      if had >= 0: tell2("You already have this file. Downloading it again", proc () = onOpenDown(old), "Open It")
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
    elif d.state == "failed": tell2(tr("Download failed:") & " " & d.name, proc () = openLib(ltDownloads), "Show")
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
  of "nofolder": tell2("No file manager can open the folder")
  of "installthere": tell2("Open the file in your Downloads folder to install it")
  of "allowinstall": tell2("Allow Qaws to install apps, then tap the file again")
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
    # back online: reload pages that failed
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
    # Add-ons need their own process, which is set when the engine starts.
    if prefs.addonsIn != (addons.len > 0):
      prefs.addonsIn = addons.len > 0
      prefsChanged()
      tellEngine(isDark())
  of "addon":
    case j{"did"}.getStr
    of "in": 
      if j{"name"}.getStr != "Qaws": tell2(j{"name"}.getStr & " " & tr("is installed"))
    of "out": tell2(j{"name"}.getStr & " " & tr("was removed"))
    of "updated": tell2(j{"name"}.getStr & " " & tr("was updated"))
    of "newest": tell2("Already up to date")
    of "stopped": tell2("Add-ons stopped working", proc () = ask("ext.restart"), "Restart")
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
    if s.len > 0: tell2(tr("Password saved for") & " " & hostOf(s))
  of "places":
    placesChanged = true
    if j{"saved"}.getBool: tell2("Address saved")
  of "homeput":
    if not j{"ok"}.getBool: tell2("This home screen does not support shortcuts")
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
    if n > 0:
      if j{"private"}.getBool: discard notify(tr("Private page"), "", tag = "web:" & $n)
      else: discard notify(j{"title"}.getStr, j{"text"}.getStr & "\n" & hostOf(j{"from"}.getStr), tag = "web:" & $n)
  of "cleared": tell2("Cleared")
  of "back":
    if j{"t"}.getStr == "hosts": sendHosts()
    elif j{"t"}.getStr == "named": reloadNamed()
    elif j{"t"}.getStr == "tried":
      let ok = if j{"ok"}.getBool: 1 else: -1
      if j{"what"}.getStr == "film": (filmCheck.film = ok; filmCheck.filmWhy = j{"why"}.getStr)
      else: (filmCheck.key = ok; filmCheck.keyWhy = j{"why"}.getStr)
    elif j{"t"}.getStr == "icon": keepIcon(j{"u"}.getStr, "", j{"data"}.getStr)
    elif j{"t"}.getStr == "badrules": troubles.add "rules: " & j{"why"}.getStr
    elif j{"t"}.getStr == "badstyle": troubles.add "style: " & j{"why"}.getStr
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

# ---- media ---------------------------------------------------------------------------------------------

proc playing*(): int =
  ## Tab that is playing or played last (0 = none).
  for id, l in lives:
    if l.media.playing: return id
  for id, l in lives:
    if l.media.here and l.media.title.len > 0: return id

proc tellMedia*() =
  ## Updates the media notification and headset controls.
  let id = playing()
  if id == 0:
    if mediaTold.len > 0:
      mediaTold = ""
      endNowPlaying()
    return
  let l = live(id)
  mediaTold = l.key
  var at = l.media.at + (if l.media.playing: float(ui.now - l.media.since) / 1000 else: 0)
  # looping sound: keep the position below the length, or it updates every frame
  if l.media.duration > 0: at = min(at, l.media.duration)
  # Android shows this on the lock screen, so a private page gives no title, site or picture
  let hidden = privateRow(id)
  setNowPlaying(NowPlaying(title: (if hidden: tr("Private page") elif l.media.title.len > 0: l.media.title else: rowTitle(id)),
    artist: (if hidden: "" elif l.media.artist.len > 0: l.media.artist else: hostOf(rowUrl(id))),
    album: (if hidden: "" else: l.media.album), artPath: (if hidden: "" else: l.media.art),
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

# ---- timers --------------------------------------------------------------------------------------------

var
  tendedAt = 0
  sweptAt = -10_000_000
  powerAt = -10_000_000

proc powerTend() =
  ## every 30 seconds: under 20% and not charging
  if ui.now - powerAt >= 30_000:
    powerAt = ui.now
    if prefs.saver != 0: chargeCame = true
    else:
      when defined(android): ask("battery")      # the answer comes as an event
      else:
        charge = battery()
        chargeCame = true
  if not chargeCame: return
  chargeCame = false
  let now = prefs.saver == 1 or (prefs.saver == 0 and charge.level in 1 .. 20 and not charge.charging)
  if now == lowPower: return
  lowPower = now
  tellEngine(isDark())
  if now and prefs.saver == 0: tell2("Battery saver is on. Qaws does less in the background")

proc awakeMost*(): int =
  ## Max awake tabs: from the settings or the device memory.
  if lowPower: return 3
  if prefs.awake > 0: return prefs.awake
  let gb = int(deviceMemory() div (1024 * 1024 * 1024))
  if gb <= 0: 6 else: clamp(gb, 3, 14)

proc sleepAuto*(): int =
  ## Minutes before a hidden tab sleeps, based on device memory. With 12 GB tabs can stay awake for long.
  let gb = float(deviceMemory()) / 1_000_000_000
  if gb >= 10: 60 elif gb >= 7: 30 elif gb >= 5: 15 elif gb >= 3.5: 10 else: 5

proc easeMemory() =
  ## Gives memory back step by step, before Android closes page processes or the whole app.
  let n = memoryNumbers()
  let signal = if trimmed.level > 0 and ui.now - trimmed.at < TrimMost: trimmed.level else: 0
  # Not the kit's `memoryPressure`: after any signal from Android it says critical for ten seconds, also with half of the
  # memory free, and all hidden tabs had to load again.
  let now = stepOf(n.free, n.device, signal)
  if now >= memStep: memCalm = ui.now
  let step = settled(now, memStep, ui.now - memCalm)
  if (step >= msEase) != (memStep >= msEase): ask("ease", if step >= msEase: "1" else: "0")
  memStep = step
  if step == msFine: return
  dropAhead()
  let shown = panes()
  var hidden: seq[HiddenTab]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing and not l.loading and
       not staysAwake(id, l): hidden.add (l.shownAt, id)          # if it gets worse, Android closes those processes
  for id in giveBack(step, hidden):
    keepState(id)
    sleepTab(id)
    whySlept[id] = "Memory was freed"
  if step >= msLow and hidden.len > 1: wakeIn(5200)          # the next one in a few seconds

proc tend*() =
  ## Runs every few seconds: puts old hidden tabs to sleep, and gives memory back when it gets short. Twice an hour it
  ## archives today's old tabs.
  if ui.now - tendedAt < 5000 and not tendSoon: return
  tendSoon = false
  tendedAt = ui.now
  wakeIn(30_000)
  powerTend()
  reloadNamed(late = true)
  syncTend()
  let shown = panes().toHashSet
  easeMemory()
  var awake: seq[(int, int)]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing and not l.loading:
      if not staysAwake(id, l): awake.add (l.shownAt, id)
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
      whySlept[which] = "Too many awake tabs"
  # refresh live folders every 30 minutes, one at a time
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
