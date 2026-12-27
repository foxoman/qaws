## More pages of the app's own: what is awake and why, the rules links follow, the person's other devices,
## and what is there for those who build pages.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, tables, algorithm]
import retroui, retroui/[system, device, allow]
from retroui/uirelays/services import systemCall
import model, omni, engine, state, look, acts, panels, getlist, devices, serve, setlist

# ---- what is awake ---------------------------------------------------------------------------------------

proc whyAwake(id: int; l: ptr Live): string =
  if id in panes(): "On the screen"
  elif l.media.playing: "It plays"
  elif l.loading: "It is loading"
  else:
    var held = false
    withRow(m, id, r): held = r.awake
    if held: "You keep it awake" else: "Used a moment ago"

proc awakePanel*(r: Rect) =
  ## Every tab the engine holds, and those it let go of: why, and what can be done about it.
  frame0(r)
  pushFrame(title0(r, "What Is Awake"))
  scrollPage("qaws:awake", dp(680), 0, dp(24)):
    var up, down: seq[(int, int)]
    for id, l in lives:
      if id <= 0 or not m.has(id): continue
      if l.started and not l.asleep: up.add (-l.shownAt, id) elif l.asleep: down.add (-l.shownAt, id)
    up.sort()
    down.sort()
    paragraph("A tab awake holds its page in memory and may work in the background. Asleep, it holds nothing, and is where you left it when you go to it.", color = pal.soft)
    space(dp(4))
    row([0, 0, -1]):
      if button(tr("Free Memory Now"), accent = true, enabled = up.len > panes().len, h = dp(42)): act(acSleepAll)
      if button(tr("Pause Everything"), h = dp(42)): act(acPauseAll)
      label(trn(up.len, "{n} awake", "{n} awake") & (if lowPower: "  -  " & tr("saving battery") else: ""), color = pal.soft)
    space(dp(6))
    var sleep0, close0 = 0
    if up.len > 0:
      label("Awake", bold = true)
      for (_, id) in up:
        let l = live(id)
        let on = id in panes()
        let hit = line("up" & $id, (if privateRow(id): tr("Private") else: rowTitle(id)), tr(whyAwake(id, l)), url = (if privateRow(id): "" else: rowUrl(id)), glyph = (if privateRow(id): "venetian-mask" else: ""),
                       act = (if on: "" else: "moon"), actTip = "Put to Sleep")
        if hit.done: sleep0 = id
        elif hit.pressed: show(id)
        elif hit.held: keepAwake(id)
    if down.len > 0:
      space(dp(8))
      label("Asleep", bold = true)
      for k, (_, id) in down:
        if k >= 40: break
        let hit = line("down" & $id, (if privateRow(id): tr("Private") else: rowTitle(id)), tr(whySlept.getOrDefault(id, "Not used for a while")), url = (if privateRow(id): "" else: rowUrl(id)),
                       glyph = (if privateRow(id): "venetian-mask" else: ""), act = "x", actTip = "Close Tab")
        if hit.done: close0 = id
        elif hit.pressed: show(id)
    space(dp(8))
    tableGroup "":
      if go0("How Long They Stay Awake", key = "awakeset"):
        onTop = pnSettings
        setTab = 1
    if sleep0 != 0:
      keepState(sleep0)
      sleepTab(sleep0)
      whySlept[sleep0] = "You put it to sleep"
    if close0 != 0: closeRow(close0)
  discard popFrame()

# ---- the rules links follow -------------------------------------------------------------------------------

var
  ruleSite = ""
  ruleHow, ruleTo = 0
  ruleTry = ""

