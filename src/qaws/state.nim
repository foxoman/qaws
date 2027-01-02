## Shared app state: the model, user settings, open panels, and how all of it is saved on the device.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, jsonutils, os, tables, times, sets, strutils, hashes]
import retroui, retroui/jobs
from retroui/uirelays/services import nil
import model, omni, engine, names, keeping
export names

const
  Version* = "1.11.1"
  AppId* = "net.foxoman.qaws"
  Home* = "https://github.com/foxoman/qaws"
  PolicyAt* = Home & "/blob/main/PRIVACY.md"
  Mail* = "sultan@foxoman.net"

type
  Prefs* = object
    ## User settings (prefs.json). Missing fields keep these defaults.
    theme*: int = 0               ## 0 system, 1 light, 2 dark
    lang*: int = 0                ## 0 system, 1 English, 2 Arabic
    engine*: int = 0              ## index in `Engines`
    ownSearch*: string            ## custom search URL ("%s")
    hints*: bool = true           ## search suggestions while typing
    tracking*: int = 1            ## 0 off, 1 standard, 2 strict
    ads*: bool = true
    https*: int = 1               ## 0 off, 1 private spaces, 2 everywhere
    gpc*: bool = true
    safe*: bool = true
    strip*: bool = true
    archive*: int = 12            ## hours before today's tabs are archived (0 = never)
    sleep*: int = -1              ## minutes in the background before a tab sleeps (0 = never, -1 = based on device
                                  ## memory)
    awake*: int = 0               ## max awake tabs (0 = based on device memory)
    ahead*: bool = true           ## DNS prefetch for links on the page
    images*: bool = true
    webfonts*: bool = true
    js*: bool = true
    motion*: bool = true
    autoplay*: int = 1            ## 0 allow, 1 muted only, 2 block
    logins*: bool = true
    places*: bool = true          ## offer to save addresses and fill them in forms
    neverKeep*: seq[string]       ## sites that never ask to save the password
    sideW*: int = 288
    side*: bool = true            ## sidebar docked next to the page (false = floating)
    bar*: int = 0                 ## top bar: 0 when the sidebar is hidden, 1 always, 2 never
    peek*: bool = true            ## links that leave a pinned tab's site open in a peek
    links*: int = 0               ## links from other apps: 0 quick window, 1 tab
    touch*: bool = true           ## send touches directly to the engine
    doh*: int = 0                 ## DNS over HTTPS: 0 off, 1 with fallback, 2 only
    drm*: bool = true
    pageDark*: int = 0            ## page color scheme: 0 same as the app, 1 light, 2 dark
    textSize*: int = 100          ## page text size in percent
    computer*: bool = true        ## desktop sites on a tablet
    alwaysZoom*: bool = true
    met*: bool = false            ## welcome screen done
    spared*: seq[string]          ## sites with ad blocking off
    listAt*: int64 = 0            ## last block list update
    listSites*: int = 0           ## number of sites in the block list
    draw*: int = 0                ## renderer: 0 auto (Vulkan), 1 OpenGL
    power*: int = 1               ## memory use: 0 low, 1 balanced, 2 fast
    smooth*: bool = true          ## ask for the highest refresh rate
    less*: bool = false           ## render pages with 25% fewer pixels
    taps*: bool = true            ## no double-tap delay
    notices*: bool = false        ## hide cookie notices
    asTablet*: seq[string] = @["netflix.com"]   ## sites that always get the tablet user agent
    asLaptop*: seq[string]        ## sites that always get the desktop user agent
    seen*: int = 0                ## user agent for all sites (`SeenNames`), 0 = Qaws
    seenBy*: seq[SeenBy]          ## user agent per site
    seenWords*: string            ## custom user agent string
    colorFrom*: int = 0           ## window color from: 0 space, 1 page, 2 wallpaper, 3 none
    away*: int = 0                ## hidden sidebar: 0 small icons, 1 fully hidden
    right*: bool = false          ## sidebar on the right
    helpers*: int = 0             ## accessibility: 0 auto, 1 always, 2 never (the engine's accessibility tree slows
                                  ## pages down)
    tools*: seq[string]           ## page buttons to show (names from `PageTools`), in order
    noteW*: int = 380             ## width of the notes panel in design pixels
    zooms*: seq[string]           ## zoom per site: "site\tpercent", latest first
    quick*: seq[string]           ## custom command bar shortcuts: "word\turl"
    helper*: int = 0              ## assistant for Ask About This Page (`Helpers`)
    saidSide*: bool = false       ## the hint about the hidden sidebar was shown
    follow*: bool = true          ## auto picture in picture when leaving a playing tab
    background*: bool = true      ## keep media playing in the background
    pictures*: bool = true        ## show the last snapshot of a tab while it loads
    early*: bool = true           ## preload the most likely page while typing
    pull*: int = 0                ## pull to refresh: 0 phones only, 1 always, 2 never
    spaceNames*: bool = true      ## show space names under the icons
    startSites*: bool = true      ## show recent sites on the start page
    startOff*: seq[string]        ## sites removed from the start page
    tips*: bool = true            ## show tips
    tipsSaid*: seq[string]
    renew*: bool = true           ## check for updates once a day
    renewAt*: int64 = 0           ## last update check
    renewSaid*: string            ## last version the user was notified about
    renewOf*: string              ## the new version found
    renewOn*: int64               ## download start time (0 = not downloading)
    lastVersion*: string          ## version of the last run
    roots*: bool = false          ## trust user-installed certificates
    phoneComputer*: bool = false  ## desktop sites on a phone
    footHides*: bool = true       ## hide the phone's bottom bar while scrolling down
    turns*: bool = true           ## rotate the phone for fullscreen video
    apart*: bool = false          ## separate GPU process, turned on after a driver crash
    addonsIn*: bool = false       ## add-ons are installed, so start their process
    sites*: seq[string]           ## sites with a search box found while browsing (`answers.toLine`)
    meets*: bool = true           ## add new ones automatically
    coin*: string                 ## home currency (empty = device region)
    recents*: int = 0             ## Ctrl+Tab order: 0 last used, 1 list order
    compact*: bool = false        ## compact sidebar rows
    startsWith*: int = 0          ## on start: 0 last tab, 1 new tab
    saver*: int = 0               ## battery saver: 0 under 20%, 1 always, 2 never
    darkSites*: bool = false      ## force dark mode on light sites
    lightSites*: seq[string]      ## sites excluded from forced dark mode
    progress*: bool = false       ## show reading progress under the tab name
    ampOff*: bool = true          ## open the original page instead of AMP
    ytShorts*: bool = false       ## hide YouTube Shorts
    ytNext*: bool = false         ## hide YouTube suggestions
    ytTalk*: bool = false         ## hide YouTube comments
    dohBy*: int = 0               ## DNS over HTTPS provider (`DnsNames`)
    dohOwn*: string
    lists*: seq[string]           ## extra block list URLs
    ownRules*: string             ## custom rules: one blocked site per line, @@site to allow
    lockPrivate*: bool = false    ## lock private spaces with the device lock
    privateHere*: bool = true     ## the private space is always beside the other spaces
    renames*: bool = true         ## clean up download file names
    counts*: bool = true          ## show unread counts from page titles
    syncOn*: bool = false         ## share open tabs with the user's other devices
    syncName*: string             ## name of this device
    syncId*: string
    locked*: bool = true          ## run pages in isolated processes
    serve*: bool = false          ## enable the local `qaws` command
    serveKey*: string
    scripts*: seq[string]         ## user scripts: "on\tname\tsites\tcode" (`toScript`)
    ownPast*: bool = true         ## separate history, downloads and closed tabs per space

  Panel* = enum
    pnNone, pnLibrary, pnSettings, pnAddons, pnReader, pnNote, pnWelcome, pnEasel, pnSpaces, pnSpeed, pnTips,
    pnAwake, pnRules, pnDevices, pnDev, pnContacts, pnReport
  LibTab* = enum
    ltArchive, ltHistory, ltDownloads, ltLater, ltNotes, ltEasels, ltPasswords
  Down* = object
    id*: int
    name*, url*, mime*, uri*, state*: string
    size*, got*: int64
    at*, since*: int
    heard*: int                     ## time of the last progress update
    was*: int64
    speed*: float
    private*: bool                ## started in a private space, not saved
    parts*: bool                  ## supports ranges, so it can be paused
    when0*: int64                 ## finish time, unix seconds
  Addon* = object
    id*, name*, version*, about*, by*, options*, icon*, page*: string
    on*, private*, inTab*: bool
    perms*, sites*: seq[string]
  AddonButton* = object
    title*, badge*, icon*: string
    back*: Color
    on*: bool
  Asked* = object
    ## A pending prompt from the engine, a page or an add-on.
    id*: int
    kind*: string
    j*: JsonNode
    text*, text2*: string
    marks*: seq[bool]
    at*: int

