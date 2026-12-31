## Everything of Qaws in one file: spaces, tabs, notes with their pictures, drawings, the reading list, styles,
## history and settings. Made off the frame; taken back whole, or added to what is here. Passwords, cookies and
## sign-ins are the engine's and stay with it: they are not in the file.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, jsonutils, os, strutils, times, tables, sets, algorithm]
import retroui, retroui/[jobs, system, device, allow, systemfiles, zip]
import model, omni, engine, state, look, acts, keeping

type Found0 = object
  ## What a file holds, read and not yet taken.
  path, version, device, why: string
  at: int64
  spaces, tabs, notes, sites: int
  addons: seq[string]

var
  saveOpen, readOpen, askOpen = false
  savePath, readPath = ""
  made = ""                         # (the file, ready to be written where it is wanted)
  making = false
  found: Found0

const Folders = ["notes", "easels", "later", "spaces"]

proc archiveOf(dir, model, prefs, history, picks, about: string): string {.gcsafe.} =
  var z = newZipWriter()
  z.addFile("about.json", about)
  z.addFile("qaws.json", model)
  z.addFile("prefs.json", prefs)
  z.addFile("history.txt", history)
  z.addFile("picks.json", picks)
  for d in Folders:
    for k, p in walkDir(dir / d):
      if k == pcFile and getFileSize(p) < 40_000_000: z.addFile(d & "/" & p.extractFilename, readFile(p))
  z.finish

proc aboutNow(): string =
  var ids = newJArray()
  for a in addons: ids.add %a.id
  $(%*{"app": AppId, "version": Version, "at": nowSec(), "device": deviceName(), "addons": ids})

proc make(then: proc (data: string)) =
  ## The file made of what is here now.
  if making: return
  making = true
  if beforeKeep != nil: beforeKeep()
  let (dir, a, b, c, d, e) = (dataDir(), m.toText, $prefs.toJson, historyText(history), picks.toText, aboutNow())
  var j: Job[string]
  j = job(proc (): string {.gcsafe.} =
    try: archiveOf(dir, a, b, c, d, e)
    except CatchableError: "",
    onDone = proc () =
      making = false
      if j.value.len > 0: then(j.value) else: tell2("The backup was not made")
      j = nil)

proc backUp*() =
  ## Asked for: the file is made, then where it goes.
  tell2("Making the backup")
  make(proc (data: string) =
    made = data
    savePath = "qaws-backup-" & now().format("yyyy-MM-dd") & ".zip"
    saveOpen = true)

proc takeBack*() = readOpen = true
  ## A backup's file asked for.

proc look0(path: string): Found0 {.gcsafe.} =
  ## What the file at `path` holds.
  result.path = path
  try:
    var texts: Table[string, string]
    for e in zipEntries(path):
      if e.name in ["about.json", "qaws.json"]: texts[e.name] = readEntry(path, e)
    if "qaws.json" notin texts: result.why = "none"
    else:
      let a = try: parseJson(texts.getOrDefault("about.json", "{}")) except CatchableError: newJObject()
      result.version = a{"version"}.getStr
      result.device = a{"device"}.getStr
      result.at = a{"at"}.getBiggestInt
      for x in a{"addons"}.getElems: result.addons.add x.getStr
      let o = fromText(texts["qaws.json"])
      result.spaces = o.spaces.len
      for s in o.spaces: result.tabs += s.pinned.len + s.today.len
      result.tabs += o.favs.len
      result.notes = o.notes.len
  except CatchableError as e: result.why = e.msg

proc into(path, dir: string; rename: proc (folder, name: string): string {.gcsafe.}): Table[string, string] {.gcsafe.} =
  ## The file's texts; its pictures and drawings put into `dir`, each under the name `rename` gives it.
  for e in zipEntries(path):
    let parts = e.name.split('/')
    if parts.len == 1: result[e.name] = readEntry(path, e)
    elif parts.len == 2 and parts[0] in Folders and parts[1].len > 0 and parts[1] == parts[1].extractFilename and parts[1] notin [".", ".."]:
      let name = rename(parts[0], parts[1])
      if name.len > 0:
        createDir(dir / parts[0])
        writeWhole(dir / parts[0] / name, readEntry(path, e), sync = false)

proc settle0() =
  ## (what is here now is other: the engine told, the tab one is in opened)
  barOpen = false
  noteSide = false
  onTop = pnNone
  tellEngine(isDark())
  tellBlock()
  tellStyles()
  changed()
  prefsChanged()
  dirtyHistory = max(1, ui.now)
  dirtyPicks = dirtyHistory
  if activeId() > 0: wake(activeId())
  ui.redraw = true

proc closeAll() =
  var ids: seq[int]
  for id in lives.keys: ids.add id
  for id in ids: closeTab(id)
  peeked = Peek()
  extPopup = (0, "", 0)

