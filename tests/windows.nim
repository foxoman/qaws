## Opens every window of the app and closes it in the two ways people use: Back (Esc), and a tap beside it. Each must close
## the window and do nothing else: same page, same tabs, no other window. Included in qaws.nim with `-d:qawsWindows`:
##
##   nim c -d:release -d:useMalloc -d:qawsWindows -d:retroCheck -o:build/windows src/qaws.nim
##   QAWS_DATA=/tmp/windows RETRO_SIZE=1280x800 RETRO_TOUCH=1 RETRO_SNAPSHOT=/tmp/w.png RETRO_SCRIPT="wait:300" build/windows
##
## It prints one line per fault and "windows: N tried" at the end, and exits with 1 if there was a fault.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

from retroui/uirelays/input import Event, MouseDownEvent, MouseUpEvent, KeyDownEvent, KeyUpEvent, LeftButton

type
  Win = object
    name: string
    open: proc ()
    isOpen: proc (): bool
    beside: bool                 # a tap beside it closes it
    wide, tall: bool             # only on a wide screen, only on a phone

var
  wins: seq[Win]
  winAt, winStep, winSince = 0
  winWas: string
  winFaults = 0

proc world(): string =
  ## what must stay the same when a window closes
  var tabs = 0
  for s in m.spaces: tabs += s.today.len + s.pinned.len
  result = "tab " & $activeId() & " " & rowUrl(activeId()) & ", " & $tabs & " tabs, space " & $m.at & ", panel " & $onTop
  if asks.len > 0: result.add ", question " & asks[0].kind
  for (name, on) in {"menu": ui.popup != 0, "bar": barOpen, "ask": asks.len > 0, "peek": peeked.open, "site": siteCard,
                     "downloads": downsOpen, "sidebar": sideFloat, "find": finding, "card": cardOpen(), "space card": spaceEdit >= 0,
                     "dialog": ui.dialogTop != 0 and not peeked.open}:
    if on: result.add ", " & name & " open"

proc press(x, y: int) =
  feedEvent Event(kind: MouseDownEvent, x: x * zoomLevel(), y: y * zoomLevel(), button: LeftButton, clicks: 1)
  feedEvent Event(kind: MouseUpEvent, x: x * zoomLevel(), y: y * zoomLevel(), button: LeftButton, clicks: 1)

proc clean() =
  ## closes everything, for the next try
  barOpen = false
  siteCard = false
  downsOpen = false
  sideFloat = false
  finding = false
  spaceEdit = -1
  asks.setLen(0)
  onTop = pnNone
  for x in [addr switchOn, addr outlineOn, addr repairOn, addr seenOn, addr partOn, addr playingOn, addr sendAsk, addr scanOn, addr qrOn,
            addr filmOn, addr bringOn, addr liveAsk]: x[] = false
  if peeked.open: closePeek()
  ui.popup = 0

proc askFor(kind: string): proc () =
  result = proc () =
    asks.add Asked(kind: kind, j: %*{"k": "t" & $activeId(), "site": "https://example.com", "name": "Example", "title": "Example",
                                     "text": "Text", "items": ["One", "Two"], "url": "https://example.com/", "what": "x"}, at: ui.now, text: "text")

