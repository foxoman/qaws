## The pages of the app's own, in the page's place: the library (what was closed, seen, downloaded,
## written, the passwords), settings, add-ons, the reader, a note, the first run's welcome -- and the
## cards where a space and a site get their own look.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, times, tables, math, os, algorithm, sequtils]
import retroui, retroui/[system, device, allow, picture, jobs, gpubackend, memwatch, speedlog, systemfiles]
import model, omni, answers, engine, state, look, acts, side, prompts, easel, speed, tips, getlist, backup, setlist, renew, photos, moves, keeping
from films import filmText

var
  libFind = ""
  readerSize = 18
  readerFont = 0
  readerTone = 0
  setFind = ""
  addonOpen = ""
  loginsNow, placesNow: JsonNode
  loginShown = ""
  loginsOpen = false
  unlockAsked = false
  importOpen, exportOpen = false
  importPath, exportPath = ""
  listJob: Job[HttpResponse]
  wantListUpdate = false
  addonUrl = ""
  tuneEdit = ""
  ownCss, ownJs = ""
  ownFor = ""
  ownOpen = false
  emojiEdit = ""
  quickWord, quickTo = ""
  liveUrl = ""
  hueAt = 0                        # (which of a space's colors the strip changes)

proc frame0*(r: Rect) =
  roundRect(r, dpf(12), pal.card)

proc title0*(r: Rect; s: string; glyph = ""): Rect =
  ## A panel's title and its way out; what is left under them.
  let edge = dp(if phoneNow: 14 else: 22)
  let bar = rect(r.x + edge, r.y + dp(if phoneNow: 4 else: 10), r.w - 2 * edge, dp(48))
  let st = style(bold = true, size = 1.5)
  say(bar.x, midY(bar, st), tr(s), pal.ink, st, w = bar.w - dp(60))
  if iconButton("panelx", "x", "Close", rtl(rect(bar.x + bar.w - dp(38), bar.y + dp(5), dp(38), dp(38)), bar), ink = pal.soft).clicked: onTop = pnNone
  let top = dp(if phoneNow: 54 else: 60)
  rect(r.x + edge, r.y + top, r.w - 2 * edge, r.h - top)

proc strip(names, glyphs: openArray[string]; at: var int; key: string): bool =
  ## A page's parts where there is no room for them side by side: an icon each, its name under it.
  let r = place(0, max(dp(58), dp(40) + lineHeight(style(size = 0.72))), fill = true)
  # (each as wide as its name, and a like share of what is left: a long one is not cut beside a short one)
  let size = if names.len > 6: 0.64 else: 0.72
  var left = r.w
  for n in names: left -= textWidth(tr(n), style(bold = true, size = size)) + dp(2)
  let share = left div names.len
  var x = r.x
  for i, n in names:
    let w = if share >= 0: textWidth(tr(n), style(bold = true, size = size)) + dp(2) + share else: r.w div names.len
    let q = rtl(rect(x, r.y, w, r.h), r)
    x += w
    let h = control(idOfLabel(key, n), q, arTab, n, focusable = false, chosen = at == i)
    let on = at == i
    let c = if on: pal.accent else: pal.soft
    let pw = min(w - dp(4), dp(52))
    if on: roundRect(rect(q.x + (w - pw) div 2, q.y + dp(3), pw, dp(30)), dpf(15), withAlpha(pal.accent, if pal.dark: 60 else: 34))
    elif h.down: roundRect(rect(q.x + (w - pw) div 2, q.y + dp(3), pw, dp(30)), dpf(15), onGround(18))
    icon(glyphs[i], q.x + w div 2, q.y + dp(18), dp(19), c)
    let st = style(bold = on, size = size)
    let words = tr(n)
    let ww = min(textWidth(words, st), w - dp(2))
    say(q.x + (w - ww) div 2, q.y + dp(36), words, c, st, w = ww + dp(1))
    if h.clicked and not on:
      at = i
      result = true

# ---- the library ------------------------------------------------------------------------------------

proc readLogins() =
  loginsNow = try: parseJson(ask("logins")) except CatchableError: newJArray()
  placesNow = try: parseJson(ask("places")) except CatchableError: newJArray()

proc lockLogins*() =
  ## What is kept for forms is behind its lock again, and not in memory.
  if not loginsOpen: return
  loginsOpen = false
  loginShown = ""
  tuneEdit = ""
  loginsNow = newJArray()
  placesNow = newJArray()

proc loginsShown*(): bool =
  ## Passwords or addresses are on the screen. Left for something else, they are locked.
  result = loginsOpen and onTop == pnLibrary and libTab == ltPasswords
  if loginsOpen and not result: lockLogins()

proc manyPasts(): bool = prefs.ownPast and m.spaces.len > 1
  ## Whether each space has a past of its own, and there is more than one.

proc listed(space: RowId): bool = libAll or not manyPasts() or space == m.cur.id
  ## Whether what is of that space is in the list on the screen.

const NothingKept = "Nothing from this space is kept after you close it"

proc ghost(): bool = m.cur.private and manyPasts() and not libAll
  ## Whether the list is a private space's own.

proc spaceWords(id: RowId): string =
  ## Whose it is, under a line of every space's: first, for a long address is cut at its end.
  if not libAll or not manyPasts(): return
  for s in m.spaces:
    if s.id == id: return s.name & " · "

proc library*(r: Rect) =
  frame0(r)
  let area = title0(r, "Library")
  pushFrame(area)
  let t = addr keptCopy(libTab, ord(libTab))
  const parts0 = ["Archive", "History", "Downloads", "Later", "Notes", "Easels", "Passwords"]
  if (if area.w < dp(560): strip(parts0, ["archive", "history", "download", "coffee", "notebook-pen", "palette", "key-round"], t[], "qaws:libtab")
      else: segmented(parts0, t[], w = min(area.w, dp(860)))):
    if LibTab(t[]) == ltNotes: openLib(ltNotes)
    else: libTab = LibTab(t[])
    libFind = ""
    lockLogins()
  space(dp(4))
  var seek = ""
  row(if libTab == ltDownloads or (libTab == ltPasswords and keptPart == 0 and loginsOpen): @[-1, 0, 0] else: @[-1, 0]):
    searchBox(libFind, placeholder = tr("Search"))
    seek = withWord(libFind)
    case libTab
    of ltArchive:
      if button("Clear", enabled = m.archive.anyIt(listed(it.space))):
        let was = m.archive
        m.archive.keepItIf(not listed(it.space))
        changed()
        forgetDays(modelFile())            # (what is cleared is in no copy of the days before either)
        tell2("Archive cleared", proc () = (m.archive = was; changed()))
    of ltHistory:
      if button("Clear", enabled = history.anyIt(listed(it.space))):
        let was = history
        history.keepItIf(not listed(it.space))
        dirtyHistory = max(1, ui.now)
        tell2("History cleared", proc () = (history = was; dirtyHistory = max(1, ui.now)))
    of ltDownloads:
      if button("Open the Folder", accent = true): ask("dl.folder")
      if button("Clear", enabled = downs.len > 0):
        let was = downs
        var keep0: seq[Down]
        for d in downs:
          if d.state in ["going", "paused"]: keep0.add d
        downs = keep0
        dirtyDowns = max(1, ui.now)
        tell2("List cleared. The files stay", proc () = (downs = was; dirtyDowns = max(1, ui.now)))
    of ltLater:
      if button("Keep This Page", accent = true, enabled = activeId() > 0): readLater()
    of ltEasels:
      if button("New Easel", accent = true): startEasel()
    of ltNotes:
      discard
    of ltPasswords:
      if loginsOpen and keptPart == 1:
        if button("New Address", accent = true): asks.add Asked(kind: "place", j: %*{"place": {}}, at: ui.now)
      else:
        if keptPart == 0 and button("Bring..."): act(acBring)
        if (keptPart == 1 or loginsOpen) and button("Lock", enabled = loginsOpen): lockLogins()
  if manyPasts() and libTab in {ltArchive, ltHistory, ltLater}:
    let w = addr keptCopy(libAll, ord(libAll))
    if segmented(["This Space", "All Spaces"], w[], w = (if area.w < dp(480): area.w else: dp(320))): libAll = w[] == 1
  space(dp(4))
  let h = remainingH() - dp(6)
  let q = sought(seek)
  case libTab
  of ltArchive:
    var l: seq[int]
    for i, a in m.archive:
      if not listed(a.space): continue
      if not q.any or fits(q, a.row.label) > 0 or fits(q, a.row.url) > 0: l.add i
    if l.len == 0: emptyState("", tr("Nothing here"), h = dp(160), detail = tr(if ghost(): NothingKept else: "Tabs you close, and those you leave for a while, wait here."))
    else:
      var back, gone = -1
      beginScroll(h, "qaws:lib", framed = false)
      for c in visibleCells(l.len, cellH = twoHigh() + dp(2), key = "qaws:archive"):
        let a = m.archive[l[c.i]]
        pushFrame(c.r)
        let x = line("a" & $a.row.id, a.row.label, spaceWords(a.space) & shown(a.row.url), url = a.row.url, icon0 = a.row.icon, act = "trash-2", actTip = "Delete", right = ago(a.at))
        if x.pressed: back = l[c.i]
        if x.done: gone = l[c.i]
        discard popFrame()
      endScroll()
      if back >= 0: show(m.restore(back))
      if gone >= 0:
        m.archive.delete(gone)
        changed()
  of ltHistory:
    var l: seq[int]
    for i, v in history:
      if not listed(v.space): continue
      if not q.any or (q.marks and not v.marks) == 0 and (fits(q, v.title) > 0 or fits(q, v.url) > 0): l.add i
    if l.len == 0: emptyState("", tr("Nothing here"), h = dp(160), detail = tr(if ghost(): NothingKept else: "The pages you open are kept here, on this device alone."))
    else:
      var gone = -1
      beginScroll(h, "qaws:lib", framed = false)
      for c in visibleCells(l.len, cellH = twoHigh() + dp(2), key = "qaws:history"):
        let v = history[l[c.i]]
        pushFrame(c.r)
        let x = line("h" & $l[c.i], if v.title.len > 0: v.title else: shown(v.url), spaceWords(v.space) & shown(v.url), url = v.url, act = "x", actTip = "Delete", right = ago(v.at))
        if x.pressed: newTab(v.url)
        if x.done: gone = l[c.i]
        discard popFrame()
      endScroll()
      if gone >= 0:
        history.delete(gone)
        dirtyHistory = max(1, ui.now)
  of ltDownloads:
    downsNew = false
    if downs.len == 0: emptyState("", tr("Nothing here"), h = dp(160), detail = tr("What you download goes to the device's Downloads."))
    else:
      beginScroll(h, "qaws:lib", framed = false)
      # (by the day they came)
      let today = int64(epochTime()) div 86400
      var part = -1
      for i in 0 ..< downs.len:
        if i >= downs.len or (q.any and fits(q, downs[i].name) == 0): continue
        let d = downs[i]
        let p = if d.state in ["going", "paused"]: 0 elif d.when0 == 0: 3 elif d.when0 div 86400 == today: 1 elif today - d.when0 div 86400 < 7: 2 else: 3
        if p != part and p > part:
          part = p
          label([tr("In Progress"), tr("Today"), tr("This Week"), tr("Earlier")][p], color = pal.soft, bold = true)
        downLine(i, "d")
      endScroll()
  of ltLater:
    var any = false
    for x in m.later:
      if listed(x.space): (any = true; break)
    if not any: emptyState("", tr("Nothing here"), h = dp(160), detail = tr("Read Later keeps a page's article whole on this device: read it with no network."))
    else:
      var open0, gone = -1
      beginScroll(h, "qaws:lib", framed = false)
      for i, x in m.later:
        if not listed(x.space) or (q.any and fits(q, x.title) == 0 and fits(q, x.url) == 0): continue
        let more = spaceWords(x.space) & x.site & (if x.words > 0: "   " & $max(1, x.words div 220) & " " & tr("min") else: "") & (if x.seen: "   " & tr("read") else: "")
        let hit = line("l" & $x.id, x.title, more, url = x.url, act = "trash-2", actTip = "Delete", right = ago(x.at))
        if hit.pressed: open0 = i
        if hit.done: gone = i
      endScroll()
      if gone >= 0: dropLater(gone)
      elif open0 >= 0: openLater(open0)
  of ltEasels:
    if m.easels.len == 0: emptyState("", tr("Nothing here"), h = dp(160), detail = tr("A sheet to draw on, with a finger or a pen -- or on a picture of the page: Capture to an Easel."))
    else:
      var gone = -1
      beginScroll(h, "qaws:lib", framed = false)
      for i, x in m.easels:
        if q.any and fits(q, x.title) == 0: continue
        let hit = line("e" & $x.id, if x.title.len > 0: x.title else: tr("Easel"), tr("Drawing"), glyph = "palette", act = "trash-2", actTip = "Delete", right = ago(x.at))
        if hit.pressed: startEasel(i)
        if hit.done: gone = i
      endScroll()
      if gone >= 0:
        let i0 = gone
        asks.add Asked(kind: "confirm", j: %*{"title": tr("Delete this easel?"), "text": tr("What is drawn on it goes too.")}, at: ui.now, text: $m.easels[i0].id, text2: "drop-easel")
  of ltNotes: discard          # (their own page: qaws/notes)
  of ltPasswords:
    let part = addr keptCopy(keptPart, keptPart)
    if segmented(["Passwords", "Addresses"], part[], w = min(area.w, dp(360))): keptPart = part[]
    space(dp(4))
    if not loginsOpen:
      emptyState("", tr(if keptPart == 1: "Your addresses" else: "Your passwords"), h = dp(130), detail = tr("Encrypted on this device with a key that never leaves it."))
      if canUnlock():
        if unlockAsked:
          case unlockAnswer()
          of laOk: (loginsOpen = true; unlockAsked = false; readLogins())
          of laFailed: unlockAsked = false
          else: wakeIn(200)
        if button("Unlock", accent = true, w = dp(200), h = dp(44)):
          askUnlock(tr(if keptPart == 1: "See your addresses" else: "See your passwords"))
          unlockAsked = true
      else:
        if button("Show Them", accent = true, w = dp(200), h = dp(44)):
          loginsOpen = true
          readLogins()
    elif keptPart == 1:
      var gone = ""
      if placesChanged:
        placesChanged = false
        readLogins()
      if placesNow.len == 0: emptyState("", tr("Nothing here"), h = dp(120), detail = tr("When you send an address in a form, Qaws offers to keep it."))
      beginScroll(max(dp(60), remainingH() - dp(6)), "qaws:lib", framed = false)
      for o in placesNow:
        var where: seq[string]
        for k in ["street", "city", "tel", "mail"]:
          if o{k}.getStr.len > 0: where.add o{k}.getStr.replace("\n", ", ")
        let name = if o{"name"}.getStr.len > 0: o{"name"}.getStr elif where.len > 0: where[0] else: tr("No name")
        if q.any and fits(q, name) == 0 and fits(q, where.join(" ")) == 0: continue
        let hit = line("a" & o{"guid"}.getStr, name, where.join("  ·  "), glyph = "contact", act = "trash-2", actTip = "Delete")
        if hit.pressed: asks.add Asked(kind: "place", j: %*{"place": o}, at: ui.now)
        if hit.done: gone = o{"guid"}.getStr
      endScroll()
      if gone.len > 0:
        ask("places.remove", gone)
        var l = newJArray()
        for o in placesNow:
          if o{"guid"}.getStr != gone: l.add o
          else:
            let was = o
            tell2("Address deleted", proc () =
              was["guid"] = %""
              ask("places.add", $was)
              placesChanged = true)
        placesNow = l
    else:
      var gone = ""
      if loginsChanged:
        loginsChanged = false
        readLogins()
      if loginsNow.len == 0: emptyState("", tr("Nothing here"), h = dp(120), detail = tr("When you sign in to a site, Qaws offers to keep its password."))
      var l: seq[JsonNode]
      for o in loginsNow:
        if not q.any or fits(q, hostOf(o{"origin"}.getStr)) > 0 or fits(q, o{"user"}.getStr) > 0: l.add o
      beginScroll(max(dp(60), remainingH() - dp(6)), "qaws:lib", framed = false)
      for c in visibleCells(l.len, cellH = twoHigh() + dp(2), key = "qaws:passwords"):
        let o = l[c.i]
        let site = hostOf(o{"origin"}.getStr)
        let g = o{"guid"}.getStr
        pushFrame(c.r)
        let open0 = loginShown == g
        let x = line("p" & g, site, o{"user"}.getStr & (if open0: "    " & o{"pass"}.getStr else: "    ********"), url = o{"origin"}.getStr, act = "ellipsis", actTip = "More")
        if x.pressed: loginShown = if open0: "" else: g
        if x.done:
          tuneEdit = g
          openPopupMenu("qaws:login", ui.mx, ui.my)
        discard popFrame()
      endScroll()
      popupMenu "qaws:login":
        for o in loginsNow:
          if o{"guid"}.getStr == tuneEdit:
            if menuItem("Copy Password"):
              ask("copysecret", o{"pass"}.getStr)
              tell2("Password copied. It is gone from there in a minute")
            if menuItem("Copy Name"): putClipboardText(o{"user"}.getStr)
            if menuItem("Change..."):
              asks.add Asked(kind: "login", j: %*{"guid": tuneEdit, "from": o{"origin"}.getStr}, text: o{"user"}.getStr, text2: o{"pass"}.getStr, at: ui.now)
            if menuItem("Open the Site"): newTab(o{"origin"}.getStr)
            menuSeparator()
            if menuItem("Delete"): gone = tuneEdit
      if gone.len > 0:
        ask("logins.remove", gone)
        var l = newJArray()
        for o in loginsNow:
          if o{"guid"}.getStr != gone: l.add o
        loginsNow = l
  discard popFrame()