proc replaceWith(path: string): bool =
  ## What is here gives way to what the file at `path` holds.
  let dir = dataDir()
  try:
    let t = into(path, dir, proc (folder, name: string): string {.gcsafe.} = name)
    var n = fromText(t["qaws.json"])
    # (a note's pictures are where this device keeps them)
    for x in n.notes.mitems:
      for p in x.pics.mitems: p = dir / "notes" / p.extractFilename
    closeAll()
    forgetStates()
    m = n
    let was = prefs
    prefs = Prefs()
    try: prefs.fromJson(parseJson(t.getOrDefault("prefs.json", "{}")), Joptions(allowMissingKeys: true, allowExtraKeys: true))
    except CatchableError: prefs = was
    # (what is this device's own, not the person's)
    (prefs.apart, prefs.locked, prefs.addonsIn, prefs.draw, prefs.listAt, prefs.listSites, prefs.met) = (was.apart, was.locked, was.addonsIn, was.draw, was.listAt, was.listSites, true)
    history = historyOf(t.getOrDefault("history.txt"))
    discard m.house(history, m.firstOpen)
    try: picks = picksOf(t.getOrDefault("picks.json", "{}"))
    except CatchableError: discard
    settle0()
    true
  except CatchableError as e:
    troubles.add "restore: " & e.msg
    false

proc addFrom(path: string): bool =
  ## What the file holds beside what is here: its spaces after these, its notes, its reading list.
  let dir = dataDir()
  try:
    var texts: Table[string, string]
    for e in zipEntries(path):
      if e.name in ["qaws.json", "history.txt"]: texts[e.name] = readEntry(path, e)
    var o = fromText(texts["qaws.json"])
    # (whose each page seen is, as that file has it, before its spaces have new numbers here)
    var seen = historyOf(texts.getOrDefault("history.txt"))
    discard o.house(seen, o.firstOpen)
    var ids: Table[int, int]
    proc other(id: int): int =
      if id <= 0: return 0
      if id notin ids: ids[id] = m.newId
      ids[id]
    proc photo(icon: var string) =
      # (a photo is named by whose it is: the new number for the old)
      if not isPhoto(icon): return
      let name = icon[PhotoMark.len .. ^1]
      var k = 0
      while k < name.len and name[k] in Digits: inc k
      if k in 1 .. 9: icon = PhotoMark & $other(parseInt(name[0 ..< k])) & name[k .. ^1]
    template move0(r: Row) =
      r.id = other(r.id)
      photo(r.glyph)
    for s in o.spaces.mitems:
      s.id = other(s.id)
      photo(s.icon)
      for r in s.pinned.mitems: move0(r)
      for r in s.today.mitems: move0(r)
      s.active = other(s.active)
      # (its sign-ins are not in the file: a name of its own that is no other's here)
      if s.profile.len > 0: s.profile.add "-" & $s.id
    for s in o.splits.mitems:
      s.id = other(s.id)
      for p in s.panes.mitems: p = other(p)
    let first = m.spaces.len
    m.spaces.add o.spaces
    m.splits.add o.splits
    var have: HashSet[string]
    for f in m.favs: have.incl f.row.home
    for f in o.favs.mitems:
      if f.row.home in have or f.profile.len > 0: continue
      move0(f.row)
      m.favs.add f
    for n in o.notes.mitems:
      n.id = other(n.id)
      for p in n.pics.mitems: p = dir / "notes" / ($n.id & "-" & p.extractFilename)
    for e in o.easels.mitems: e.id = other(e.id)
    for l in o.later.mitems: (l.id = other(l.id); l.space = other(l.space))
    var owner: Table[string, string]           # (a note's picture: its new name)
    for n in o.notes:
      for p in n.pics:
        let q = p.extractFilename
        owner[q[q.find('-') + 1 .. ^1]] = q
    let known = ids
    discard into(path, dir, proc (folder, name: string): string {.gcsafe.} =
      if folder == "notes": return owner.getOrDefault(name)
      # (drawings and articles are named by their number)
      var k = 0
      while k < name.len and name[k] in Digits: inc k
      if k == 0: return ""
      let n = known.getOrDefault(parseInt(name[0 ..< k]))
      if n > 0: $n & name[k .. ^1] else: "")
    m.notes.add o.notes
    m.easels.add o.easels
    m.later.add o.later
    # (its spaces are new ones here, each with its own past: the newest first, as all of it is)
    for v in seen.mitems: v.space = other(v.space)
    history.add seen
    history.sort(proc (a, b: Visit): int = cmp(b.at, a.at))
    history.fairly(8000, proc (v: Visit): int {.nimcall.} = v.space)
    m.at = min(first, m.spaces.high)
    settle0()
    true
  except CatchableError as e:
    troubles.add "add from a backup: " & e.msg
    false