proc rulesPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Rules for Links"))
  scrollPage("qaws:rules", dp(680), 0, dp(24)):
    paragraph("Where a link goes when another app opens it, or when it is shared here: the first rule that fits. Nothing fits: as Links From Other Apps says in the settings.", color = pal.soft)
    space(dp(4))
    var gone = -1
    var up0 = -1
    # (the places a link can go to: the spaces, and the other ways)
    var places: seq[string]
    var ids: seq[int]
    for s in m.spaces:
      if not s.private:
        places.add s.name
        ids.add s.id
    let own = places.len
    places.add tr("The space used last")
    places.add tr("The quick window")
    places.add tr("A new tab here")
    if m.routes.len == 0: emptyState("", tr("No rules yet"), h = dp(90), detail = tr("For example: github.com/yourteam always in Work."))
    else:
      tableGroup "":
        for i in 0 ..< m.routes.len:
          let x = m.routes[i]
          var to = own + max(0, x.to - 1)
          if x.to == 0: to = ids.find(x.space)
          let how = case x.how
                    of 1: tr("anywhere in the address")
                    of 2: tr("the whole address")
                    else: ""
          let rr = place(0, dp(56), fill = true)
          let h = control(idOfLabel("qaws:rule", $i), rr, arListItem, x.site, focusable = false)
          if h.down or (h.hover and canHover()): fill(rr, onGround(if h.down: 20 else: 9))
          let ink = if x.off: withAlpha(pal.ink, 110) else: pal.ink
          say(rr.x + dp(16), rr.y + dp(8), x.site, ink, style(bold = true), w = rr.w - dp(140))
          say(rr.x + dp(16), rr.y + dp(8) + FontH + dp(2), (if x.off: tr("Off") else: "→ ".replace("→", if arabic: "←" else: "→") & (if to in 0 .. places.high: places[to] else: tr("a space that is gone"))) & (if how.len > 0: "  (" & how & ")" else: ""),
              pal.soft, style(size = 0.88), w = rr.w - dp(140))
          let b = dp(36)
          template at(k: int): Rect = rtl(rect(rr.x + rr.w - dp(8) - k * b, rr.y + dp(10), b, b), rr)
          if iconButton("rulex" & $i, "trash-2", "Delete", at(1), ink = pal.soft, size = 17).clicked: gone = i
          if i > 0 and iconButton("ruleu" & $i, "chevron-up", "Move Earlier", at(2), ink = pal.soft, size = 18).clicked: up0 = i
          if h.clicked and not (mouseIn(at(1)) or mouseIn(at(2))):
            m.routes[i].off = not x.off
            changed()
    if gone >= 0:
      let was = m.routes[gone]
      let at = gone
      m.routes.delete(gone)
      changed()
      tell2("The rule is gone", proc () = (m.routes.insert(was, min(at, m.routes.len)); changed()))
    if up0 > 0:
      swap(m.routes[up0], m.routes[up0 - 1])
      changed()
    space(dp(10))
    label("A new rule", bold = true)
    let w = min(dp(680), r.w - dp(if phoneNow: 30 else: 48))
    discard edit(ruleSite, hint = tr("example.com, or example.com/team"), h = dp(42), w = w)
    discard segmented([tr("A site"), tr("Anywhere in the address"), tr("The whole address")], ruleHow, w = w)
    ruleTo = clamp(ruleTo, 0, places.high)
    row([-1, 0]):
      discard combo(places, ruleTo)
      if button("Add", accent = true, enabled = ruleSite.strip.len > 2, h = dp(42)):
        let s = ruleSite.strip
        m.routes.add Route(site: (if ruleHow == 0: bareUrl(s).strip(leading = false, chars = {'/'}) else: s), how: ruleHow, to: (if ruleTo < own: 0 else: ruleTo - own + 1), space: (if ruleTo < own: ids[ruleTo] else: 0))
        ruleSite = ""
        changed()
    space(dp(10))
    label("Try an address", bold = true)
    discard edit(ruleTry, hint = "https://", h = dp(42), w = w)
    if ruleTry.strip.len > 3:
      let i = m.ruleFor(toUrl(ruleTry))
      label(if i < 0: tr("No rule fits it") else: tr("It follows:") & " " & m.routes[i].site, color = pal.soft)
  discard popFrame()

# ---- the person's other devices ----------------------------------------------------------------------------

var
  setWay = 0
  setWords, setWords2, setName, setDav = ""
  treeOpen = false
  treeAsked = 0

proc askTree() =
  ## The system's own folder picker: what is chosen stays Qaws' to read and write.
  when defined(android):
    discard systemCall("treeAsk", "")
    treeAsked = max(1, ui.now)
  else: treeOpen = true

proc begun(where: string) =
  beginSync(where, setWords.strip, (if setName.strip.len > 0: setName.strip else: deviceName()))
  setWords = ""
  setWords2 = ""
  tell2("Your tabs will be on your other devices")

