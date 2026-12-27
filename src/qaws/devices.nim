## The tabs open on the person's other devices: seen here, opened where one was reading, sent from one to
## the other. There is no account and no server of anybody's: each device writes one file, sealed with
## words only the person knows, into a folder of theirs -- one Syncthing, Nextcloud or the like keeps the
## same on all of them -- or on a WebDAV server of their own.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, times, os, uri, sets, algorithm, sysrand, base64]
import retroui, retroui/[jobs, vault, secrets]
from retroui/uirelays/services import systemCall
import model, omni, engine, state

type
  FarTab* = object
    title*, url*, space*: string
    at*: int64
    far*: float                      ## how far it is read (0 .. 1)
  Device* = object
    id*, name*: string
    at*: int64
    tabs*: seq[FarTab]
  Sent = object
    ## A tab sent to another device: it is in this one's file till that one had a week to see it.
    to, url, title, key: string
    at: int64
    far: float
  Round = object
    ## What one look at the folder brought.
    ok: bool
    why: string
    devices: seq[Device]
    sent: seq[tuple[frm: string; s: Sent]]
    keys: seq[VaultKey]

const
  Ends = ".qawstabs"
  Weeks = 30 * 86_400'i64            # (a device not heard of for so long is not shown)

var
  others*: seq[Device]               ## the person's other devices, the last used first
  syncWhy*: string                   ## why the last look did not work ("": it did)
  syncAt*: int                       ## `ui.now` of the last one that did
  onSent*: proc (url, title, frm: string; far: float)
  sending: seq[Sent]
  got: seq[string]                   # (what came already)
  keys: seq[VaultKey]                # (each device's: made from the words once)
  ownKey: ref VaultKey
  job0: Job[Round]
  lookedAt = -10_000_000
  wroteAt = -10_000_000
  lastText = ""
  kept = false

proc deviceFile(): string = dataDir() / "devices.json"

proc keepOwn() =
  var j = %*{"at": prefs.syncId, "sent": [], "got": got}
  for s in sending: j["sent"].add %*{"to": s.to, "u": s.url, "t": s.title, "k": s.key, "at": s.at, "f": s.far}
  j["where"] = %loadSecret("qaws", "sync-where")
  try: keep(deviceFile(), $j)
  except CatchableError: discard

proc readOwn() =
  if kept: return
  kept = true
  try:
    let j = parseJson(readFile(deviceFile()))
    for x in j{"got"}.getElems: got.add x.getStr
    for x in j{"sent"}.getElems: sending.add Sent(to: x{"to"}.getStr, url: x{"u"}.getStr, title: x{"t"}.getStr, key: x{"k"}.getStr, at: x{"at"}.getBiggestInt, far: x{"f"}.getFloat)
  except CatchableError: discard

proc randomWord(n = 6): string =
  var b = newSeq[byte](n)
  if urandom(b):
    for x in b: result.add toHex(int(x), 2).toLowerAscii

proc whereNow*(): string = loadSecret("qaws", "sync-where")
  ## Where the files are: "tree:..." a folder the system gave, "dav:https://..." a server, else a folder's path.

proc whereWords*(): string =
  let w = whereNow()
  if w.startsWith("dav:"): hostOf(w[4 .. ^1]) elif w.startsWith("tree:"): w[5 .. ^1].split('\t')[^1].decodeUrl.split(':')[^1] else: w

# ---- the folder ---------------------------------------------------------------------------------------

proc davAsk(where, name, verb: string; body = ""): HttpResponse {.gcsafe.} =
  ## (the person's name and password are in the address, as they typed it)
  var u = parseUri(where[4 .. ^1])
  var h: seq[(string, string)]
  if u.username.len > 0: h.add ("Authorization", "Basic " & encode(decodeUrl(u.username, false) & ":" & decodeUrl(u.password, false)))
  u.username = ""
  u.password = ""
  let base = ($u).strip(leading = false, chars = {'/'}) & "/"
  httpRequest(verb, base & name, h, body, 20)

const Index = "qaws-devices.txt"     # (on a server: the files' names, a line each -- not every one lists a folder to all)

proc davNames(where: string): seq[string] {.gcsafe.} =
  let a = davAsk(where, Index, "GET")
  if a.status == 404: return
  if a.status notin 200 .. 299: raise newException(IOError, if a.status == 0: a.error else: "HTTP " & $a.status)
  for x in a.body.splitLines:
    let n = x.strip
    if n.endsWith(Ends) and '/' notin n and n.len < 80: result.add n

proc davTell(where: string; names: seq[string]) {.gcsafe.} =
  let a = davAsk(where, Index, "PUT", names.join("\n") & "\n")
  if a.status notin 200 .. 299: raise newException(IOError, "HTTP " & $a.status)