# ---- the add-ons --------------------------------------------------------------------------------------

type PickedAddon = tuple[name, slug, about: string]

const
  ForSpeed: seq[PickedAddon] = @[
    ("uBlock Origin", "ublock-origin", "Pages load less: ads, trackers and what they pull in. The one that speeds the web up most"),
    ("Decentraleyes", "decentraleyes", "Common scripts come from the device itself, not from the network"),
    ("ClearURLs", "clearurls", "Links without the codes that follow you, and fewer detours on the way"),
    ("Consent-O-Matic", "consent-o-matic", "Answers cookie notices for you: no to what is not needed"),
    ("Privacy Badger", "privacy-badger17", "Learns what follows you, and stops it")]
  ForWork: seq[PickedAddon] = @[
    ("SingleFile", "single-file", "A whole page saved as one file, just as it looks"),
    ("LeechBlock NG", "leechblock-ng", "Sites that eat your time, shut at the hours you choose"),
    ("Immersive Translate", "immersive-translate", "A page in two languages, one under the other; PDF too"),
    ("Read Aloud", "read-aloud", "Any page read to you"),
    ("Dark Reader", "darkreader", "Every site in the dark"),
    ("Tampermonkey", "tampermonkey", "Your own scripts in pages")]
  ForVideo: seq[PickedAddon] = @[
    ("SponsorBlock", "sponsorblock", "Skips the sponsors in YouTube videos"),
    ("Unhook", "youtube-recommended-videos", "YouTube without what it wants you to watch next"),
    ("YouTube High Definition", "youtube-high-definition", "Videos start in the quality you choose")]

proc pickedHere(p: PickedAddon): bool =
  for a in addons:
    if a.name.toLowerAscii.startsWith(p.name.toLowerAscii): return true

proc putIn(l: openArray[PickedAddon]) =
  ## Each of these that is not here asked for: Mozilla's file, its permissions shown first.
  for p in l:
    if not pickedHere(p): ask("ext.install", "https://addons.mozilla.org/firefox/downloads/latest/" & p.slug & "/latest.xpi")

proc addonsPanel*(r: Rect) =
  frame0(r)
  let area = title0(r, "Add-ons")
  pushFrame(area)
  scrollPage("qaws:addons", dp(720), 0, dp(20)):
    if not hasEngine: label("A stand-in: the add-ons are Firefox's, on Android", color = pal.soft)
    row(buttonsRow("Get Add-ons", "Update All", "Put In the Fast Set")):
      if button("Get Add-ons", accent = true, h = dp(42)): act(acGetAddons)
      if button("Update All", enabled = addons.len > 0, h = dp(42)):
        for a in addons: ask("ext.update", a.id)
      if button("Put In the Fast Set", enabled = not pickedHere(ForSpeed[0]) or not pickedHere(ForSpeed[1]) or not pickedHere(ForSpeed[2]), h = dp(42)):
        putIn(ForSpeed[0 .. 2])
        tell2("Getting uBlock Origin, Decentraleyes and ClearURLs")
    space(dp(6))
    for a in addons:
      withId(a.id):
        beginSurfaceCard("")
        let q = place(0, max(dp(52), twoHigh() - dp(6)), fill = true)
        let ir = rtl(rect(q.x, q.y + dp(6), dp(40), dp(40)), q)
        let b = if a.icon.len > 0 and fileExists(a.icon): pictureBitmap(a.icon, ir.w, ir.h) else: nil
        if b != nil: drawBitmap(ir, b, dpf(8))
        else:
          roundRect(ir, dpf(10), onGround(18))
          icon("puzzle", ir.x + dp(20), ir.y + dp(20), dp(20), pal.soft)
        var on = a.on
        let tx = q.x + dp(54)
        say(tx, q.y + dp(6), a.name, pal.ink, style(bold = true), w = q.w - dp(130))
        say(tx, q.y + dp(8) + FontH, a.version & (if a.by.len > 0: "   " & a.by else: ""), pal.soft, style(size = 0.88), w = q.w - dp(130))
        let sw = rtl(rect(q.x + q.w - dp(46), q.y + dp(14), dp(46), dp(26)), q)
        let h = control(idOf("on"), sw, arCheckBox, a.name, checked = on, focusable = false)
        let t = animated(if on: 1.0 else: 0.0, 140)
        roundRect(sw, dpf(13), mixColor(mixColor(pal.card, pal.ink, 0.2), pal.accent, t))
        disc(float(sw.x) + dpf(13) + (t) * dpf(20), float(sw.y) + dpf(13), dpf(10), color(255, 255, 255))
        if h.clicked: ask("ext.on", a.id, if on: "0" else: "1")
        if a.about.len > 0: paragraph(a.about, color = pal.soft)
        let can = if addonOpen == a.id: "Less" else: "What It Can Do"
        row(if a.options.len > 0: buttonsRow("Its Settings", can, "Remove") else: buttonsRow(can, "Remove")):
          if a.options.len > 0 and button("Its Settings", enabled = a.on): newTab(a.options)
          if button(can): addonOpen = if addonOpen == a.id: "" else: a.id
          if button("Remove"):
            let (id, name) = (a.id, a.name)
            asks.add Asked(kind: "confirm", j: %*{"title": tr("Remove") & " " & name & "?", "text": tr("Its settings go with it.")}, at: ui.now, text: id, text2: "remove-addon")
        if addonOpen == a.id:
          let l = addonPerms(%a.perms, %a.sites)
          if l.len == 0: label("Nothing special", color = pal.soft)
          for x in l: label("- " & tr(x))
          let p = addr keptCopy(addonOpen, a.private)
          if toggle("Works in private spaces", p[]): ask("ext.private", a.id, if p[]: "1" else: "0")
        endSurfaceCard()
        space(dp(8))
    if addons.len == 0: paragraph("Firefox's add-ons work here: those made for Android. Pick one below, or look through Mozilla's own site.", color = pal.soft)
    template group(title: string; l: seq[PickedAddon]) =
      block:
        var left = 0
        for p in l:
          if not pickedHere(p): inc left
        if left > 0:
          space(dp(6))
          heading(tr(title), level = 3)
          for p in l:
            if pickedHere(p): continue
            let x = line("pick" & p.slug, p.name, tr(p.about), whole = true, glyph = "puzzle", act = "download", actTip = "Put In")
            if x.pressed: newTab("https://addons.mozilla.org/android/addon/" & p.slug & "/")
            if x.done:
              putIn([p])
              tell2(tr("Getting") & " " & p.name)
    group("Faster Pages", ForSpeed)
    group("For Work", ForWork)
    group("For Video", ForVideo)
    space(dp(4))
    paragraph("Each add-on costs some memory and a little time on every page. Two or three good ones are faster than ten.", color = pal.soft)
    space(dp(8))
    label("From a file's address (.xpi, signed by Mozilla)", color = pal.soft)
    row([-1, 0]):
      discard edit(addonUrl, hint = "https://", h = dp(42))
      if button("Put In", enabled = addonUrl.strip.len > 8, h = dp(42)):
        ask("ext.install", addonUrl.strip, "install-from-file")
        addonUrl = ""
  discard popFrame()

