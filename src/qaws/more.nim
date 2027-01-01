## More pages: What Is Awake, link rules, other devices and developer tools.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, tables, algorithm]
import retroui, retroui/[system, device, allow]
from retroui/uirelays/services import systemCall
import model, omni, engine, state, look, acts, panels, getlist, devices, serve, setlist, contacts, renew

# ---- what is awake ---------------------------------------------------------------------------------------

proc whyAwake(id: int; l: ptr Live): string =
  if id in panes(): "Visible"
  elif l.media.playing: "Playing"
  elif l.loading: "Loading"
  else:
    var held = false
    withRow(m, id, r): held = r.awake
    if held: "Kept awake by you" elif l.typed: "Has text you typed" else: "Used recently"

proc awakePanel*(r: Rect) =
  ## Lists the open tabs and the sleeping ones with the reason and actions.
  frame0(r)
  pushFrame(title0(r, "Awake Tabs"))
  scrollPage("qaws:awake", dp(680), 0, dp(24)):
    var up, down: seq[(int, int)]
    for id, l in lives:
      if id <= 0 or not m.has(id): continue
      if l.started and not l.asleep: up.add (-l.shownAt, id) elif l.asleep: down.add (-l.shownAt, id)
    up.sort()
    down.sort()
    paragraph("Awake tabs use memory and can work in the background. Sleeping tabs use no memory and open again where you left them.", color = pal.soft)
    space(dp(4))
    row(buttonsRow("Free Memory Now", "Pause All")):
      if button(tr("Free Memory Now"), accent = true, enabled = up.len > panes().len, h = dp(42)): act(acSleepAll)
      if button(tr("Pause All"), h = dp(42)): act(acPauseAll)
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
      if go0("Sleep Settings", key = "awakeset"):
        onTop = pnSettings
        setTab = 1
    if sleep0 != 0:
      keepState(sleep0)
      sleepTab(sleep0)
      whySlept[sleep0] = "Put to sleep by you"
    if close0 != 0: closeRow(close0)
  discard popFrame()

# ---- link rules --------------------------------------------------------------------------------------------

var
  ruleSite = ""
  ruleHow, ruleTo = 0
  ruleTry = ""

