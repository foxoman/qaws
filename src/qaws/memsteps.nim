## How short the device is of memory, and what to give back at each step. Only decisions, so tests/test_memsteps.nim can
## check them without a device.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/algorithm

type
  MemStep* = enum
    msFine                         ## nothing to do
    msEase                         ## drop the images of hidden pages and the preloaded page
    msLow                          ## also put the oldest hidden tab to sleep, one every few seconds
    msCritical                     ## put all hidden tabs to sleep
  HiddenTab* = tuple[shownAt, id: int]

const
  MB = 1024'i64 * 1024
  TrimLow* = 10                    ## Android's TRIM_MEMORY_RUNNING_LOW
  TrimCritical* = 15               ## Android's TRIM_MEMORY_RUNNING_CRITICAL
  TrimMost* = 30_000               ## a signal from Android counts for this long, in ms

proc stepOf*(free, device: int64; trim = 0): MemStep =
  ## `free` and `device` in bytes (0 = not known). `trim` = Android's last signal, 0 = none. Android sends its signals when
  ## it already closes other apps, so they count more than the numbers.
  if device > 0 and free > 0:
    let f = free.float / device.float
    if f < 0.04 or free < 64 * MB: result = msCritical
    elif f < 0.08 or free < 200 * MB: result = msLow
    elif f < 0.13 or free < 350 * MB: result = msEase
  if trim >= TrimCritical: result = max(result, msLow)
  elif trim >= TrimLow: result = max(result, msEase)

proc settled*(now, was: MemStep; calm: int): MemStep =
  ## The step to act on. It rises at once and falls only after the device had more memory for 20 seconds (`calm` in ms),
  ## otherwise dropping one image would end the step and the next page would bring it back.
  if now >= was or calm >= 20_000: now else: was

proc giveBack*(step: MemStep; hidden: openArray[HiddenTab]; keep = 1): seq[int] =
  ## Ids of the tabs to put to sleep now, oldest first. `msLow` keeps the last `keep` tabs, so going back stays fast.
  if step < msLow: return
  var l = @hidden
  l.sort()
  if step == msLow:
    if l.len > keep: result.add l[0].id
  else:
    for x in l: result.add x.id
