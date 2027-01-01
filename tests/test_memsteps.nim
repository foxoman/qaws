## What Qaws gives back when memory gets short. nim r tests/test_memsteps.nim
import std/[random, sequtils]
import ../src/qaws/memsteps

const GB = 1024'i64 * 1024 * 1024
const MB = 1024'i64 * 1024

# a 12 GB tablet and a 4 GB phone
doAssert stepOf(6 * GB, 12 * GB) == msFine and stepOf(1400 * MB, 12 * GB) == msEase and stepOf(800 * MB, 12 * GB) == msLow and stepOf(300 * MB, 12 * GB) == msCritical
doAssert stepOf(1 * GB, 4 * GB) == msFine and stepOf(340 * MB, 4 * GB) == msEase and stepOf(190 * MB, 4 * GB) == msLow and stepOf(60 * MB, 4 * GB) == msCritical
# unknown numbers: only Android's signal counts
doAssert stepOf(0, 0) == msFine and stepOf(0, 12 * GB) == msFine and stepOf(-1, 12 * GB) == msFine
doAssert stepOf(0, 0, TrimLow) == msEase and stepOf(0, 0, TrimCritical) == msLow and stepOf(6 * GB, 12 * GB, TrimCritical) == msLow
doAssert stepOf(300 * MB, 12 * GB, TrimLow) == msCritical

# rises at once, falls after 20 seconds
doAssert settled(msLow, msFine, 0) == msLow and settled(msFine, msLow, 5000) == msLow and settled(msFine, msLow, 20_000) == msFine

# oldest first, and the last one stays
let l = @[(500, 5), (100, 1), (300, 3)]
doAssert giveBack(msFine, l).len == 0 and giveBack(msEase, l).len == 0
doAssert giveBack(msLow, l) == @[1] and giveBack(msLow, l[0 .. 0]).len == 0 and giveBack(msLow, newSeq[HiddenTab]()).len == 0
doAssert giveBack(msCritical, l) == @[1, 3, 5]

# less free memory never gives back less
var r = initRand(7)
for i in 1 .. 20_000:
  let device = int64(r.rand(1 .. 24)) * GB div 2
  let a = int64(r.rand(1.0) * device.float)
  let b = int64(r.rand(1.0) * device.float)
  let t = r.rand(0 .. 20)
  doAssert stepOf(min(a, b), device, t) >= stepOf(max(a, b), device, t) or min(a, b) == 0
  var h: seq[HiddenTab]
  for k in 0 ..< r.rand(0 .. 12): h.add (r.rand(0 .. 9000), k + 1)
  let s = giveBack(MemStep(r.rand(0 .. 3)), h)
  doAssert s.len == s.deduplicate.len and s.allIt(it in 1 .. h.len)
echo "memsteps: ok"
