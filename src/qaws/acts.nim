## What can be done, by whatever asked for it -- a press, a key, the command bar, a page, an add-on:
## tabs opened and closed, spaces, splits, the peek, the reader; and what the engine says taken in.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, tables, strutils, times, sets, hashes, math]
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
  ReaderPage* = object
    title*, by*, site*, html*, url*: string
    words*: int
    rtl*, busy*: bool

var
  peeked*: Peek
  pageMenu*: MenuOn                ## the page's menu asked for (a link's, a picture's)
  sel*: Sel                        ## words chosen in a page
  reader*: ReaderPage
  extPopup*: tuple[id: int, ext: string, at: int]     ## an add-on's popup (id under 0; 0: none)
  pip*: tuple[id: int, w, h: int]  ## the tab whose video is in the small window, and its shape (id 0: none)
  pipR*: Rect
  popAsked*: tuple[id, at: int]    ## a tab asked for its video, not yet answered: kept on the screen till then
  showWait: tuple[id, at: int]     ## the tab to be shown once it has
  finding*: bool
  findText*: string
  barOpen*: bool                   ## the command bar
  barText*: string
  barFor*: int                     ## it changes this tab's address (0: a new tab)
  barFresh*: bool
  welcomeAt*: int
  styleFor*: string                ## the site whose own style is being made ("": none)
  zapping*: bool
  noteAt*: int = -1                ## the note open (its index)
  spaceEdit*: int = -1             ## the space whose name and color are being changed
  toastUndo*: proc ()              ## what "Undo" does, while its toast shows
  toastText*: string
  toastTill*: int
  toastDo*: string
  langs*: seq[(string, string)]
  nextOdd = 0                      ## (numbers for tabs that are no row's: under 0)
  quickLinks*: seq[string]
  closedStack*: seq[int]           ## (the archive's newest are the last closed)
  openers: Table[int, int]         ## the tab each one came out of: closed, it is shown again
  textFor*: int
  sideFloat*: bool                 ## the sidebar over the page, while it is away
  narrowNow*: bool                 ## no room for the sidebar beside the page
  siteCard*: bool                  ## the site's own card (its lock, its settings)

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
            shield = hostOf(u) notin prefs.spared, zoom = (if r.zoom > 0: r.zoom else: 100), state = st)

proc endPip*() =
  ## The video back in its page.
  if pip.id == 0: return
  tell(pip.id, "pop", "0")
  pip = (0, 0, 0)
  ui.redraw = true

const PopWait = when defined(qawsLog): 25_000 else: 450
  ## How long a tab's video is waited for before the tab is left (ms; an emulator is slow).

proc show*(id: int; now = false) =
  ## Tab `id` on the screen.
  if id <= 0: return
  let w = m.find(id)
  if w.i < 0: return
  let was = activeId()
  if was != id and not now:
    # (a video that plays goes on in the small window as its tab is left: it is asked first -- the
    # engine gives it only to the tab in front --, the tab left as it is given, a blink later)
    if showWait.id != 0:
      showWait.id = id
      return
    let l = live(was)
    if was > 0 and id notin panes() and pip.id == 0 and prefs.follow and l != nil and l.media.playing and not l.full and onTop == pnNone:
      popAsked = (was, ui.now)
      showWait = (id, ui.now)
      tell(was, "pop", "1", "1")
      wakeIn(PopWait)
      return
  if pip.id == id: endPip()
  if w.section != scFavorites: m.at = w.space
  if m.cur.active != id: sel.on = false
  m.cur.active = id
  withRow(m, id, r): r.used = nowSec()
  onTop = pnNone
  siteCard = false
  lastFocus = id
  wake(id)
  changed()

proc settle*() =
  ## (once a frame: the tab asked for shown, its video given or not coming)
  if popAsked.id != 0 and ui.now - popAsked.at > PopWait + 200: popAsked = (0, 0)
  if showWait.id != 0:
    if popAsked.id == 0 or ui.now - showWait.at > PopWait:
      let id = showWait.id
      showWait = (0, 0)
      show(id, now = true)
    else: wakeIn(max(1, PopWait - (ui.now - showWait.at)))