var
  m*: Model
  prefs*: Prefs
  picks*: Picks
  history*: seq[Visit]
  onTop*: Panel                          ## panel shown over the page
  libTab*: LibTab
  libAll*: bool                          ## show items of all spaces
  downs*: seq[Down]                      ## newest first
  downsNew*: bool                        ## new downloads the user has not seen yet
  addons*: seq[Addon]
  buttons*: OrderedTable[string, AddonButton]
  asks*: seq[Asked]
  dirtyModel*, dirtyPrefs*, dirtyHistory*, dirtyDowns*, dirtyPicks*, dirtySeen: int   ## `ui.now` of the last change (0 =
                                                                                      ## saved)
  downsKept*: int                   ## last save of active downloads
  seenLines = ""                    # history lines not written yet
  seenKept = 0                      # size of the history file already on disk
  lastFocus*: int                        ## pane with keyboard focus (row id)
  notice*: string                        ## last engine error, for the diagnostics
  troubles*: seq[string]
  arabic*: bool
  listCount*: int                        ## number of sites in the block list
  smallScreen*: bool                     ## phone screen, or a folded foldable
  lowPower*: bool                        ## battery saver is active

proc dataDir*(): string =
  let e = getEnv("QAWS_DATA")
  if e.len > 0: e else: services.dataDir("qaws")

proc computerNow*(): bool = (if smallScreen: prefs.phoneComputer else: prefs.computer)
  ## Default for desktop mode when the site has no setting: on for tablets, off for phones.

proc driverFell*(faults: string): bool =
  ## True if the last crash was in the GPU driver.
  let i = faults.rfind("--- the app stopped")
  if i < 0: return false
  let last = faults[i .. ^1].toLowerAscii
  for d in ["libgles", "libegl", "libgsl", "libmali", "maleoon", "vulkan", "llvm-glnext", "libpvr", "libsrv_um"]:
    if d in last: return true

proc tryingFile*(): string = dataDir() / "trying"      ## exists until a start is confirmed as good
proc prefsFile*(): string = dataDir() / "prefs.json"
proc modelFile*(): string = dataDir() / "qaws.json"

proc prefsOf*(text: string): Prefs =
  ## Parses saved settings, from this device or from a backup. Values out of range are corrected.
  result = Prefs()                   # Use Prefs(), `var p: Prefs` would lose the default values.
  result.fromJson(parseJson(text), Joptions(allowMissingKeys: true, allowExtraKeys: true))
  result.sideW = clamp(result.sideW, 220, 420)
  result.engine = clamp(result.engine, 0, Engines.high)
  result.textSize = clamp(result.textSize, 50, 200)
  result.draw = clamp(result.draw, 0, 1)
  result.power = clamp(result.power, 0, 2)
  result.seen = clamp(result.seen, 0, SeenNames.high)
  # Migration: page buttons are saved by name, and some had another name before 1.9.2.
  for t in result.tools.mitems:
    for (was, now) in [("Picture", "Screenshot"), ("Contents", "Outline"), ("Part", "Area"), ("Every Space", "All Spaces")]:
      if t == was: t = now

proc loadPrefs*() =
  var at: int64
  prefs = Prefs()
  discard readKept(prefsFile(), proc (text: string): bool =
    try:
      prefs = prefsOf(text)
      true
    except CatchableError, Defect: false, at)