# ---- the settings --------------------------------------------------------------------------------------

var spotAt = -1                   # (when the setting looked for was drawn first)

proc spot*(title: string) =
  ## (the setting that was looked for is the next one: brought into sight, and marked for a moment)
  if setTo != title: return
  # (counted from its first frame: a slow device makes that later than the time it is brought into sight in)
  if spotAt != setToAt: (setToAt = ui.now; spotAt = setToAt)
  let age = ui.now - setToAt
  if age > 2600:
    setTo = ""
    return
  let r = rect(layoutX(), layoutY(), layoutWidth(), dp(56))
  if age < 400: bringIntoSight(rect(r.x, r.y - dp(40), r.w, r.h + dp(90)))
  let t = if age < 2000: 1.0 else: 1 - float(age - 2000) / 600
  roundRect(r, dpf(10), withAlpha(pal.accent, int(70 * t)))
  wakeIn(30)

proc pick*(title: string; v: var int; names: openArray[string]; glyph = ""): bool =
  ## A setting of a few, its choices beside its name.
  spot(title)
  var w = dp(12)
  for n in names: w += textWidth(tr(n)) + dp(30)
  let into = dp(14) + (if glyph.len > 0: dp(34) else: 0)
  let menu = w > cellRoom() * 58 div 100 or textWidth(tr(title)) > cellRoom() - w - into - dp(20)
  # (a long name: a little smaller, then on two lines, before it is cut)
  let st = style(size = 0.94)
  let nw = if menu: min(textWidth(tr(names[clamp(v, 0, names.high)]), st), cellRoom() div 2) else: 0
  let room1 = cellRoom() - nw - into - dp(48)
  let ts = style(size = clamp(float(room1) / float(max(1, textWidth(tr(title)))), 0.88, 1.0))
  let (one, two) = if menu: twoLines(tr(title), room1, ts) else: (tr(title), "")
  let r = place(0, dp(if two.len > 0: 62 else: 54), fill = true)
  let x = r.x + into
  if glyph.len > 0: icon(glyph, rtl(rect(r.x + dp(14), r.y, dp(20), r.h), r).x + dp(10), r.y + r.h div 2, dp(18), pal.soft)
  if menu:
    # (no room for them all: the one chosen, the others in a menu)
    let h = control(idOfLabel("qaws:pick", title), r, arButton, title, names[clamp(v, 0, names.high)], focusable = false)
    if pressSeen(h) or (h.hover and canHover()): fill(r, onGround(if pressSeen(h): 20 else: 9))
    let now = tr(names[clamp(v, 0, names.high)])
    let room = r.w - nw - into - dp(48)
    if two.len > 0:
      let y = r.y + (r.h - 2 * lineHeight(ts)) div 2
      say(x, y, one, pal.ink, ts, w = room)
      say(x, y + lineHeight(ts), two, pal.ink, ts, w = room)
    else: say(x, midY(r, ts), one, pal.ink, ts, w = room)
    say(r.x + r.w - nw - dp(36), midY(r, st), now, pal.soft, st, w = nw + dp(2))
    icon("chevron-down", r.x + r.w - dp(20), r.y + r.h div 2, dp(16), pal.soft)
    let key = "qaws:pick " & title
    if h.clicked: openPopupMenu(key, r.x + r.w - dp(24), r.y + r.h - dp(6))
    popupMenu key:
      for i, n in names:
        if menuItem(n, checked = i == v):
          v = i
          result = true
    return
  let room = r.w - w - into - dp(20)
  say(x, midY(r), tr(title), pal.ink, w = room)
  pushFrame(rect(r.x + r.w - w - dp(10), r.y + dp(8), w, 0))
  # (bound to a place of its own: `v` may be one the frame made)
  var kept {.global.}: Table[string, ref int]
  let k = kept.mgetOrPut(title, nil).addr
  if k[] == nil: k[] = new int
  k[][] = v
  withId(title): result = segmented(names, k[][], w = w)
  if result: v = k[][]
  discard popFrame()

proc sw*(title: string; v: var bool; glyph = ""; about = ""): bool =
  ## The kit's row with a switch: a long name, and what it is about, go on in more lines before the switch.
  spot(title)
  tableSwitch(title, v, subtitle = (if about.len > 0: tr(about) else: ""))

template inGroup*(h: int; body: untyped) =
  ## (a field or a slider in a group's box, with the room its rows have)
  block:
    let r = place(0, h, fill = true)
    pushFrame(rect(r.x + dp(14), r.y + dp(5), r.w - dp(28), 0))
    body
    discard popFrame()

proc go0*(title: string; detail = ""; subtitle = ""; key = ""): bool =
  ## A row that is pressed.
  spot(title)
  tableRow(tr(title), detail = detail, subtitle = subtitle, lines = 3, accessory = taChevron, key = (if key.len > 0: key else: title)).clicked

proc told*(changed0: bool) =
  if changed0:
    prefsChanged()
    tellEngine(isDark())

var fellBefore = -1               # how often the app fell in the last week (-1: not asked yet)

proc diagnostics*(): string =
  ## What to send when something is wrong: no address, no title, nothing typed.
  result = "Qaws " & Version & "\nEngine: GeckoView " & (if engineVersion.len > 0: engineVersion else: "not started") &
    "\nDevice: " & deviceName() & "\nDrawn by: " & gpuDescription() & "\nWindow: " & $ui.w & " x " & $ui.h & ", density " & $pxScale & " x " & formatFloat(ui.k, ffDecimal, 2) &
    "\nMemory: " & $(deviceMemory() div 1048576) & " MB in the device, pressure " & $memoryPressure() &
    "\nTabs: " & $lives.len & " open"
  try:
    let f = parseJson(ask("device"))
    result.add "\nScreen: " & $f{"rate"}.getInt & " of " & $f{"top"}.getInt & " Hz\nProtected video: " & f{"drm"}.getStr
  except CatchableError: discard
  if filmText().len > 0: result.add "\n" & filmText()
  for id in panes():
    let l = live(id)
    if l != nil and l.took.done > 0: result.add "\nThis page: seen in " & $l.took.seen & " ms, all there in " & $l.took.done & " ms, " & $l.took.parts & " parts, " & $l.kept & " kept out"
  var asleep, painted = 0
  for l in lives.values:
    if l.asleep: inc asleep
    if l.painted: inc painted
  result.add ", " & $asleep & " asleep, " & $painted & " drawn\nAdd-ons: "
  for a in addons: result.add a.name & " " & a.version & (if a.on: "" else: " (off)") & "; "
  result.add "\nSettings: " & "touch " & $prefs.touch & ", tracking " & $prefs.tracking & ", ads " & $prefs.ads & " (" & $listCount & "), https " & $prefs.https & ", doh " & $prefs.doh & ", helpers " & $prefs.helpers & ", power " & $prefs.power & ", color " & $prefs.colorFrom
  let ends = ask("ends")
  if ends.len > 0: result.add "\n\nHow it ended before, as Android has it:\n" & ends
  result.add "\n\nTroubles:\n" & (if troubles.len == 0: "none\n" else: troubles.join("\n") & "\n")
  result.add "\n" & speedText()
  let log = speedLogText()
  if log.len > 0: result.add "\n" & log
  when defined(qawsLog):
    for l in result.splitLines: echo "QAWS says ", l

const MoreLists* = [
  ("Ads and Trackers (the app's own)", "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"),
  ("AdGuard DNS", "https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt"),
  ("OISD Small", "https://small.oisd.nl/"),
  ("Dangerous Sites (URLhaus)", "https://malware-filter.gitlab.io/malware-filter/urlhaus-filter-hosts.txt"),
  ("Social Media Buttons", "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/social-only/hosts")]
  ## Lists one may add: each a hosts file, or an ad blocker's of whole sites.

proc updateList() =
  let us = @[MoreLists[0][1]] & prefs.lists
  tell2(if us.len > 1: "Getting the newest lists" else: "Getting the newest list")
  listJob = job(proc (): HttpResponse {.gcsafe.} =
      # (one after the other, all in one file; the app's own must come, the others may fail)
      for i, u in us:
        let a = try: httpRequest("GET", u, timeoutSec = 60) except CatchableError: HttpResponse()
        if i == 0:
          result = a
          if a.status != 200: return
        elif a.status == 200 and a.body.len < 30_000_000: result.body.add("\n" & hostsOf(a.body).join("\n")),
    onDone = proc () =
      let a = listJob.value
      if a.status == 200 and a.body.len > 100_000:
        try:
          keep(listFile(), a.body)
          prefs.listAt = nowSec()
          prefsChanged()
          tellBlock()
          tell2("The list is new")
        except CatchableError as e: tell2(tr("Not kept:") & " " & e.msg)
      else: tell2("The list did not come"))

var
  sitesOpen = false
  rulesOpen = false
  rulesText = ""
  listsNew = false

proc forgetSince(sec: int) =
  ## The pages seen in the last while taken out of the history.
  let t = nowSec() - sec
  let was = history
  var left: seq[Visit]
  for v in history:
    if v.at < t: left.add v
  let n = was.len - left.len
  history = left
  dirtyHistory = max(1, ui.now)
  tell2(trn(n, "{n} page forgotten", "{n} pages forgotten"), proc () = (history = was; dirtyHistory = max(1, ui.now)))

var defaultAsked = -100_000
var defaultIs = false

proc isDefaultNow(): bool =
  ## Whether links open in Qaws (the system asked every two seconds at most).
  if ui.now - defaultAsked > 2000:
    defaultAsked = ui.now
    defaultIs = ask("isdefault") == "1"
  defaultIs

