## What can be done, by whatever asked for it -- a press, a key, the command bar, a page, an add-on:
## tabs opened and closed, spaces, splits, the peek, the reader; and what the engine says taken in.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, tables, strutils, times, sets, hashes, math, os, uri, algorithm]
import retroui, retroui/[jobs, system, device, allow, mediasession, memwatch, notify]
import model, omni, engine, state, look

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
  onShape*: proc (dpi: int) {.nimcall.}   ## the screen is another one, or set larger or smaller
  noteCame: bool                   ## (the notes were beside the page, until there was no room)
  siteCard*: bool                  ## the site's own card (its lock, its settings)
  spaceCame*: int                  ## (`ui.now` the space on the screen was gone to)
  pull*: tuple[id, by: int; go: bool]   ## the page drawn down at its top, how far (the screen's pixels); far enough

proc odd(): int =
  dec nextOdd
  nextOdd

proc tell2*(text: string; undo: proc () = nil; name = "Undo") =
  ## Said at the foot of the window for a while, with what can be done about it.
  toastText = tr(text)
  toastUndo = undo
  toastDo = name
  toastTill = ui.now + (if undo != nil: 6000 else: 3200)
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
  w.i >= 0 and w.section != scFavorites and m.spaces[w.space].private

proc spaceOf(id: int): int =
  let w = m.find(id)
  if w.i < 0 or w.section == scFavorites: m.at else: w.space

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
            shield = hostOf(u) notin prefs.spared, zoom = (if r.zoom > 0: r.zoom else: 100), state = st,
            picture = pictureFor(id, s.private))
    if not s.private: undress(id)

proc bring(id: int; there = false) =
  ## Tab `id` woken if it sleeps, its picture over it till it is there. `there`: it is on the screen already.
  let up = live(id)
  if up != nil and up.started and not up.asleep:
    lookAt(id, there)
    if not there and up.painted and not privateRow(id): undress(id)
  else:
    wake(id)
    lookAt(id, false)

proc keepsPicture(id: int) =
  ## (a tab the engine made itself: its page is kept as it looks too)
  let f = pictureFor(id, privateRow(id))
  if f.len > 0: tell(id, "picture", f)

proc endPip*() =
  ## The video back in its page.
  if pip.id == 0: return
  layOver(pip.id, false)
  tell(pip.id, "pop", "0")
  pip = (0, 0, 0)
  ui.redraw = true

proc show*(id: int) =
  ## Tab `id` on the screen.
  if id <= 0: return
  let onScreen = onTop == pnNone and id in panes()
  let w = m.find(id)
  if w.i < 0: return
  # (a video that plays goes on in the small window as its tab is left; back in its tab, it is the page's)
  let was = activeId()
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
    if x.url.startsWith("http"): visited(r.url, r.title)
  tell(id, "picture", pictureFor(id, false))
  tell(id, "tell", """{"t":"look"}""")
  true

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

proc closeRow*(id: int; quiet = false) =
  ## Tab `id` closed (a pinned one let go of, its row kept).
  let w = m.find(id)
  if w.i < 0: return
  let today = w.section == scToday
  if pip.id == id: pip = (0, 0, 0)
  let back = if activeId() == id: openers.getOrDefault(id) else: 0
  openers.del id
  closeTab(id)
  forgetState(id)
  m.close(id)
  # (a tab a link or a page opened: back to where it came from)
  if back > 0 and m.find(back).i >= 0 and (m.find(back).section == scFavorites or m.find(back).space == m.at): show(back)
  elif activeId() > 0: wake(activeId())
  if today and not quiet and not m.spaces[w.space].private and m.archive.len > 0:
    tell2("Tab closed", proc () =
      if m.archive.len > 0: show(m.restore(0)))
  changed()

proc reopen*() =
  ## The tab closed last, back.
  for i in 0 ..< m.archive.len:
    if not m.archive[i].auto:
      show(m.restore(i))
      return
  tell2("Nothing was closed")

