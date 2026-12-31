## How what is the person's is kept on the device: each file whole or not at all, the newest last, and copies of the
## days before to go back to. No window in it (tests/test_keeping.nim runs it alone).
##
##   let n = nextNumber()                   # taken where the words are made: which are newer
##   discard keepWhole(path, text, n)       # here, or from a job: an older one that comes late writes nothing
##   let how = readKept(path, takes)        # the file, or the newest copy that can be read
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[algorithm, atomics, locks, os, strutils, tables, times]
import retroui/wholefile
when defined(posix):
  from std/posix import fsync
  proc cRename(was, now: cstring): cint {.importc: "rename", header: "<stdio.h>".}

const DaysKept* = 7                ## as many copies of days before are there

var
  turn: Lock                       # (one file is written at a time: two of one name would race for its place)
  newest: Table[string, int]       # what number each file has now
  numbers: Atomic[int]
  refused: Atomic[int]             # how many could not be written since it was last asked

initLock turn

proc nextNumber*(): int = numbers.fetchAdd(1) + 1

proc refusals*(): int = refused.exchange(0)
  ## How many files the device did not take since this was last asked: it is full, most likely.

proc beside(path, text: string; sync: bool) =
  ## `text` in a file beside `path`, and that one in its place once all of it is there. (The kit's `writeWhole` writes
  ## into the file itself where it cannot make one beside it. The folder is Qaws's own: that is a full disk then, and
  ## writing into the file would empty it first.)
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
    # (the system's own rename: Nim's `moveFile` goes on to copy where that is refused, and takes the file away when the
    # copy fails too)
    when defined(posix):
      if cRename(new.cstring, path.cstring) != 0: raise newException(IOError, "cannot write " & path)
    else: moveFile(new, path)
  except CatchableError:
    try: removeFile(new)
    except OSError: discard
    raise

proc daysDir(path: string): string = path.parentDir / "days"

proc daysOf*(path: string): seq[tuple[at: int64, file: string]] =
  ## The copies of the file `path`, the newest first, each with when what is in it was last kept.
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
  ## (before the first writing of a day: the file as it was left goes beside the others)
  try:
    if not fileExists(path): return
    let at = getLastModificationTime(path).toUnix
    let had = daysOf(path)
    if dayOf(at) == dayOf(getTime().toUnix): return              # (written today already)
    if had.len > 0 and had[0].at >= at: return
    let text = readFile(path)
    if text.len < 2 or text[0] != '{' or text[^1] != '}': return # (a file that is hurt is no copy to go back to)
    createDir(daysDir(path))
    beside(daysDir(path) / ($at & "-" & path.extractFilename), text, sync = true)
    for i in DaysKept - 1 ..< had.len: removeFile(had[i].file)
  except CatchableError: discard

proc forgetDays*(path: string) {.gcsafe.} =
  ## The copies gone, and a file that was put aside: what was in them was cleared by the person.
  try:
    for d in daysOf(path): removeFile(d.file)
    for k, f in walkDir(path.parentDir):
      if f.extractFilename.startsWith(path.extractFilename & ".") and f.endsWith(".unread"): removeFile(f)
  except OSError: discard

proc keepWhole*(path, text: string; number: int; days = false; sync = true): bool {.gcsafe.} =
  ## `text` as the file `path`; false when the device did not take it: the one before is there still. `number`
  ## (`nextNumber`) says how new it is: nothing older goes over it, whichever thread comes last.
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
  ## `text` as the file `path`, and what was added beside it in `late` till then, which is in it, gone.
  result = keepWhole(path, text, number)
  if not result: return
  {.cast(gcsafe).}:
    withLock turn:
      # (words that were added since stay: they are not in it)
      if newest.getOrDefault(late) < number:
        try: removeFile(late)
        except OSError: discard

proc addTo*(late, path, text: string; number: int): bool {.gcsafe.} =
  ## `text` at the end of the file `late`, unless `path` was written whole since: it is in there then.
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
  ## The app begins: how many times before this one it did and did not last. Told before anything that may fall.
  try: result = clamp(parseInt(readFile(file).strip), 0, 99)
  except CatchableError: discard
  # (the disk not waited for: it is for an app that falls, not for a battery that ends)
  try: writeWhole(file, $(result + 1), sync = false)
  except CatchableError: discard

proc tryLasted*(file: string) =
  ## It stands: nothing of the falls before it counts any more.
  try: removeFile(file)
  except OSError: discard

type Kept* = enum
  kpNone          ## nothing was ever kept
  kpGood          ## the file itself
  kpDay           ## it could not be read: the newest copy of a day before
  kpLost          ## it could not be read, and there is no copy that can

proc readKept*(path: string; takes: proc (text: string): bool; at: var int64): Kept =
  ## What is kept at `path` given to `takes`, which says whether it is good; else each copy, the newest first (`at`:
  ## when it is of). A file that is no good is put aside, never written over.
  at = 0
  template good(f: string): bool =
    # (asked for a few times, half a second at most: a device that has just woken up may say no once)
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