proc keepDevice*(was: Prefs) =
  ## After a restored backup: keeps the settings that belong to this device. Two devices with the same sync id would
  ## overwrite each other's tabs.
  template own(f: untyped) = prefs.f = was.f
  own apart
  own locked
  own addonsIn
  own draw
  own listAt
  own listSites
  own syncOn
  own syncName
  own syncId
  own serve
  own serveKey
  own renewAt
  own renewSaid
  own renewOf
  own renewOn
  own lastVersion
  prefs.met = true

proc siteZoom*(host: string): int =
  ## Zoom for site `host` in percent.
  for z in prefs.zooms:
    if z.len > host.len and z[host.len] == '\t' and z.startsWith(host):
      return (try: clamp(parseInt(z[host.len + 1 .. ^1]), 30, 300) except ValueError: 100)
  100

proc keepZoom*(host: string; percent: int) =
  for i in countdown(prefs.zooms.high, 0):
    if prefs.zooms[i].startsWith(host & "\t"): prefs.zooms.delete(i)
  if percent != 100: prefs.zooms.insert(host & "\t" & $percent, 0)
  if prefs.zooms.len > 400: prefs.zooms.setLen(400)

proc zoomsMoved*(m: var Model): bool =
  ## Migration: before 1.8 the zoom was saved per tab.
  template move0(r: Row) =
    if not r.folder and r.zoom notin [0, 100]:
      let h = hostOf(if r.url.len > 0: r.url else: r.home)
      if h.len > 0 and siteZoom(h) == 100: keepZoom(h, r.zoom)
      r.zoom = 0
      result = true
  for s in m.spaces.mitems:
    if s.private: continue
    for r in s.pinned.mitems: move0(r)
    for r in s.today.mitems: move0(r)
  for f in m.favs.mitems: move0(f.row)

proc inSpace*(space: RowId): bool = not prefs.ownPast or space == m.cur.id
  ## True if an item of that space should show in the current space.

proc hiddenHere*(i: int): bool = i != m.at and (prefs.ownPast or m.spaces[i].private)
  ## True if the tabs of space `i` must stay hidden in the current space.

proc house*(m: var Model; h: var seq[Visit]; first: int): bool =
  ## Migration: assigns old history and downloads to the most likely space.
  var some = false
  for v in h:
    if v.space == 0: (some = true; break)
  for x in m.later:
    if x.space == 0: (some = true; break)
  if not some: return
  var clues: seq[Clue]
  for s in m.spaces:
    if s.private: continue
    for r in s.pinned & s.today:
      if not r.folder: clues.add (r.url, s.id, r.used)
  for a in m.archive: clues.add (a.row.url, a.space, max(a.row.used, 0))
  let home = homeOf(clues, first)
  for v in h.mitems:
    if v.space == 0: v.space = home(v.url, v.at)
  for x in m.later.mitems:
    if x.space == 0: x.space = home(x.url, x.at)
  true

proc firstOpen*(m: Model): RowId =
  ## First space that is not private.
  for s in m.spaces:
    if not s.private: return s.id
  m.spaces[0].id

var tabsFrom*: tuple[how: Kept; at: int64]
  ## Which file the tabs were loaded from.

proc modelOf*(text: string; into: var Model): bool =
  ## Parses a saved model. Returns true and fills `into` if it is valid.
  if "\"spaces\"" notin text: return
  try:
    into = fromText(text)
    result = into.spaces.len > 0
  except CatchableError, Defect: result = false

proc loadAll*() =
  try: createDir(dataDir() / "state")
  except CatchableError: discard
  loadPrefs()
  var got: Model
  tabsFrom.how = readKept(modelFile(), proc (text: string): bool = modelOf(text, got), tabsFrom.at)
  m = if tabsFrom.how in {kpGood, kpDay}: got else: start()
  # the history file plus the lines added after it
  let (h, late) = (dataDir() / "history.txt", dataDir() / "history.new")
  try: history = historyOf((if fileExists(h): readFile(h) else: ""), (if fileExists(late): readFile(late) else: ""))
  except CatchableError: history = @[]
  try: seenKept = int(getFileSize(late))
  except CatchableError: seenKept = 0
  if seenKept > 60_000: dirtyHistory = 1
  if m.house(history, m.firstOpen): (dirtyHistory = 1; dirtyModel = 1)
  if m.zoomsMoved: (dirtyPrefs = 1; dirtyModel = 1)
  if tabsFrom.how in {kpDay, kpLost}: dirtyModel = 1
  try: picks = picksOf(readFile(dataDir() / "picks.json"))
  except CatchableError: picks = Picks()
  # Old downloads get negative ids, the engine starts from 1 again on every run.
  downs.setLen(0)
  try:
    for x in parseJson(readFile(dataDir() / "downs.json")).getElems:
      downs.add Down(id: -(downs.len + 1), name: x{"name"}.getStr, url: x{"url"}.getStr, mime: x{"mime"}.getStr, uri: x{"uri"}.getStr,
                     state: x{"state"}.getStr, size: x{"size"}.getBiggestInt, got: x{"got"}.getBiggestInt(x{"size"}.getBiggestInt), when0: x{"at"}.getBiggestInt)
      # the app was closed during the download: keep it as paused
      if downs[^1].state == "going": downs[^1].state = "paused"
  except CatchableError: discard

proc changed*() =
  ## Marks the model as changed. It is saved shortly after.
  dirtyModel = max(1, ui.now)
  ui.redraw = true

proc prefsChanged*() =
  dirtyPrefs = max(1, ui.now)
  ui.redraw = true

proc writeLater(path, text: string; days = false; sync = true) =
  ## Runs on a worker thread. If two writes of the same file overlap, the newer one wins.
  let n = nextNumber()
  discard job(proc (): bool {.gcsafe.} = keepWhole(path, text, n, days, sync), key = "keep:" & path)

var beforeKeep*: proc () = nil      ## hook to flush pending edits, like an open note, into the model

proc orNow(wait: bool; what: proc (): bool {.gcsafe.}) =
  if wait: discard what() else: discard job(what)

