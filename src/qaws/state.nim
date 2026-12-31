## What the whole app shares: the model, the person's settings, what is open over the page, and how
## all of it is kept on the device.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, jsonutils, os, tables, times, sets, strutils, hashes]
import retroui, retroui/jobs
from retroui/uirelays/services import nil
import model, omni, engine, names, keeping
export names

const
  Version* = "1.9.1"
  AppId* = "net.foxoman.qaws"
  Home* = "https://github.com/foxoman/qaws"
  PolicyAt* = Home & "/blob/main/PRIVACY.md"

type
  Prefs* = object
    ## The person's settings (prefs.json); what a file does not say stays as here.
    theme*: int = 0               ## 0 as the system, 1 light, 2 dark
    lang*: int = 0                ## 0 as the system, 1 English, 2 Arabic
    engine*: int = 0              ## Engines' index
    ownSearch*: string            ## an engine of the person's own ("%s")
    hints*: bool = true           ## the engine's suggestions as one types
    tracking*: int = 1            ## 0 off, 1 standard, 2 strict
    ads*: bool = true
    https*: int = 1               ## 0 any, 1 private spaces, 2 everywhere
    gpc*: bool = true
    safe*: bool = true
    strip*: bool = true
    archive*: int = 12            ## hours a tab of today's stays (0: always)
    sleep*: int = -1              ## minutes out of sight before a tab sleeps (0: never; -1: by the device's memory)
    awake*: int = 0               ## tabs awake at once (0: by the device's memory)
    ahead*: bool = true           ## sites a page links to looked up before they are pressed
    images*: bool = true
    webfonts*: bool = true
    js*: bool = true
    motion*: bool = true
    autoplay*: int = 1            ## 0 all, 1 silent ones, 2 none
    logins*: bool = true
    places*: bool = true          ## addresses offered to be kept, and filled in forms
    neverKeep*: seq[string]       ## the sites whose passwords are not to be asked about
    sideW*: int = 288
    side*: bool = true            ## the sidebar beside the page (else it floats over it)
    bar*: int = 0                 ## the bar over the page: 0 when the sidebar is away, 1 always, 2 never
    peek*: bool = true            ## a link out of a pinned tab's site opens in a peek
    links*: int = 0               ## a link from another app: 0 a quick window, 1 a tab
    touch*: bool = true           ## fingers straight to the engine
    doh*: int = 0                 ## DNS over HTTPS: 0 off, 1 first, 2 only
    drm*: bool = true
    pageDark*: int = 0            ## pages' own dark: 0 as the app, 1 light, 2 dark
    textSize*: int = 100          ## pages' text
    computer*: bool = true        ## sites as a computer gets them: a tablet's page is as wide as a laptop's
    alwaysZoom*: bool = true
    met*: bool = false            ## the first run's welcome was seen
    spared*: seq[string]          ## sites whose ads are let be
    listAt*: int64 = 0            ## when the block list was last fetched
    listSites*: int = 0           ## how many sites are on it
    draw*: int = 0                ## the window drawn with: 0 the system's best (Vulkan), 1 OpenGL
    power*: int = 1               ## what memory is spent for: 0 as little as can be, 1 balanced, 2 the fastest
    smooth*: bool = true          ## the screen's fastest rate asked for
    less*: bool = false           ## pages drawn with a quarter fewer points
    taps*: bool = true            ## a tap acts at once: no wait for a second one that would zoom
    notices*: bool = false        ## cookie notices hidden
    asTablet*: seq[string] = @["netflix.com"]   ## sites told this is a tablet, whatever `computer` says
    asLaptop*: seq[string]        ## ... a computer
    seen*: int = 0                ## the browser sites are told this is (`SeenNames`): 0 Qaws itself
    seenBy*: seq[SeenBy]          ## ... and those told another one
    seenWords*: string            ## the line that says so, in the person's own words
    colorFrom*: int = 0           ## the window's color: 0 each space's own, 1 the page's, 2 the wallpaper's, 3 none
    away*: int = 0                ## the sidebar put away: 0 small icons, 1 gone
    right*: bool = false          ## the sidebar at the window's end
    helpers*: int = 0             ## screen readers and the like: 0 when one is on, 1 always, 2 never (the engine's tree of a page costs speed)
    tools*: seq[string]           ## the page's buttons the person wants at hand (`PageTools`' names), in their order
    noteW*: int = 380             ## the notes' width beside a page (design pixels)
    zooms*: seq[string]           ## how large each site is made: "site\tpercent", the last changed first
    quick*: seq[string]           ## the person's own words in the command bar: "word\taddress"
    helper*: int = 0              ## who is asked about a page (`Helpers`)
    saidSide*: bool = false       ## how the sidebar comes back was said once
    follow*: bool = true          ## a video that plays goes to the small window as its tab is left
    background*: bool = true      ## what plays goes on with the app away
    pictures*: bool = true        ## a page shown as it was last seen while it wakes
    early*: bool = true           ## the likeliest page begun while its address is typed
    pull*: int = 0                ## the page drawn down at its top loads again: 0 on a phone, 1 everywhere, 2 never
    spaceNames*: bool = true      ## the spaces' names under their icons
    startSites*: bool = true      ## the start page has the sites and pages one was at
    startOff*: seq[string]        ## ... but not these sites
    tips*: bool = true            ## what can be done, said once at its moment
    tipsSaid*: seq[string]
    renew*: bool = true           ## a newer version is looked for once a day
    renewAt*: int64 = 0           ## when it last was
    renewSaid*: string            ## the version it was told of
    renewOf*: string              ## ... the newer one, as it was told of
    renewOn*: int64               ## ... when it was last asked for (0: it is not on its way)
    lastVersion*: string          ## the one that ran last
    roots*: bool = false          ## certificates the person put in on the device are trusted
    phoneComputer*: bool = false  ## `computer`, on a phone's screen: a page as a phone gets it
    footHides*: bool = true       ## a phone's bar goes down as one reads on, and comes back
    turns*: bool = true           ## a phone turned on its side for a video that fills it
    apart*: bool = false          ## the graphics card's work in a process of its own: its driver stopped the app once
    addonsIn*: bool = false       ## there are add-ons: they have a process of their own from the next start
    sites*: seq[string]           ## sites met that can be searched from the command bar (`answers.toLine`)
    meets*: bool = true           ## ... those one visits are added
    coin*: string                 ## the person's own money ("": by the device's region)
    recents*: int = 0             ## Ctrl+Tab: 0 the tabs last used, 1 the list's order
    compact*: bool = false        ## the sidebar's rows closer together
    startsWith*: int = 0          ## Qaws opens: 0 on the last tab, 1 on a new one
    saver*: int = 0               ## less work on a low battery: 0 under a fifth, 1 always, 2 never
    darkSites*: bool = false      ## light sites made dark while Qaws is dark
    lightSites*: seq[string]      ## ... but these
    progress*: bool = false       ## how far a page is read, under its tab's name
    ampOff*: bool = true          ## a page's own address, not its AMP copy
    ytShorts*: bool = false       ## YouTube without its Shorts
    ytNext*: bool = false         ## ... its suggestions
    ytTalk*: bool = false         ## ... its comments
    dohBy*: int = 0               ## whose secure DNS (`DnsNames`)
    dohOwn*: string
    lists*: seq[string]           ## more block lists, by their addresses
    ownRules*: string             ## the person's own: a site to keep out a line, @@site to let one be
    lockPrivate*: bool = false    ## private spaces open with the device's lock
    renames*: bool = true         ## a download's name made readable
    counts*: bool = true          ## a tab's unread count, from its title
    syncOn*: bool = false         ## the tabs open here are seen on the person's other devices
    syncName*: string             ## ... under this name
    syncId*: string
    locked*: bool = true          ## pages in Android's isolated processes, which reach nothing of the device
    serve*: bool = false          ## the `qaws` command answers on this device
    serveKey*: string
    scripts*: seq[string]         ## the person's own scripts: "on\tname\tsites\tcode" (`toScript`)
    ownPast*: bool = true         ## each space shows only what was opened, kept and closed in it; off: every space shows all

  Panel* = enum
    pnNone, pnLibrary, pnSettings, pnAddons, pnReader, pnNote, pnWelcome, pnEasel, pnSpaces, pnSpeed, pnTips,
    pnAwake, pnRules, pnDevices, pnDev
  LibTab* = enum
    ltArchive, ltHistory, ltDownloads, ltLater, ltNotes, ltEasels, ltPasswords
  Down* = object
    id*: int
    name*, url*, mime*, uri*, state*: string
    size*, got*: int64
    at*, since*: int
    heard*: int                     ## (when more of it last came)
    was*: int64
    speed*: float
    private*: bool                ## begun in a private space: not kept
    parts*: bool                  ## it comes in parts: it can be put to rest
    when0*: int64                 ## the time it was there (seconds)
  Addon* = object
    id*, name*, version*, about*, by*, options*, icon*, page*: string
    on*, private*, inTab*: bool
    perms*, sites*: seq[string]
  AddonButton* = object
    title*, badge*, icon*: string
    back*: Color
    on*: bool
  Asked* = object
    ## Something waiting for the person (the engine's, a page's, an add-on's).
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
  onTop*: Panel                          ## what lies over the page area
  libTab*: LibTab
  libAll*: bool                          ## ... with every space's, not this one's alone
  downs*: seq[Down]                      ## the last first
  downsNew*: bool                        ## one came that was not looked at yet
  addons*: seq[Addon]
  buttons*: OrderedTable[string, AddonButton]
  asks*: seq[Asked]
  dirtyModel*, dirtyPrefs*, dirtyHistory*, dirtyDowns*, dirtyPicks*, dirtySeen: int   ## (`ui.now` each last changed; 0: kept)
  downsKept*: int                   ## (when the downloads on their way were last kept)
  seenLines = ""                    # (pages seen since the history was last written, a line each)
  seenKept = 0                      # (... and how long the file with those of before is)
  lastFocus*: int                        ## the pane that has the page's keys (a row's id)
  notice*: string                        ## the last trouble the engine told, for the diagnostics
  troubles*: seq[string]
  arabic*: bool
  listCount*: int                        ## sites on the block list
  smallScreen*: bool                     ## a phone's screen, or a folding phone's shut
  lowPower*: bool                        ## the battery is low (or the person asks for it): less is done