proc settingsPanel*(r: Rect) =
  frame0(r)
  var area = title0(r, "Settings")
  const tabs0 = SetTabs
  const glyphs = ["settings", "gauge", "shield", "layers", "layout-grid", "info"]
  let wide = area.w > dp(680)
  var body0 = area
  # (what one looks for, by its name or by any word for it)
  pushFrame(rect(area.x, area.y, area.w, 0))
  searchBox(setFind, placeholder = tr("Find a setting"))
  let seek = withWord(setFind)
  let under0 = layoutY() + dp(4)
  discard popFrame()
  body0 = rect(area.x, under0, area.w, area.y + area.h - under0)
  if seek.strip.len > 0:
    var l: seq[(float, int)]
    let sf = sought(seek)
    for i, x in AllSettings:
      let f = settingFits(sf, x)
      if f > 0: l.add (-f, i)
    l.sort()
    pushFrame(body0)
    scrollPage("qaws:setfound", dp(680), 0, dp(24)):
      if l.len == 0: emptyState("", tr("Nothing here"), h = dp(160), detail = tr("No setting has that name."))
      else:
        tableGroup "":
          for k in 0 ..< min(l.len, 14):
            let x = AllSettings[l[k][1]]
            if tableRow(tr(x.title), detail = tr(SetTabs[x.tab]), accessory = taChevron, key = "found" & $l[k][1]).clicked:
              openSetting(l[k][1])
              setFind = ""
              if ui.composing.len > 0: keyboardForget()
    discard popFrame()
    return
  area = body0
  if wide:
    # (its parts at the side, one press each: nothing to wait for)
    let w = dp(186)
    template part(i: int; t: string; q: Rect) =
      let h = control(idOfLabel("qaws:settab", t), q, arTab, t, focusable = false, chosen = setTab == i)
      if setTab == i: roundRect(q, dpf(12), withAlpha(pal.accent, if pal.dark: 60 else: 34))
      elif pressSeen(h) or (h.hover and canHover()): roundRect(q, dpf(12), onGround(12))
      let c = if setTab == i: pal.accent else: pal.ink
      icon(glyphs[i], rtl(rect(q.x + dp(12), q.y, dp(20), q.h), q).x + dp(10), q.y + q.h div 2, dp(18), c)
      say(q.x + dp(44), midY(q), tr(t), c, w = q.w - dp(54))
      # (a newer version waits there)
      if i == tabs0.high and renewing in {rsFound, rsReady}:
        let e = rtl(rect(q.x + q.w - dp(22), q.y, dp(8), q.h), q)
        disc(float(e.x) + dpf(4), float(q.y) + float(q.h) / 2, dpf(4), pal.accent)
      if h.clicked: setTab = i
    if area.h >= dp(6) + tabs0.len * dp(48):
      for i, t in tabs0: part(i, t, rtl(rect(area.x, area.y + dp(6) + i * dp(48), w, dp(44)), area))
    else:
      # (a phone on its side is lower than all of them: they scroll, the last ones ran off the window's foot)
      pushFrame(rtl(rect(area.x, area.y, w, area.h), area))
      scrollPage("qaws:setrail", 186, 0, 12):
        for i, t in tabs0:
          let q = place(0, dp(46), fill = true)
          part(i, t, rect(q.x, q.y, q.w, dp(44)))
      discard popFrame()
    body0 = rtl(rect(area.x + w + dp(18), area.y, area.w - w - dp(18), area.h), area)
  pushFrame(body0)
  if not wide:
    if body0.w < dp(560): discard strip(tabs0, glyphs, setTab, "qaws:settab") else: discard segmented(tabs0, setTab, w = body0.w)
    space(dp(6))
  scrollPage("qaws:set" & $setTab, dp(680), 0, dp(24)):
    case setTab
    of 0:
      tableGroup "Look":
        told pick("Colors", prefs.theme, ["As the Device", "Light", "Dark"], "sun")
        if pick("Pages", prefs.pageDark, ["As Qaws", "Light", "Dark"], "file-text"): (told(true); tellDark())
        if sw("Dark for Every Site", prefs.darkSites, about = "While Qaws is dark, light sites are made dark too. One site: Made Dark, on its card."): (prefsChanged(); tellDark())
        if pick("Window's Color", prefs.colorFrom, ["Each Space's", "The Page's", "The Wallpaper's", "None"], "palette"):
          prefsChanged()
          if prefs.colorFrom == 2:
            askWallpaper()
            if wallColors.len == 0: tell2("This device does not tell its wallpaper's colors: each space keeps its own")
        if pick("Language", prefs.lang, ["As the Device", "English", "Arabic"], "languages"): prefsChanged()
      if not phoneNow: tableGroup("Sidebar", "Its button puts it away and brings it back, and so does Ctrl+S. Hidden, it can be drawn in from the edge too."):
        if pick("When Hidden, Show", prefs.away, ["Small Icons", "Nothing"], "panel-left"): prefsChanged()
        var side0 = ord(prefs.right)
        if sw("Closer Rows", prefs.compact, about = "More tabs in the same height."): prefsChanged()
        if pick("Side of the Window", side0, (if arabic: ["Right", "Left"] else: ["Left", "Right"]), "columns-2"):
          prefs.right = side0 == 1
          prefsChanged()
      tableGroup("Buttons at Hand", (if phoneNow: "Pressed here, a button stands over the tabs. All of them are on the site's card." else: "Pressed here, a button stands in the sidebar and on the page's bar. All of them are on the site's card.")):
        let cols = if body0.w < dp(520): 4 else: 8
        let r0 = place(0, (PageTools.len + cols - 1) div cols * dp(58) + dp(8), fill = true)
        let cw = (r0.w - dp(16)) div cols
        for i, (kind, name, glyph) in PageTools:
          let c = rtl(rect(r0.x + dp(8) + (i mod cols) * cw, r0.y + dp(4) + (i div cols) * dp(58), cw, dp(58)), r0)
          let on = name in prefs.tools
          let h = control(idOfLabel("qaws:hand", name), c, arCheckBox, name, focusable = false, checked = on)
          let q = inset(c, dp(3))
          if on: roundRect(q, dpf(12), withAlpha(pal.accent, if pal.dark: 80 else: 40)) elif h.hover and canHover(): roundRect(q, dpf(12), onGround(12))
          icon(glyph, c.x + c.w div 2, c.y + dp(20), dp(19), if on: pal.accent else: pal.ink)
          let words = tr(name)
          let st = style(size = 0.78 * min(1.0, float(c.w - dp(4)) / float(max(1, textWidth(words, style(size = 0.78))))))
          let ww = min(textWidth(words, st), c.w - dp(4))
          say(c.x + (c.w - ww) div 2, c.y + dp(36), words, if on: pal.accent else: pal.soft, st, w = ww + dp(2))
          if h.clicked:
            if on: prefs.tools.delete(prefs.tools.find(name)) else: prefs.tools.add name
            prefsChanged()
      tableGroup "":
        if smallScreen: told sw("Sites as on a Computer", prefs.phoneComputer, about = "Off, they send a phone's pages. One tab: Desktop Site, on its site's card.")
        else: told sw("Sites as on a Computer", prefs.computer, about = "For the tabs you open next. One tab: Desktop Site, on its site's card.")
      tableGroup("", "For sites that take only the browsers they know, and for the pages you open next. One site alone: Open as Another Browser, on its card."):
        if pick("Sites Are Told This Is", prefs.seen, SeenNames, "globe"):
          told(true)
          tellNames()
        if prefs.seen == SeenWords or prefs.seenBy.anyIt(it.who == SeenWords):
          inGroup(dp(56)):
            space(dp(6))
            if edit(prefs.seenWords, hint = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) ...", h = dp(42)):
              told(true)
              tellNames()
        for i in countdown(prefs.seenBy.high, 0):
          let x = prefs.seenBy[i]
          if tableRow(x.site, detail = tr(SeenNames[clamp(x.who, 0, SeenWords)]), accessory = taChevron, key = "seen" & x.site).clicked:
            prefs.seenBy.delete(i)
            told(true)
            tellNames()
            tell2(tr("As every site again:") & " " & x.site)
      tableGroup "":
        if pick("Pull Down to Reload", prefs.pull, ["On a Phone", "Always", "Never"], "rotate-cw"): told(true)
        if sw("Sites You Visit on the Start Page", prefs.startSites, about = "And the pages you had open. Never in a private space."): prefsChanged()
        if pick("Qaws Opens On", prefs.startsWith, ["The Last Tab", "A New Tab"], "house"): prefsChanged()
        if sw("Tips", prefs.tips, about = "Short hints, each shown once when it is useful."): prefsChanged()
      tableGroup "Text in Pages":
        inGroup(dp(50)):
          row([-1, 50]):
            let v = addr keptCopy(prefs.textSize, prefs.textSize)
            accessName(tr("Text in Pages"))
            if slider(v[], 60, 180):
              prefs.textSize = (v[] + 2) div 5 * 5
              told(true)
            label($prefs.textSize & "%")
      if phoneNow or smallScreen:
        tableGroup "On a Phone":
          if sw("Hide the Bar as You Scroll", prefs.footHides, about = "Scroll back a little to bring it up again."): prefsChanged()
          if sw("Turn the Screen for a Video", prefs.turns, about = "When a wide video fills the screen."): prefsChanged()
      if not phoneNow: tableGroup("Page Bar", "Automatic: the bar shows when the sidebar is away."):
        if pick("Bar Over the Page", prefs.bar, ["Automatic", "Always", "Never"], "panel-left"): prefsChanged()
      tableGroup "Search":
        inGroup(dp(54)):
          var names: seq[string]
          for e in Engines: names.add e.name
          accessName(tr("Search engine"))
          if combo(names, prefs.engine, w = min(dp(300), body0.w - dp(40))): prefsChanged()
        told sw("Suggestions as You Type", prefs.hints, about = "Asked of the search engine. Never in a private space.")
        inGroup(dp(84)):
          label("Your own search engine (%s where the words go)", color = pal.soft)
          if edit(prefs.ownSearch, hint = "https://example.com/?q=%s", h = dp(42)): prefsChanged()
      tableGroup("Asked About a Page", "It opens beside the page. It is told the page's address, or the words you chose, and only when you ask."):
        inGroup(dp(54)):
          var names: seq[string]
          for (n, _) in Helpers: names.add n
          accessName(tr("Asked About a Page"))
          if combo(names, prefs.helper, w = min(dp(300), body0.w - dp(40))): prefsChanged()
      tableGroup("Search Inside a Site", "In the command bar type a site or its short word and press Tab, or its button: then what you type is looked for there. !yt anywhere does the same, and \"yt\" before the words offers it. Dozens of sites are known already."):
        var gone = -1
        for i, q in prefs.quick:
          let s = site2Of(q)
          if s.url.len > 0 and tableRow(s.word, detail = s.name, subtitle = shown(s.url), key = "quick" & $i).clicked: gone = i
        if gone >= 0:
          let was = prefs.quick[gone]
          prefs.quick.delete(gone)
          prefsChanged()
          tell2("Taken out", proc () = (prefs.quick.add was; prefsChanged()))
        told sw("Learn the Sites You Visit", prefs.meets, about = "A site that says how it is searched is added. Never in a private space.")
        if prefs.sites.len > 0:
          if go0("Sites Learned", detail = $prefs.sites.len): sitesOpen = true
        inGroup(dp(54)):
          ui.m.gap = dp(8)
          row([110, -1, 0]):
            discard edit(quickWord, hint = tr("Word"), h = dp(42))
            discard edit(quickTo, hint = "https://example.com/?q=%s", h = dp(42))
            if button("Add", enabled = quickWord.strip.len > 0 and quickTo.strip.len > 3, h = dp(42)):
              let u = toUrl(quickTo)
              prefs.quick.add toLine(Site2(word: quickWord.strip.toLowerAscii, name: hostOf(u).replace("www.", ""), url: u))
              quickWord = ""
              quickTo = ""
              prefsChanged()
      tableGroup "Default Browser":
        if tableRow(if isDefaultNow(): tr("Qaws opens your links") else: tr("Make Qaws the Default Browser"), accessory = taChevron).clicked: ask("default")
        if pick("Links From Other Apps", prefs.links, ["Quick Window", "New Tab"], "external-link"): prefsChanged()
        if go0("Rules for Links", detail = (if m.routes.len > 0: $m.routes.len else: "")): act(acRules)
      tableGroup("Money and Measures", "Type 100 usd, 5 km in miles or 72 f in the command bar. The day's rates come from a free public list."):
        var names = @[tr("As the Device")]
        const some = ["omr", "aed", "sar", "qar", "kwd", "bhd", "usd", "eur", "gbp", "inr", "pkr", "bdt", "php", "egp", "jod", "try"]
        for c in some: names.add c.toUpperAscii
        let at = addr keptCopy(prefs.coin, some.find(prefs.coin) + 1)
        inGroup(dp(54)):
          accessName(tr("Money and Measures"))
          if combo(names, at[], w = min(dp(300), body0.w - dp(40))):
            prefs.coin = if at[] == 0: "" else: some[at[] - 1]
            prefsChanged()
      tableGroup("Your Other Devices", "The tabs open on each, on all of them, through a folder of yours and locked with your words."):
        if go0("Tabs on Your Other Devices", detail = (if prefs.syncOn: tr("On") else: tr("Off"))): act(acDevices)
      tableGroup("Backup", "Spaces, tabs, notes, drawings, history and settings in one file. Sign-ins and passwords are not in it."):
        if go0("Back Up Everything..."): backUp()
        if go0("Restore a Backup..."): takeBack()
        if go0("Go Back to an Earlier Day...", detail = (let n = daysOf(modelFile()).len; if n > 0: $n else: "")): earlierDays()
      tableGroup("Bring In, Take Out", "A bookmarks file of any browser, Arc's StorableSidebar.json, a space's file, or any text with links in it."):
        if go0("Import Bookmarks or Arc's Sidebar..."): importOpen = true
        if go0("Open Links From the Clipboard"): act(acPasteLinks)
        if go0("This Space as a File..."): act(acGiveSpace)
        if go0("Export Pinned Tabs as Bookmarks..."):
          exportPath = "qaws-bookmarks.html"
          exportOpen = true
    of 1:
      tableGroup "":
        if go0("Speed Test", subtitle = tr("How fast Qaws is on this device, and what would help")): act(acSpeed)
      tableGroup("Drawing", "Pages and the app are both drawn by the graphics card. Qaws never falls back to the processor by itself."):
        if tableRow(tr("Drawn By"), detail = gpuDescription()).clicked: discard
        if pick("Draw With", prefs.draw, ["Automatic", "OpenGL"], "monitor"):
          prefsChanged()
          tell2("Works the next time Qaws opens")
        told sw("Fastest Screen Rate", prefs.smooth, about = "The screen's smoothest picture while Qaws is open. Off saves battery.")
        told sw("Smoother Pages", prefs.less, about = "Pages are drawn with a quarter fewer points: less work as they scroll. Words are a little softer.")
        told sw("Instant Taps", prefs.taps, about = "No wait for a second tap. Zoom with two fingers instead of a double tap.")
        told pick("Screen Readers", prefs.helpers, ["Automatic", "Always", "Never"], "volume-2")
        told sw("Direct Touch", prefs.touch, about = "Fingers go straight to the page. Turn it off if scrolling misbehaves.")
        told sw("Smooth Scrolling and Motion", prefs.motion)
      tableGroup("Loading", "Changes work on the next page you open."):
        told sw("Look Up Links Ahead", prefs.ahead, about = "Connects to linked sites before you press them. Faster, a little more data.")
        told sw("Preload Sites You Visit Often", prefs.early, about = "Starts before you press Enter. Not in private, nor on metered data.")
        told sw("Keep Ads and Trackers Out", prefs.ads, about = "Pages load less, and sooner.")
        told sw("Load Pictures", prefs.images)
        told sw("Load Sites' Own Fonts", prefs.webfonts)
        told sw("Run JavaScript", prefs.js, about = "Most sites need it.")
      tableGroup("Memory", "A sleeping tab gives its memory back. Pressed, it is where you left it. How the engine spends memory changes as Qaws opens again."):
        if pick("The Engine", prefs.power, ["Least Memory", "Balanced", "Fastest"], "gauge"):
          prefs.sleep = [5, -1, 120][prefs.power]
          prefs.awake = [3, 0, 0][prefs.power]
          told(true)
        if sw("Show a Tab's Last Picture While It Loads", prefs.pictures, about = "Taken once, as you leave the tab, and kept here. Off, none is taken. Never for a private space."):
          prefsChanged()
          picturesTold()
          if not prefs.pictures: forgetPictures()
        const Afters = [-1, 0, 5, 10, 30, 120]
        var s = Afters.find(prefs.sleep)
        if s < 0: s = 0
        if pick("Put Unused Tabs to Sleep After", s, [tr($sleepAuto() & " min") & tr(" (auto)"), "Never", "5 min", "10 min", "30 min", "2 h"], "moon"):
          prefs.sleep = Afters[s]
          prefsChanged()
        var w = [0, 3, 6, 10, 20].find(prefs.awake)
        if w < 0: w = 0
        if pick("Most Tabs Awake at Once", w, [$awakeMost() & tr(" (auto)"), "3", "6", "10", "20"], "battery-charging"):
          prefs.awake = [0, 3, 6, 10, 20][w]
          prefsChanged()
        if go0("Free Memory Now"): act(acSleepAll)
        if go0("What Is Awake"): act(acAwake)
        if pick("Battery Saver", prefs.saver, ["Under 20%", "Always", "Never"], "battery-charging"): prefsChanged()
    of 2:
      tableGroup "What Is Kept Out":
        told pick("Trackers", prefs.tracking, ["Off", "Standard", "Strict"], "shield")
        if sw("Ads", prefs.ads):
          prefsChanged()
          tellBlock()
        if go0("Update the Ad List", detail = $listCount & " " & tr("sites")): updateList()
        if go0("Your Own Lists and Rules...", detail = (if prefs.lists.len > 0 or prefs.ownRules.strip.len > 0: tr("On") else: "")):
          rulesText = prefs.ownRules
          rulesOpen = true
        if prefs.spared.len > 0:
          for s in prefs.spared:
            if tableRow(s, detail = tr("let be"), accessory = taNone, key = "spare" & s).clicked:
              spare(s, false)
              break
      tableGroup "Connections":
        told pick("HTTPS Only", prefs.https, ["Off", "Private", "Always"], "lock")
        told pick("Secure DNS", prefs.doh, ["Off", "On", "Only"], "globe")
        if prefs.doh > 0:
          inGroup(if prefs.dohBy == DnsNames.high: dp(100) else: dp(54)):
            var names: seq[string]
            for (n, _) in DnsNames: names.add tr(n)
            accessName(tr("Secure DNS"))
            if combo(names, prefs.dohBy, w = min(dp(300), body0.w - dp(40))): told(true)
            if prefs.dohBy == DnsNames.high and edit(prefs.dohOwn, hint = "https://dns.example.com/dns-query", h = dp(42)): told(true)
        told sw("Warn of Dangerous Sites", prefs.safe)
        if sw("Locked Page Processes", prefs.locked, about = "A page that breaks into the browser reaches nothing on this device. Films play all the same."):
          prefsChanged()
          tell2("Works the next time Qaws opens")
        told sw("Trust Certificates Added to This Device", prefs.roots, about = "Your company's or home server's, added in Android's settings.")
      tableGroup "What Sites Learn":
        told sw("Ask Sites Not to Sell Your Data", prefs.gpc)
        told sw("Take Tracking Codes Off Links", prefs.strip)
        if sw("Skip AMP Copies", prefs.ampOff, about = "The site's own page, not Google's copy of it."): (prefsChanged(); tellDark())
        if sw("Hide Cookie Notices", prefs.notices, about = "Hidden, not answered: neither yes nor no."):
          prefsChanged()
          tellStyles()
        told pick("Videos That Play Automatically", prefs.autoplay, ["All", "Silent", "None"], "play")
        told sw("Protected Video (DRM)", prefs.drm, about = "Paid films and series need it.")
        if go0("Video on This Device"): filmOn = true
      tableGroup "YouTube":
        if sw("Without Shorts", prefs.ytShorts): (prefsChanged(); tellStyles())
        if sw("Without Suggested Videos", prefs.ytNext): (prefsChanged(); tellStyles())
        if sw("Without Comments", prefs.ytTalk): (prefsChanged(); tellStyles())
      if canUnlock(): tableGroup "Private Spaces":
        if sw("Open With the Device's Lock", prefs.lockPrivate, about = "Your finger, your face or your code. Locked again when you leave Qaws."): prefsChanged()
      tableGroup "Passwords and Addresses":
        told sw("Offer to Keep Passwords", prefs.logins)
        if go0("See Passwords"): act(acPasswords)
        if go0("Bring Passwords...", subtitle = tr("From Chrome, Firefox or a password app")): act(acBring)
        told sw("Keep Addresses and Fill Them In", prefs.places, about = "Name, phone and address, in the forms that ask. Never a payment card.")
        if go0("See Addresses"): act(acPlaces)
        if prefs.neverKeep.len > 0 and go0("Ask Again Where You Said Never"):
          let was = prefs.neverKeep
          prefs.neverKeep.setLen(0)
          prefsChanged()
          tell2("Qaws asks there again", proc () = (prefs.neverKeep = was; prefsChanged()))
      tableGroup("Clear", "What sites keep on this device, for every space."):
        if go0("Cookies and Sign-ins"):
          asks.add Asked(kind: "confirm", j: %*{"title": tr("Clear every cookie?"), "text": tr("You will be signed out of every site, in every space.")}, at: ui.now, text2: "clear-cookies")
        if go0("Pictures and Pages Kept for Speed"):
          ask("clear", "6")
          forgetPictures()
        if go0("Site Permissions"): ask("clear", "64")
        if go0("History"): openLib(ltHistory)
        if go0("History of the Last Hour"): forgetSince(3600)
        if go0("History of Today"): forgetSince(86_400)
    of 3:
      tableGroup("Today's Tabs", "Tabs that play, or stand in a split, always stay."):
        var a = [0, 12, 24, 168, 720].find(prefs.archive)
        if a < 0: a = 1
        if pick("Archived After", a, ["Never", "12 h", "1 day", "7 days", "30 days"], "archive"):
          prefs.archive = [0, 12, 24, 168, 720][a]
          prefsChanged()
      tableGroup "":
        if pick("Ctrl+Tab Goes Through", prefs.recents, ["Recent Tabs", "The List"], "history"): prefsChanged()
        if sw("Unread Counts on Favorites", prefs.counts, about = "The number a site puts in its title."): prefsChanged()
        if sw("Reading Progress Under Tabs", prefs.progress, about = "A thin line: how far a long page is read."): (prefsChanged(); tellDark())
        if sw("Readable Names for Downloads", prefs.renames, about = "report_v2%20final.pdf becomes report v2 final.pdf."): prefsChanged()
        told sw("Videos Follow You", prefs.follow, about = "Leave a tab whose video plays, and it goes on in a small window.")
      tableGroup "Pinned Tabs":
        if sw("Open Links to Other Sites in a Peek", prefs.peek, about = "The pinned page stays where it is."):
          prefsChanged()
          for id in lives.keys:
            if id > 0 and m.find(id).section != scToday: tell(id, "holdout", if prefs.peek: siteOf(hostOf(rowUrl(id))) else: "")
      tableGroup("Links Kept in a Space", "Also on a site's own card: Always Open Here."):
        if go0("Rules for Links", detail = (if m.routes.len > 0: $m.routes.len else: tr("None yet")), key = "rules2"): act(acRules)
      tableGroup "Sites With a Style of Their Own":
        if m.styles.len == 0: (discard tableRow(tr("None yet"), enabled = false, key = "nonestyles"))
        for i in 0 ..< m.styles.len:
          var on = m.styles[i].on
          if tableSwitch(m.styles[i].site, on):
            m.styles[i].on = on
            tellStyles()
            changed()
    of 4:
      tableGroup "":
        if sw("Names Under the Spaces", prefs.spaceNames, about = "At the bottom of the sidebar, when there is room."): prefsChanged()
        if sw("Each Space Keeps to Itself", prefs.ownPast, about = "Its own history, open pages, closed pages and reading list. Off: every space shows all of them."): prefsChanged()
      tableGroup("Spaces", "Press one to change its name, icon, color and sign-ins."):
        for i in 0 ..< m.spaces.len:
          if m.spaces[i].private: continue
          if tableRow(m.spaces[i].name, detail = $(m.spaces[i].pinned.len + m.spaces[i].today.len) & " " & tr("tabs"), accessory = taChevron, key = "space" & $m.spaces[i].id).clicked:
            goSpace(i)
            spaceEdit = i
        if go0("New Space"): act(acNewSpace)
    else:
      heading("Qaws " & Version, level = 2)
      paragraph("A calm browser for tablets, phones and folding ones: spaces, a sidebar, split pages, notes. Its pages are drawn by GeckoView, Mozilla's engine.", color = pal.soft)
      if not fromStore:
        renewCard()
        tableGroup "":
          if tableRow(tr("Version"), detail = renewWords(), accessory = taChevron, key = "renew").clicked: lookForNewer(asked = true)
          if sw("Look for New Versions", prefs.renew, about = "Once a day, on the project's page at GitHub."): prefsChanged()
        if renewing == rsFailed and renewWhy.len > 0: paragraph(renewWhy, color = pal.soft)
      tableGroup "":
        if go0("Tips and Gestures"): act(acTips)
        if go0("Privacy Policy"): newTab(PolicyAt)
        if tableRow(tr("Engine"), detail = "GeckoView " & engineVersion).clicked: discard
        if tableRow(tr("Developed by"), detail = (if phoneNow: "Sultan Al Isaiee" else: "Sultan Al Isaiee  @foxoman")).clicked: newTab("https://www.foxoman.net")
        if go0("Source Code"): newTab(Home)
        if go0("Licences"): newTab("about:license")
        if go0("Every Setting of the Engine"): newTab("about:config")
        if go0("For Developers"): act(acDev)
      tableGroup("If Something Is Wrong", "Says how the app runs and what went wrong. No address, title or word of yours is in it."):
        # (what Android wrote down of the last week, asked once: a person who is told of it can send what happened)
        if fellBefore < 0: fellBefore = (try: max(0, parseInt(ask("falls"))) except ValueError: 0)
        if go0("Copy the Diagnostics", subtitle = (if fellBefore > 0: trn(fellBefore, "Qaws stopped by itself {n} time in the last week. What happened is in them.", "Qaws stopped by itself {n} times in the last week. What happened is in them.") else: "")):
          putClipboardText(diagnostics())
          tell2("Copied. Paste it where you report it")
      label("How fast it runs: record, use Qaws, stop, share", color = pal.soft)
      speedLog()
      paragraph("Not affiliated with Mozilla or The Browser Company.", color = pal.soft)
  discard popFrame()