proc rulesPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Link Rules"))
  scrollPage("qaws:rules", dp(680), 0, dp(24)):
    paragraph("Where links from other apps open. The first matching rule is used. Without a match, the setting Links From Other Apps applies.", color = pal.soft)
    space(dp(4))
    var gone = -1
    var up0 = -1
    # targets: the spaces and the other options
    var places: seq[string]
    var ids: seq[int]
    for s in m.spaces:
      if not s.private:
        places.add s.name
        ids.add s.id
    let own = places.len
    places.add tr("Last used space")
    places.add tr("Quick window")
    places.add tr("New tab in this space")
    if m.routes.len == 0: emptyState("", tr("No rules yet"), h = dp(90), detail = tr("For example: github.com/yourteam always in Work."))
    else:
      tableGroup "":
        for i in 0 ..< m.routes.len:
          let x = m.routes[i]
          var to = own + max(0, x.to - 1)
          if x.to == 0: to = ids.find(x.space)
          let how = case x.how
                    of 1: tr("part of the address")
                    of 2: tr("exact address")
                    else: ""
          let rr = place(0, dp(56), fill = true)
          let h = control(idOfLabel("qaws:rule", $i), rr, arListItem, x.site, focusable = false)
          if pressSeen(h) or (h.hover and canHover()): fill(rr, onGround(if pressSeen(h): 20 else: 9))
          let ink = if x.off: withAlpha(pal.ink, 110) else: pal.ink
          say(rr.x + dp(16), rr.y + dp(8), x.site, ink, style(bold = true), w = rr.w - dp(140))
          say(rr.x + dp(16), rr.y + dp(8) + FontH + dp(2), (if x.off: tr("Off") else: "→ ".replace("→", if arabic: "←" else: "→") & (if to in 0 .. places.high: places[to] else: tr("a deleted space"))) & (if how.len > 0: "  (" & how & ")" else: ""),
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
      tell2("Rule deleted", proc () = (m.routes.insert(was, min(at, m.routes.len)); changed()))
    if up0 > 0:
      swap(m.routes[up0], m.routes[up0 - 1])
      changed()
    space(dp(10))
    label("New Rule", bold = true)
    let w = min(dp(680), r.w - dp(if phoneNow: 30 else: 48))
    discard edit(ruleSite, hint = tr("example.com, or example.com/team"), h = dp(42), w = w)
    accessName(tr("New Rule"))
    discard choices([tr("A site"), tr("Part of the address"), tr("Exact address")], ruleHow, w)
    ruleTo = clamp(ruleTo, 0, places.high)
    row([-1, 0]):
      accessName(tr("Space"))
      discard combo(places, ruleTo)
      if button("Add", accent = true, enabled = ruleSite.strip.len > 2, h = dp(42)):
        let s = ruleSite.strip
        m.routes.add Route(site: (if ruleHow == 0: bareUrl(s).strip(leading = false, chars = {'/'}) else: s), how: ruleHow, to: (if ruleTo < own: 0 else: ruleTo - own + 1), space: (if ruleTo < own: ids[ruleTo] else: 0))
        ruleSite = ""
        changed()
    space(dp(10))
    label("Test an address", bold = true)
    discard edit(ruleTry, hint = "https://", h = dp(42), w = w)
    if ruleTry.strip.len > 3:
      let i = m.ruleFor(toUrl(ruleTry))
      label(if i < 0: tr("No matching rule") else: tr("Matching rule:") & " " & m.routes[i].site, color = pal.soft)
  discard popFrame()

# ---- other devices -----------------------------------------------------------------------------------------

var
  setWay = 0
  setWords, setWords2, setName, setDav = ""
  treeOpen = false
  treeAsked = 0

proc askTree() =
  ## Opens the system folder picker and keeps read and write access to the folder.
  when defined(android):
    discard systemCall("treeAsk", "")
    treeAsked = max(1, ui.now)
  else: treeOpen = true

proc begun(where: string) =
  beginSync(where, setWords.strip, (if setName.strip.len > 0: setName.strip else: deviceName()))
  setWords = ""
  setWords2 = ""
  tell2("Your tabs are synced now")

proc devicesPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Your Other Devices"))
  let w = min(dp(680), r.w - dp(if phoneNow: 30 else: 48))
  scrollPage("qaws:devices", dp(680), 0, dp(24)):
    if not prefs.syncOn:
      paragraph("See the open tabs of your other devices, and send tabs between them.", color = pal.soft)
      paragraph("No account and no server needed. Each device writes one encrypted file to a folder that you sync with Syncthing, Nextcloud or a similar app, or to your own WebDAV server.", color = pal.soft)
      space(dp(6))
      if setName.len == 0: setName = deviceName()
      label("This device's name", bold = true)
      discard edit(setName, h = dp(42), w = w)
      label("Passphrase", bold = true)
      discard edit(setWords, hint = tr("At least four words, the same on every device"), h = dp(42), w = w, password = true)
      discard edit(setWords2, hint = tr("Repeat"), h = dp(42), w = w, password = true)
      label("The file cannot be read without the passphrase. It cannot be recovered, so keep it in a safe place.", color = pal.soft)
      discard segmented([tr("A folder"), tr("WebDAV")], setWay, w = w)
      let same = setWords.strip.len >= 8 and setWords == setWords2
      if setWay == 0:
        if button("Choose the Folder...", accent = true, enabled = same, h = dp(44), w = w): askTree()
      else:
        discard edit(setDav, hint = "https://name:password@cloud.example.com/dav/qaws", h = dp(42), w = w)
        if button("Start", accent = true, enabled = same and (setDav.startsWith("https://") or setDav.startsWith("http://")), h = dp(44), w = w): begun("dav:" & setDav.strip)
        if setDav.startsWith("http://") and '@' in setDav: label("This address is not encrypted. Others on the network can read the server password. Use https if you can.", color = badColor())
      if setWords.len > 0 and setWords.strip.len < 8: label("The passphrase is too short", color = badColor())
      elif setWords2.len > 0 and setWords != setWords2: label("The passphrases do not match", color = badColor())
    else:
      if syncWhy.len > 0:
        label(if syncWhy == "words": tr("The other device uses a different passphrase. Turn this off and on again with the same one.")
              elif syncWhy in ["HTTP 401", "HTTP 403"]: tr("The server does not accept this user name or password. Turn this off and on again to change them.")
              else: tr("The folder could not be read:") & " " & syncWhy, color = badColor())
      if others.len == 0:
        if syncBusy(): spin(r.x + r.w div 2, place(0, dp(80), fill = true).y + dp(40), dp(28), pal.accent)
        else: emptyState("", tr("No other device yet"), h = dp(130), detail = tr("Turn this on in Qaws on your other device, with the same folder and passphrase."))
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
        if go0("Sync Now", detail = (if syncBusy(): tr("Syncing") elif syncAt == 0: "" elif ui.now - syncAt < 60_000: tr("Synced just now") else: ago(nowSec() - (ui.now - syncAt) div 1000))): look()
        if go0("Send This Tab to a Device"): act(acSendTo)
        if go0("Turn Off"): endSync()
  discard popFrame()
  when not defined(android):
    var p {.global.} = ""
    if filePicker(treeOpen, p, fmFolder, [], "Choose a Folder"): begun(p)

proc devicesTend*() =
  ## called once per frame: result of the folder picker
  when defined(android):
    if treeAsked == 0: return
    wakeIn(300)
    let g = systemCall("treePicked", "")
    if g.len == 0: return
    treeAsked = 0
    if '\t' in g and setWords.strip.len >= 8: begun("tree:" & g)

# ---- developer tools ---------------------------------------------------------------------------------------

var
  scriptAt = -1
  scriptNow: Script
  scriptOpen = false

proc devPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Developer Tools"))
  scrollPage("qaws:dev", dp(680), 0, dp(24)):
    tableGroup("The qaws Command", "Controls Qaws from a terminal on this device, such as Termux: qaws tabs, qaws open nim-lang.org, qaws text, qaws shot page.jpg. qaws mcp is for MCP clients. It has no access to private spaces or passwords."):
      if sw("Enable the qaws Command", prefs.serve, about = "Only for apps on this device that have the key."):
        prefsChanged()
        serveNow()
      if prefs.serve:
        if go0("Copy the Install Command", subtitle = tr("Paste it in the terminal once")):
          putClipboardText(command(prefs.serveKey))
          tell2("Copied. Paste it in the terminal")
        if go0("New Key", subtitle = tr("The installed command stops working")):
          prefs.serveKey = ""
          serveNow()
          tell2("New key created. Copy the install command again")
        if tableRow(tr("Last used"), detail = (if servedAt == 0: tr("Not yet") else: $max(0, (ui.now - servedAt) div 60_000) & " " & tr("min ago")), key = "served").clicked: discard
    tableGroup("User Scripts", "Scripts run on their sites after the page has loaded. Only add scripts you trust. They can read everything on the page."):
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
      if go0("Engine Settings (about:config)", key = "devconfig"): newTab("about:config")
      if go0("Copy Diagnostics", key = "devdiag"):
        putClipboardText(diagnostics())
        tell2("Copied. Paste it into your report")
  discard popFrame()
  dialogRoom: dialog(scriptOpen, "Script", 560):
    label("Name")
    discard edit(scriptNow.name, h = dp(40))
    label("Sites (separated by spaces, * = all sites)")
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
      if button("Save", isDefault = true, accent = true, enabled = scriptNow.code.strip.len > 0 and scriptNow.sites.strip.len > 0):
        if scriptAt in 0 .. prefs.scripts.high: prefs.scripts[scriptAt] = toLine(scriptNow) else: prefs.scripts.add toLine(scriptNow)
        prefsChanged()
        tellStyles()
        scriptOpen = false
        tell2("Runs on the next page you open")

# ---- connections ---------------------------------------------------------------------------------------

proc stateOf(key: string): tuple[host, now: string; on: bool] =
  ## The server as it is set now, and if the connection is on.
  result.on = true
  case key
  of "renew": result.on = not fromStore
  of "safe": result.on = prefs.safe
  of "live":
    var hosts: seq[string]
    for s in m.spaces:
      for r in s.pinned:
        if r.folder and r.feed.len > 0 and hostOf(r.feed) notin hosts: hosts.add hostOf(r.feed)
    result.host = hosts[0 ..< min(4, hosts.len)].join(", ") & (if hosts.len > 4: "..." else: "")
    result.on = hosts.len > 0
  of "sync":
    result.on = prefs.syncOn
    if result.on: result.host = whereWords()
  of "doh":
    result.on = prefs.doh > 0
    if result.on: result.host = hostOf(dnsUrl())
  of "hints":
    result.host = hostOf(Engines[clamp(prefs.engine, 0, Engines.high)].hints)
    result.on = prefs.hints and result.host.len > 0
  of "ahead": result.on = prefs.ahead
  of "ask": result.host = hostOf(Helpers[clamp(prefs.helper, 0, Helpers.high)][1])
  of "drm": result.on = prefs.drm
  else: discard
  if not result.on: result.now = "Off"
  elif key in requests: result.now = trn(requests[key], "{n} request", "{n} requests")

proc contactsPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Qaws Connections"))
  scrollPage("qaws:contacts", dp(680), 0, dp(24)):
    paragraph("Qaws has no account, no ads, no analytics and no crash reports. Besides the sites you open and what they load, these are all the servers Qaws and its engine contact. Requests are counted since Qaws was started.", color = pal.soft)
    for w in ContactWhen:
      tableGroup $w:
        for c in Contacts:
          if c.at != w or c.key == "renew" and fromStore: continue
          let s = stateOf(c.key)
          let host = if s.host.len > 0: s.host else: c.host
          if tableRow(tr(c.title), detail = s.now, subtitle = (if host.len > 0 and s.on: host & "\n" else: "") & tr(c.about), lines = 6,
              accessory = (if c.setting: taChevron else: taNone), key = "contact" & c.key).clicked and c.setting: openSetting(c.title)
    tableGroup "":
      if go0("Privacy Policy"): newTab(PolicyAt)
  discard popFrame()

# ---- report a problem ----------------------------------------------------------------------------------

proc reportPanel*(r: Rect) =
  frame0(r)
  pushFrame(title0(r, "Report a Problem"))
  scrollPage("qaws:report", dp(680), 0, dp(24)):
    if reportNow.facts.len == 0:
      reportNow.facts = diagnostics()
      reportNow.device = deviceName() & ", " & osVersion()
    paragraph("The form opens on GitHub with this text filled in. Nothing is sent before you press Create there. Reports are public, and you need a GitHub account.", color = pal.soft)
    label("What did you do, and what happened?")
    discard editArea(reportNow.what, lines = 6)
    label("Site address, if the problem is on a site")
    row([-1, 0]):
      discard edit(reportNow.site, hint = "https://example.com", h = dp(42))
      let u = rowUrl(activeId())
      if button("This Page", h = dp(42), enabled = u.startsWith("http") and not m.cur.private): reportNow.site = u
    discard toggle("Include the diagnostics", reportFacts)
    let whole = Problem(what: reportNow.what, site: reportNow.site.strip, device: reportNow.device, facts: (if reportFacts: reportNow.facts else: ""))
    let ready = reportNow.what.strip.len > 0
    row([-1]):
      if button("Open the Form on GitHub", accent = true, h = dp(46), enabled = ready):
        let (u, short) = issueUrl(whole, Home)
        if short:
          putClipboardText(whole.whole)
          tell2("The text is long. The full text is on the clipboard, paste it into the form")
        newTab(u)
        reportSent = ui.now
    row([-1, -1]):
      if button("Send by E-mail", h = dp(46), enabled = ready): discard retroui.openLink(mailUrl(whole, Mail))
      if button("Copy", h = dp(46), enabled = ready):
        putClipboardText(whole.whole)
        tell2("Copied")
    if reportFacts:
      space(dp(10))
      label("Device, versions and recent errors. Please check the text before you send it.", color = pal.soft)
      var t = reportNow.facts
      discard editArea(t, lines = 14, readOnly = true)
  discard popFrame()