proc dropRow*(id: int) =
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
  if w.section == scToday: m.move(id, scPinned, w.space, m.spaces[w.space].pinned.len)
  else: m.move(id, scToday, m.at, 0)
  tell(id, "holdout", (if w.section == scToday and prefs.peek: siteOf(hostOf(rowUrl(id))) else: ""))
  changed()

proc favorite*(id: int) =
  let w = m.find(id)
  if w.i < 0: return
  if w.section == scFavorites: m.move(id, scPinned, m.at, 0)
  else: m.move(id, scFavorites, m.at, m.favs.len)
  changed()

proc goSpace*(i: int) =
  ## Another space on the screen, at the tab it was left at.
  if i notin 0 .. m.spaces.high or i == m.at: return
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
  let s = if space >= 0: space else: m.at
  let u = peeked.url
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

proc openLink*(url: string; quick = false) =
  ## A link from outside the pages: to the space its site is kept in, else where the person wants
  ## other apps' links.
  let u = toUrl(url)
  let r = m.spaceFor(hostOf(u))
  if r >= 0:
    m.at = r
    newTab(u, space = r)
  elif quick and prefs.links == 0: openPeek(u, quick = true)
  else: newTab(u)

proc startBar*(text = ""; forTab = 0) =
  barOpen = true
  barFresh = true
  barText = text
  barFor = forTab
  sideFloat = false
  sel.on = false
  takeKeys()

var
  refusedSaid: HashSet[string]
  easelAt*: int = -1               ## the easel open (its index)
  easelPicture*: string            ## a picture to be put on it as it opens
  captureAsked*: bool              ## a picture of the page was asked for, to draw on
  liveAsk*: bool                   ## the address of a new live folder is being asked for
  iconFor*: int                    ## the row whose icon is being chosen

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

proc zoomBy*(d: int; exact = 0) =
  let a = activeId()
  withRow(m, a, r):
    let z0 = if r.zoom > 0: r.zoom else: 100
    let z = if exact > 0: exact else: clamp(((z0 + 5) div 10) * 10 + d, 30, 300)
    r.zoom = z
    tell(a, "set", "zoom", $(z / 100))
    tell2(tr("Zoom") & " " & $z & "%")
    changed()

proc setDesktop*(id: int; on: bool) =
  ## The site on tab `id` told this is a computer, or a tablet: now and from now on.
  let h = hostOf(rowUrl(id))
  if h.len == 0: return
  setAsComputer(h, on)
  prefsChanged()
  tellEngine(isDark())
  tell(id, "set", "desktop", if on: "1" else: "0")

proc isDesktop*(id: int): bool = asComputer(hostOf(rowUrl(id)))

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
    if x.url == rowUrl(a):
      tell2("It is in your reading list already")
      return
  laterFor = a
  tell(a, "tell", """{"t":"reader"}""")

proc keepLater(id: int; j: JsonNode) =
  let html = j{"html"}.getStr
  let e = Later(id: m.newId, url: rowUrl(id), title: j{"title"}.getStr, site: j{"site"}.getStr, words: (if html.len < 200: 0 else: j{"words"}.getInt),
                at: nowSec(), rtl: j{"rtl"}.getBool)
  if html.len >= 200:
    let f = laterFile(e.id)
    discard job(proc (): bool {.gcsafe.} =
      try: keep(f, html)
      except CatchableError: discard
      true)
  m.later.insert(e, 0)
  changed()
  tell2("Kept to read later", proc () = (onTop = pnLibrary; libTab = ltLater), "Show")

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
  j = job(proc (): HttpResponse {.gcsafe.} =
      try: httpRequest("GET", at, timeoutSec = 15) except CatchableError: HttpResponse(),
    onDone = proc () =
      feedsAsked.excl folder
      if not m.has(folder): return
      let items = if j.value.status == 200: feedOf(j.value.body, 12) else: @[]
      if items.len > 0:
        for id in m.fill(folder, items):
          closeTab(id)
          forgetState(id)
        withRow(m, folder, r):
          r.feed = at
          r.fed = nowSec()
        changed()
      elif tries == 0 and j.value.status == 200 and feedIn(j.value.body, at).len > 0: refreshFeed(folder, feedIn(j.value.body, at), 1)
      else:
        withRow(m, folder, r):
          if r.fed == 0: tell2("No feed was found at that address")
          r.fed = nowSec())