proc speedPanel*(r: Rect) =
  frame0(r)
  if probing(): drawProbe(r)
  else: speedPage(title0(r, "Speed Test"))

proc tipsPanel*(r: Rect) =
  frame0(r)
  let area = title0(r, "Tips and Gestures")
  pushFrame(area)
  scrollPage("qaws:tips", dp(620), 0, dp(24)): tipsPage()
  discard popFrame()

# ---- the reader ----------------------------------------------------------------------------------------

var
  parts: seq[string]              # the article read aloud, a paragraph at a time
  partAt = -1                     # the one being said (-1: nothing)
  partsOf = ""
  spokeAt = 0

proc wordsOf(html: string): seq[string] =
  ## An article's paragraphs as plain words, none too long for a voice to take at once.
  var cur = ""
  template cut() =
    let t = cur.multiReplace(("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&amp;", "&")).strip
    if t.len > 0: result.add t
    cur.setLen(0)
  var i = 0
  while i < html.len:
    if html[i] == '<':
      let e = html.find('>', i)
      if e < 0: break
      let tag = html[i + 1 ..< e].toLowerAscii
      if tag in ["/p", "/h2", "/h3", "/h4", "/li", "/blockquote", "/pre", "/td", "br"]: cut()
      i = e + 1
    else:
      cur.add html[i]
      inc i
      if cur.len > 1500 and cur[^1] in {'.', '!', '?'}: cut()
  cut()