proc listAt(where: string): seq[(string, string)] {.gcsafe.} =
  ## The devices' files: their name, and what they are read by.
  if where.startsWith("dav:"):
    for n in davNames(where): result.add (n, n)
  elif where.startsWith("tree:"):
    let p = where[5 .. ^1].split('\t')
    let l = systemCall("list", p[0] & "\t" & p[1])
    if l == "\0": raise newException(IOError, "the folder is not there")
    for x in l.splitLines:
      let q = x.split('\t')
      if q.len >= 3 and q[1].endsWith(Ends): result.add (q[1], q[0])
  else:
    if not dirExists(where): raise newException(IOError, "the folder is not there")
    for k, f in walkDir(where):
      if f.endsWith(Ends): result.add (f.extractFilename, f)

proc droidOpen(tree, id, how: string): File {.gcsafe.} =
  var fd = -1
  try: fd = parseInt(systemCall("open", tree & "\t" & id & "\t" & how))
  except ValueError: discard
  if fd < 0 or not open(result, FileHandle(fd), if how == "r": fmRead else: fmWrite): raise newException(IOError, "not opened")

proc readAt(where, id: string): string {.gcsafe.} =
  if where.startsWith("dav:"):
    let a = davAsk(where, encodeUrl(id, false), "GET")
    if a.status == 200: a.body else: ""
  elif where.startsWith("tree:"):
    let f = droidOpen(where[5 .. ^1].split('\t')[0], id, "r")
    defer: f.close()
    f.readAll
  else: readFile(id)

proc writeAt(where, name, text: string) {.gcsafe.} =
  if where.startsWith("dav:"):
    let a = davAsk(where, encodeUrl(name, false), "PUT", text)
    if a.status notin 200 .. 299: raise newException(IOError, "HTTP " & $a.status)
    let l = davNames(where)
    if name notin l: davTell(where, l & name)
  elif where.startsWith("tree:"):
    let p = where[5 .. ^1].split('\t')
    var id = ""
    for (n, i) in listAt(where):
      if n == name: id = i
    if id.len == 0:
      id = systemCall("create", p[0] & "\t" & p[1] & "\tapplication/octet-stream\t" & name)
      if id == "\0" or id.len == 0: raise newException(IOError, "the folder cannot be written into")
    let f = droidOpen(p[0], id, "wt")
    defer: f.close()
    if text.len > 0 and f.writeBuffer(unsafeAddr text[0], text.len) != text.len: raise newException(IOError, "not written")
  else: keep(where / name, text)

proc removeAt(where, name: string) {.gcsafe.} =
  if where.startsWith("dav:"):
    discard davAsk(where, encodeUrl(name, false), "DELETE")
    var l = davNames(where)
    let i = l.find(name)
    if i >= 0:
      l.delete(i)
      davTell(where, l)
  else:
    for (n, i) in listAt(where):
      if n == name:
        if where.startsWith("tree:"): discard systemCall("delete", where[5 .. ^1].split('\t')[0] & "\t" & i) else: removeFile(i)

# ---- what is in a file ----------------------------------------------------------------------------------

proc deviceText*(id, name: string; m: Model; at: int64; far: proc (id: int): float): string =
  ## This device's tabs, as they are written (before they are sealed): nothing of a private space.
  var l = newJArray()
  proc put(r: Row; space: string) =
    if r.folder or not (r.url.startsWith("http")): return
    l.add %*{"t": r.label, "u": r.url, "s": space, "at": r.used, "f": far(r.id)}
  for s in m.spaces:
    if s.private: continue
    for r in s.today: put(r, s.name)
    for r in s.pinned:
      if r.url.len > 0 and r.url != r.home: put(r, s.name)
  $(%*{"v": 1, "id": id, "name": name, "at": at, "tabs": l})

proc deviceOf*(text: string): Device =
  let j = parseJson(text)
  result = Device(id: j{"id"}.getStr, name: j{"name"}.getStr, at: j{"at"}.getBiggestInt)
  for x in j{"tabs"}.getElems:
    let u = x{"u"}.getStr
    # (another device's file says what is opened here: pages only)
    if not (u.startsWith("https://") or u.startsWith("http://")): continue
    result.tabs.add FarTab(title: x{"t"}.getStr, url: u, space: x{"s"}.getStr, at: x{"at"}.getBiggestInt, far: clamp(x{"f"}.getFloat, 0, 1))
    if result.tabs.len >= 400: break
  result.tabs.sort(proc (a, b: FarTab): int = cmp(b.at, a.at))

proc round(where, words, me, mine: string; had: seq[VaultKey]; own: VaultKey; hasOwn: bool): Round {.gcsafe.} =
  ## The folder looked through, and this device's own file written (`mine`: "" when nothing of it changed).
  try:
    result.keys = had
    if mine.len > 0:
      let k = if hasOwn: own else: newVaultKey(words)
      if not hasOwn: result.keys.insert(k, 0)
      writeAt(where, me & Ends, k.seal(mine))
    var closed = 0
    for (name, id) in listAt(where):
      if name == me & Ends: continue
      try:
        let sealed = readAt(where, id)
        if not isSealed(sealed): continue
        var k: VaultKey
        var found = false
        for x in result.keys:
          if x.matches(sealed): (k = x; found = true; break)
        if not found:
          k = vaultKeyFor(sealed, words)
          result.keys.add k
        let text = k.unseal(sealed)
        {.cast(gcsafe).}:
          let d = deviceOf(text)
          result.devices.add d
          for x in parseJson(text){"sent"}.getElems:
            if x{"to"}.getStr == me: result.sent.add (d.name, Sent(url: x{"u"}.getStr, title: x{"t"}.getStr, key: x{"k"}.getStr, at: x{"at"}.getBiggestInt, far: x{"f"}.getFloat))
      except VaultError: inc closed
      except CatchableError: discard
    if closed > 0 and result.devices.len == 0: result.why = "words"
    result.ok = true
  except CatchableError as e: result.why = e.msg

