## What the whole app shares: the model, the person's settings, what is open over the page, and how
## all of it is kept on the device.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, jsonutils, os, tables, times, sets, strutils]
import retroui, retroui/jobs
from retroui/uirelays/services import nil
import model, omni, engine

const
  Version* = "1.0.0"
  AppId* = "net.foxoman.qaws"
  Home* = "https://github.com/foxoman/qaws"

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
    sleep*: int = 10              ## minutes out of sight before a tab sleeps (0: never)
    awake*: int = 0               ## tabs awake at once (0: by the device's memory)
    ahead*: bool = true           ## sites a page links to looked up before they are pressed
    images*: bool = true
    webfonts*: bool = true
    js*: bool = true
    motion*: bool = true
    autoplay*: int = 1            ## 0 all, 1 silent ones, 2 none
    logins*: bool = true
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
    draw*: int = 0                ## the window drawn with: 0 the system's best (Vulkan), 1 OpenGL
    follow*: bool = true          ## a video that plays goes to the small window as its tab is left
    background*: bool = true      ## what plays goes on with the app away

  Panel* = enum
    pnNone, pnLibrary, pnSettings, pnAddons, pnReader, pnNote, pnWelcome
  LibTab* = enum
    ltArchive, ltHistory, ltDownloads, ltNotes, ltPasswords
  Down* = object
    id*: int
    name*, url*, mime*, uri*, state*: string
    size*, got*: int64
    at*, since*: int
    was*: int64
    speed*: float
    private*: bool                ## begun in a private space: not kept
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
  downs*: seq[Down]                      ## the last first
  addons*: seq[Addon]
  buttons*: OrderedTable[string, AddonButton]
  asks*: seq[Asked]
  dirtyModel*, dirtyPrefs*, dirtyHistory*, dirtyDowns*: int   ## (`ui.now` each last changed; 0: kept)
  lastFocus*: int                        ## the pane that has the page's keys (a row's id)
  notice*: string                        ## the last trouble the engine told, for the diagnostics
  troubles*: seq[string]
  arabic*: bool
  listCount*: int                        ## sites on the block list

proc dataDir*(): string =
  let e = getEnv("QAWS_DATA")
  if e.len > 0: e else: services.dataDir("qaws")

proc loadPrefs*() =
  let f = dataDir() / "prefs.json"
  prefs = Prefs()
  if fileExists(f):
    try: prefs.fromJson(parseJson(readFile(f)), Joptions(allowMissingKeys: true, allowExtraKeys: true))
    except CatchableError: prefs = Prefs()
  prefs.sideW = clamp(prefs.sideW, 220, 420)
  prefs.engine = clamp(prefs.engine, 0, Engines.high)
  prefs.textSize = clamp(prefs.textSize, 50, 200)
  prefs.draw = clamp(prefs.draw, 0, 1)

proc loadAll*() =
  createDir(dataDir())
  createDir(dataDir() / "state")
  loadPrefs()
  m = load(dataDir() / "qaws.json")
  try: history = historyOf(readFile(dataDir() / "history.txt"))
  except CatchableError: history = @[]
  try: picks = picksOf(readFile(dataDir() / "picks.json"))
  except CatchableError: picks = Picks()
  # (the downloads of before: their numbers under 0, the engine's begin at 1 each time)
  downs.setLen(0)
  try:
    for x in parseJson(readFile(dataDir() / "downs.json")):
      downs.add Down(id: -(downs.len + 1), name: x{"name"}.getStr, url: x{"url"}.getStr, mime: x{"mime"}.getStr, uri: x{"uri"}.getStr,
                     state: x{"state"}.getStr, size: x{"size"}.getBiggestInt, got: x{"size"}.getBiggestInt)
  except CatchableError: discard

proc changed*() =
  ## The model changed: kept a moment later.
  dirtyModel = max(1, ui.now)
  ui.redraw = true

proc prefsChanged*() =
  dirtyPrefs = max(1, ui.now)
  ui.redraw = true