proc devicesPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Your Other Devices"))
  let w = min(dp(680), r.w - dp(if phoneNow: 30 else: 48))
  scrollPage("qaws:devices", dp(680), 0, dp(24)):
    if not prefs.syncOn:
      paragraph("See the tabs open on your phone here and this device's there, open one where you were reading, or send a tab over.", color = pal.soft)
      paragraph("There is no account and no server of mine. Each device writes one file into a folder of yours, locked with words only you know: Syncthing, Nextcloud or any app that keeps a folder the same on your devices carries it. Or a WebDAV address of your own.", color = pal.soft)
      space(dp(6))
      if setName.len == 0: setName = deviceName()
      label("This device's name", bold = true)
      discard edit(setName, h = dp(42), w = w)
      label("Your words", bold = true)
      discard edit(setWords, hint = tr("Four words or more, the same on every device"), h = dp(42), w = w, password = true)
      discard edit(setWords2, hint = tr("Again"), h = dp(42), w = w, password = true)
      label("Without them nobody can read the file. They cannot be brought back: keep them somewhere.", color = pal.soft)
      discard segmented([tr("A folder"), tr("WebDAV")], setWay, w = w)
      let same = setWords.strip.len >= 8 and setWords == setWords2
      if setWay == 0:
        if button("Choose the Folder...", accent = true, enabled = same, h = dp(44), w = w): askTree()
      else:
        discard edit(setDav, hint = "https://name:password@cloud.example.com/dav/qaws", h = dp(42), w = w)
        if button("Begin", accent = true, enabled = same and (setDav.startsWith("https://") or setDav.startsWith("http://")), h = dp(44), w = w): begun("dav:" & setDav.strip)
      if setWords.len > 0 and setWords.strip.len < 8: label("Longer words, please", color = badColor())
      elif setWords2.len > 0 and setWords != setWords2: label("The two are not the same", color = badColor())
    else:
      if syncWhy.len > 0:
        label(if syncWhy == "words": tr("The other device used other words: turn this off here and on again with the same ones.") else: tr("The folder could not be read:") & " " & syncWhy, color = badColor())
      if others.len == 0:
        if syncBusy(): spin(r.x + r.w div 2, place(0, dp(80), fill = true).y + dp(40), dp(28), pal.accent)
        else: emptyState("", tr("No other device yet"), h = dp(130), detail = tr("Turn this on in Qaws on your phone or your other tablet, with the same folder and words."))
      var drop = -1
      for i, d in others:
        space(dp(6))
        block:
          let q = place(0, dp(40), fill = true)
          icon("smartphone", rtl(rect(q.x + dp(4), q.y, dp(24), q.h), q).x + dp(12), q.y + q.h div 2, dp(20), pal.ink)
          say(q.x + dp(38), midY(q, style(bold = true, size = 1.1)), d.name, pal.ink, style(bold = true, size = 1.1), w = q.w - dp(200))
          say(q.x + q.w - dp(160), midY(q), ago(d.at), pal.soft, style(size = 0.9), w = dp(110), align = 2)
          if iconButton("devx" & d.id, "x", "Forget This Device", rtl(rect(q.x + q.w - dp(40), q.y + dp(2), dp(36), dp(36)), q), ink = pal.soft, size = 16).clicked: drop = i
        if d.tabs.len == 0: label("No tabs open there", color = pal.soft)
        for k, x in d.tabs:
          if k >= 60: break
          if line("far" & d.id & $k, (if x.title.len > 0: x.title else: shown(x.url)), hostOf(x.url).replace("www.", "") & (if x.space.len > 0: "  -  " & x.space else: ""), url = x.url, right = ago(x.at), meter = (if x.far > 0.03: x.far else: -1.0)).pressed: openFar(x.url, x.far)
      if drop >= 0: forgetDevice(others[drop])
      space(dp(12))
      tableGroup "":
        if tableRow(tr("This device's name"), detail = prefs.syncName, key = "syncname").clicked: discard
        if tableRow(tr("Where"), detail = whereWords(), key = "syncwhere").clicked: discard
        if go0("Look Again Now", detail = (if syncBusy(): tr("Looking") elif syncAt > 0: tr("Looked a moment ago") else: "")): look()
        if go0("Send This Tab to a Device"): act(acSendTo)
        if go0("Turn This Off"): endSync()
  discard popFrame()
  when not defined(android):
    var p {.global.} = ""
    if filePicker(treeOpen, p, fmFolder, [], "Choose a Folder"): begun(p)