proc quiet() =
  if partAt >= 0: stopSpeaking()
  partAt = -1

proc listen() =
  ## The next paragraph said when the last one is done.
  if partAt < 0: return
  wakeIn(400)
  if ui.now - spokeAt < 400: return
  spokeAt = ui.now
  if speaking(): return
  if partAt >= parts.len:
    partAt = -1
    return
  let l = live(activeId())
  if not speak(parts[partAt], if l != nil and l.lang.len > 0: l.lang elif reader.rtl: "ar" else: ""):
    partAt = -1
    tell2("No voice here to read with")
  else: inc partAt

proc readerGone*() = quiet()
  ## (the reader left: nothing read aloud any more)

proc readerPanel*(r: Rect) =
  const tones = [(255, 255, 255, 28, 30, 36), (247, 240, 226, 62, 50, 36), (30, 31, 36, 222, 224, 230)]
  if readerTone == 0 and pal.dark and readerSize == 18 and reader.busy: readerTone = 2
  let (br, bg, bb, fr, fg, fb) = tones[readerTone]
  let back = color(br, bg, bb)
  let ink = color(fr, fg, fb)
  roundRect(r, dpf(12), back)
  let soft = withAlpha(ink, 170)
  let bar = rect(r.x + dp(10), r.y + dp(6), r.w - dp(20), dp(40))
  if iconButton("rdx", if arabic: "arrow-right" else: "arrow-left", "Back to the Page", rtl(rect(bar.x, bar.y, dp(38), dp(38)), bar), ink = soft).clicked: onTop = pnNone
  template at(i: int): Rect = rtl(rect(bar.x + bar.w - dp(38) * i, bar.y, dp(38), dp(38)), bar)
  if iconButton("rdc", (if readerTone == 0: "sun" elif readerTone == 1: "coffee" else: "moon"), "Paper", at(1), ink = soft).clicked: readerTone = (readerTone + 1) mod 3
  if iconButton("rdf", "type", "Letters", at(2), ink = soft).clicked: readerFont = (readerFont + 1) mod 2
  let a1 = at(3)
  if iconButton("rdp", "plus", "Larger", a1, ink = soft).clicked: readerSize = min(30, readerSize + 2)
  if not reader.busy:
    if iconButton("rdl", if partAt >= 0: "volume-x" else: "volume-2", if partAt >= 0: "Stop Reading" else: "Listen", at(5), ink = soft, on = partAt >= 0).clicked:
      if partAt >= 0: quiet()
      else:
        parts = @[reader.title] & wordsOf(reader.html)
        partsOf = reader.url
        partAt = 0
        spokeAt = 0
    if partAt >= 0 and partsOf != reader.url: quiet()
    listen()
  let a2 = at(4)
  if iconButton("rdm", "", "Smaller", a2, ink = soft).clicked: readerSize = max(12, readerSize - 2)
  fill(rect(a2.x + dp(13), a2.y + dp(18), dp(12), max(1, dp(2))), soft)
  if reader.busy:
    spin(r.x + r.w div 2, r.y + r.h div 2, dp(30), soft)
    return
  let w = min(dp(720), r.w - dp(40))
  pushFrame(rect(r.x + (r.w - w) div 2, r.y + dp(50), w, r.h - dp(54)))
  proc hex(c: Color): string = "#" & toHex(int(c.r), 2) & toHex(int(c.g), 2) & toHex(int(c.b), 2)
  proc esc(s: string): string = s.multiReplace(("&", "&amp;"), ("<", "&lt;"))
  let html = keptText((readerSize, readerFont, readerTone, reader.url, reader.html.len),
    "<html dir=" & (if reader.rtl: "rtl" else: "ltr") & "><style>body{background:" & hex(back) & ";color:" & hex(ink) & ";font-size:" & $readerSize &
    "px;line-height:1.65;font-family:" & (if readerFont == 0: "sans-serif" else: "serif") & ";padding:10px 14px 60px}h1{font-size:1.75em;line-height:1.25;margin:0 0 .3em}" &
    "img{max-width:100%;border-radius:10px}a{color:" & hex(if readerTone == 2: color(140, 180, 255) else: color(20, 80, 200)) & "}blockquote{border-left:3px solid " & hex(mixColor(back, ink, 0.3)) &
    ";padding-left:14px;margin-left:0}pre{background:" & hex(mixColor(back, ink, 0.07)) & ";padding:12px;border-radius:10px}.m{opacity:.65;margin:0 0 1.6em}</style><body><h1>" &
    esc(reader.title) & "</h1><p class=m>" & esc(reader.site) & (if reader.by.len > 0: " - " & esc(reader.by) else: "") & " - " & $max(1, reader.words div 220) & " " & tr("min") &
    "</p>" & reader.html & "</body></html>")
  let vr = rect(r.x + (r.w - w) div 2, r.y + dp(50), w, r.h - dp(54))
  # (the view without the kit's line round it: in the paper's own color)
  let themeWas = ui.theme
  ui.theme.line = back
  ui.theme.edge = back
  ui.theme.field = back
  let e = htmlView(html, height = r.h - dp(54), key = "qaws:reader")
  ui.theme = themeWas
  discard popFrame()
  if e.link.startsWith("http"): newTab(e.link)

# ---- a space's name, icon and color ---------------------------------------------------------------------

proc cardAt(w, h: int; key: string): Rect =
  let r = clearOfFold(rect((ui.w - w) div 2, max(ui.safe.top + dp(10), (ui.h - h) div 2), w, h))
  notePlaced(r)
  floating(r, 24)
  r

type ReadyColors = tuple[name: string, hue: int, more: array[2, int], n, much: int]

const Ready: seq[ReadyColors] = @[
  ("Sohar Sea", 204, [176, 0], 1, 62), ("Frankincense", 42, [24, 0], 1, 48), ("Mountain Rose", 340, [14, 0], 1, 58), ("Wadi", 158, [92, 0], 1, 55),
  ("Desert Dusk", 28, [342, 268], 2, 70), ("Night Dhow", 230, [268, 0], 1, 82), ("Mint", 160, [0, 0], 0, 45), ("Sky", 214, [0, 0], 0, 50)]