proc dataDir*(): string =
  let e = getEnv("QAWS_DATA")
  if e.len > 0: e else: services.dataDir("qaws")

proc computerNow*(): bool = (if smallScreen: prefs.phoneComputer else: prefs.computer)
  ## Whether sites are told this is a computer, where nothing else was said of them: a tablet yes, a phone no.

proc driverFell*(faults: string): bool =
  ## Whether what stopped the app the last time was the graphics card's driver.
  let i = faults.rfind("--- the app stopped")
  if i < 0: return false
  let last = faults[i .. ^1].toLowerAscii
  for d in ["libgles", "libegl", "libgsl", "libmali", "maleoon", "vulkan", "llvm-glnext", "libpvr", "libsrv_um"]:
    if d in last: return true

proc tryingFile*(): string = dataDir() / "trying"      ## there while a start has not lasted yet
proc prefsFile*(): string = dataDir() / "prefs.json"
proc modelFile*(): string = dataDir() / "qaws.json"

proc loadPrefs*() =
  var at: int64
  prefs = Prefs()
  discard readKept(prefsFile(), proc (text: string): bool =
    try:
      var p = Prefs()                # (not `var p: Prefs`: what the file does not say stays as it is meant to be)
      p.fromJson(parseJson(text), Joptions(allowMissingKeys: true, allowExtraKeys: true))
      prefs = p
      true
    except CatchableError, Defect: false, at)
  prefs.sideW = clamp(prefs.sideW, 220, 420)
  prefs.engine = clamp(prefs.engine, 0, Engines.high)
  prefs.textSize = clamp(prefs.textSize, 50, 200)
  prefs.draw = clamp(prefs.draw, 0, 1)

