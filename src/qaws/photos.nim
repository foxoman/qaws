## Photos as icons for spaces, favorites and tabs. Chosen with the system picker, cropped to a square, saved in a small
## size in `spaces/` and included in backups.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, os, strutils, sets]
import retroui, retroui/[systemfiles, device, jobs]
import model, state, look, acts, engine

var
  pickOpen = false
  pickPath = ""
  pickFor = 0                       # id of the space or tab
  making* = 0                       ## id of the icon being processed (0 = none)

proc pickPhoto*(id: int) =
  ## Opens the photo picker for space or tab `id`.
  pickFor = id
  pickPath = ""
  pickOpen = true

proc wear(id: int; name: string) =
  for s in m.spaces.mitems:
    if s.id == id:
      s.icon = PhotoMark & name
      changed()
      return
  withRow(m, id, r):
    r.glyph = PhotoMark & name
    changed()

proc photoMade*(j: JsonNode) =
  ## resized by the Java side, event `iconmade`
  making = 0
  if j{"ok"}.getBool: wear(j{"id"}.getStr.parseInt, j{"out"}.getStr.extractFilename)
  else: tell2("That photo could not be read")

proc make(id: int; src: string) =
  try: createDir(photoDir())
  except CatchableError: discard
  let to = photoDir() / $id & "-" & $nowSec() & ".png"
  making = id
  when defined(android): ask("icon.make", $id, src, to)
  else:
    var j: Job[string]
    j = job(proc (): string {.gcsafe.} =
      try: copyFully(src, to)
      except CatchableError as e: return e.msg
      "",
      onDone = proc () =
        photoMade(%*{"id": $id, "out": to, "ok": j.value.len == 0})
        j = nil)

proc photoDialogs*() =
  if not pickOpen and pickPath.len == 0: return
  if filePicker(pickOpen, pickPath, fmOpen, ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.heic", "*"], "Choose a Photo"):
    make(pickFor, pickPath)
  if not pickOpen: pickPath = ""

proc sweepPhotos*() =
  ## Deletes unused photos. Runs at start, because a change can be undone until then.
  var worn: HashSet[string]
  for s in m.spaces:
    worn.incl s.icon
    for r in s.pinned: worn.incl r.glyph
    for r in s.today: worn.incl r.glyph
  for f in m.favs: worn.incl f.row.glyph
  for a in m.archive: worn.incl a.row.glyph
  try:
    for k, f in walkDir(photoDir()):
      if k == pcFile and PhotoMark & f.extractFilename notin worn: removeFile(f)
  except CatchableError: discard