proc winList() =
  template win(n: string; how, shown: untyped; side = true; w = false; t = false) =
    wins.add Win(name: n, open: proc () = how, isOpen: proc (): bool = shown, beside: side, wide: w, tall: t)
  for p in [pnLibrary, pnSettings, pnAddons, pnSpaces, pnSpeed, pnTips, pnAwake, pnRules, pnDevices, pnDev, pnContacts, pnReport]:
    (proc (p: typeof(onTop)) = win($p, (onTop = p), onTop == p, side = false))(p)
  win("command bar", startBar(), barOpen)
  win("site card", (siteCard = true), siteCard)
  win("downloads", (downsFor = activeId(); downsOpen = true), downsOpen)
  win("find", (finding = true), finding, side = false)
  win("tab switcher", (switchOn = true), switchOn)
  win("repair", (repairOn = true), repairOn)
  win("user agent", (seenOn = true), seenOn)
  win("QR code", (qrOn = true), qrOn)
  win("video on this device", (filmOn = true), filmOn)
  win("import passwords", (bringOn = true), bringOn)
  win("send tab", (sendAsk = true), sendAsk)
  win("now playing", (playingOn = true), playingOn)
  win("outline", (outlineOn = true; outlineFor = activeId(); headings.setLen(0); headings.setLen(3)), outlineOn)
  win("peek", openPeek("https://example.com/a", from0 = activeId()), peeked.open)
  win("quick window", openPeek("https://example.com/b", quick = true), peeked.open)
  win("space card", (spaceEdit = 0), spaceEdit >= 0)
  # two at once: Back takes the one in front and leaves the other
  win("bar over a peek", (openPeek("https://example.com/c"); winWas = world(); startBar()), barOpen)
  win("question over a peek", (openPeek("https://example.com/c"); winWas = world(); askFor("confirm")()), asks.len > 0, side = false)
  win("peek over find", (finding = true; winWas = world(); openPeek("https://example.com/c")), peeked.open, side = false)
  win("peek over the site card", (siteCard = true; winWas = world(); openPeek("https://example.com/c")), peeked.open, side = false)
  win("card over a peek", (openPeek("https://example.com/c"); winWas = world(); playingOn = true), playingOn)
  # what comes to the front takes the place of a peek
  win("another tab after a peek", (openPeek("https://example.com/c"); newTab("https://example.com/new")), not peeked.open and rowUrl(activeId()).endsWith("/new"), side = false)
  win("settings after a peek", (openPeek("https://example.com/c"); discard doKey("Ctrl+,")), onTop == pnSettings and not peeked.open, side = false)
  win("live folder", (liveAsk = true), liveAsk, side = false)
  win("sidebar", (sideFloat = true), sideFloat, t = true)
  for k in ["qaws:goto", "qaws:make", "qaws:page"]:
    # (a low phone screen is filled by a menu: nothing beside it)
    (proc (k: string) = win("menu " & k, openPopupMenu(k, ui.w div 2, ui.h div 2), ui.popup != 0, side = ui.h > dp(500)))(k)
  for k in ["alert", "confirm", "text", "repost", "app", "home", "leave", "savelogin", "auth", "may", "addon", "clipboard", "refused", "unliked", "nofilm", "account", "login", "color", "date", "popup", "redirect"]:
    (proc (k: string) = win("question " & k, askFor(k)(), asks.len > 0, side = false))(k)

proc fault(s: string) =
  inc winFaults
  stderr.writeLine "FAULT " & $ui.w & "x" & $ui.h & " " & wins[winAt].name & ": " & s

proc leftApp() =
  ## Back found nothing to close: on Android the app goes to the background
  cancelClose()
  if winAt in 0 .. wins.high: fault("Back left the app")

proc windowsStep() =
  ## called in each frame, before anything is drawn
  if ui.now < 4500:                # old tabs are archived first
    wakeIn(100)
    return
  if wins.len == 0:
    clean()
    newTab("https://example.com/")
    winList()
    winSince = ui.now + 1500
  if winAt > wins.high: return
  wakeIn(60)
  let past = ui.now - winSince
  template next() =
    inc winStep
    winSince = ui.now
  let w = wins[winAt]
  if (w.wide and phoneNow) or (w.tall and not phoneNow):
    inc winAt
  else:
    case winStep
    of 0, 4:
      if past > 350:
        winWas = world()
        w.open()                     # can change winWas
        ui.redraw = true
        next()
    of 1, 5:
      if past > 650:
        if not w.isOpen():
          fault("did not open")
          winStep = 7
        elif winStep == 1:
          feedEvent Event(kind: KeyDownEvent, key: KeyEsc)
          feedEvent Event(kind: KeyUpEvent, key: KeyEsc)
        elif phoneNow: press(ui.w div 2, max(ui.safe.top + 4, dp(8)))
        else: press(dp(6), ui.h div 2)
        next()
    of 2, 6:
      if past > 650:
        let how = if winStep == 2: "Back" else: "a tap beside it"
        if w.isOpen(): fault(how & " does not close it: " & world())
        elif world() != winWas: fault(how & " did more than close it: " & winWas & "  ->  " & world())
        clean()
        next()
    of 3:
      if w.beside: next() else: winStep = 7
    else:
      if past > 200:
        winStep = 0
        winSince = ui.now
        inc winAt
  if winAt > wins.high:
    stderr.writeLine "windows: " & $wins.len & " tried at " & $ui.w & "x" & $ui.h & ", " & $winFaults & " faults"
    quit(ord(winFaults > 0))