proc newLive*(address: string) =
  ## A live folder: the newest pages of a site, always there.
  let u = toUrl(address)
  if hostOf(u).len == 0: return
  let id = m.addFolder(m.at, siteOf(hostOf(u)))
  withRow(m, id, r):
    r.feed = u
    r.open = true
  changed()
  refreshFeed(id)

proc tidyTabs*() =
  ## Today's tabs put by their sites, the ones open twice closed.
  let was = m.cur.today
  let (same) = m.tidy(m.at)
  for id in same: closeRow(id, quiet = true)
  changed()
  let sp = m.cur.id
  tell2(if same.len > 0: trn(same.len, "Tidy. {n} tab open twice closed", "Tidy. {n} tabs open twice closed") else: tr("Tidy: each site's tabs together"), proc () =
    for i in 0 ..< m.spaces.len:
      if m.spaces[i].id == sp and same.len == 0: m.spaces[i].today = was
    for k in 0 ..< same.len:
      if m.archive.len > 0: discard m.restore(0)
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
  let ids = m.clearToday(m.at)
  if ids.len == 0: return
  for id in ids:
    closeTab(id)
    forgetState(id)
  let n = ids.len
  tell2(trn(n, "{n} tab archived", "{n} tabs archived"), proc () =
    let shown = activeId()
    for k in 0 ..< n:
      if m.archive.len > 0: discard m.restore(0)
    if shown > 0: m.cur.active = shown)
  changed()

proc freeMemory*(but: HashSet[int]): int {.discardable.} =
  ## Every tab out of sight that plays nothing put to sleep.
  var l: seq[int]
  for id, x in lives:
    if id > 0 and x.started and not x.asleep and id notin but and not x.media.playing: l.add id
  for id in l:
    keepState(id)
    sleepTab(id)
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
    keepState(awake[i][1])
    sleepTab(awake[i][1])

# ---- the actions, by name ---------------------------------------------------------------------------

type ActKind* = enum
  acNewTab, acPrivate, acReopen, acClose, acPin, acFavorite, acReload, acHardReload, acBack, acForward, acSide, acSplit,
  acSplitDown, acUnsplit, acReader, acFind, acDesktop, acTranslate, acPip, acShot, acPdf, acPrint, acShare, acCopy, acStyle,
  acBlock, acArchive, acHistory, acDownloads, acNotes, acNewNote, acAddons, acGetAddons, acSettings, acNewSpace, acNewFolder,
  acClear, acSleepAll, acDuplicate, acDark, acFull, acZoomIn, acZoomOut, acZoomReset, acPasswords, acDefault, acTop,
  acLater, acLaterList, acAsk, acTidy, acSpaces, acEasel, acEasels, acLive, acSource, acCapture, acSpeed, acTips, acNextPane

type Act* = tuple[kind: ActKind, name, icon, keys, also: string]

const Acts*: seq[Act] = @[
  (acNewTab, "New Tab", "plus", "Ctrl+T", "open"), (acPrivate, "New Private Tab", "venetian-mask", "Ctrl+Shift+N", "incognito"),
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
  (acDefault, "Make Qaws the Default Browser", "check", "", ""), (acSettings, "Settings", "settings", "Ctrl+,", "preferences options")]

const PageTools*: seq[tuple[kind: ActKind; name, icon: string]] = @[
  ## What can be done with a page, a press each: the site card's tiles, and what the person may keep at hand.
  (acReader, "Reader", "book-open"), (acNotes, "Notes", "notebook-pen"), (acLater, "Later", "coffee"), (acAsk, "Ask", "sparkles"),
  (acCapture, "Draw", "pen"), (acPip, "Small Video", "picture-in-picture-2"), (acShot, "Picture", "camera"), (acShare, "Share", "share-2"),
  (acFind, "Find", "search"), (acPdf, "PDF", "file-text"), (acPrint, "Print", "printer"), (acSource, "Source", "code"),
  # (these for the buttons at hand alone)
  (acTranslate, "Translate Page", "languages"), (acSplit, "Split View", "columns-2"), (acDesktop, "Desktop Site", "monitor"), (acSpaces, "Every Space", "layout-grid")]

proc openLib*(t: LibTab) =
  if t == ltNotes:
    # (the notes have a page of their own)
    noteSide = false
    noteId = 0
    onTop = pnNote
    return
  libTab = t
  onTop = pnLibrary
  sideFloat = false

var fullWindow*: bool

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
  of acPasswords: openLib(ltPasswords)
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
  of "Ctrl+Tab": nextTab(1)
  of "Ctrl+Shift+Tab": nextTab(-1)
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

proc goBack*(): bool =
  ## The system's Back: what is open over the page closed first, then the page before, then the tab
  ## this one came from. False when there is nowhere left to go.
  result = true
  let a = activeId()
  let l = live(a)
  if barOpen: barOpen = false
  elif asks.len > 0:
    let q = asks[0]
    if q.id > 0: answer(q.id, %*{"ok": false})
    asks.delete(0)
  elif siteCard: siteCard = false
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

var mediaTold = ""

proc said(event: string; j: JsonNode) =
  let id = tabOf(j{"k"}.getStr)
  if onTold != nil and onTold(event, id, j): return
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
    if u notin ["", "about:blank"] and emptied.hasKey(id):
      let e = emptied[id]
      emptied.del id
      let o = live(e)
      if o != nil and o.url in ["", "about:blank"] and not o.canBack:
        let was = m.archive.len
        closeRow(e, quiet = true)
        if m.archive.len > was: m.archive.delete(0)
  of "title":
    let t = j{"title"}.getStr
    if id == peeked.id and peeked.open: peeked.title = t
    withRow(m, id, r):
      if t.len > 0 and r.title != t and not ours(r.url):
        r.title = t
        changed()
      if t.len > 0 and not privateRow(id): visited(r.url, t)
  of "stop":
    withRow(m, id, r):
      if not privateRow(id):
        if not ours(r.url): visited(r.url, r.title)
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
    if onShape != nil: onShape(j{"dpi"}.getInt)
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
      let was = m.archive.len
      closeRow(id, quiet = true)
      if m.archive.len > was: m.archive.delete(0)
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
      if id in offerShut or (id notin panes() and id != peeked.id) or j{"users"}.len == 0: answer(j{"id"}.getInt, %*{"ok": false})
      else:
        var l: seq[string]
        for u in j{"users"}.getElems: l.add u.getStr
        if offer.on and offer.goneAt == 0 and offer.id != j{"id"}.getInt: answer(offer.id, %*{"ok": false})
        offer = Offer(on: true, id: j{"id"}.getInt, tab: id, users: l, at: (if offer.on and offer.tab == id: offer.at else: ui.now))
    of "savelogin":
      if hostOf(j{"from"}.getStr) in prefs.neverKeep: answer(j{"id"}.getInt, %*{"ok": false})
      else: asks.add Asked(id: j{"id"}.getInt, kind: "savelogin", j: j, text: j{"user"}.getStr, at: ui.now)
    else: asks.add Asked(id: j{"id"}.getInt, kind: j{"kind"}.getStr, j: j, text: j{"value"}.getStr(j{"user"}.getStr), at: ui.now)
  of "unask":
    # (each letter typed makes the engine take its offer back and make it anew: it stands a moment, not to blink)
    if offer.on and offer.id == j{"id"}.getInt: offer.goneAt = ui.now
    for i in 0 ..< asks.len:
      if asks[i].id == j{"id"}.getInt:
        asks.delete(i)
        break
  of "key": discard doKey(j{"name"}.getStr)
  of "start":
    let shut = offerShut.find(id)
    if shut >= 0: offerShut.del(shut)
    if offer.on and offer.tab == id: offer.on = false
    if pip.id == id and id != 0:                       # (a new page: its video went with the old)
      layOver(id, false)
      pip = (0, 0, 0)
  of "gone":
    if pip.id == id:
      layOver(id, false)
      pip = (0, 0, 0)
    if id == activeId(): tell2("This page stopped working")
  of "filed":
    # (a tab opened for what turned out to be a file: there is no page in it, and it goes)
    let l = live(id)
    if l != nil and l.url in ["", "about:blank"] and m.find(id).section == scToday and not l.canBack:
      let was = m.archive.len
      closeRow(id, quiet = true)
      if m.archive.len > was: m.archive.delete(0)
  of "download":
    let n = j{"id"}.getInt
    var at = -1
    for i in 0 ..< downs.len:
      if downs[i].id == n: at = i
    if at < 0:
      downs.insert(Down(id: n, at: ui.now, since: ui.now, private: privateRow(activeId())), 0)
      at = 0
      tell2(tr("Downloading") & " " & j{"name"}.getStr, proc () = openLib(ltDownloads), "Show")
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
  of "notify":
    let n = j{"id"}.getInt
    if n > 0: discard notify(j{"title"}.getStr, j{"text"}.getStr & "\n" & hostOf(j{"from"}.getStr), tag = "web:" & $n)
  of "cleared": tell2("Cleared")
  of "back":
    if j{"t"}.getStr == "hosts": sendHosts()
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

proc awakeMost*(): int =
  ## How many tabs may be awake: what the person said, else by the device's memory.
  if prefs.awake > 0: return prefs.awake
  let gb = int(deviceMemory() div (1024 * 1024 * 1024))
  if gb <= 0: 6 else: clamp(gb, 3, 14)

proc tend*() =
  ## Every few seconds: tabs long out of sight put to sleep, the oldest awake when there are too many,
  ## all of them when the device is short of memory; twice an hour today's old ones archived.
  if ui.now - tendedAt < 5000: return
  tendedAt = ui.now
  wakeIn(30_000)
  let shown = panes().toHashSet
  if memoryPressure() == mpCritical:
    freeMemory(shown)
    return
  var awake: seq[(int, int)]
  for id, l in lives:
    if id > 0 and l.started and not l.asleep and id notin shown and not l.media.playing and not l.loading: awake.add (l.shownAt, id)
  for (at, id) in awake:
    if prefs.sleep > 0 and ui.now - at > prefs.sleep * 60_000:
      keepState(id)
      sleepTab(id)
  let most = awakeMost()
  if awake.len + shown.len > most:
    var oldest = high(int)
    var which = 0
    for (at, id) in awake:
      if at < oldest: (oldest, which) = (at, id)
    if which != 0:
      keepState(which)
      sleepTab(which)
  # (live folders: every half an hour, one at a time)
  if feedsAsked.len == 0 and not ui.paused:
    let t = nowSec()
    for s in m.spaces:
      for r in s.pinned:
        if r.folder and r.feed.len > 0 and t - r.fed > 1800 and feedsAsked.len == 0: refreshFeed(r.id)
  if ui.now - sweptAt > 1_800_000:
    sweptAt = ui.now
    var busy: HashSet[int]
    for id, l in lives:
      if l.media.playing: busy.incl id
    let before = m.archive.len
    if m.sweep(int64(prefs.archive) * 3600, busy) > 0:
      for i in 0 ..< min(m.archive.len, max(0, m.archive.len - before)):
        closeTab(m.archive[i].row.id)
        forgetState(m.archive[i].row.id)
      changed()