proc siteZoom*(host: string): int =
  ## How large the person has the site `host`, in percent.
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
  ## Till 1.8 each tab had a size of its own: it is its site's now.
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
  ## Whether what belongs to that space is shown in the one that is on the screen.

proc hiddenHere*(i: int): bool = i != m.at and (prefs.ownPast or m.spaces[i].private)
  ## Whether the tabs of space `i` are not told of in the one on the screen.

proc house*(m: var Model; h: var seq[Visit]; first: int): bool =
  ## What was kept before each space had a past of its own given to the space it most likely is of.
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
  ## The first space that is not a private one.
  for s in m.spaces:
    if not s.private: return s.id
  m.spaces[0].id

var tabsFrom*: tuple[how: Kept; at: int64]
  ## Where the tabs one has were read from as Qaws began.

proc modelOf*(text: string; into: var Model): bool =
  ## Whether `text` is what was kept of the tabs, notes and spaces: then `into` is it.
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
  # (the history as it was last written whole, and what was seen after that)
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
  # (the downloads of before: their numbers under 0, the engine's begin at 1 each time)
  downs.setLen(0)
  try:
    for x in parseJson(readFile(dataDir() / "downs.json")).getElems:
      downs.add Down(id: -(downs.len + 1), name: x{"name"}.getStr, url: x{"url"}.getStr, mime: x{"mime"}.getStr, uri: x{"uri"}.getStr,
                     state: x{"state"}.getStr, size: x{"size"}.getBiggestInt, got: x{"got"}.getBiggestInt(x{"size"}.getBiggestInt), when0: x{"at"}.getBiggestInt)
      # (on its way as the app was ended: what is there of it waits)
      if downs[^1].state == "going": downs[^1].state = "paused"
  except CatchableError: discard

