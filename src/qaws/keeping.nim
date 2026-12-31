## Safe storage for user data: atomic writes, the newest version wins, and daily copies to restore from. No UI, see
## tests/test_keeping.nim.
##
##   let n = nextNumber()                   # take it when the text is created, it defines the order
##   discard keepWhole(path, text, n)       # from any thread, an older version is ignored
##   let how = readKept(path, takes)        # the file, or the newest copy that is valid
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[algorithm, atomics, locks, os, strutils, tables, times]
import retroui/wholefile
when defined(posix):
  from std/posix import fsync
  proc cRename(was, now: cstring): cint {.importc: "rename", header: "<stdio.h>".}

const DaysKept* = 7                ## number of daily copies

var
  turn: Lock                       # one write at a time, two writes of the same file would race
  newest: Table[string, int]       # latest version number of each file
  numbers: Atomic[int]
  refused: Atomic[int]             # failed writes since the last check

initLock turn

proc nextNumber*(): int = numbers.fetchAdd(1) + 1

proc refusals*(): int = refused.exchange(0)
  ## Number of failed writes since the last call. Usually the storage is full.

proc beside(path, text: string; sync: bool) =
  ## Writes `text` to a temp file next to `path` and renames it. I do not use the kit's `writeWhole` here, because it
  ## writes in place if it cannot create the temp file. On a full disk that would empty the file.
  let new = path & ".new"
  try:
    var f: File
    if not open(f, new, fmWrite): raise newException(IOError, "cannot write " & new)
    try:
      if text.len > 0 and writeBuffer(f, addr text[0], text.len) != text.len: raise newException(IOError, "cannot write " & new)
      flushFully(f)
      when defined(posix):
        if sync and fsync(getFileHandle(f)) != 0: raise newException(IOError, "cannot write " & new)
    except CatchableError:
      close(f)
      raise
    closeFully(f)
    if getFileSize(new) != text.len: raise newException(IOError, "cannot write " & new)
    # rename directly: Nim's `moveFile` falls back to a copy and deletes the source even if the copy fails
    when defined(posix):
      if cRename(new.cstring, path.cstring) != 0: raise newException(IOError, "cannot write " & path)
    else: moveFile(new, path)
  except CatchableError:
    try: removeFile(new)
    except OSError: discard
    raise

proc daysDir(path: string): string = path.parentDir / "days"

proc daysOf*(path: string): seq[tuple[at: int64, file: string]] =
  ## Daily copies of `path`, newest first, with the time of the last save in each.
  let name = path.extractFilename
  try:
    for k, f in walkDir(daysDir(path)):
      if k != pcFile: continue
      let n = f.extractFilename
      if n.endsWith("-" & name) and n.len > name.len + 1:
        try: result.add (parseBiggestInt(n[0 ..< n.len - name.len - 1]).int64, f)
        except ValueError: discard
  except OSError: discard
  result.sort(proc (a, b: tuple[at: int64, file: string]): int = cmp(b.at, a.at))

proc dayOf(at: int64): int = int((at + int64(local(fromUnix(at)).utcOffset) * -1) div 86400)

proc keepDay(path: string) =
  ## first write of the day: keep the old file as a daily copy
  try:
    if not fileExists(path): return
    let at = getLastModificationTime(path).toUnix
    let had = daysOf(path)
    if dayOf(at) == dayOf(getTime().toUnix): return              # already done today
    if had.len > 0 and had[0].at >= at: return
    let text = readFile(path)
    if text.len < 2 or text[0] != '{' or text[^1] != '}': return # do not keep a broken file as a copy
    createDir(daysDir(path))
    beside(daysDir(path) / ($at & "-" & path.extractFilename), text, sync = true)
    for i in DaysKept - 1 ..< had.len: removeFile(had[i].file)
  except CatchableError: discard

proc forgetDays*(path: string) {.gcsafe.} =
  ## Deletes all copies and the broken file, used when the user clears this data.
  try:
    for d in daysOf(path): removeFile(d.file)
    for k, f in walkDir(path.parentDir):
      if f.extractFilename.startsWith(path.extractFilename & ".") and f.endsWith(".unread"): removeFile(f)
  except OSError: discard

proc keepWhole*(path, text: string; number: int; days = false; sync = true): bool {.gcsafe.} =
  ## Writes `text` to `path`. Returns false if it failed, the old file is still there then. `number` (`nextNumber`) is
  ## the version: an older one never replaces a newer one, from any thread.
  {.cast(gcsafe).}:
    withLock turn:
      if newest.getOrDefault(path) > number: return true
      try:
        createDir(path.parentDir)
        if days: keepDay(path)
        beside(path, text, sync)
        newest[path] = number
        result = true
      except CatchableError:
        discard refused.fetchAdd(1)

proc keepOver*(path, late, text: string; number: int): bool {.gcsafe.} =
  ## Writes `text` to `path` and clears the append log `late`, which is already included in it.
  result = keepWhole(path, text, number)
  if not result: return
  {.cast(gcsafe).}:
    withLock turn:
      # keep lines appended in the meantime, they are not in `text`
      if newest.getOrDefault(late) < number:
        try: removeFile(late)
        except OSError: discard

proc addTo*(late, path, text: string; number: int): bool {.gcsafe.} =
  ## Appends `text` to the log `late`, unless `path` was fully rewritten since then, because it is already included.
  {.cast(gcsafe).}:
    withLock turn:
      if newest.getOrDefault(path) > number: return true
      try:
        var f: File
        if not open(f, late, fmAppend): raise newException(IOError, late)
        try: f.write text
        finally: closeFully(f)
        newest[late] = max(number, newest.getOrDefault(late))
        result = true
      except CatchableError:
        discard refused.fetchAdd(1)

proc tryBegins*(file: string): int =
  ## Call at start, before anything that can crash. Returns how many previous starts failed.
  try: result = clamp(parseInt(readFile(file).strip), 0, 99)
  except CatchableError: discard
  # no fsync: this is for app crashes, not for power loss
  try: writeWhole(file, $(result + 1), sync = false)
  except CatchableError: discard

proc tryLasted*(file: string) =
  ## The start was successful, reset the counter.
  try: removeFile(file)
  except OSError: discard

type Kept* = enum
  kpNone          ## nothing was saved yet
  kpGood          ## the file is valid
  kpDay           ## the file was broken, a daily copy was used
  kpLost          ## the file was broken and there is no valid copy

proc readKept*(path: string; takes: proc (text: string): bool; at: var int64): Kept =
  ## Reads `path` and passes it to `takes`, which returns true if it is valid. Otherwise tries the copies, newest first
  ## (`at` = date of the copy). A broken file is moved aside and never overwritten.
  at = 0
  template good(f: string): bool =
    # retry for up to half a second, reading can fail right after the device wakes up
    var yes = false
    for again in 0 .. 9:
      try:
        yes = takes(readFile(f))
        break
      except IOError, OSError: sleep(12 * again)
      except CatchableError: break
    yes
  let there = fileExists(path)
  if there and good(path): return kpGood
  let days = daysOf(path)
  if not there and days.len == 0: return kpNone
  if there:
    try: moveFile(path, path & "." & $getTime().toUnix & ".unread")
    except CatchableError: discard
  for d in days:
    if good(d.file):
      at = d.at
      return kpDay
  if there: kpLost else: kpNone