proc bringAddons() =
  ## The add-ons it had, asked for one after another: each says what it wants before it is put in.
  var here: HashSet[string]
  for a in addons: here.incl a.id
  for id in found.addons:
    if id notin here: ask("ext.install", "https://addons.mozilla.org/firefox/downloads/latest/" & id & "/latest.xpi")

proc dayWords*(at: int64): string =
  ## When a copy is of, in words.
  fromUnix(at).local.format(if arabic: "d/M/yyyy, HH:mm" else: "ddd d MMM, HH:mm")

var
  daysOpen = false
  days: seq[tuple[at: int64, file: string; spaces, tabs, notes: int]]

proc earlierDays*() =
  ## The copies of the last days: Qaws keeps one itself, the first time something changes on a day.
  days.setLen(0)
  daysOpen = true
  let path = modelFile()
  var j: Job[typeof(days)]
  j = job(proc (): typeof(days) {.gcsafe.} =
    for d in daysOf(path):
      try:
        let o = fromText(readFile(d.file))
        var n = o.favs.len
        for s in o.spaces:
          for r in s.pinned & s.today: (if not r.folder: inc n)
        result.add (d.at, d.file, o.spaces.len, n, o.notes.len)
      except CatchableError: discard,
    onDone = proc () =
      days = j.value
      if days.len == 0:
        daysOpen = false
        tell2("There is no copy of a day before yet")
      j = nil)

proc goBackTo*(text: string): bool =
  ## Spaces, tabs, notes and the reading list as `text` has them; settings and history stay.
  var o: Model
  if not modelOf(text, o): return
  closeAll()
  forgetStates()
  m = o
  settle0()
  true

proc backupDialogs*() =
  dialog(daysOpen, "Go Back to an Earlier Day", 440):
    paragraph("Spaces, tabs and notes as they were then. Settings and history stay as they are.", color = pal.soft)
    space(dp(4))
    for i, d in days:
      withId(i):
        row([-1]):
          let words = trn(d.spaces, "{n} space", "{n} spaces") & ", " & trn(d.tabs, "{n} tab", "{n} tabs") & ", " & trn(d.notes, "{n} note", "{n} notes")
          if tableRow(dayWords(d.at), subtitle = words, accessory = taChevron, key = "day" & $i).clicked:
            daysOpen = false
            if beforeKeep != nil: beforeKeep()
            let was = m.toText
            let ok = try: goBackTo(readFile(d.file)) except CatchableError: false
            if ok: tell2(tr("As it was on") & " " & dayWords(d.at), proc () = (if goBackTo(was): tell2("Back to how it was")))
            else: tell2("The copy could not be read")
    row([-1]):
      if button("Cancel", h = dp(46)): daysOpen = false
  if filePicker(saveOpen, savePath, fmSave, ["*.zip"], "Back Up"):
    try:
      writeFully(savePath, made)
      tell2("Backed up")
    except CatchableError as e: tell2(tr("Not written:") & " " & e.msg)
    made = ""
  if filePicker(readOpen, readPath, fmOpen, ["*.zip", "*"], "Restore a Backup"):
    let p = readPath
    var j: Job[Found0]
    j = job(proc (): Found0 {.gcsafe.} = look0(p),
      onDone = proc () =
        found = j.value
        if found.why.len > 0: tell2("That file is not a Qaws backup") else: askOpen = true
        j = nil)
  dialog(askOpen, "Restore a Backup", 440):
    var words = ""
    if found.at > 0: words = fromUnix(found.at).local.format(if arabic: "d/M/yyyy, HH:mm" else: "d MMM yyyy, HH:mm")
    if found.version.len > 0: words.add (if words.len > 0: ", " else: "") & "Qaws " & found.version
    if found.device.len > 0: words.add ", " & found.device
    label(words, bold = true)
    label(trn(found.spaces, "{n} space", "{n} spaces") & ", " & trn(found.tabs, "{n} tab", "{n} tabs") & ", " & trn(found.notes, "{n} note", "{n} notes"), color = pal.soft)
    paragraph("A backup does not include sign-ins or passwords, so you will need to sign in to your sites again.", color = pal.soft)
    space(dp(6))
    row([-1]):
      if button("Replace Everything Here", accent = true, h = dp(46)):
        askOpen = false
        let path = found.path
        let before = dataDir() / "before.zip"
        make(proc (data: string) =
          var kept = true
          try: writeWhole(before, data)
          except CatchableError: kept = false
          if replaceWith(path):
            bringAddons()
            tell2("Restored", (if kept: (proc () = (if replaceWith(before): tell2("Back to how it was"))) else: nil))
          else: tell2("The backup could not be read"))
    row([-1]):
      if button("Add to What Is Here", h = dp(46)):
        askOpen = false
        tell2(if addFrom(found.path): "Added" else: "The backup could not be read")
    row([-1]):
      if button("Cancel", h = dp(46)): askOpen = false