proc newTab*(url: string; space = -1; front = true; under = 0): int {.discardable.} =
  let s = if space >= 0: space else: m.at
  result = m.addTab(url, space = s, front = front, under = under)
  withRow(m, result, r): r.desktop = prefs.computer
  if under > 0: openers[result] = under
  if front: show(result)
  else:
    # (behind: opened all the same, so it is there when it is wanted)
    let sp = m.spaces[s]
    openTab(result, url, profile = sp.profile, private = sp.private, desktop = prefs.computer, shield = hostOf(url) notin prefs.spared)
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
  sel.on = false
  siteCard = false
  if onTop notin [pnSettings, pnLibrary, pnAddons]: onTop = pnNone
  let a = activeId()
  if a > 0:
    if not m.has(a): m.cur.active = 0
    else: wake(a)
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
  openTab(id, url, profile = s.profile, private = s.private, desktop = prefs.computer, shield = hostOf(url) notin prefs.spared)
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
    lives.del p.id
    lives[id] = l
    keyIds[l.key] = id
  else: closeTab(p.id)
  withRow(m, id, r): (r.icon = p.icon; r.desktop = prefs.computer)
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
  withRow(m, id, r):
    r.desktop = on
    tell(id, "set", "desktop", if on: "1" else: "0")
    changed()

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

proc startNote*(i = -1) =
  if i < 0:
    m.notes.insert(Note(id: m.newId, at: nowSec()), 0)
    noteAt = 0
    changed()
  else: noteAt = i
  onTop = pnNote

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

# ---- the actions, by name ---------------------------------------------------------------------------

type ActKind* = enum
  acNewTab, acPrivate, acReopen, acClose, acPin, acFavorite, acReload, acHardReload, acBack, acForward, acSide, acSplit,
  acSplitDown, acUnsplit, acReader, acFind, acDesktop, acTranslate, acPip, acShot, acPdf, acPrint, acShare, acCopy, acStyle,
  acBlock, acArchive, acHistory, acDownloads, acNotes, acNewNote, acAddons, acGetAddons, acSettings, acNewSpace, acNewFolder,
  acClear, acSleepAll, acDuplicate, acDark, acFull, acZoomIn, acZoomOut, acZoomReset, acPasswords, acDefault, acTop

type Act* = tuple[kind: ActKind, name, icon, keys, also: string]

const Acts*: seq[Act] = @[
  (acNewTab, "New Tab", "plus", "Ctrl+T", "open"), (acPrivate, "New Private Tab", "venetian-mask", "Ctrl+Shift+N", "incognito"),
  (acReopen, "Reopen Closed Tab", "undo-2", "Ctrl+Shift+T", "restore undo"), (acClose, "Close Tab", "x", "Ctrl+W", ""),
  (acPin, "Pin Tab", "pin", "Ctrl+D", "unpin"), (acFavorite, "Add to Favorites", "star", "", "remove"),
  (acDuplicate, "Duplicate Tab", "copy", "", ""), (acReload, "Reload", "rotate-cw", "Ctrl+R", "refresh"),
  (acHardReload, "Reload Without the Cache", "rotate-cw", "Ctrl+Shift+R", "force refresh"),
  (acSide, "Show or Hide the Sidebar", "panel-left", "Ctrl+S", "compact mode"),
  (acSplit, "Split View", "columns-2", "Ctrl+\\", "side by side"), (acSplitDown, "Split View, One Over the Other", "rows-2", "Ctrl+Shift+\\", ""),
  (acUnsplit, "Leave the Split", "maximize-2", "", ""), (acReader, "Reader", "book-open", "Ctrl+Alt+R", "read article"),
  (acFind, "Find on Page", "search", "Ctrl+F", ""), (acDesktop, "Desktop Site", "monitor", "Ctrl+Shift+D", "mobile tablet"),
  (acTranslate, "Translate Page", "languages", "", "language arabic english"), (acPip, "Video in a Small Window", "picture-in-picture-2", "", "pip"),
  (acShot, "Screenshot of the Whole Page", "camera", "Ctrl+Shift+E", "capture picture"), (acPdf, "Save as PDF", "file-text", "", ""),
  (acPrint, "Print", "printer", "Ctrl+P", ""), (acShare, "Share", "share-2", "", "send"), (acCopy, "Copy Link", "link", "Ctrl+Shift+C", "url address"),
  (acStyle, "This Site's Own Style", "paintbrush", "", "boost theme css dark zap"), (acBlock, "Ads on This Site", "shield", "", "blocker allow"),
  (acTop, "Back to the Top", "chevron-up", "", "scroll"), (acZoomIn, "Zoom In", "plus", "Ctrl+=", "larger"),
  (acZoomOut, "Zoom Out", "search", "Ctrl+-", "smaller"), (acZoomReset, "Zoom to 100%", "search", "Ctrl+0", ""),
  (acArchive, "Archive", "archive", "", "closed tabs"), (acHistory, "History", "history", "Ctrl+H", ""),
  (acDownloads, "Downloads", "download", "Ctrl+J", "files"), (acPasswords, "Passwords", "key-round", "", "logins"),
  (acNotes, "Notes", "notebook-pen", "", ""), (acNewNote, "New Note", "square-pen", "", "write"),
  (acAddons, "Add-ons", "puzzle", "", "extensions"), (acGetAddons, "Get Add-ons", "puzzle", "", "extensions store ublock mozilla"),
  (acNewSpace, "New Space", "layers", "", ""), (acNewFolder, "New Folder", "folder-plus", "", ""),
  (acClear, "Clear Today's Tabs", "archive", "", "close all"), (acSleepAll, "Free Memory", "moon", "", "sleep tabs"),
  (acDark, "Light or Dark", "sun", "", "theme night mode"), (acFull, "Full Screen", "maximize-2", "F11", ""),
  (acDefault, "Make Qaws the Default Browser", "check", "", ""), (acSettings, "Settings", "settings", "Ctrl+,", "preferences options")]