proc spaceCard*() =
  if spaceEdit notin 0 .. m.spaces.high: 
    spaceEdit = -1
    return
  let i = spaceEdit
  let id = idOfLabel("qaws", "spacecard")
  let was = ui.curDialog
  ui.curDialog = id
  ui.dialogTopNow = id
  pushLayer(LayerDialog)
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, if pal.dark: 90 else: 40))
  let st = addr state(id)
  let w = min(dp(430), ui.w - dp(30))
  let r = cardAt(w, min(max(dp(300), st.aux), ui.h - ui.safe.top - dp(20)), "space")
  pushFrame(rect(r.x + dp(22), r.y + dp(18), r.w - dp(44), 0))
  beginScroll(r.h - dp(30), "qaws:spacecard", framed = false)
  let y0 = layoutY()
  template s: untyped = m.spaces[i]
  heading(tr("Space"), level = 3)
  if edit(s.name, h = dp(44), hint = tr("Name")): changed()
  space(dp(4))
  # its icon: one of the app's, or an emoji typed
  let cols = 10
  let iw = w - dp(48)
  let c = iw div cols
  var k = 0
  let rows = (SpaceIcons.len + cols - 1) div cols
  let g = place(0, rows * c, fill = true)
  for n in SpaceIcons:
    let q = rect(g.x + (k mod cols) * c, g.y + (k div cols) * c, c, c)
    let h = control(idOfLabel("qaws:spaceicon", n), q, arRadioButton, n, focusable = false, checked = s.icon == n)
    if s.icon == n: roundRect(inset(q, dp(3)), dpf(10), pal.accent)
    elif pressSeen(h) or (h.hover and canHover()): roundRect(inset(q, dp(3)), dpf(10), onGround(16))
    icon(n, q.x + c div 2, q.y + c div 2, dp(18), if s.icon == n: pal.onAccent else: pal.ink)
    if h.clicked:
      s.icon = n
      changed()
    inc k
  # (or a photo of one's own: the picker is the system's)
  row([52, -1, 90]):
    let q = place(dp(46), dp(46))
    if isPhoto(s.icon):
      ring(float(q.x) + dpf(23), float(q.y) + dpf(23), dpf(23), dpf(2), pal.accent)
      drawPhoto(s.icon, q.x + dp(23), q.y + dp(23), dp(38), pal.ink)
    else:
      disc(float(q.x) + dpf(23), float(q.y) + dpf(23), dpf(19), onGround(16))
      icon("image", q.x + dp(23), q.y + dp(23), dp(18), pal.soft)
    if button(if making == s.id: "One Moment" elif isPhoto(s.icon): "Another Photo..." elif phoneNow: "Photo..." else: "Choose a Photo...", h = dp(42), enabled = making == 0): pickPhoto(s.id)
    emojiEdit = if iconIndex(s.icon) >= 0 or s.icon == "home" or isPhoto(s.icon): "" else: s.icon
    if edit(emojiEdit, hint = tr("Emoji"), h = dp(42)):
      if emojiEdit.strip.len > 0: s.icon = emojiEdit.strip
      changed()
  space(dp(6))
  # where its color comes from
  if not s.private:
    accessName(tr("Color"))
    if combo([tr("Color: as in the Settings"), tr("Color: its own"), tr("Color: the page's"), tr("Color: the wallpaper's"), tr("Color: none")], s.source, w = w - dp(48)):
      if s.source == 3: askWallpaper()
      changed()
  if sourceOf(s) == 1:
    # ready ones, one press each
    let pr = place(0, dp(40), fill = true)
    let pc = pr.w div Ready.len
    for i, x in Ready:
      let q = rect(pr.x + i * pc, pr.y, pc, pr.h)
      let h = control(idOfLabel("qaws:ready", x.name), q, arRadioButton, tr(x.name), focusable = false)
      if h.hover and canHover(): ui.tip = tr(x.name)
      let d = dp(28)
      let dr = rect(q.x + (q.w - d) div 2, q.y + (q.h - d) div 2, d, d)
      let on = s.hue == x.hue and s.more == @(x.more[0 ..< x.n])
      if on: ring(float(dr.x + d div 2), float(dr.y + d div 2), float(d) / 2 + dpf(4), dpf(2), pal.accent)
      let c0 = hsl(float(x.hue), 0.62, 0.60)
      if x.n > 0: gradientFill(dr, c0, hsl(float(x.more[x.n - 1]), 0.62, 0.60), float(d) / 2) else: roundRect(dr, float(d) / 2, c0)
      if h.clicked:
        s.hue = x.hue
        s.more = @(x.more[0 ..< x.n])
        s.depthOfColor = x.much
        hueAt = 0
        changed()
    # its own colors: one, two or three, the strip under them changes the one chosen
    hueAt = clamp(hueAt, 0, s.more.len)
    let cr = place(0, dp(40), fill = true)
    for i in 0 .. s.more.len:
      let q = rect(cr.x + i * dp(44), cr.y + dp(2), dp(36), dp(36))
      let hue0 = if i == 0: s.hue else: s.more[i - 1]
      let h = control(idOfLabel("qaws:hueof", $i), q, arRadioButton, "Color", focusable = false, checked = hueAt == i)
      if hueAt == i: ring(float(q.x) + dpf(18), float(q.y) + dpf(18), dpf(18), dpf(2.4), pal.ink)
      disc(float(q.x) + dpf(18), float(q.y) + dpf(18), dpf(13), if hue0 < 0: color(150, 152, 160) else: hsl(float(hue0), 0.72, 0.56))
      if h.clicked: hueAt = i
    if s.more.len < 2 and s.hue >= 0:
      if iconButton("morehue", "plus", "One More Color", rect(cr.x + (s.more.len + 1) * dp(44), cr.y + dp(2), dp(36), dp(36)), ink = pal.soft).clicked:
        s.more.add (s.hue + 50 + 40 * s.more.len) mod 360
        hueAt = s.more.len
        changed()
    if hueAt > 0:
      if iconButton("lesshue", "trash-2", "Take This Color Away", rect(cr.x + cr.w - dp(40), cr.y + dp(2), dp(36), dp(36)), ink = pal.soft).clicked:
        s.more.delete(hueAt - 1)
        hueAt = 0
        changed()
    let hr = place(0, dp(36), fill = true)
    let hh = interact(idOfLabel("qaws", "hue"), hr, focusable = false, drags = true)
    let steps = 48
    for q in 0 ..< steps:
      let x0 = hr.x + hr.w * q div steps
      let x1 = hr.x + hr.w * (q + 1) div steps
      fill(rect(x0, hr.y + dp(6), x1 - x0, hr.h - dp(12)), hsl(float(q * 360 div steps), 0.72, 0.56))
    let hue1 = if hueAt == 0 or hueAt > s.more.len: s.hue else: s.more[hueAt - 1]
    if hue1 >= 0:
      let hx = hr.x + hr.w * hue1 div 360
      roundRect(rect(hx - dp(6), hr.y, dp(12), hr.h), dpf(6), color(255, 255, 255))
      roundRect(rect(hx - dp(4), hr.y + dp(2), dp(8), hr.h - dp(4)), dpf(4), hsl(float(hue1), 0.72, 0.5))
    if hh.dragging or hh.clicked:
      let v = clamp((ui.mx - hr.x) * 360 div max(1, hr.w), 0, 359)
      if hueAt == 0 or hueAt > s.more.len: s.hue = v else: s.more[hueAt - 1] = v
      changed()
  row([-1, 0]):
    accessName(tr("Color"))
    if slider(s.depthOfColor, 0, 100): changed()
    if button("Gray", enabled = sourceOf(s) == 1):
      s.hue = -1
      s.more.setLen(0)
      hueAt = 0
      changed()
  if not s.private:
    accessName(tr("Light or dark as the app"))
    if choices([tr("Light or dark as the app"), tr("Light"), tr("Dark")], s.tone, w - dp(48)): changed()
  space(dp(4))
  # (whose sign-ins: those most spaces share, its own, or another space's)
  var jars = @[""]
  var jarNames = @[tr(if phoneNow: "Sign-ins: shared with others" else: "Sign-ins: shared with the other spaces"), tr("Sign-ins: its own")]
  jars.add "space" & $s.id
  if not s.private:
    for x in m.spaces:
      if x.id != s.id and x.profile.len > 0 and not x.private and x.profile notin jars:
        jars.add x.profile
        jarNames.add tr("Sign-ins: as") & " " & x.name
    if s.profile notin jars:
      jars.add s.profile
      jarNames.add tr("Sign-ins: its own")
  let jar = addr keptCopy(s.profile, max(0, jars.find(s.profile)))
  accessName(tr("Sign-ins"))
  if not s.private and combo(jarNames, jar[], w = w - dp(48)) and jars[jar[]] != s.profile:
    # (its tabs start afresh in the other jar)
    s.profile = jars[jar[]]
    for x in s.pinned & s.today:
      closeTab(x.id)
      forgetState(x.id)
    changed()
    if activeId() > 0: wake(activeId())
  label("Sign in to a site twice, once in each space. Favorites go with the sign-ins.", color = pal.soft)
  space(dp(8))
  row([0, -1, 120]):
    if button("Delete", enabled = m.spaces.len > 1, h = dp(42)):
      spaceEdit = -1
      dropSpaceAt(i)
    space(0)
    if button("Done", accent = true, isDefault = true, h = dp(42)): spaceEdit = -1
  let used = layoutY() - y0 + dp(44)
  endScroll()
  discard popFrame()
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  popLayer()
  ui.curDialog = was
  if canInput() or ui.curDialog == 0:
    if keyHit(KeyEsc) or (ui.pressed and not over(r) and ui.popup == 0): spaceEdit = -1
  if spaceEdit < 0 and m.spaces.len > i and m.spaces[i].name.strip.len == 0: m.spaces[i].name = tr("Space")

# ---- a site's own style ---------------------------------------------------------------------------------

const Fonts = [("Its Own", ""), ("Plain", "system-ui,sans-serif"), ("Book", "serif"), ("Code", "monospace"), ("Round", "ui-rounded,system-ui")]

proc styleCard*(area: Rect) =
  if styleFor.len == 0: return
  let i = styleOf(styleFor)
  template s: untyped = m.styles[i]
  let w = dp(310)
  let st = addr state(idOfLabel("qaws", "stylecard"))
  let h = min(max(dp(240), st.aux), area.h - dp(24))
  let r = rtl(rect(area.x + area.w - w - dp(14), area.y + area.h - h - dp(14), w, h), area)
  beginFloating(r)
  notePlaced(r)
  floating(r, 20)
  pushFrame(rect(r.x + dp(18), r.y + dp(12), r.w - dp(36), 0))
  beginScroll(r.h - dp(20), "qaws:stylecard", framed = false)
  let y0 = layoutY()
  row([-1, 36]):
    label(styleFor, bold = true)
    if iconButton("stylex", "x", "Done", place(dp(32), dp(32)), ink = pal.soft).clicked: endStyle()
  if styleFor.len > 0:
    var dirty = false
    dirty = toggle("Dark Page", s.dark) or dirty
    if toggle("No shadows in its drawings (faster)", s.flat):
      s.on = true
      changed()
      tellStyles()
      tell(activeId(), "reload", "0")
    row([-1, 0]):
      label("Tint", color = pal.soft)
      if button("No Tint", enabled = s.hue >= 0):
        s.hue = -1
        dirty = true
    let hr = place(0, dp(30), fill = true)
    let hh = interact(idOfLabel("qaws", "tint"), hr, focusable = false, drags = true)
    for q in 0 ..< 36:
      let x0 = hr.x + hr.w * q div 36
      fill(rect(x0, hr.y + dp(6), hr.x + hr.w * (q + 1) div 36 - x0, hr.h - dp(12)), hsl(float(q * 10), 0.72, 0.56))
    if s.hue >= 0: roundRect(rect(hr.x + hr.w * s.hue div 360 - dp(5), hr.y, dp(10), hr.h), dpf(5), pal.ink)
    if hh.dragging or hh.clicked:
      s.hue = clamp((ui.mx - hr.x) * 360 div max(1, hr.w), 0, 359)
      dirty = true
    label("Less color", color = pal.soft)
    dirty = slider(s.gray, 0, 100) or dirty
    var f = 0
    var names: seq[string]
    for k, (n, v) in Fonts:
      names.add n
      if v == s.font: f = k
    label("Its letters", color = pal.soft)
    if combo(names, f, w = w - dp(36)):
      s.font = Fonts[f][1]
      dirty = true
    label("Size of its text", color = pal.soft)
    let z = addr keptCopy(s.size, if s.size == 0: 100 else: s.size)
    if slider(z[], 70, 160):
      s.size = if z[] in 97 .. 103: 0 else: z[]
      dirty = true
    if button(if zapping: "Done Hiding" else: "Hide Parts of the Page...", accent = zapping, w = w - dp(36)):
      zapping = not zapping
      tell(activeId(), "tell", $(%*{"t": "zap", "on": zapping}))
    if zapping: label("Press what should go", color = pal.accent)
    if s.hidden.len > 0:
      row([-1, 0]):
        label(trn(s.hidden.len, "{n} part hidden", "{n} parts hidden"), color = pal.soft)
        if button("Undo"):
          s.hidden.setLen(s.hidden.len - 1)
          tryStyle()
          tellStyles()
          tell(activeId(), "reload", "0")
    if button("Your Own CSS and Script...", w = w - dp(36)):
      ownFor = styleFor
      ownCss = s.css
      ownJs = s.js
      ownOpen = true
    row([-1, -1]):
      if button("Start Over"):
        m.styles[i] = Style(site: styleFor, on: true, hue: -1)
        dirty = true
      if button("Keep", accent = true): endStyle()
    if dirty: tryStyle()
  let used = layoutY() - y0 + dp(30)
  endScroll()
  discard popFrame()
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  endFloating()

