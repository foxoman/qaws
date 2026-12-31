## Parses and compares release info (update.json, written by tools/release.py).
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils]

type Newer* = object
  version*, notes*, url*, sum*, page*: string
  size*: int64

func isNewer*(a, b: string): bool =
  ## True if version `a` is newer than `b` ("1.10.0" > "1.9.2").
  func part(s: string; i: int): int =
    ## number `i` of the version, "3-beta" counts as 3
    var at = 0
    for p in s.strip(chars = {'v', ' '}).split('.'):
      if at == i:
        for c in p:
          if c notin Digits or result > 99_999: break
          result = result * 10 + ord(c) - ord('0')
        return
      inc at
  for i in 0 .. 3:
    let (x, y) = (part(a, i), part(b, i))
    if x != y: return x > y

proc readNewer*(text, abi, home: string; anywhere = false): Newer =
  ## Reads the release in `text` for device type `abi`. The APK URL must be in the project's own releases (`home`) and
  ## must have a checksum, otherwise `url` is empty. `anywhere` is for tests.
  let j = parseJson(text)
  result.version = j{"version"}.getStr
  result.notes = j{"notes"}.getStr
  result.page = j{"page"}.getStr
  if not anywhere and not result.page.startsWith(home & "/"): result.page = home & "/releases"
  let f = j{"files", abi}
  if f == nil: return
  result.sum = f{"sha256"}.getStr.toLowerAscii
  result.size = f{"size"}.getBiggestInt
  let u = f{"url"}.getStr
  if (anywhere or u.startsWith(home & "/releases/download/")) and result.sum.len == 64 and allCharsInSet(result.sum, HexDigits):
    result.url = u