proc writeLater(path, text: string) =
  ## (off the frame; two writes of one file are done in the order asked: the last wins)
  discard job(proc (): bool {.gcsafe.} =
    try:
      keep(path, text)
      true
    except CatchableError: false, key = "keep:" & path)

proc keepNow*(wait = false) =
  ## What changed written (`wait`: here, now -- the app is going away).
  template put(name, text: string) =
    if wait:
      try: keep(dataDir() / name, text)
      except CatchableError as e: troubles.add "not kept: " & name & ": " & e.msg
    else: writeLater(dataDir() / name, text)
  if dirtyModel > 0: put("qaws.json", m.toText)
  if dirtyPrefs > 0: put("prefs.json", $prefs.toJson)
  if dirtyHistory > 0:
    put("history.txt", historyText(history))
    put("picks.json", picks.toText)
  if dirtyDowns > 0:
    var l = newJArray()
    for d in downs:
      if d.private or l.len >= 200 or d.state == "going": continue
      l.add %*{"name": d.name, "url": d.url, "mime": d.mime, "uri": d.uri, "state": d.state, "size": d.size}
    put("downs.json", $l)
  dirtyModel = 0
  dirtyPrefs = 0
  dirtyHistory = 0
  dirtyDowns = 0

proc keepSome*() =
  ## (once a frame: what changed a second and a half ago)
  for d in [dirtyModel, dirtyPrefs, dirtyHistory, dirtyDowns]:
    if d > 0:
      if ui.now - d > 1500:
        keepNow()
        return
      wakeIn(1600)

# ---- a tab's history and place, for the next start ------------------------------------------------

proc stateFile(id: int): string = dataDir() / "state" / $id & ".json"

proc keepState*(id: int) =
  let s = stateOf(id)
  if s.len > 2 and s.len < 3_000_000: writeLater(stateFile(id), s)

proc stateKept*(id: int): string =
  try: readFile(stateFile(id))
  except CatchableError: ""

proc forgetState*(id: int) =
  let f = stateFile(id)
  discard job(proc (): bool {.gcsafe.} =
    try: removeFile(f)
    except CatchableError: discard
    true, key = "forget:" & f)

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

const PageKeys* = ["Ctrl+T", "Ctrl+L", "Ctrl+K", "Ctrl+W", "Ctrl+Shift+T", "Ctrl+Shift+N", "Ctrl+S", "F9", "Ctrl+D", "Ctrl+\\",
  "Ctrl+Shift+\\", "Ctrl+Tab", "Ctrl+Shift+Tab", "Ctrl+F", "F3", "F5", "Ctrl+R", "Ctrl+Shift+R", "Ctrl+J", "Ctrl+H", "Ctrl+,",
  "Ctrl+=", "Ctrl+-", "Ctrl+0", "Ctrl+Shift+C", "Ctrl+Shift+D", "Ctrl+P", "Ctrl+1", "Ctrl+2", "Ctrl+3", "Ctrl+4", "Ctrl+5",
  "Ctrl+6", "Ctrl+7", "Ctrl+8", "Ctrl+9", "Alt+1", "Alt+2", "Alt+3", "Alt+4", "Alt+5", "Alt+6", "Alt+7", "Alt+8", "Alt+9",
  "Alt+Left", "Alt+Right", "Ctrl+Alt+Left", "Ctrl+Alt+Right", "Ctrl+Alt+R", "F11", "Ctrl+Shift+E", "Back"]
  ## The app's own shortcuts, kept from the pages.