proc changed*() =
  ## The model changed: kept a moment later.
  dirtyModel = max(1, ui.now)
  ui.redraw = true

proc prefsChanged*() =
  dirtyPrefs = max(1, ui.now)
  ui.redraw = true

proc writeLater(path, text: string; days = false; sync = true) =
  ## (off the frame; of two writings of one file the later one stays, whichever is done first)
  let n = nextNumber()
  discard job(proc (): bool {.gcsafe.} = keepWhole(path, text, n, days, sync), key = "keep:" & path)

var beforeKeep*: proc () = nil      ## (what is held elsewhere put into the model first: a note being written)

proc orNow(wait: bool; what: proc (): bool {.gcsafe.}) =
  if wait: discard what() else: discard job(what)

proc keepHistory(wait: bool) =
  ## All of it, newest first; the lines written since the last time are in it.
  let (path, late, text, n) = (dataDir() / "history.txt", dataDir() / "history.new", historyText(history), nextNumber())
  seenLines = ""
  seenKept = 0
  orNow(wait, proc (): bool {.gcsafe.} = keepOver(path, late, text, n))

proc keepSeen(wait: bool) =
  ## Only what was seen since: a line added to a file, not a megabyte written anew for each page.
  let (path, late, text, n) = (dataDir() / "history.txt", dataDir() / "history.new", seenLines, nextNumber())
  seenKept += text.len
  seenLines = ""
  orNow(wait, proc (): bool {.gcsafe.} = addTo(late, path, text, n))

proc keepNow*(wait = false) =
  ## What changed written (`wait`: here, now -- the app is going away).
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

var onRefused*: proc () {.nimcall.} = nil    ## the device did not take what was to be kept: it is full

proc keepSome*() =
  ## (once a frame: what changed a second and a half ago)
  if refusals() > 0:
    # (none of it is lost: it is here, and is written again a little later)
    let again = ui.now + 20_000
    (dirtyModel, dirtyPrefs, dirtyHistory, dirtyPicks) = (again, again, again, again)
    if onRefused != nil: onRefused()
  for d in [dirtyModel, dirtyPrefs, dirtyHistory, dirtyDowns, dirtyPicks, dirtySeen]:
    if d > 0:
      if ui.now - d > 1500:
        keepNow()
        return
      wakeIn(1600)

# ---- a tab's history and place, for the next start ------------------------------------------------

proc stateFile(id: int): string = dataDir() / "state" / $id & ".json"