proc keepHistory(wait: bool) =
  ## Full history, newest first, including lines not saved yet.
  let (path, late, text, n) = (dataDir() / "history.txt", dataDir() / "history.new", historyText(history), nextNumber())
  seenLines = ""
  seenKept = 0
  orNow(wait, proc (): bool {.gcsafe.} = keepOver(path, late, text, n))

proc keepSeen(wait: bool) =
  ## Appends new lines only, instead of rewriting the whole file on every page.
  let (path, late, text, n) = (dataDir() / "history.txt", dataDir() / "history.new", seenLines, nextNumber())
  seenKept += text.len
  seenLines = ""
  orNow(wait, proc (): bool {.gcsafe.} = addTo(late, path, text, n))

proc keepNow*(wait = false) =
  ## Saves what changed. `wait` = save now, because the app is closing.
  if beforeKeep != nil: beforeKeep()
  template put(name, text: string; copies = false) =
    if wait: discard keepWhole(dataDir() / name, text, nextNumber(), copies)
    else: writeLater(dataDir() / name, text, copies)
  if dirtyModel > 0: put("qaws.json", m.toText, true)
  if dirtyPrefs > 0: put("prefs.json", $prefs.toJson, true)
  if dirtyHistory > 0 or seenKept > 120_000: keepHistory(wait)
  elif seenLines.len > 0: keepSeen(wait)
  if dirtyPicks > 0: put("picks.json", picks.toText)
  if dirtyDowns > 0:
    var l = newJArray()
    for d in downs:
      if d.private or l.len >= 200 or (d.state == "going" and not d.parts): continue
      l.add %*{"name": d.name, "url": d.url, "mime": d.mime, "uri": d.uri, "state": d.state, "size": d.size, "got": d.got, "at": d.when0}
    put("downs.json", $l)
  dirtyModel = 0
  dirtyPrefs = 0
  dirtyHistory = 0
  dirtyDowns = 0
  dirtyPicks = 0
  dirtySeen = 0

var onRefused*: proc () {.nimcall.} = nil    ## called when saving fails because the storage is full

proc keepSome*() =
  ## called once per frame, saves 1.5 s after the last change
  if refusals() > 0:
    # keep it in memory and try again later
    let again = ui.now + 20_000
    (dirtyModel, dirtyPrefs, dirtyHistory, dirtyPicks) = (again, again, again, again)
    if onRefused != nil: onRefused()
  for d in [dirtyModel, dirtyPrefs, dirtyHistory, dirtyDowns, dirtyPicks, dirtySeen]:
    if d > 0:
      if ui.now - d > 1500:
        keepNow()
        return
      wakeIn(1600)

# ---- tab history and scroll position between runs -------------------------------------------------

proc stateFile(id: int): string = dataDir() / "state" / $id & ".json"

proc pictureFile*(id: int): string = dataDir() / "state" / $id & ".jpg"
  ## Snapshot of tab `id`, shown while it loads. Never saved for private spaces.

proc keepState*(id: int) =
  let s = stateOf(id)
  if s.len > 2 and s.len < 3_000_000: writeLater(stateFile(id), s, sync = false)

proc stateKept*(id: int): string =
  try: readFile(stateFile(id))
  except CatchableError: ""

proc forgetState*(id: int) =
  let f = stateFile(id)
  let p = pictureFile(id)
  discard job(proc (): bool {.gcsafe.} =
    for x in [f, p]:
      try: removeFile(x)
      except CatchableError: discard
    true, key = "forget:" & f)

proc forgetStates*() =
  ## Deletes all saved tab states, because the tab ids changed.
  try:
    for k, p in walkDir(dataDir() / "state"): removeFile(p)
  except CatchableError: discard

proc forgetPictures*() =
  ## Deletes all page snapshots (history or cache cleared, or the setting turned off).
  let dir = dataDir() / "state"
  discard job(proc (): bool {.gcsafe.} =
    try:
      for k, p in walkDir(dir):
        if p.endsWith(".jpg"): removeFile(p)
    except CatchableError: discard
    true)

proc sweepStates*() =
  ## once at start: remove states of tabs that no longer exist
  var has: HashSet[string]
  for s in m.spaces:
    for r in s.pinned & s.today: has.incl $r.id
  for f in m.favs: has.incl $f.row.id
  let dir = dataDir() / "state"
  discard job(proc (): bool {.gcsafe.} =
    try:
      for k, p in walkDir(dir):
        if p.splitFile.name notin has: removeFile(p)
    except CatchableError: discard
    true)

# ---- engine settings ------------------------------------------------------------------------------

proc androidKey(name: string): (int, int) =
  ## Converts "Ctrl+T" to an Android key code and modifiers: Ctrl 1, Alt 2, Shift 4.
  var mods = 0
  var k = name
  while true:
    if k.startsWith("Ctrl+"): (mods = mods or 1; k = k[5 .. ^1])
    elif k.startsWith("Alt+"): (mods = mods or 2; k = k[4 .. ^1])
    elif k.startsWith("Shift+"): (mods = mods or 4; k = k[6 .. ^1])
    else: break
  let code =
    if k.len == 1 and k[0] in {'A'..'Z'}: 29 + ord(k[0]) - ord('A')
    elif k.len == 1 and k[0] in {'0'..'9'}: 7 + ord(k[0]) - ord('0')
    elif k.len in 2 .. 3 and k[0] == 'F' and k[1] in {'1'..'9'}: 130 + parseInt(k[1 .. ^1])
    else:
      case k
      of "Tab": 61
      of "Left": 21
      of "Right": 22
      of "Up": 19
      of "Down": 20
      of "=": 70
      of "-": 69
      of "\\": 73
      of ",": 55
      of "Back": 4
      of "Delete": 112
      else: 0
  (code, mods)

