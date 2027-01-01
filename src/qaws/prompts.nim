## Prompts from pages and add-ons in the app's own design: alerts, select lists, logins, dates, colors, permissions and
## add-on installs.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, tables]
import retroui, retroui/[system, device, allow, systemfiles]
import model, omni, engine, state, look, acts, easel

proc permWords(p: string): string =
  ## Readable text for an add-on permission (empty = not worth showing).
  case p
  of "tabs": "See your open tabs and their addresses"
  of "history": "See your browsing history"
  of "bookmarks": "See and change your bookmarks"
  of "downloads", "downloads.open": "Download files and see your downloads"
  of "notifications": "Show notifications"
  of "webRequest", "webRequestBlocking", "webRequestFilterResponse", "webRequestFilterResponse.serviceWorkerScript": "See and block what pages load"
  of "declarativeNetRequest", "declarativeNetRequestFeedback", "declarativeNetRequestWithHostAccess": "Block what pages load"
  of "clipboardRead": "Read the clipboard"
  of "clipboardWrite": "Write to the clipboard"
  of "geolocation": "Know your location"
  of "privacy": "Change the browser's privacy settings"
  of "proxy": "Control the proxy settings"
  of "nativeMessaging": "Exchange messages with other apps"
  of "management": "See and change your other add-ons"
  of "browsingData": "Clear your browsing data"
  of "cookies": "Read and change sites' cookies"
  of "unlimitedStorage": "Store unlimited data on this device"
  of "scripting", "userScripts": "Run scripts in pages"
  of "tabHide": "Hide tabs"
  of "find": "Read the text of every tab"
  else: ""

proc addonPerms*(perms, sites: JsonNode): seq[string] =
  ## Permissions of an add-on as text, without duplicates, most important first.
  var hosts: seq[string]
  for s in sites.getElems:
    let h = s.getStr
    if h == "<all_urls>" or h.startsWith("*://*/") or h.startsWith("http://*/") or h.startsWith("https://*/"):
      if "Read and change every page you open" notin result: result.add "Read and change every page you open"
    else:
      let x = hostOf(h.replace("*://", "https://").replace("*.", ""))
      if x.len > 0 and x notin hosts: hosts.add x
  if result.len == 0 and hosts.len > 0:
    result.add tr("Read and change pages of") & " " & hosts[0 ..< min(3, hosts.len)].join(", ") &
               (if hosts.len > 3: " +" & $(hosts.len - 3) else: "")
  for p in perms.getElems:
    let w = permWords(p.getStr)
    if w.len > 0 and w notin result: result.add w

proc done(i: int; j: JsonNode) =
  if asks[i].id == 0 and j{"yes"}.getBool:
    # prompts from the app itself
    case asks[i].text2
    of "remove-addon": ask("ext.remove", asks[i].text)
    of "clear-cookies": ask("clear", "49")
    of "install-app":
      let p = asks[i].text.split('\t')
      if p.len == 3: ask("dl.open", p[0], p[1], p[2])
    of "drop-easel":
      for k in 0 ..< m.easels.len:
        if $m.easels[k].id == asks[i].text:
          dropEasel(k)
          break
    else: discard
  if asks[i].id > 0:
    answered(tabOf(asks[i].j{"k"}.getStr))
    answer(asks[i].id, j)
  asks.delete(i)
  ui.redraw = true

proc told0(text: string) =
  ## Message text of a page. It scrolls if it is long, so the buttons stay visible.
  let high = min(ui.h div 2, dp(280))
  if text.len > 400 or text.count('\n') > 8:
    beginScroll(high, "qaws:asktext", framed = false)
    paragraph(cut(text, 20_000))
    endScroll()
  else: paragraph(text)

proc mayWords(what: string): (string, string, string) =
  ## icon, text, and the Android permission it needs
  case what
  of "camera": ("camera", "use your camera", "camera")
  of "mic": ("mic", "use your microphone", "mic")
  of "camera+mic": ("video", "use your camera and microphone", "camera")
  of "place": ("map-pin", "know your location", "place")
  of "notify": ("bell", "send you notifications", "notify")
  of "storage": ("cookie", "use its cookies here", "")
  of "vr": ("eye", "use a headset", "")
  of "network": ("globe", "connect to devices on your network", "")
  else: ("settings", "use this device's hardware", "")