proc devicesTend*() =
  ## (once a frame: the folder the system's picker gave)
  when defined(android):
    if treeAsked == 0: return
    wakeIn(300)
    let g = systemCall("treePicked", "")
    if g.len == 0: return
    treeAsked = 0
    if '\t' in g and setWords.strip.len >= 8: begun("tree:" & g)

# ---- for those who build pages ------------------------------------------------------------------------------

var
  scriptAt = -1
  scriptNow: Script
  scriptOpen = false

proc devPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "For Developers"))
  scrollPage("qaws:dev", dp(680), 0, dp(24)):
    tableGroup("From a Computer", "Firefox on a computer looks into Qaws' pages over a USB cable: about:debugging there, USB debugging on here, in the device's own settings."):
      if sw("Remote Debugging", prefs.usbDebug, about = "Off when you do not use it."): told(true)
    tableGroup("The qaws Command", "For a terminal on this device, Termux for one: qaws tabs, qaws open nim-lang.org, qaws text, qaws shot page.jpg. qaws mcp speaks MCP to a program that works a browser. Private spaces and password boxes are never within its reach."):
      if sw("Answer the qaws Command", prefs.serve, about = "Only programs on this device, only with the key in the command."):
        prefsChanged()
        serveNow()
      if prefs.serve:
        if go0("Copy the Command to Install It", subtitle = tr("Paste it in the terminal once")):
          putClipboardText(command(prefs.serveKey))
          tell2("Copied. Paste it in the terminal")
        if go0("A New Key", subtitle = tr("The command put in before stops working")):
          prefs.serveKey = ""
          serveNow()
          tell2("The key is new: copy the command again")
        if tableRow(tr("Last used"), detail = (if servedAt == 0: tr("Not yet") else: $max(0, (ui.now - servedAt) div 60_000) & " " & tr("min ago")), key = "served").clicked: discard
    tableGroup("Your Scripts", "Run on the sites they are for, once the page is there. Only run what you wrote or trust: a script reads the page as you see it."):
      for i, l in prefs.scripts:
        let x = scriptOf(l)
        if tableRow((if x.name.len > 0: x.name else: tr("Script")), detail = (if x.on: x.sites else: tr("Off")), accessory = taChevron, key = "script" & $i).clicked:
          scriptAt = i
          scriptNow = x
          scriptOpen = true
      if go0("New Script..."):
        scriptAt = -1
        scriptNow = Script(on: true, sites: hostOf(rowUrl(activeId())))
        scriptOpen = true
    tableGroup "":
      if go0("Page Source"): (onTop = pnNone; act(acSource))
      if go0("Every Setting of the Engine", key = "devconfig"): newTab("about:config")
      if go0("Copy the Diagnostics", key = "devdiag"):
        putClipboardText(diagnostics())
        tell2("Copied. Paste it where you report it")
  discard popFrame()
  dialogRoom: dialog(scriptOpen, "Script", 560):
    label("Name")
    discard edit(scriptNow.name, h = dp(40))
    label("Sites (a space between; * is every site)")
    discard edit(scriptNow.sites, hint = "example.com news.test", h = dp(40))
    label("JavaScript")
    discard editArea(scriptNow.code, lines = 9, wrap = false)
    discard toggle("On", scriptNow.on)
    row:
      if scriptAt >= 0 and button("Delete"):
        prefs.scripts.delete(scriptAt)
        prefsChanged()
        tellStyles()
        scriptOpen = false
      spring()
      if button("Cancel"): scriptOpen = false
      if button("Keep", isDefault = true, accent = true, enabled = scriptNow.code.strip.len > 0 and scriptNow.sites.strip.len > 0):
        if scriptAt in 0 .. prefs.scripts.high: prefs.scripts[scriptAt] = toLine(scriptNow) else: prefs.scripts.add toLine(scriptNow)
        prefsChanged()
        tellStyles()
        scriptOpen = false
        tell2("It runs on the next page you open")