proc farOf(id: int): float =
  let l = live(id)
  if l != nil: l.far else: 0.0

proc look*(now = false) =
  ## This device's tabs written if they changed, the others' read. In the background: nothing waits for it.
  if not prefs.syncOn or job0 != nil: return
  readOwn()
  let where = whereNow()
  let words = loadSecret("qaws", "sync-words")
  if where.len == 0 or words.len == 0: return
  if prefs.syncId.len == 0:
    prefs.syncId = randomWord()
    prefsChanged()
  lookedAt = ui.now
  let t = nowSec()
  for i in countdown(sending.high, 0):
    if t - sending[i].at > 7 * 86_400: sending.delete(i)
  var text = deviceText(prefs.syncId, prefs.syncName, m, 0, farOf)
  var sent = newJArray()
  for s in sending: sent.add %*{"to": s.to, "u": s.url, "t": s.title, "k": s.key, "at": s.at, "f": s.far}
  text.setLen(text.len - 1)
  text.add ",\"sent\":" & $sent & "}"
  # (told again after a while though nothing changed: it says the device is still there)
  let mine = if text != lastText or ui.now - wroteAt > 6 * 3_600_000: text.replace("\"at\":0,\"tabs\"", "\"at\":" & $t & ",\"tabs\"") else: ""
  let (me, had) = (prefs.syncId, keys)
  let hasOwn = ownKey != nil
  let own = if hasOwn: ownKey[] else: VaultKey()
  job0 = job(proc (): Round {.gcsafe.} = round(where, words, me, mine, had, own, hasOwn), key = "sync", onDone = proc () =
    let r = job0.value
    job0 = nil
    syncWhy = r.why
    ui.redraw = true
    if not r.ok: return
    syncAt = ui.now
    keys = r.keys
    if mine.len > 0:
      lastText = text
      wroteAt = ui.now
      if ownKey == nil and keys.len > 0: (new ownKey; ownKey[] = keys[0])
    others.setLen(0)
    for d in r.devices:
      if nowSec() - d.at < Weeks: others.add d
    others.sort(proc (a, b: Device): int = cmp(b.at, a.at))
    var some = false
    for (frm, s) in r.sent:
      if s.key in got or not s.url.startsWith("http"): continue
      got.add s.key
      if got.len > 200: got.delete(0)
      some = true
      if onSent != nil: onSent(s.url, s.title, frm, clamp(s.far, 0, 1))
    if some: keepOwn())

proc syncTend*() =
  ## (every few seconds: the folder looked at each two minutes, sooner once something here changed)
  if not prefs.syncOn: return
  if job0 == nil and ui.now - lookedAt > (if dirtyModel > 0 or ui.now - wroteAt > 60_000: 90_000 else: 120_000): look()

proc syncSoon*() =
  ## Something is about to show them: looked up again if that was a while ago.
  if prefs.syncOn and ui.now - lookedAt > 30_000: look()

proc syncBusy*(): bool = job0 != nil

proc sendTab*(d: Device; url, title: string; far = 0.0) =
  readOwn()
  sending.add Sent(to: d.id, url: url, title: title, key: randomWord(8), at: nowSec(), far: far)
  keepOwn()
  look()

proc beginSync*(where, words, name: string) =
  ## Turned on: `where` as `whereNow` says it.
  discard saveSecret("qaws", "sync-where", where)
  discard saveSecret("qaws", "sync-words", words)
  prefs.syncName = name
  prefs.syncOn = true
  prefsChanged()
  keys.setLen(0)
  ownKey = nil
  lastText = ""
  others.setLen(0)
  syncWhy = ""
  look()

proc endSync*() =
  ## Turned off: this device's file is taken out of the folder, the words are forgotten.
  let (where, me) = (whereNow(), prefs.syncId)
  prefs.syncOn = false
  prefsChanged()
  others.setLen(0)
  keys.setLen(0)
  ownKey = nil
  lastText = ""
  sending.setLen(0)
  if where.len > 0 and me.len > 0:
    discard job(proc (): bool {.gcsafe.} =
      try:
        removeAt(where, me & Ends)
        true
      except CatchableError: false, key = "sync-off")
  discard saveSecret("qaws", "sync-words", "")
  discard saveSecret("qaws", "sync-where", "")

proc forgetDevice*(d: Device) =
  let where = whereNow()
  let name = d.id & Ends
  for i in countdown(others.high, 0):
    if others[i].id == d.id: others.delete(i)
  discard job(proc (): bool {.gcsafe.} =
    try:
      removeAt(where, name)
      true
    except CatchableError: false, key = "sync")
