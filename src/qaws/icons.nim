## The app's line icons, drawn at any size from their pen's path (icondata.nim): each made once a
## size, a mask of how much the pen covers each pixel, and drawn in any color -- one small picture
## for the graphics card, no icon font.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[math, tables]
import retroui
import icondata

type Made = tuple[icon: int16, px: int16, pen: int16]

var
  index: Table[string, int]
  masks: Table[Made, Bitmap]

for i, x in Icons: index[x.name] = i

proc iconIndex*(name: string): int = index.getOrDefault(name, -1)
  ## (-1: no icon of that name)

proc mask(i, px: int; pen: float): Bitmap =
  ## How much a round pen `pen` wide (of 24) covers each pixel of a square `px` wide.
  let k: Made = (int16(i), int16(px), int16(pen * 100))
  if masks.hasKey(k): return masks[k]
  if masks.len > 600: masks.clear()
  result = newBitmap(px, px)
  let s = float32(px) / (24 * 128)
  let r = float32(pen * 64) * s
  var dist = newSeq[float32](px * px)
  for d in dist.mitems: d = 1e6
  let p = Icons[i].pts
  var j = 0
  var had = false
  var ax, ay: float32
  while j < p.len:
    if p[j] == -1:
      had = false
      inc j
      continue
    let bx = float32(p[j]) * s
    let by = float32(p[j + 1]) * s
    j += 2
    if had:
      # (only the pixels the pen can reach from this piece)
      let x0 = max(0, int(min(ax, bx) - r - 1.5))
      let x1 = min(px - 1, int(max(ax, bx) + r + 1.5))
      let y0 = max(0, int(min(ay, by) - r - 1.5))
      let y1 = min(px - 1, int(max(ay, by) + r + 1.5))
      let dx = bx - ax
      let dy = by - ay
      let n = dx * dx + dy * dy
      for y in y0 .. y1:
        for x in x0 .. x1:
          let qx = float32(x) + 0.5'f32 - ax
          let qy = float32(y) + 0.5'f32 - ay
          let t = if n > 0: clamp((qx * dx + qy * dy) / n, 0, 1) else: 0'f32
          let ex = qx - t * dx
          let ey = qy - t * dy
          let d = ex * ex + ey * ey
          if d < dist[y * px + x]: dist[y * px + x] = d
    ax = bx
    ay = by
    had = true
  for q in 0 ..< px * px:
    let a = clamp(r + 0.5'f32 - sqrt(dist[q]), 0, 1)
    result.px[q] = uint32(a * 255 + 0.5'f32) shl 24 or 0xFFFFFF'u32
  masks[k] = result

proc icon*(name: string; cx, cy, size: int; c: Color; pen = 1.9) =
  ## The icon `name` `size` logical pixels wide, its middle at `cx`, `cy`.
  let i = iconIndex(name)
  if i < 0 or size <= 0: return
  drawBitmap(rect(cx - size div 2, cy - size div 2, size, size), mask(i, max(8, size * pxScale), pen), tint = c, alpha = int(c.a))
