## Every setting the search knows is on its page, by the name it is looked for with -- and every one on a page
## can be found.  nim r tests/test_setlist.nim
import std/[strutils, sequtils, os]

let dir = currentSourcePath().parentDir / ".." / "src" / "qaws"

proc strings(line: string): seq[string] =
  ## The words in quotes in `line`, a comment's left out.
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

# the pages, as the panel draws them: `of 0:` to the last, each to the next one
var pages: array[6, seq[string]]     # (their lines)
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

# what the search knows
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

# (and the other way round: the first words of each row that is a setting)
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
doAssert bad == 0
echo "setlist: ", known.len, " settings, each on its page"