proc speedSettings*(): JsonNode =
  ## The engine's own settings for speed (about:config's names), as the person has them.
  result = %*{
    # drawing: the graphics card's, the first picture of a page as soon as there is one
    "gfx.webrender.all": true, "gfx.webrender.software": false, "layers.acceleration.force-enabled": true,
    "nglayout.initialpaint.delay": 0, "nglayout.initialpaint.delay_in_oopif": 0,
    "content.notify.interval": 100000,
    # the network: more at once, sites looked up ahead
    "network.http.max-persistent-connections-per-server": 10,
    "network.http.speculative-parallel-limit": (if prefs.ahead: 10 else: 0),
    "network.dns.disablePrefetch": not prefs.ahead, "network.dns.disablePrefetchFromHTTPS": not prefs.ahead,
    "network.prefetch-next": prefs.ahead, "network.predictor.enabled": prefs.ahead,
    "network.http.http3.enable": true, "network.http.http3.enable_0rtt": true, "security.tls.enable_0rtt_data": true,
    # (Android's own resolver is also asked for each site's HTTPS record, and waited for up to 20 seconds:
    # many routers and private DNS servers never answer that, and every new site hangs. Not asked)
    "network.dns.native_https_query": false, "network.dns.native_https_timeout_android": 2000, "dom.security.https_first": true, "network.ssl_tokens_cache_capacity": 10240,
    # what was seen kept close: Back is at once
    "browser.sessionhistory.max_total_viewers": 4,
    "browser.cache.disk.smart_size.enabled": false, "browser.cache.disk.capacity": 512000,
    # an add-on that reads its lists in for the first time is not stopped half way
    "dom.max_ext_content_script_run_time": 0,
    # a sign-in page asks for a passkey as it loads: on Android the system's whole sheet, unasked. Only on a press
    "security.webauthn.enable_conditional_mediation": false,
    # what the person chose
    "permissions.default.image": (if prefs.images: 1 else: 2),
    "general.smoothScroll": prefs.motion, "ui.prefersReducedMotion": (if prefs.motion: 0 else: 1),
    "media.eme.enabled": prefs.drm,
    # nothing sent about how it is used
    "toolkit.telemetry.enabled": false, "datareporting.healthreport.uploadEnabled": false}

proc tellEngine*(dark: bool) =
  ## The engine's settings from the person's (told as it starts, and when they change).
  var ks = newJArray()
  for k in PageKeys:
    let (code, mods) = androidKey(k)
    if code > 0: ks.add %*[code, mods, k]
  config = %*{"tracking": prefs.tracking, "https": prefs.https, "gpc": prefs.gpc, "safebrowsing": prefs.safe,
    "stripparams": prefs.strip, "js": prefs.js, "webfonts": prefs.webfonts, "logins": prefs.logins, "drm": prefs.drm,
    "autoplay": prefs.autoplay, "doh": prefs.doh, "computer": prefs.computer, "slow": defined(qawsLog), "alwayszoom": prefs.alwaysZoom, "fontsize": prefs.textSize / 100,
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
  directTouch = prefs.touch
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

proc tellStyles*() =
  ## Every site's own style told to the engine: in each page from its first moment.
  var items = newJArray()
  for s in m.styles:
    if s.on and (dragStyle(s).len > 0 or s.js.strip.len > 0):
      items.add %*{"site": s.site, "css": dragStyle(s), "js": s.js}
  ask("inject", $(%*{"t": "inject", "items": items}))

const StartHosts* = staticRead("blocklist.txt")
  ## The ad and tracker sites the app comes with (some 22,000).

proc tellBlock*(hosts: seq[string] = @[]) =
  ## The ads' and trackers' sites told to the engine's own part (`hosts`: from the list fetched).
  var j = %*{"t": "block", "on": prefs.ads, "spared": prefs.spared}
  if hosts.len > 0: j["hosts"] = %hosts
  ask("block", $j)

proc listFile*(): string = dataDir() / "blocklist.txt"

proc readBlock*() =
  ## The block list read and told, off the frame.
  let f = listFile()
  let begin = StartHosts
  var j: Job[seq[string]]
  j = job(proc (): seq[string] {.gcsafe.} =
    try: (if fileExists(f): hostsOf(readFile(f)) else: hostsOf(begin))
    except CatchableError: hostsOf(begin),
    onDone = proc () =
      tellBlock(j.value)
      listCount = j.value.len)

proc visited*(url, title: string) =
  history.visit(url, title, getTime().toUnix)
  dirtyHistory = max(1, ui.now)
