## A photo of the person's as the icon of a space, a favorite or a tab: chosen with the system's own picker, cut to
## a square, kept small beside the rest (`spaces/`, named by what it is for), and in a backup too.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, os, strutils, sets]
import retroui, retroui/[systemfiles, device, jobs]
import model, state, look, acts, engine

var
  pickOpen = false
  pickPath = ""
  pickFor = 0                       # (the space's or the tab's number)
  making* = 0                       ## what a photo is being made ready for (0: none)

proc pickPhoto*(id: int) =
  ## A photo asked for, to be the icon of space or tab `id`.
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
  ## (the device made it small: `iconmade`)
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
  ## Photos no icon wears any more, taken away (as the app begins: a change can be undone till then).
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
