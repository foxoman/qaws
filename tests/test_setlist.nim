## Every setting in the search list exists on its page, and every setting on a page is in the search list. nim r
## tests/test_setlist.nim
import std/[strutils, sequtils, os, unicode]
import ../src/qaws/words

let dir = currentSourcePath().parentDir / ".." / "src" / "qaws"

proc strings(line: string): seq[string] =
  ## String literals in `line`, without comments.
  var i = 0
  while i < line.len:
    if line[i] == '#': return
    if line[i] == '"':
      var s = ""
      inc i
      while i < line.len and line[i] != '"':
        if line[i] == '\\' and i + 1 < line.len: inc i
        s.add line[i]
        inc i
      result.add s
    inc i

# settings pages in the panel code: from `of 0:` to the last one
var pages: array[6, seq[string]]     # their lines
block:
  var on = -1
  var inside = false
  for l in lines(dir / "panels.nim"):
    if l.startsWith("proc settingsPanel*"): inside = true
    elif inside and l.startsWith("proc "): break
    if not inside: continue
    if l.startsWith("    of ") and l.endsWith(":") and l[7 .. ^2].allCharsInSet(Digits): on = parseInt(l[7 .. ^2])
    elif l.startsWith("    else:") and on >= 0: on = pages.high
    elif on >= 0: pages[on].add l
for i, p in pages: doAssert p.len > 5, "page " & $i & " is not where it was"

# entries of the search list
var known: seq[(int, string)]
block:
  var inside = false
  for l in lines(dir / "setlist.nim"):
    if l.startsWith("const AllSettings*"): inside = true
    elif inside and l.startsWith("proc "): break
    if not inside: continue
    var at = 0
    while true:
      at = l.find('(', at)
      if at < 0: break
      if at + 1 < l.len and l[at + 1] in Digits:
        let s = strings(l[at .. ^1])
        known.add (parseInt($l[at + 1]), s[0])
      inc at
doAssert known.len > 60, $known.len

var bad = 0
for (tab, title) in known:
  if not pages[tab].anyIt(title in strings(it)):
    echo "not on page ", tab, ": ", title
    inc bad

# the other way: the first string of each setting row
const Rows = ["told sw(", "if sw(", "told pick(", "if pick(", "told choose(", "if choose(", "told slide(", "if slide("]
for tab, p in pages:
  for l in p:
    for r in Rows:
      let at = l.find(r)
      if at < 0: continue
      let s = strings(l[at .. ^1])
      if s.len > 0 and s[0].len > 0 and l[at + r.len] == '"' and not known.anyIt(it[1] == s[0]):
        echo "not to be found, page ", tab, ": ", s[0]
        inc bad
# a switch row shows three lines of description, longer ones are cut on a phone
for p in pages:
  for l in p:
    for r in ["told sw(", "if sw("]:
      let at = l.find(r)
      if at < 0: continue
      for t in strings(l[at .. ^1]):
        for (en, ar) in Arabic:
          if en == t and max(en.runeLen, ar.runeLen) > 76:
            echo "too long for a switch row: ", en, " | ", ar
            inc bad
doAssert bad == 0
echo "setlist: ", known.len, " settings, each on its page"