const PageKeys* = ["Ctrl+T", "Ctrl+L", "Ctrl+K", "Ctrl+W", "Ctrl+Shift+T", "Ctrl+Shift+N", "Ctrl+S", "F9", "F6", "Ctrl+D", "Ctrl+\\",
  "Ctrl+Shift+\\", "Ctrl+Tab", "Ctrl+Shift+Tab", "Ctrl+F", "F3", "F5", "Ctrl+R", "Ctrl+Shift+R", "Ctrl+J", "Ctrl+H", "Ctrl+,",
  "Ctrl+=", "Ctrl+-", "Ctrl+0", "Ctrl+Shift+C", "Ctrl+Shift+D", "Ctrl+P", "Ctrl+1", "Ctrl+2", "Ctrl+3", "Ctrl+4", "Ctrl+5",
  "Ctrl+6", "Ctrl+7", "Ctrl+8", "Ctrl+9", "Alt+1", "Alt+2", "Alt+3", "Alt+4", "Alt+5", "Alt+6", "Alt+7", "Alt+8", "Alt+9",
  "Alt+Left", "Alt+Right", "Ctrl+Alt+Left", "Ctrl+Alt+Right", "Ctrl+Alt+R", "F11", "Ctrl+Shift+E", "Ctrl+Shift+S", "Ctrl+Alt+N",
  "Ctrl+Shift+A", "Ctrl+Shift+L", "Ctrl+Shift+K", "Ctrl+O", "Ctrl+Alt+Tab", "Ctrl+Alt+Up", "Ctrl+Alt+Down", "Alt+F", "Back"]
  ## App shortcuts that pages must not receive.

proc speedSettings*(): JsonNode =
  ## Engine prefs (about:config names) for speed, based on the user's settings. All of them exist in GeckoView 162. The
  ## default is noted where it matters.
  # `p`: 0 low, 1 balanced, 2 fast. Devices with little memory use one level lower.
  let p = clamp(prefs.power - (if deviceMemory() in 1'i64 .. 5_000_000_000'i64: 1 else: 0), 0, 2)
  let roomy = p == 2
  let spare = deviceMemory() > 7_000_000_000'i64
  result = %*{
    # Touch latency: pages with touch listeners can block scrolling for up to 600 ms, and a tap waits 300 ms for a
    # double tap.
    "apz.content_response_timeout": 200, "apz.allow_double_tap_zooming": not prefs.taps, "ui.touch_activation.delay_ms": 30,
    "apz.touch_start_tolerance": "0.05",
    # Scrolling: Android keeps only half a screen of tiles ready, which shows white areas on large screens when
    # scrolling fast. Use the desktop value if there is enough memory.
    "apz.y_skate_size_multiplier": (if spare: ["1.5", "2.5", "3.5"][p] else: "1.5"),
    # Rendering: use the GPU and keep the compiled shaders between runs.
    "gfx.webrender.all": true, "gfx.webrender.software": false, "gfx.webrender.program-binary-disk": true,
    "gfx.canvas.accelerated": true, "gfx.canvas.accelerated.cache-size": [128, 256, 512][p], "gfx.content.skia-font-cache-size": [5, 12, 20][p],
    # Images: larger decode chunks. By default decoded images can use a quarter of the memory (3 GB of 12) and stay for
    # a minute, so limit both.
    "image.mem.decode_bytes_at_a_time": 32768, "image.mem.surfacecache.max_size_kb": [196608, 524288, 1048576][p],
    "image.mem.surfacecache.min_expiration_ms": [15000, 30000, 60000][p], "image.mem.shared.unmap.min_expiration_ms": [15000, 30000, 60000][p],
    # JavaScript: cache bytecode from the second visit instead of the fourth, and use two GC threads for shorter pauses.
    "dom.script_loader.bytecode_cache.strategy": 1, "javascript.options.mem.gc_parallel_marking": p > 0,
    "javascript.options.compact_on_user_inactive_delay": [5000, 15000, 300000][p],
    # Network: more connections, no pacing, longer DNS and TLS session cache, kept across restarts.
    "network.http.max-connections": 900, "network.http.max-persistent-connections-per-server": 10,
    "network.http.max-urgent-start-excessive-connections-per-host": 5, "network.http.request.max-start-delay": 5,
    "network.http.pacing.requests.enabled": false,
    "network.dnsCacheExpiration": 3600, "network.ssl_tokens_cache_capacity": 10240, "network.ssl_tokens_cache_persistence": true,
    "network.http.speculative-parallel-limit": (if prefs.ahead and not lowPower: 20 else: 0),
    "network.dns.disablePrefetch": not prefs.ahead, "network.dns.disablePrefetchFromHTTPS": not prefs.ahead, "network.prefetch-next": prefs.ahead,
    # speculation rules: prefetch the page a site marks as next
    "dom.speculation_rules.enabled": prefs.ahead and not lowPower,
    "network.http.http3.enable": true, "network.http.http3.enable_0rtt": true, "security.tls.enable_0rtt_data": true,
    # Android's resolver also queries HTTPS records and waits up to 20 seconds. Many routers and private DNS servers
    # never answer, so every new site hangs. Off.
    "network.dns.native_https_query": false, "network.dns.native_https_timeout_android": 2000, "dom.security.https_first": true,
    # Android already does the connectivity checks
    "network.captive-portal-service.enabled": false, "network.connectivity-service.enabled": false,
    # Cache: 512 MB on disk, and recent pages in memory so Back is instant (-1 = the engine decides).
    "browser.sessionhistory.max_total_viewers": [1, 4, -1][p],
    "browser.cache.disk.smart_size.enabled": false, "browser.cache.disk.capacity": 512000, "browser.cache.disk.metadata_memory_limit": (if roomy: 4096 else: 1024),
    "media.memory_cache_max_size": [8192, 16384, 65536][p],
    # Processes: about 80 MB each. This is the limit for awake tabs, sites with a login get their own.
    "dom.ipc.processCount": [2, 4, 8][p],
    # keep one process preloaded, unless memory is low
    "dom.ipc.processPrelaunch.enabled": p > 0,
    # A separate GPU process costs 50 MB, a slower first paint and extra touch latency. It only helps if the driver
    # crashes, so use it with plenty of memory or after a crash (`driverFell`).
    "layers.gpu-process.enabled": roomy or prefs.apart,
    # Without a GPU process the engine disables WebGL and accelerated canvas, unless they are allowed in the main
    # process like on Linux.
    "webgl.allow-in-parent": true, "gfx.canvas.accelerated.allow-in-parent": true,
    # JS nursery per process, up to 64 MB before a minor GC
    "javascript.options.mem.nursery.max_kb": [16384, 32768, 65536][p],
    "browser.cache.memory.capacity": [8192, 24576, -1][p], "media.memory_caches_combined_limit_kb": [32768, 131072, 524288][p],
    # The engine's memory error sampling is on for devices with 8 GB or more. It is for crash reports, and Qaws does not
    # send any.
    "memory.phc.enabled": false,
    # do not stop an add-on while it loads its lists for the first time
    "dom.max_ext_content_script_run_time": 0,
    # Some sign-in pages ask for a passkey on load, which opens a full system sheet on Android. Only allow it after a
    # tap.
    "security.webauthn.enable_conditional_mediation": false,
    # user settings
    "permissions.default.image": (if prefs.images: 1 else: 2),
    "general.smoothScroll": prefs.motion, "ui.prefersReducedMotion": (if prefs.motion: 0 else: 1),
    "media.eme.enabled": prefs.drm,
    # Autoplay as an engine pref. With the default per-page request on Android, a fast page can decide before the answer
    # arrives and a muted video stays paused.
    "media.geckoview.autoplay.request": false, "media.autoplay.default": [0, 1, 5][clamp(prefs.autoplay, 0, 2)],
    "media.autoplay.block-webaudio": true,
    # Address autofill in every region and language, including Arabic. No credit cards.
    "extensions.formautofill.addresses.enabled": prefs.places, "extensions.formautofill.addresses.supported": "on",
    "extensions.formautofill.supportRTL": true, "extensions.formautofill.creditCards.enabled": false,
    # no scripts in PDF files, to reduce the attack surface
    "pdfjs.enableScripting": false,
    # Do not ask Mozilla for the country of this device (location.services.mozilla.com), nothing here needs it. Do not
    # ask Google about downloaded files. Qaws downloads them itself.
    "browser.region.update.enabled": false, "browser.region.network.url": "", "browser.safebrowsing.downloads.remote.enabled": false,
    # no telemetry
    "toolkit.telemetry.enabled": false, "datareporting.healthreport.uploadEnabled": false}