proc ownDialogs*() =
  ## The dialogs that are the kit's own: a site's CSS and script, files in and out.
  dialog(sitesOpen, "Sites Learned", 500):
    label("Pressed, a site is taken out.", color = pal.soft)
    var gone = -1
    let l = min(prefs.sites.len, 40)
    beginScroll(min(ui.h div 2, dp(12) + l * dp(48)), "qaws:sitesmet", framed = false)
    for i in 0 ..< l:
      let s = site2Of(prefs.sites[i])
      if tableRow(s.name, detail = s.word, subtitle = shown(s.url), key = "met" & $i).clicked: gone = i
    endScroll()
    if gone >= 0:
      prefs.sites.delete(gone)
      prefsChanged()
    row:
      if button("Forget Them All"):
        prefs.sites.setLen(0)
        prefsChanged()
        sitesOpen = false
      spring()
      if button("Done", isDefault = true, accent = true): sitesOpen = false
  dialog(rulesOpen, "Your Own Lists and Rules", 560):
    label("More lists of ads and trackers", bold = true)
    for i in 1 .. MoreLists.high:
      let v = addr keptCopy(prefs.lists, MoreLists[i][1] in prefs.lists)
      if toggle(MoreLists[i][0], v[]):
        if v[]: prefs.lists.add MoreLists[i][1]
        else:
          let k = prefs.lists.find(MoreLists[i][1])
          if k >= 0: prefs.lists.delete(k)
        prefsChanged()
        listsNew = true
    label("Your own rules", bold = true)
    label("A site a line is kept out: ads.example.com. With @@ before it, it is let be: @@good.example.com", color = pal.soft)
    discard editArea(rulesText, lines = 6, wrap = false)
    row:
      spring()
      if button("Cancel"): rulesOpen = false
      if button("Keep", isDefault = true, accent = true):
        rulesOpen = false
        if rulesText != prefs.ownRules:
          prefs.ownRules = rulesText
          prefsChanged()
          tellBlock()
        if listsNew: updateList()
        listsNew = false
  dialog(ownOpen, "Your Own CSS and Script", 560):
    label("CSS")
    discard editArea(ownCss, lines = 8, wrap = false)
    label("JavaScript, run once the page is there")
    discard editArea(ownJs, lines = 5, wrap = false)
    label("Only run what you wrote or trust: it can read this site as you see it.", color = pal.soft)
    row:
      spring()
      if button("Cancel"): ownOpen = false
      if button("Keep", isDefault = true, accent = true):
        ownOpen = false
        let i = styleOf(ownFor)
        m.styles[i].css = ownCss
        m.styles[i].js = ownJs
        m.styles[i].on = true
        tellStyles()
        changed()
        tell(activeId(), "reload", "0")
  dialog(liveAsk, "New Live Folder", 460):
    label("The address of a site, of its feed, or of a project at GitHub or GitLab: its pull requests, or its issues. The newest stand in the folder, looked up twice an hour.", color = pal.soft)
    if liveUrl.len == 0 and activeId() > 0 and rowUrl(activeId()).startsWith("http"): liveUrl = rowUrl(activeId())
    discard edit(liveUrl, hint = "https://", h = dp(42))
    row:
      spring()
      if button("Cancel"):
        liveAsk = false
        liveUrl = ""
      if button("Follow", isDefault = true, accent = true, enabled = liveUrl.strip.len > 3):
        liveAsk = false
        newLive(liveUrl.strip)
        liveUrl = ""
  var iconOpen = iconFor != 0
  dialog(iconOpen, "Change Icon", 420):
    let c = dp(42)
    let cols = 9
    let g = place(0, (SpaceIcons.len + cols - 1) div cols * c, fill = true)
    for k, n in SpaceIcons:
      let q = rect(g.x + (k mod cols) * c, g.y + (k div cols) * c, c, c)
      let h = control(idOfLabel("qaws:rowicon", n), q, arButton, n, focusable = false)
      if pressSeen(h) or (h.hover and canHover()): roundRect(inset(q, dp(3)), dpf(10), onGround(18))
      icon(n, q.x + c div 2, q.y + c div 2, dp(20), pal.ink)
      if h.clicked:
        withRow(m, iconFor, r): r.glyph = n
        changed()
        iconOpen = false
    row([-1, 0, 0, 0]):
      discard edit(emojiEdit, hint = tr("Or an emoji"), h = dp(42))
      if button("Use It", enabled = emojiEdit.strip.len > 0, h = dp(42)):
        withRow(m, iconFor, r): r.glyph = emojiEdit.strip
        emojiEdit = ""
        changed()
        iconOpen = false
      if button("Photo...", h = dp(42)):
        pickPhoto(iconFor)
        iconOpen = false
      if button("Its Own Icon", h = dp(42)):
        withRow(m, iconFor, r): r.glyph = ""
        changed()
        iconOpen = false
  if not iconOpen: iconFor = 0
  if filePicker(importOpen, importPath, fmOpen, ["*.html", "*.htm", "*.json", "*.qaws", "*.txt", "*.md", "*"], "Import"):
    try:
      let text = readFile(importPath)
      if takeSpace(text): return
      undoPoint("Import")
      let n = if text.strip.startsWith("{"): m.fromArc(text) elif text.toLowerAscii.contains("<a "): m.fromBookmarks(text, m.at) else: bringLinks(text, tr("Links"))
      changed()
      tell2(if n > 0: trn(n, "{n} tab brought in", "{n} tabs brought in") else: tr("Nothing in that file could be brought in"))
      if n > 0: onTop = pnNone
    except CatchableError as e: tell2(tr("Not read:") & " " & e.msg)
  if filePicker(exportOpen, exportPath, fmSave, ["*.html"], "Export"):
    try:
      writeFully(exportPath, m.toBookmarks)
      tell2("Exported")
    except CatchableError as e: tell2(tr("Not written:") & " " & e.msg)

# ---- every space at once ---------------------------------------------------------------------------------

var spacesFind = ""

proc spacesPanel*(r: Rect) =
  ## All the spaces side by side, their tabs in them: found, gone to, closed, moved.
  frame0(r)
  let area = title0(r, "Every Space")
  pushFrame(area)
  searchBox(spacesFind, placeholder = tr("Find a tab"))
  let q = withWord(spacesFind).strip
  let top = layoutY() + dp(6)
  let n = m.spaces.len
  let gap = dp(10)
  let cw = max(dp(220), min(dp(300), (area.w - gap * (n - 1)) div max(1, n)))
  let h = area.y + area.h - top - dp(12)
  # (more of them than there is room for: drawn sideways)
  let all = n * cw + (n - 1) * gap
  let sid = idOfLabel("qaws", "spacesx")
  let st = addr state(sid)
  let most = max(0, all - area.w)
  let hit = interact(sid, rect(area.x, top, area.w, dp(40)), focusable = false, drags = true)
  if hit.dragging: st.aux = clamp(st.aux - (ui.mx - st.scrollY), 0, most)
  st.scrollY = ui.mx
  if ui.wheel != 0 and ShiftPressed in ui.mods: st.aux = clamp(st.aux - ui.wheel * dp(60), 0, most)
  st.aux = clamp(st.aux, 0, most)
  var go0, close0 = 0
  var to = -1
  pushClip(rect(area.x, top, area.w, h))
  for i in 0 ..< n:
    let x = area.x + i * (cw + gap) - st.aux
    if behindLock(i): continue
    if x > area.x + area.w or x + cw < area.x: continue
    let c = rect(x, top, cw, h)
    let p = spacePalette(i)
    roundRect(c, dpf(16), p.ground)
    withId(m.spaces[i].id):
      let hr = rect(c.x, c.y, c.w, dp(46))
      let hh = control(idOf("column"), hr, arButton, m.spaces[i].name, focusable = false)
      drawSpaceIcon(m.spaces[i], c.x + dp(24), c.y + dp(23), dp(18), p.accent)
      say(c.x + dp(42), midY(hr, style(bold = true)), m.spaces[i].name, p.ink, style(bold = true), w = c.w - dp(90))
      let count = $(m.spaces[i].pinned.len + m.spaces[i].today.len)
      say(c.x + c.w - dp(44), midY(hr, style(size = 0.88)), count, p.soft, style(size = 0.88), w = dp(32), align = 2)
      if hh.clicked: to = i
      pushFrame(rect(c.x + dp(6), c.y + dp(46), c.w - dp(12), c.h - dp(54)))
      let gapWas = ui.m.gap
      ui.m.gap = 0
      beginScroll(c.h - dp(54), "qaws:col" & $m.spaces[i].id, framed = false)
      for part in 0 .. 1:
        let l = if part == 0: m.spaces[i].pinned else: m.spaces[i].today
        for row in l:
          if row.folder or (q.len > 0 and fits(q, row.label) == 0 and fits(q, row.url) == 0): continue
          let rr = place(0, dp(38), fill = true)
          withId(row.id):
            let id = idOf("cell")
            let hx = interact(id, rr, focusable = false)
            accessNode(arListItem, row.label, id = id, r = rr)
            if m.spaces[i].active == row.id: roundRect(rr, dpf(10), p.active)
            elif pressSeen(hx) or (hx.hover and canHover()): roundRect(rr, dpf(10), withAlpha(p.ink, 20))
            drawRowIcon(row, rect(rr.x + dp(8), rr.y + dp(10), dp(18), dp(18)), dim = part == 0 and live(row.id) == nil)
            let bx = rect(rr.x + rr.w - dp(32), rr.y + dp(5), dp(28), dp(28))
            say(rr.x + dp(34), midY(rr), row.label, p.ink, w = rr.w - dp(70))
            if part == 1 and iconButton("cx" & $row.id, "x", "Close Tab", bx, ink = p.soft, size = 14, radius = 8).clicked: close0 = row.id
            elif hx.clicked and not mouseIn(bx): go0 = row.id
        if part == 0 and m.spaces[i].pinned.len > 0 and m.spaces[i].today.len > 0:
          let lr = place(0, dp(11), fill = true)
          fill(rect(lr.x + dp(8), lr.y + dp(5), lr.w - dp(16), max(1, dp(1))), withAlpha(p.ink, 40))
      endScroll()
      ui.m.gap = gapWas
      discard popFrame()
  popClip()
  discard popFrame()
  if close0 != 0: closeRow(close0)
  elif go0 != 0: show(go0)
  elif to >= 0:
    goSpace(to)
    onTop = pnNone

# ---- the first run ---------------------------------------------------------------------------------------

proc welcome*(r: Rect) =
  roundRect(r, dpf(12), pal.card)
  let w = min(dp(520), r.w - dp(40))
  let h = dp(530)
  pushFrame(rect(r.x + (r.w - w) div 2, max(r.y + dp(20), r.y + (r.h - h) div 2), w, 0))
  let q = place(0, dp(100), fill = true)
  drawMark(float(q.x + q.w div 2), float(q.y) + dpf(50), dpf(96), pal.accent)
  let st = style(bold = true, size = 2.2)
  let t = place(0, lineHeight(st) + dp(6), fill = true)
  say(t.x, t.y, if arabic: "قوس" else: "Qaws", pal.ink, st, w = t.w, align = 1)
  let sub = place(0, dp(56), fill = true)
  say(sub.x, sub.y, tr("Everything on the web, one calm window."), pal.soft, style(size = 1.1), w = sub.w, align = 1)
  if tableRow(tr("Bring In Your Bookmarks"), subtitle = tr("From any browser, or Arc's own sidebar"), lines = 3, accessory = taChevron).clicked: importOpen = true
  if go0("Bring In Your Passwords", subtitle = tr("From Chrome, Firefox or a password app")): act(acBring)
  if tableRow(tr("Put In uBlock Origin"), subtitle = tr("The ad blocker most people want beside the built-in one"), lines = 3, accessory = taChevron).clicked:
    ask("ext.install", "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi")
  if go0("Make Qaws the Default Browser"): ask("default")
  space(dp(14))
  if button("Start", accent = true, isDefault = true, w = w, h = dp(50)):
    prefs.met = true
    prefsChanged()
    onTop = pnNone
    startBar()
  discard popFrame()