proc openLib*(t: LibTab) =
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
    if narrowNow: sideFloat = not sideFloat
    else:
      prefs.side = not prefs.side
      sideFloat = false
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
    withRow(m, a, r): setDesktop(a, not r.desktop)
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
  of acNotes: openLib(ltNotes)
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
    fullWindow = not fullWindow
    fullScreenWindow(fullWindow)
  of acZoomIn: zoomBy(10)
  of acZoomOut: zoomBy(-10)
  of acZoomReset: zoomBy(0, 100)
  of acDefault: ask("default")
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
  of "F9": act(acSide)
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
  elif sel.on:
    sel.on = false
    tell(sel.id, "selection", "UNSELECT")
  elif peeked.open:
    let p = live(peeked.id)
    if p != nil and p.canBack: tell(peeked.id, "back") else: closePeek()
  elif sideFloat: sideFloat = false
  elif l != nil and l.full and pip.id != a: tell(a, "exitfull")
  elif onTop == pnNote: onTop = pnLibrary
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
  case event
  of "url":
    let u = j{"url"}.getStr
    if ours(u): return
    if id == peeked.id and peeked.open: peeked.url = u
    withRow(m, id, r):
      if r.url != u:
        r.url = u
        changed()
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
      if id == peeked.id and peeked.open: peeked.icon = u
      if not privateRow(id):
        withRow(m, id, r):
          if r.icon != u:
            r.icon = u
            changed()
    of "reader":
      if onTop == pnReader:
        reader = ReaderPage(title: j{"title"}.getStr, by: j{"by"}.getStr, site: j{"site"}.getStr, html: j{"html"}.getStr,
                            words: j{"words"}.getInt, rtl: j{"rtl"}.getBool, url: rowUrl(id))
        if reader.html.len < 200:
          onTop = pnNone
          tell2("This page has no article to read")
    of "popped":
      if j{"ok"}.getBool:
        if pip.id == id and j{"w"}.getInt > 0 and j{"h"}.getInt > 0:
          pip.w = j{"w"}.getInt
          pip.h = j{"h"}.getInt
          pipR.w = 0
      else:
        popAsked = (0, 0)
        if not j{"auto"}.getBool: tell2("There is no video to put in a small window here")
    of "zapped":
      if styleFor.len > 0:
        let i = styleOf(styleFor)
        let s = j{"sel"}.getStr
        if s.len > 0 and s notin m.styles[i].hidden:
          m.styles[i].hidden.add s
          tryStyle()
    else: discard
  of "window":
    # (a page's new window: its own session, a tab beside the one that asked)
    let key = j{"key"}.getStr
    let u = j{"url"}.getStr
    let sp = if id > 0: m.find(id).space else: m.at
    var desk = prefs.computer
    withRow(m, id, r): desk = r.desktop
    if id == peeked.id and peeked.open:
      # (out of a peek: a tab)
      let n = m.addTab(u, space = m.at)
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      show(n)
    else:
      let n = m.addTab(u, space = (if sp >= 0: sp else: m.at), front = true, under = max(0, id))
      if id > 0: openers[n] = id
      withRow(m, n, r): r.desktop = desk
      adopt(n, key)
      show(n)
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
  of "menu":
    pageMenu = MenuOn(id: id, x: j{"x"}.getInt, y: j{"y"}.getInt, kind: j{"type"}.getInt, link: j{"link"}.getStr,
                      text: j{"text"}.getStr, src: j{"src"}.getStr, alt: j{"alt"}.getStr)
  of "select":
    var c: seq[string]
    for x in j{"can"}.getElems: c.add x.getStr
    # (a caret put somewhere, nothing chosen and nothing to do with it: no bar for that)
    sel = Sel(on: c.len > 0 and (j{"text"}.getStr.len > 0 or "PASTE" in c or "COPY" in c), id: id, r: rect(j{"x"}.getInt, j{"y"}.getInt, j{"w"}.getInt, j{"h"}.getInt), text: j{"text"}.getStr,
              can: c, editable: (j{"flags"}.getInt and 2) != 0)
  of "unselect": sel.on = false
  of "ask": asks.add Asked(id: j{"id"}.getInt, kind: j{"kind"}.getStr, j: j, text: j{"value"}.getStr(j{"user"}.getStr), at: ui.now)
  of "unask":
    for i in 0 ..< asks.len:
      if asks[i].id == j{"id"}.getInt:
        asks.delete(i)
        break
  of "key": discard doKey(j{"name"}.getStr)
  of "full":
    # (a video asked for the small window is full screen in its page's surface alone)
    if popAsked.id == id and id != 0 and j{"on"}.getBool:
      pip = (id, 16, 9)
      popAsked = (0, 0)
    elif pip.id == id and id != 0:
      if not j{"on"}.getBool: pip = (0, 0, 0)
    else: fullScreenWindow(j{"on"}.getBool or fullWindow)
  of "gone":
    if id == activeId(): tell2("This page stopped working")
  of "download":
    let n = j{"id"}.getInt
    var at = -1
    for i in 0 ..< downs.len:
      if downs[i].id == n: at = i
    if at < 0:
      downs.insert(Down(id: n, at: ui.now, since: ui.now, private: privateRow(activeId())), 0)
      at = 0
      tell2("Downloading", proc () = openLib(ltDownloads), "Show")
    template d: untyped = downs[at]
    d.name = j{"name"}.getStr
    d.url = j{"url"}.getStr
    d.mime = j{"mime"}.getStr
    d.size = j{"size"}.getBiggestInt
    d.got = j{"got"}.getBiggestInt
    d.uri = j{"uri"}.getStr
    d.state = j{"state"}.getStr
    if ui.now - d.since > 700:
      let s = float(d.got - d.was) / (float(ui.now - d.since) / 1000)
      d.speed = if d.speed <= 0: s else: d.speed * 0.6 + s * 0.4
      d.was = d.got
      d.since = ui.now
    if d.state != "going": dirtyDowns = max(1, ui.now)
    if d.state == "done" and ui.paused: discard notify(tr("Downloaded"), d.name, tag = "download")
    if d.state == "done":
      let x = d
      tell2(tr("Downloaded") & " " & d.name, proc () = ask("dl.open", x.uri, x.mime), "Open")
    elif d.state == "failed": tell2(tr("Not downloaded:") & " " & d.name)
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
    let s = j{"saved"}.getStr
    if s.len > 0: tell2(tr("Password kept for") & " " & hostOf(s))
  of "notify":
    let n = j{"id"}.getInt
    if n > 0: discard notify(j{"title"}.getStr, j{"text"}.getStr & "\n" & hostOf(j{"from"}.getStr), tag = "web:" & $n)
  of "cleared": tell2("Cleared")
  of "back":
    if j{"t"}.getStr == "badstyle": troubles.add "style " & j{"site"}.getStr & ": " & j{"why"}.getStr
  of "trouble":
    troubles.add j{"where"}.getStr & ": " & j{"what"}.getStr
    if troubles.len > 60: troubles.delete(0)
  of "kept":
    let h = j{"host"}.getStr
    for i, l in lives.mpairs:
      if (l.shownAt == 0 or ui.now - l.shownAt < 5000 or l.loading) and i > 0 and hostOf(rowUrl(i)).endsWith(h.replace("www.", "")):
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