proc listed(l: openArray[string]; host: string): bool =
  for s in l:
    if host == s or host.endsWith("." & s): return true

proc asComputer*(host: string): bool =
  ## Returns true if a site should get the desktop user agent. The Java side uses the same rules.
  if listed(prefs.asTablet, host): false elif listed(prefs.asLaptop, host): true else: computerNow()

proc seenWhat*(host: string): int = prefs.seenBy.seenAs(host, clamp(prefs.seen, 0, SeenWords))
  ## User agent for a site.

proc seenLine*(who: int): string = seenText(who, nowSec(), engineVersion, prefs.seenWords, smallScreen)

proc seenPlaces(): JsonNode =
  ## User agents for the engine: the global one and the per-site ones (empty = Qaws).
  result = %*{"all": seenLine(prefs.seen), "sites": []}
  for x in prefs.seenBy: result["sites"].add %*[x.site, seenLine(x.who)]

proc tellNames*() =
  ## Sends the per-site user agents to the background script, which patches navigator and the Chrome client hint headers
  ## (`names.js`).
  var l = newJArray()
  if prefs.seen != 0 and seenLine(prefs.seen).len > 0: l.add %*{"site": "", "hints": hints(seenLine(prefs.seen))}
  for x in prefs.seenBy: l.add %*{"site": x.site, "own": seenLine(x.who).len == 0, "hints": hints(seenLine(x.who))}
  ask("inject.names", $(%*{"t": "names", "list": l}))

proc setAsComputer*(host: string; on: bool) =
  ## Saves the user agent the user picked for this site.
  let s = siteOf(host)
  if s.len == 0: return
  for l in [addr prefs.asTablet, addr prefs.asLaptop]:
    for i in countdown(l[].high, 0):
      if l[][i] == s or host == l[][i]: l[].delete(i)
  if on != computerNow():
    if on: prefs.asLaptop.add s else: prefs.asTablet.add s

const DnsNames* = [("Cloudflare", "https://mozilla.cloudflare-dns.com/dns-query"), ("Quad9", "https://dns.quad9.net/dns-query"),
  ("AdGuard", "https://dns.adguard-dns.com/dns-query"), ("Mullvad", "https://dns.mullvad.net/dns-query"), ("Google", "https://dns.google/dns-query"),
  ("NextDNS", "https://dns.nextdns.io/"), ("Custom", "")]
  ## DNS over HTTPS providers. The last one is a custom URL.

proc dnsUrl*(): string =
  let i = clamp(prefs.dohBy, 0, DnsNames.high)
  if i == DnsNames.high and prefs.dohOwn.startsWith("https://"): prefs.dohOwn
  elif i == DnsNames.high: DnsNames[0][1]
  else: DnsNames[i][1]