proc head(glyph, title: string; site = "") =
  let st = style(bold = true, size = 1.1)
  let (title, more) = twoLines(endOf(title, cellRoom() - dp(52), st), cellRoom() - dp(52), st)
  let r = place(0, dp(46) + (if more.len > 0: lineHeight(st) - (if site.len > 0: 0 else: dp(12)) else: 0), fill = true)
  let ir = rtl(rect(r.x, r.y, dp(40), dp(40)), r)
  roundRect(ir, dpf(12), withAlpha(pal.accent, if pal.dark: 60 else: 34))
  icon(glyph, ir.x + dp(20), ir.y + dp(20), dp(20), pal.accent)
  let room = r.w - dp(52)
  let x = r.x + dp(52)
  var y = if site.len > 0 or more.len > 0: r.y else: r.y + (dp(40) - lineHeight(st)) div 2
  say(x, y, title, pal.ink, st, w = room)
  y += lineHeight(st)
  if more.len > 0:
    say(x, y, more, pal.ink, st, w = room)
    y += lineHeight(st)
  if site.len > 0: say(x, y, endOf(site, room, style(size = 0.9)), pal.soft, style(size = 0.9), w = room)

# ---- address form -----------------------------------------------------------------------------------------

const PlaceParts = ["name", "org", "street", "city", "region", "post", "country", "tel", "mail"]
var
  placeOf = 0                          # prompt it belongs to
  placeNow: array[9, string]
  lands: seq[tuple[code, name: string]]
  landsIn = ""

proc placeRead(j: JsonNode; at: int) =
  if placeOf == at: return
  placeOf = at
  for i, k in PlaceParts: placeNow[i] = j{k}.getStr
  let lang = if arabic: "ar" else: "en"
  if landsIn != lang:
    landsIn = lang
    lands = @[("", "")]
    try:
      for x in parseJson(ask("countries", lang)).getElems: lands.add (x{0}.getStr, x{1}.getStr)
    except CatchableError: discard

proc placeJson(guid: string): JsonNode =
  result = %*{"guid": guid}
  for i, k in PlaceParts: result[k] = %placeNow[i].strip

proc placeEdit() =
  ## Input fields of an address.
  let h = dp(44)
  row([-1]): discard edit(placeNow[0], h = h, hint = tr("Full name"))
  row([-1]): discard edit(placeNow[2], h = h, hint = tr("Street and number"))
  row([-1, -1]):
    discard edit(placeNow[3], h = h, hint = tr("City"))
    discard edit(placeNow[4], h = h, hint = tr("Region"))
  row([-1, -1]):
    discard edit(placeNow[5], h = h, hint = tr("Postal code"))
    var names: seq[string]
    var at = 0
    for i, (c, n) in lands:
      names.add (if i == 0: tr("Country") else: n)
      if c == placeNow[6]: at = i
    if combo(names, at): placeNow[6] = lands[at].code
  row([-1, -1]):
    discard edit(placeNow[7], h = h, hint = tr("Phone"))
    discard edit(placeNow[8], h = h, hint = tr("E-mail"))

var
  askShown = 0                      # id of the visible prompt and since when it is shown
  askSince = 0

proc two(yes, no: string; ok = true): int =
  ## Allow and Deny buttons: 1 yes, 2 no, 0 no answer yet. Allow is disabled for half a second, so a page cannot place
  ## its prompt under a tap that was meant for something else.
  space(dp(6))
  let ok = ok and ui.now - askSince > 500
  if ui.now - askSince <= 500: wakeIn(520 - (ui.now - askSince))
  row([-1, -1]):
    if button(no, h = dp(44)): result = 2
    if button(yes, isDefault = true, accent = true, enabled = ok, h = dp(44)): result = 1