proc pictureFile*(id: int): string = dataDir() / "state" / $id & ".jpg"
  ## The page of tab `id` as it was last seen: shown while it wakes. Never of a private space.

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
  ## Every tab's kept history, place and picture gone: other tabs have their numbers now.
  try:
    for k, p in walkDir(dataDir() / "state"): removeFile(p)
  except CatchableError: discard

proc forgetPictures*() =
  ## Every page's picture gone (the history or what is kept for speed cleared, the setting off).
  let dir = dataDir() / "state"
  discard job(proc (): bool {.gcsafe.} =
    try:
      for k, p in walkDir(dir):
        if p.endsWith(".jpg"): removeFile(p)
    except CatchableError: discard
    true)

proc sweepStates*() =
  ## (once, as the app starts: states of tabs that are gone)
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

# ---- the engine's settings --------------------------------------------------------------------------

proc androidKey(name: string): (int, int) =
  ## ("Ctrl+T" as Android's key code and its Ctrl (1), Alt (2), Shift (4))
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
  "Ctrl+Shift+A", "Ctrl+Shift+L", "Ctrl+Shift+K", "Ctrl+O", "Ctrl+Alt+Tab", "Ctrl+Alt+Up", "Ctrl+Alt+Down", "Back"]
  ## The app's own shortcuts, kept from the pages.