proc tellEngine*(dark: bool) =
  ## Engine settings from the user settings, sent at start and on every change.
  var ks = newJArray()
  for k in PageKeys:
    let (code, mods) = androidKey(k)
    if code > 0: ks.add %*[code, mods, k]
  config = %*{"tracking": prefs.tracking, "https": prefs.https, "gpc": prefs.gpc, "safebrowsing": prefs.safe,
    "stripparams": prefs.strip, "js": prefs.js, "webfonts": prefs.webfonts, "logins": prefs.logins, "drm": prefs.drm,
    "roots": prefs.roots,
    "pull": prefs.pull == 1 or (prefs.pull == 0 and smallScreen),
    "autoplay": prefs.autoplay, "doh": prefs.doh, "dohurl": dnsUrl(), "computer": computerNow(), "addons": prefs.addonsIn, "tablet": prefs.asTablet, "names": seenPlaces(), "laptop": prefs.asLaptop, "smooth": prefs.smooth and not lowPower, "less": prefs.less, "isolated": prefs.locked, "neatnames": prefs.renames, "helpers": prefs.helpers, "slow": defined(qawsLog), "alwayszoom": prefs.alwaysZoom, "fontsize": prefs.textSize / 100,
    "scheme": (if prefs.pageDark == 1: 1 elif prefs.pageDark == 2: 2 elif dark: 2 else: 1),
    "keys": ks, "prefs": speedSettings(), "locales": (if arabic: %*["ar", "en-US"] else: %*["en-US", "ar"]),
    "errors": {"dir": (if arabic: "rtl" else: "ltr"), "again": tr("Try again"), "anyway": tr("Continue anyway"),
      "offline": [tr("You are offline"), tr("Check your Wi-Fi or mobile data, then try again.")],
      "host": [tr("This site was not found"), tr("Check the address for typing mistakes. Your DNS server may also not know the site.")],
      "refused": [tr("The site refused the connection"), tr("It may be overloaded or under maintenance.")],
      "timeout": [tr("The site took too long"), tr("It may be busy, or the connection is slow.")],
      "reset": [tr("The connection was interrupted"), tr("The network or the site closed it.")],
      "loop": [tr("Too many redirects"), tr("The site keeps redirecting. Clearing its cookies often helps.")],
      "cert": [tr("This connection is not private"), tr("The site's certificate is not valid. Someone may be able to read what you send.")],
      "hsts": [tr("This connection is not private"), tr("The site's certificate is not valid, and the site does not allow exceptions.")],
      "https": [tr("This site has no secure connection"), tr("Others on the network can see what you read and send there.")],
      "unsafe": [tr("Dangerous site"), tr("It is known for stealing passwords or spreading malware.")],
      "other": [tr("This page could not be opened"), tr("Something went wrong while loading it.")]}}
  # Screen readers find pages through a touch overlay, see QawsPad.java.
  directTouch = prefs.touch or ask("reads") == "1"
  configure()

proc dragStyle*(s: Style): string =
  ## CSS for a site style.
  if not s.on: return ""
  if s.dark:
    result.add "html{background:#fff!important;filter:invert(.93) hue-rotate(180deg)" &
               (if s.gray > 0: " saturate(" & $(100 - s.gray) & "%)" else: "") & "!important}" &
               "img,video,picture,canvas,iframe,embed,object,[style*=\"background-image\"]{filter:invert(1) hue-rotate(180deg)!important}"
  elif s.gray > 0: result.add "html{filter:saturate(" & $(100 - s.gray) & "%)!important}"
  if s.hue >= 0:
    result.add "html::after{content:\"\";position:fixed;inset:0;pointer-events:none;z-index:2147483646;" &
               "background:hsl(" & $s.hue & " 90% 55%);opacity:.16;mix-blend-mode:" & (if s.dark: "screen" else: "multiply") & "}"
  if s.font.len > 0:
    result.add "body,p,li,h1,h2,h3,h4,a,span,div,td,button,input,textarea{font-family:" & s.font & "!important}"
  if s.size > 0 and s.size != 100: result.add "html{-moz-text-size-adjust:" & $s.size & "%!important;font-size:" & $s.size & "%!important}"
  for h in s.hidden: result.add h & "{display:none!important}"
  result.add s.css

const CookieNotices = "#onetrust-consent-sdk,#onetrust-banner-sdk,#CybotCookiebotDialog,#CybotCookiebotDialogBodyUnderlay,#didomi-host," &
  ".qc-cmp2-container,#truste-consent-track,.truste_overlay,.truste_box_overlay,#usercentrics-root,#usercentrics-cmp-ui," &
  "[id^=\"sp_message_container\"],.osano-cm-window,.cky-consent-container,.cky-overlay,#cmplz-cookiebanner-container,#iubenda-cs-banner," &
  ".klaro .cookie-notice,.cc-window.cc-banner,.fc-consent-root,#cookie-law-info-bar,#cookiescript_injected,#tarteaucitronRoot," &
  "#cookie-notice,#gdpr-cookie-message,.evidon-banner,#consent_blackbar,#axeptio_overlay,.termly-styles-root{display:none!important}"
  ## Selectors of common cookie notice services. They are hidden, not accepted or rejected.

type Script* = object
  ## A user script and the sites it runs on.
  on*: bool
  name*, sites*, code*: string     ## sites: "example.com other.test" or "*"

proc scriptOf*(line: string): Script =
  try:
    let j = parseJson(line)
    Script(on: j{"on"}.getBool, name: j{"name"}.getStr, sites: j{"sites"}.getStr, code: j{"code"}.getStr)
  except CatchableError: Script()

proc toLine*(s: Script): string = $(%*{"on": s.on, "name": s.name, "sites": s.sites, "code": s.code})

const
  NoShorts = "ytd-reel-shelf-renderer,ytd-rich-shelf-renderer[is-shorts],ytd-rich-section-renderer:has(ytd-rich-shelf-renderer[is-shorts]),grid-shelf-view-model:has(ytm-shorts-lockup-view-model)," &
    "ytd-guide-entry-renderer:has(a[title=\"Shorts\"]),ytd-mini-guide-entry-renderer:has(a[title=\"Shorts\"]),ytm-reel-shelf-renderer,ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model)," &
    "ytm-pivot-bar-item-renderer:has(.pivot-shorts),yt-tab-shape[tab-title=\"Shorts\"],ytd-video-renderer:has(a[href^=\"/shorts/\"]){display:none!important}"
  NoNext = "#related,#secondary #related,ytd-watch-next-secondary-results-renderer,ytm-item-section-renderer[section-identifier=\"related-items\"],ytm-single-column-watch-next-results-renderer ytm-item-section-renderer:has(ytm-video-with-context-renderer)," &
    ".ytp-endscreen-content,.ytp-ce-element,ytd-browse[page-subtype=\"home\"] ytd-rich-grid-renderer{display:none!important}"
  NoTalk = "ytd-comments,#comments,ytm-comments-entry-point-header-renderer,ytm-comment-section-renderer,ytm-item-section-renderer[section-identifier=\"comments-entry-point\"]{display:none!important}"