proc drawAsks*() =
  ## Draws the first pending prompt.
  if asks.len == 0 or barOpen: return
  let q = addr asks[0]
  let j = q.j
  let from0 = hostOf(j{"from"}.getStr)
  if askShown != q.at * 64 + asks.len:
    askShown = q.at * 64 + asks.len
    askSince = ui.now
  var ans: JsonNode = nil
  var no = false
  var hushNow = 0
  let id = idOfLabel("qaws", "ask")
  let was = ui.curDialog
  # page lists and pickers are closed by the page when it loses the focus, so keep it there
  if q.kind notin ["choice", "date", "month", "week", "time", "datetime", "color", "file"]: takeKeys()
  ui.curDialog = id
  ui.dialogTopNow = id
  dialogFocus(id)
  pushLayer(LayerDialog)
  let t = animated(1.0, 150, "qaws:ask:" & $q.at, start = 0)
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 120 else: 70) * t)))
  let w = min(dp(if q.kind == "addon": 460 else: 420), ui.w - dp(32))
  let st = addr state(id)
  let kb = keyboardRect()
  let bottom = if kb.h > 0: kb.y else: ui.h
  let h = max(dp(120), st.aux)
  # phone: close to the thumb or above the keyboard
  let y = if phoneNow: bottom - h - dp(12) - (if kb.h > 0: 0 else: ui.safe.bottom) else: (bottom - h) div 2
  let r = clearOfFold(rect((ui.w - w) div 2, max(ui.safe.top + dp(8), y) + int((1 - t) * dpf(14)), w, h))
  notePlaced(r)
  floating(r, 24)
  if accessOn: accessBegin(arDialog, "Question", r, id, {asModal})
  pushFrame(rect(r.x + dp(22), r.y + dp(20), r.w - dp(44), 0))
  let y0 = layoutY()
  let title = j{"title"}.getStr
  template wayOut() =
    # The page keeps opening dialogs: offer to stop them. The button is above the others, so they stay at the same place
    # and nobody hits it by accident.
    if q.id > 0 and pesters(tabOf(j{"k"}.getStr)):
      space(dp(4))
      if button("Stop This Page's Messages", w = w - dp(44), h = dp(44)): hushNow = tabOf(j{"k"}.getStr)
      space(dp(2))
  case q.kind
  of "alert":
    head("info", if title.len > 0 and q.id == 0: title else: tr("This page says"), hostOf(rowUrl(tabOf(j{"k"}.getStr))))
    told0(j{"text"}.getStr)
    wayOut()
    space(dp(6))
    if button("OK", isDefault = true, accent = true, w = w - dp(44), h = dp(44)): no = true
  of "confirm":
    head("info", if title.len > 0 and q.id == 0: title else: tr("This page asks"), hostOf(rowUrl(tabOf(j{"k"}.getStr))))
    told0(j{"text"}.getStr)
    wayOut()
    case two("OK", "Cancel")
    of 1: ans = %*{"ok": true, "yes": true}
    of 2: ans = %*{"ok": true, "yes": false}
    else: discard
  of "text":
    head("text-cursor-input", if title.len > 0 and q.id == 0: title else: tr("This page asks"), hostOf(rowUrl(tabOf(j{"k"}.getStr))))
    told0(j{"text"}.getStr)
    discard edit(q.text, w = w - dp(44), h = dp(44))
    if ui.focus == 0 and ui.dialogTop == id: (ui.focus = ui.lastId; ui.redraw = true)
    wayOut()
    case two("OK", "Cancel")
    of 1: ans = %*{"ok": true, "value": q.text}
    of 2: no = true
    else: discard
  of "auth":
    head("key-round", tr("Sign in"), from0)
    if j{"wrong"}.getBool: label("Wrong username or password", color = badColor())
    if j{"text"}.getStr.len > 0: paragraph(j{"text"}.getStr, color = pal.soft)
    if not j{"only"}.getBool: discard edit(q.text, w = w - dp(44), h = dp(44), hint = tr("Name"))
    discard edit(q.text2, w = w - dp(44), h = dp(44), password = true, hint = tr("Password"))
    case two("Sign In", "Cancel")
    of 1: ans = %*{"ok": true, "user": q.text, "pass": q.text2}
    of 2: no = true
    else: discard
  of "choice":
    # <select>: single, multiple, with groups
    if j{"text"}.getStr.len > 0: label(j{"text"}.getStr, bold = true)
    var items: seq[(JsonNode, bool)]
    for x in j{"items"}.getElems:
      if x{"items"}.getElems.len > 0:
        items.add (x, true)
        for z in x{"items"}.getElems: items.add (z, false)
      else: items.add (x, false)
    let many = j{"many"}.getBool
    if q.marks.len != items.len:
      q.marks.setLen(items.len)
      for i, (x, _) in items: q.marks[i] = x{"on"}.getBool
    let rh = dp(44)
    let room = min(items.len * rh, bottom - ui.safe.top - dp(if many: 160 else: 90))
    let gapWas = ui.m.gap
    ui.m.gap = 0
    beginScroll(max(rh, room) + 2 * Pad, "qaws:choice" & $q.id, framed = false)
    for i, (x, group) in items:
      if x{"line"}.getBool:
        fill(place(0, max(1, dp(1)), fill = true), withAlpha(pal.ink, 24))
        continue
      let rr = place(0, rh, fill = true)
      let lab = x{"label"}.getStr
      if group:
        say(rr.x + dp(6), midY(rr, style(size = 0.9, bold = true)), lab, pal.soft, style(size = 0.9, bold = true), w = rr.w - dp(12))
        continue
      let off = x{"off"}.getBool
      let hh = control(accessSubId(id, i + 10), rr, (if many: arCheckBox else: arRadioButton), lab, enabled = not off, focusable = false, checked = q.marks[i])
      if pressSeen(hh) or (hh.hover and canHover()): roundRect(rr, dpf(10), onGround(if pressSeen(hh): 26 else: 14))
      let on = q.marks[i]
      say(rr.x + dp(12), midY(rr), lab, if off: withAlpha(pal.ink, 90) elif on: pal.accent else: pal.ink, w = rr.w - dp(52))
      if on: icon("check", rtl(rect(rr.x + rr.w - dp(32), rr.y, dp(20), rr.h), rr).x + dp(10), rr.y + rr.h div 2, dp(18), pal.accent)
      if hh.clicked:
        if many: q.marks[i] = not on
        else: ans = %*{"ok": true, "ids": [x{"id"}.getStr]}
    endScroll()
    ui.m.gap = gapWas
    if many:
      case two("OK", "Cancel")
      of 1:
        var ids = newJArray()
        for i, (x, _) in items:
          if q.marks[i]: ids.add x{"id"}
        ans = %*{"ok": true, "ids": ids}
      of 2: no = true
      else: discard
  of "date", "month", "week", "time", "datetime":
    head(if q.kind == "time": "clock" else: "calendar", tr(if q.kind == "time": "Pick a time" else: "Pick a date"))
    # value in HTML format: 2026-12-25, 2026-12, 2026-W52, 14:30, 2026-12-25T14:30
    if q.text2.len == 0:
      q.text2 = "x"
      if q.text.len == 0:
        let d = today()
        let day = align($d.year, 4, '0') & "-" & align($d.month, 2, '0') & "-" & align($d.day, 2, '0')
        q.text = case q.kind
                 of "date": day
                 of "month": day[0 .. 6]
                 of "time": "12:00"
                 of "datetime": day & "T12:00"
                 else: ""
    if q.kind == "week":
      paragraph("Week, like 2026-W52", color = pal.soft)
      discard edit(q.text, w = w - dp(44), h = dp(44))
    if q.kind in ["date", "month", "datetime"]:
      var d = today()
      (d.year, d.month, d.day) = dateIn(q.text, d.year, d.month, d.day)
      if q.kind == "month": d.day = 1
      if datePicker(d) or true:
        let day = align($d.year, 4, '0') & "-" & align($d.month, 2, '0')
        let rest = if 'T' in q.text: q.text[q.text.find('T') .. ^1] else: ""
        q.text = if q.kind == "month": day else: day & "-" & align($d.day, 2, '0') & rest
    if q.kind in ["time", "datetime"]:
      let tpart = if 'T' in q.text: q.text[q.text.find('T') + 1 .. ^1] else: q.text
      var (hh, mm) = timeIn(tpart)
      discard timePicker(hh, mm)
      let v = align($hh, 2, '0') & ":" & align($mm, 2, '0')
      q.text = if 'T' in q.text: q.text[0 .. q.text.find('T')] & v else: v
    case two("Set", "Clear")
    of 1: ans = %*{"ok": true, "value": q.text}
    of 2: ans = %*{"ok": true, "value": ""}
    else: discard
  of "color":
    head("palette", tr("Pick a color"))
    var c = color(0, 0, 0)
    let had = if q.text.len == 7: hexColor(q.text[1 .. ^1]) else: Color()
    if had.a > 0: c = had
    discard colorPicker(c)
    q.text = "#" & (toHex(int(c.r), 2) & toHex(int(c.g), 2) & toHex(int(c.b), 2)).toLowerAscii
    case two("Choose", "Cancel")
    of 1: ans = %*{"ok": true, "value": q.text}
    of 2: no = true
    else: discard
  of "may":
    let (glyph, words, _) = mayWords(j{"what"}.getStr)
    head(glyph, if from0.len > 0: from0 else: tr("This page"))
    paragraph(tr("This site wants to") & " " & tr(words) & ".")
    if hostOf(j{"third"}.getStr) notin ["", from0]: label(tr("For") & " " & hostOf(j{"third"}.getStr), color = pal.soft)
    case two("Allow", "Don't Allow")
    of 1:
      case j{"what"}.getStr
      of "camera", "camera+mic": askSystem(spCamera)
      of "place": askSystem(spPlace)
      of "notify": askSystem(spNotifications)
      else: discard
      ans = %*{"ok": true}
    of 2: no = true
    else: discard
  of "clipboard":
    head("clipboard", tr("Let this page read the clipboard?"), from0)
    case two("Allow", "Don't Allow")
    of 1: ans = %*{"ok": true}
    of 2: no = true
    else: discard
  of "popup", "redirect":
    head("external-link", tr(if q.kind == "popup": "Open a new window?" else: "Go to another site?"), hostOf(rowUrl(tabOf(j{"k"}.getStr))))
    paragraph(shown(j{"from"}.getStr), color = pal.soft)
    case two("Open", "Block")
    of 1: ans = %*{"ok": true, "yes": true}
    of 2: ans = %*{"ok": true, "yes": false}
    else: discard
  of "leave":
    head("triangle-alert", tr("Leave this page?"))
    paragraph("Text you typed there may be lost.")
    case two("Leave", "Stay")
    of 1: ans = %*{"ok": true, "yes": true}
    of 2: ans = %*{"ok": true, "yes": false}
    else: discard
  of "repost":
    head("triangle-alert", tr("Send the form again?"))
    paragraph("Reloading this page sends the form data again. For example, an order could be placed twice.")
    case two("Send Again", "Cancel")
    of 1: ans = %*{"ok": true, "yes": true}
    of 2: ans = %*{"ok": true, "yes": false}
    else: discard
  of "share":
    let ok = share(text = j{"text"}.getStr, url = j{"from"}.getStr)
    ans = %*{"ok": true, "yes": ok}
  of "savelogin":
    # the username is already saved for this site: update the password
    let known = j{"known"}.getBool
    head("key-round", tr(if known: "Update the saved password?" else: "Save this password?"), from0)
    paragraph(tr("For") & " " & (if j{"user"}.getStr.len > 0: j{"user"}.getStr else: tr("this site")) & ". " &
              tr(if known: "This replaces the saved one." else: "It is encrypted and stays on this device."))
    case two(if known: "Change" else: "Save", "Not Now")
    of 1: ans = %*{"ok": true}
    of 2: no = true
    else: discard
    if not known and button("Never for This Site", w = w - dp(44), h = dp(44)):
      if from0 notin prefs.neverKeep: prefs.neverKeep.add from0
      prefsChanged()
      no = true
  of "saveplace":
    # address from a submitted form, can be corrected before saving
    placeRead(j{"place"}, q.at)
    head("contact", tr("Save this address?"), from0)
    placeEdit()
    paragraph("It is encrypted and stays on this device. Qaws uses it to fill in forms.", color = pal.soft)
    case two("Save", "Not Now")
    of 1: ans = %*{"ok": true, "place": placeJson("")}
    of 2: no = true
    else: discard
  of "place":
    placeRead(j{"place"}, q.at)
    let guid = j{"place"}{"guid"}.getStr
    head("contact", tr(if guid.len > 0: "Edit Address" else: "New Address"))
    placeEdit()
    case two("Save", "Cancel", ok = (placeNow[0] & placeNow[2] & placeNow[3] & placeNow[7] & placeNow[8]).strip.len > 0)
    of 1:
      ask("places.add", $placeJson(guid))
      placesChanged = true
      no = true
    of 2: no = true
    else: discard
  of "home":
    # home screen shortcut: name, and start page or current page
    head("house-plus", tr("Add to Home Screen"), hostOf(q.text2))
    if q.marks.len == 0: q.marks = @[false]
    discard edit(q.text, w = w - dp(44), h = dp(44), hint = tr("Name"))
    if j{"url"}.getStr != q.text2: discard toggle("Open at this page", q.marks[0])
    paragraph("It opens the site's tab in Qaws.", color = pal.soft)
    case two("Add", "Cancel", ok = q.text.strip.len > 0)
    of 1:
      let o = %*{"url": (if q.marks[0]: q.text2 else: j{"url"}.getStr), "name": q.text.strip, "icon": j{"icon"}.getStr,
                 "maskable": j{"maskable"}.getBool, "color": int(pal.accent.r) shl 16 or int(pal.accent.g) shl 8 or int(pal.accent.b)}
      ask("home", $o)
      no = true
    of 2: no = true
    else: discard
  of "nofilm":
    # DRM video failed: explain the reason and the options
    let id = (try: parseInt(q.text) except ValueError: 0)
    head("video", tr("The video did not start"), siteOf(hostOf(rowUrl(id))))
    paragraph(if j{"why"}.getStr == "refused": "The site needs a higher DRM level than the Firefox engine has on Android. Try the app of the service."
              else: "The site or the device did not allow this DRM video to play. Try the app of the service.", color = pal.soft)
    space(dp(4))
    if button(tr("Open in Another App..."), isDefault = true, accent = true, w = w - dp(44), h = dp(44)):
      ask("elsewhere", rowUrl(id))
      no = true
    if button(tr("Check Video on This Device"), w = w - dp(44), h = dp(44)):
      filmOn = true
      no = true
    if button(tr("Not Now"), w = w - dp(44), h = dp(44)): no = true
  of "login":
    # edit a saved address
    head("key-round", tr("Edit Password"), from0)
    discard edit(q.text, w = w - dp(44), h = dp(44), hint = tr("Name"))
    discard edit(q.text2, w = w - dp(44), h = dp(44), password = not (q.marks.len > 0 and q.marks[0]), hint = tr("Password"))
    if q.marks.len == 0: q.marks = @[false]
    discard toggle("Show the Password", q.marks[0])
    case two("Save", "Cancel", ok = q.text2.len > 0)
    of 1:
      ask("logins.add", $(%*{"guid": j{"guid"}.getStr, "origin": j{"from"}.getStr, "user": q.text, "pass": q.text2}))
      no = true
    of 2: no = true
    else: discard
  of "picklogin", "account":
    head("user", tr(if q.kind == "account": "Pick an account" else: "Fill in a password"), from0)
    for i, u in j{"users"}.getElems:
      if button(if u.getStr.len > 0: u.getStr else: tr("No name"), w = w - dp(44), h = dp(44)): ans = %*{"ok": true, "at": i}
    if button("Cancel", w = w - dp(44), h = dp(44)): no = true
  of "policy":
    head("user", tr("Sign in with") & " " & from0)
    paragraph(tr("It will share your name, e-mail and picture with") & " " & j{"text"}.getStr & ".")
    case two("Continue", "Cancel")
    of 1: ans = %*{"ok": true, "yes": true}
    of 2: ans = %*{"ok": true, "yes": false}
    else: discard
  of "addon", "addonmore", "addonupdate":
    head("puzzle", tr(if q.kind == "addon": "Put in" elif q.kind == "addonupdate": "Update" else: "Allow more permissions for") & " " & j{"name"}.getStr & "?")
    let l = addonPerms(j{"perms"}, j{"sites"})
    if l.len == 0: paragraph("It needs no special permissions.", color = pal.soft)
    else:
      label("It can:", color = pal.soft)
      for x in l:
        let rr = place(0, max(dp(30), dp(30)), fill = true)
        icon("check", rtl(rect(rr.x, rr.y, dp(18), rr.h), rr).x + dp(9), rr.y + rr.h div 2, dp(15), pal.accent)
        say(rr.x + dp(28), midY(rr), tr(x), pal.ink, w = rr.w - dp(28))
    if j{"data"}.getElems.len > 0 and j{"data"}.getElems[0].getStr != "none":
      var what: seq[string]
      for x in j{"data"}.getElems: what.add x.getStr
      paragraph(tr("The developer says it collects:") & " " & what.join(", "), color = warnColor())
    if q.kind == "addon":
      if q.marks.len == 0: q.marks = @[false]
      discard toggle("Allow in private spaces", q.marks[0])
    case two(if q.kind == "addon": "Install" else: "Allow", "Cancel")
    of 1: ans = %*{"ok": true, "private": q.marks.len > 0 and q.marks[0]}
    of 2: no = true
    else: discard
  of "app":
    head("external-link", tr("Open another app?"))
    # name of the target app, or the URL scheme
    var whose = j{"url"}.getStr.split(':')[0]
    if whose == "intent":
      for part in ["scheme=", "package="]:
        let i = j{"url"}.getStr.find(";" & part)
        if i > 0: whose = j{"url"}.getStr[i + 1 + part.len .. ^1].split(';')[0]
    paragraph(tr("This page wants to open") & " " & whose[0 ..< min(80, whose.len)], color = pal.soft)
    case two("Open", "Stay Here")
    of 1:
      ask("app", j{"url"}.getStr)
      asks.delete(0)
    of 2: no = true
    else: discard
  of "refused":
    # streaming service not supported: show what can help
    let id = (try: parseInt(q.text) except ValueError: 0)
    let site = j{"site"}.getStr
    let desk = isDesktop(id)
    head("video", site & " " & tr("does not play here"))
    paragraph(if site.endsWith("netflix.com"): tr("Netflix works only in browsers it supports, and it supports none on Android tablets and phones. Use the Netflix app.")
              else: tr("This service checks the browser before it plays a video, and it rejected this one."), color = pal.soft)
    if j{"code"}.getStr.len > 0: label(tr("Error code:") & " " & j{"code"}.getStr, color = pal.soft)
    space(dp(4))
    if button(tr("Open the App"), isDefault = true, accent = true, w = w - dp(44), h = dp(44)):
      ask("app", rowUrl(id))
      no = true
    if button((if desk: (if smallScreen: tr("Try the Mobile Site") else: tr("Try the Tablet Site")) else: tr("Try the Desktop Site")), w = w - dp(44), h = dp(44)):
      setDesktop(id, not desk)
      no = true
    if button(tr("Not Now"), w = w - dp(44), h = dp(44)): no = true
  of "unliked":
    # the page rejects this browser: suggest another user agent
    let id = (try: parseInt(q.text) except ValueError: 0)
    head("globe", siteOf(hostOf(rowUrl(id))) & " " & tr("may not support this browser"))
    paragraph("Most sites work when Qaws identifies as Chrome. You can change it on the site card.", color = pal.soft)
    space(dp(4))
    if button(tr("Open as Chrome"), isDefault = true, accent = true, w = w - dp(44), h = dp(44)):
      setSeen(id, if smallScreen: SeenChromePhone else: SeenChrome)
      no = true
    if button(tr("Another Browser..."), w = w - dp(44), h = dp(44)):
      seenOn = true
      no = true
    if button(tr("Not Now"), w = w - dp(44), h = dp(44)): no = true
  of "file":
    # system picker above the app
    var open = true
    var path = q.text
    if systemFileDialog(open, path, false, "qaws-file:" & $q.id):
      ans = %*{"ok": true, "files": ["file://" & path]}
    elif not open: no = true
    paragraph("Pick a file")
    if button("Cancel"): no = true
  else: no = true
  let used = layoutY() - y0 + dp(34)
  discard popFrame()
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  if canInput() and keyHit(KeyEsc): no = true
  if accessOn: accessEnd()
  popLayer()
  ui.curDialog = was
  if hushNow != 0: hush(hushNow)
  elif ans != nil and asks.len > 0: done(0, ans)
  elif no and asks.len > 0: done(0, %*{"ok": false})