proc speedSettings*(): JsonNode =
  ## The engine's own settings for speed (about:config's names), as the person has them. Each is one
  ## this engine still reads (GeckoView 162's own list), with its default where it matters.
  # (`p`: little, balanced, fastest -- a tablet short of memory has one less than it asks for)
  let p = clamp(prefs.power - (if deviceMemory() in 1'i64 .. 5_000_000_000'i64: 1 else: 0), 0, 2)
  let roomy = p == 2
  let spare = deviceMemory() > 7_000_000_000'i64
  result = %*{
    # a finger: what it does is seen at once. (A page that listens to touches may hold the scroll back:
    # 600 ms by default, till it answers; a tap waits 300 ms for a second one where two would zoom)
    "apz.content_response_timeout": 200, "apz.allow_double_tap_zooming": not prefs.taps, "ui.touch_activation.delay_ms": 30,
    "apz.touch_start_tolerance": "0.05",
    # ... and as it goes by: on Android the engine has half a screen of the page ready beyond what is seen, a phone's
    # measure; thrown fast on a large screen, the page came in white. With memory to spare more of it, as on a computer
    "apz.y_skate_size_multiplier": (if spare: ["1.5", "2.5", "3.5"][p] else: "1.5"),
    # drawing: the graphics card's, its programs kept made between two starts
    "gfx.webrender.all": true, "gfx.webrender.software": false, "gfx.webrender.program-binary-disk": true,
    "gfx.canvas.accelerated": true, "gfx.canvas.accelerated.cache-size": [128, 256, 512][p], "gfx.content.skia-font-cache-size": [5, 12, 20][p],
    # pictures: read in larger bites; unpacked, they may fill a quarter of the tablet's memory (3 GB of 12)
    # and stay a minute after they were seen: a bound that fits, and gone sooner
    "image.mem.decode_bytes_at_a_time": 32768, "image.mem.surfacecache.max_size_kb": [196608, 524288, 1048576][p],
    "image.mem.surfacecache.min_expiration_ms": [15000, 30000, 60000][p], "image.mem.shared.unmap.min_expiration_ms": [15000, 30000, 60000][p],
    # scripts: compiled once and kept from a page's second visit (not its fourth); their rubbish taken
    # away by two threads, not one: shorter stops
    "dom.script_loader.bytecode_cache.strategy": 1, "javascript.options.mem.gc_parallel_marking": p > 0,
    "javascript.options.compact_on_user_inactive_delay": [5000, 15000, 300000][p],
    # the network: more at once, nothing paced, addresses and keys kept longer -- over a restart too
    "network.http.max-connections": 900, "network.http.max-persistent-connections-per-server": 10,
    "network.http.max-urgent-start-excessive-connections-per-host": 5, "network.http.request.max-start-delay": 5,
    "network.http.pacing.requests.enabled": false,
    "network.dnsCacheExpiration": 3600, "network.ssl_tokens_cache_capacity": 10240, "network.ssl_tokens_cache_persistence": true,
    "network.http.speculative-parallel-limit": (if prefs.ahead and not lowPower: 20 else: 0),
    "network.dns.disablePrefetch": not prefs.ahead, "network.dns.disablePrefetchFromHTTPS": not prefs.ahead, "network.prefetch-next": prefs.ahead,
    # (the page a site says is the likely next one, fetched before it is pressed)
    "dom.speculation_rules.enabled": prefs.ahead and not lowPower,
    "network.http.http3.enable": true, "network.http.http3.enable_0rtt": true, "security.tls.enable_0rtt_data": true,
    # (Android's own resolver is also asked for each site's HTTPS record, and waited for up to 20 seconds:
    # many routers and private DNS servers never answer that, and every new site hangs. Not asked)
    "network.dns.native_https_query": false, "network.dns.native_https_timeout_android": 2000, "dom.security.https_first": true,
    # (its own checks of the network: Android has them)
    "network.captive-portal-service.enabled": false, "network.connectivity-service.enabled": false,
    # what was seen kept: half a gigabyte of pages on the disk; the last pages whole in memory, so Back is
    # at once (-1: as many as the engine sees fit for the memory there is)
    "browser.sessionhistory.max_total_viewers": [1, 4, -1][p],
    "browser.cache.disk.smart_size.enabled": false, "browser.cache.disk.capacity": 512000, "browser.cache.disk.metadata_memory_limit": (if roomy: 4096 else: 1024),
    "media.memory_cache_max_size": [8192, 16384, 65536][p],
    # processes: some 80 MB each. The tabs awake share this many (a site one signs in to has its own)
    "dom.ipc.processCount": [2, 4, 8][p],
    # ... and one kept ready for the next site, but where memory is short
    "dom.ipc.processPrelaunch.enabled": p > 0,
    # (a process of its own for the graphics card's work is 50 MB more, one more to start before the first
    # picture, and one more for each touch to go through. Its use -- a driver that falls over takes that
    # process alone -- is worth it only where memory is plenty, or once a driver did: `driverFell`)
    "layers.gpu-process.enabled": roomy or prefs.apart,
    # (without that process the engine turns 3D pages, WebGL, and the graphics card for a page's drawings off, but where
    # it is told that they may be in the app's own, as on a computer with Linux)
    "webgl.allow-in-parent": true, "gfx.canvas.accelerated.allow-in-parent": true,
    # scripts' newest things, each process's: they may grow to 64 MB before they are looked through
    "javascript.options.mem.nursery.max_kb": [16384, 32768, 65536][p],
    "browser.cache.memory.capacity": [8192, 24576, -1][p], "media.memory_caches_combined_limit_kb": [32768, 131072, 524288][p],
    # (the engine's hunt for its own memory mistakes, on where there are eight gigabytes: it is there for the crash
    # reports, and Qaws sends none)
    "memory.phc.enabled": false,
    # an add-on that reads its lists in for the first time is not stopped half way
    "dom.max_ext_content_script_run_time": 0,
    # a sign-in page asks for a passkey as it loads: on Android the system's whole sheet, unasked. Only on a press
    "security.webauthn.enable_conditional_mediation": false,
    # what the person chose
    "permissions.default.image": (if prefs.images: 1 else: 2),
    "general.smoothScroll": prefs.motion, "ui.prefersReducedMotion": (if prefs.motion: 0 else: 1),
    "media.eme.enabled": prefs.drm,
    # (whether a film may begin by itself: known to the engine beforehand. Asked for each page, as it does on Android
    # else, a page that comes quickly had decided before the answer was there, and a silent film stood still)
    "media.geckoview.autoplay.request": false, "media.autoplay.default": [0, 1, 5][clamp(prefs.autoplay, 0, 2)],
    "media.autoplay.block-webaudio": true,
    # an address filled in a form: the engine finds the boxes, wherever the person is and in Arabic too; no cards
    "extensions.formautofill.addresses.enabled": prefs.places, "extensions.formautofill.addresses.supported": "on",
    "extensions.formautofill.supportRTL": true, "extensions.formautofill.creditCards.enabled": false,
    # (a PDF's own scripts are not run: a page's worth of doors for a form that adds up)
    "pdfjs.enableScripting": false,
    # nothing sent about how it is used
    "toolkit.telemetry.enabled": false, "datareporting.healthreport.uploadEnabled": false}