proc tellStyles*() =
  ## Sends all site styles to the engine so they apply from the first paint.
  var items = newJArray()
  let yt = (if prefs.ytShorts: NoShorts else: "") & (if prefs.ytNext: NoNext else: "") & (if prefs.ytTalk: NoTalk else: "")
  if yt.len > 0: items.add %*{"site": "youtube.com", "css": yt}
  for l in prefs.scripts:
    let x = scriptOf(l)
    if not x.on or x.code.strip.len == 0: continue
    for w in x.sites.split({' ', ',', ';', '\n'}):
      let h = w.strip
      if h == "*": items.add %*{"site": "*", "js": x.code}
      elif h.len > 2: items.add %*{"site": (if "://" in h: hostOf(h) else: h.split('/')[0].replace("*.", "")), "js": x.code}
  if prefs.notices: items.add %*{"site": "*", "css": CookieNotices}
  for s in m.styles:
    if s.on and (dragStyle(s).len > 0 or s.js.strip.len > 0 or s.flat):
      items.add %*{"site": s.site, "css": dragStyle(s), "js": s.js, "flat": s.flat}
  ask("inject", $(%*{"t": "inject", "items": items}))

const StartHosts* = staticRead("blocklist.txt")
  ## Bundled block list, about 22,000 ad and tracker sites.

proc listFile*(): string = dataDir() / "blocklist.txt"

const
  StartStamp = static("own" & $hash(StartHosts))
  StartCount = static:
    var n = 0
    for l in StartHosts.splitLines:
      if l.len > 0 and l[0] != '#': inc n
    n

proc ownRules*(): tuple[keepOut, letBe: seq[string]] =
  ## Custom rules: a site to block, or "@@site" to allow.
  for l in prefs.ownRules.splitLines:
    var s = l.strip
    if s.len == 0 or s[0] in {'#', '!'}: continue
    let free = s.startsWith("@@")
    if free: s = s[2 .. ^1]
    let h = hostsOf(if s.startsWith("||"): s else: "0.0.0.0 " & (if "://" in s: hostOf(s) else: s.split('/')[0].strip(chars = {'*', '.', ' '})))
    if h.len == 1: (if free: result.letBe.add h[0] else: result.keepOut.add h[0])

proc listStamp(): string =
  ## Active block list: the downloaded one or the bundled one, plus the custom rules.
  let f = listFile()
  let own = if prefs.ownRules.strip.len > 0: "+" & $hash(prefs.ownRules) else: ""
  try:
    if fileExists(f): return "got" & $getFileSize(f) & "-" & $getLastModificationTime(f).toUnix & own
  except CatchableError: discard
  StartStamp & own

proc letBeAll(): seq[string] = prefs.spared & ownRules().letBe

var
  judged: Table[string, bool]      # visited sites that were already checked
  goneTo: seq[string]              # visited sites that are on the list

proc listChanged() = judged.clear()

proc tellBlock*() =
  ## Tells the background script which sites to block. It keeps the list from the last run and asks for it if it is
  ## missing (`sendHosts`).
  listCount = if fileExists(listFile()): prefs.listSites else: StartCount
  listChanged()
  ask("block", $(%*{"t": "block", "on": prefs.ads, "spared": letBeAll(), "stamp": listStamp()}))

proc listHas*(text, h: string): bool =
  ## Checks if site `h` is in list `text` (one site per line, hosts file or ad blocker format).
  var i = text.find(h)
  while i >= 0:
    let e = i + h.len
    if (i == 0 or text[i - 1] in {'\n', ' ', '\t', '|'}) and (e >= text.len or text[e] in {'\n', '\r', ' ', '\t', '^', '#'}): return true
    i = text.find(h, e)

proc pageBegins*(url: string) =
  ## If the user opens a listed site directly, everything on it is allowed. The background script gets this from here
  ## instead of loading 20,000 sites twice at start.
  if not prefs.ads or not url.startsWith("http"): return
  let h = hostOf(url)
  if h.len == 0 or h in judged: return
  if judged.len > 400: judged.clear()
  judged[h] = false
  let f = listFile()
  let begin = StartHosts
  let own = ownRules().keepOut
  var j: Job[bool]
  j = job(proc (): bool {.gcsafe.} =
    {.cast(gcsafe).}:
      let text = try: (if fileExists(f): readFile(f) else: begin) except CatchableError: begin
      var part = h
      while true:
        if part in own or listHas(text, part): return true
        let k = part.find('.')
        if k < 0 or part.find('.', k + 1) < 0: break
        part = part[k + 1 .. ^1]
      false,
    onDone = proc () =
      judged[h] = j.value
      if j.value and h notin goneTo:
        goneTo.add h
        if goneTo.len > 60: goneTo.delete(0)
        ask("visit", $(%*{"t": "visit", "hosts": goneTo}))
      j = nil)

proc sendHosts*() =
  ## Sends the full list. It is read and written on a worker thread and not kept in memory.
  let f = listFile()
  let begin = StartHosts
  let own = ownRules()
  let head = $(%*{"t": "block", "on": prefs.ads, "spared": letBeAll(), "stamp": listStamp()})
  var j: Job[(string, int)]
  j = job(proc (): (string, int) {.gcsafe.} =
    var l = try: (if fileExists(f): hostsOf(readFile(f)) else: hostsOf(begin))
            except CatchableError: hostsOf(begin)
    if own.letBe.len > 0 or own.keepOut.len > 0:
      # remove allowed sites and their parent domains from the list
      var free: HashSet[string]
      for h in own.letBe: free.incl h
      var out0 = newSeqOfCap[string](l.len + own.keepOut.len)
      for h in l:
        if h notin free: out0.add h
      for h in own.keepOut:
        if h notin out0: out0.add h
      l = out0
    var s = newStringOfCap(l.len * 22 + head.len)
    s.add head[0 ..< head.high]
    s.add ",\"hosts\":["
    for i, h in l:
      if i > 0: s.add ','
      s.add '"'
      s.add h
      s.add '"'
    s.add "]}"
    (s, l.len),
    onDone = proc () =
      ask("hosts", j.value[0])
      if listCount != j.value[1]:
        listCount = j.value[1]
        if fileExists(f): (prefs.listSites = listCount; prefsChanged())
      j = nil)

proc visited*(url, title: string; space: RowId) =
  let was = history.len
  history.visit(url, title, getTime().toUnix, space = space)
  if history.len == 0 or (history.len == was and (history[0].url != url or history[0].space != space)): return
  history[0].line(seenLines)
  dirtySeen = max(1, ui.now)