proc listed(l: openArray[string]; host: string): bool =
  for s in l:
    if host == s or host.endsWith("." & s): return true

proc asComputer*(host: string): bool =
  ## Whether a site is told this is a computer (the engine's side decides the same way).
  if listed(prefs.asTablet, host): false elif listed(prefs.asLaptop, host): true else: computerNow()

proc seenWhat*(host: string): int = prefs.seenBy.seenAs(host, clamp(prefs.seen, 0, SeenWords))
  ## What a site is told this browser is.

proc seenLine*(who: int): string = seenText(who, nowSec(), engineVersion, prefs.seenWords, smallScreen)

proc seenPlaces(): JsonNode =
  ## ... for the engine: every site's line, and the ones with a line of their own ("": as Qaws).
  result = %*{"all": seenLine(prefs.seen), "sites": []}
  for x in prefs.seenBy: result["sites"].add %*[x.site, seenLine(x.who)]

proc tellNames*() =
  ## The engine's background page told which sites are told another browser: what a page's scripts find of it, and
  ## the headers Chrome has for it (`names.js`).
  var l = newJArray()
  if prefs.seen != 0 and seenLine(prefs.seen).len > 0: l.add %*{"site": "", "hints": hints(seenLine(prefs.seen))}
  for x in prefs.seenBy: l.add %*{"site": x.site, "own": seenLine(x.who).len == 0, "hints": hints(seenLine(x.who))}
  ask("inject.names", $(%*{"t": "names", "list": l}))

proc setAsComputer*(host: string; on: bool) =
  ## ... as the person wants it for this site from now on.
  let s = siteOf(host)
  if s.len == 0: return
  for l in [addr prefs.asTablet, addr prefs.asLaptop]:
    for i in countdown(l[].high, 0):
      if l[][i] == s or host == l[][i]: l[].delete(i)
  if on != computerNow():
    if on: prefs.asLaptop.add s else: prefs.asTablet.add s

const DnsNames* = [("Cloudflare", "https://mozilla.cloudflare-dns.com/dns-query"), ("Quad9", "https://dns.quad9.net/dns-query"),
  ("AdGuard", "https://dns.adguard-dns.com/dns-query"), ("Mullvad", "https://dns.mullvad.net/dns-query"), ("Google", "https://dns.google/dns-query"),
  ("NextDNS", "https://dns.nextdns.io/"), ("Your Own", "")]
  ## Who looks names up in secret, for those who want that (the last: an address the person gives).

proc dnsUrl*(): string =
  let i = clamp(prefs.dohBy, 0, DnsNames.high)
  if i == DnsNames.high and prefs.dohOwn.startsWith("https://"): prefs.dohOwn
  elif i == DnsNames.high: DnsNames[0][1]
  else: DnsNames[i][1]

proc tellEngine*(dark: bool) =
  ## The engine's settings from the person's (told as it starts, and when they change).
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
      "offline": [tr("You are offline"), tr("Check the Wi-Fi or the mobile data, then try again.")],
      "host": [tr("This site was not found"), tr("Its address may be mistyped, or the network's name server does not know it.")],
      "refused": [tr("The site did not answer"), tr("It is there, but it turned the connection down. It may be busy or being worked on.")],
      "timeout": [tr("The site took too long"), tr("It may be busy, or the connection is slow.")],
      "reset": [tr("The connection was cut"), tr("Something between here and the site dropped it.")],
      "loop": [tr("The page goes in circles"), tr("The site keeps sending you back and forth. Clearing its cookies often mends it.")],
      "cert": [tr("This connection is not private"), tr("The site could not prove it is the one you asked for. Someone may be reading what you send.")],
      "hsts": [tr("This connection is not private"), tr("The site could not prove it is the one you asked for, and it asks never to be opened that way.")],
      "https": [tr("This site has no secure connection"), tr("What you read and send there can be seen on the way.")],
      "unsafe": [tr("A dangerous site"), tr("It is known for stealing passwords or putting harmful apps on devices.")],
      "other": [tr("This page did not open"), tr("Something went wrong on the way to it.")]}}
  # (a screen reader finds a page where fingers do: the panel over it, QawsPad.java)
  directTouch = prefs.touch or ask("reads") == "1"
  configure()

proc dragStyle*(s: Style): string =
  ## A site's own style as CSS.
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
  ## The notices of the services most sites use for them (hidden: neither accepted nor refused).

type Script* = object
  ## A script of the person's own, run on the sites it is for.
  on*: bool
  name*, sites*, code*: string     ## (sites: "example.com other.test", or "*")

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
  ## Every site's own style told to the engine: in each page from its first moment.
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
  ## The ad and tracker sites the app comes with (some 22,000).

proc listFile*(): string = dataDir() / "blocklist.txt"

const
  StartStamp = static("own" & $hash(StartHosts))
  StartCount = static:
    var n = 0
    for l in StartHosts.splitLines:
      if l.len > 0 and l[0] != '#': inc n
    n

proc ownRules*(): tuple[keepOut, letBe: seq[string]] =
  ## The person's own lines: a site to keep out, "@@site" one to let be.
  for l in prefs.ownRules.splitLines:
    var s = l.strip
    if s.len == 0 or s[0] in {'#', '!'}: continue
    let free = s.startsWith("@@")
    if free: s = s[2 .. ^1]
    let h = hostsOf(if s.startsWith("||"): s else: "0.0.0.0 " & (if "://" in s: hostOf(s) else: s.split('/')[0].strip(chars = {'*', '.', ' '})))
    if h.len == 1: (if free: result.letBe.add h[0] else: result.keepOut.add h[0])

proc listStamp(): string =
  ## Which list there is: the one fetched, else the app's own -- with the person's own lines.
  let f = listFile()
  let own = if prefs.ownRules.strip.len > 0: "+" & $hash(prefs.ownRules) else: ""
  try:
    if fileExists(f): return "got" & $getFileSize(f) & "-" & $getLastModificationTime(f).toUnix & own
  except CatchableError: discard
  StartStamp & own

proc letBeAll(): seq[string] = prefs.spared & ownRules().letBe

var
  judged: Table[string, bool]      # (the sites gone to: on the list?)
  goneTo: seq[string]              # (... those that are)

proc listChanged() = judged.clear()

proc tellBlock*() =
  ## Which sites are kept out told to the engine's own part. It has the list itself from the last time;
  ## where it does not, it asks (`sendHosts`).
  listCount = if fileExists(listFile()): prefs.listSites else: StartCount
  listChanged()
  ask("block", $(%*{"t": "block", "on": prefs.ads, "spared": letBeAll(), "stamp": listStamp()}))

proc listHas*(text, h: string): bool =
  ## Whether site `h` is on the list `text`: one a line, or as a hosts file or an ad blocker's list writes it.
  var i = text.find(h)
  while i >= 0:
    let e = i + h.len
    if (i == 0 or text[i - 1] in {'\n', ' ', '\t', '|'}) and (e >= text.len or text[e] in {'\n', '\r', ' ', '\t', '^', '#'}): return true
    i = text.find(h, e)

proc pageBegins*(url: string) =
  ## A site on the list that is itself gone to has all it asks: the engine's part is told of it. (It has no list
  ## of its own for that: twenty thousand sites twice, read at every start.)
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
  ## The whole list handed over, read and written off the frame, nothing of it kept here.
  let f = listFile()
  let begin = StartHosts
  let own = ownRules()
  let head = $(%*{"t": "block", "on": prefs.ads, "spared": letBeAll(), "stamp": listStamp()})
  var j: Job[(string, int)]
  j = job(proc (): (string, int) {.gcsafe.} =
    var l = try: (if fileExists(f): hostsOf(readFile(f)) else: hostsOf(begin))
            except CatchableError: hostsOf(begin)
    if own.letBe.len > 0 or own.keepOut.len > 0:
      # (a site let be is not on the list, nor is what it is a part of)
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
