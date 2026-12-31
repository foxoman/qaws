## Exports and imports a space as a file, and lists of links. Both show a preview first.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, base64, os, sets]
from std/sequtils import insert
import retroui, retroui/[system, device]
import model, omni, state, look, acts

type
  SpaceFile* = object
    ## Content of a space file.
    ok*: bool
    space*: Space
    favs*: seq[Row]
    styles*: seq[Style]
    routes*: seq[Route]
    photo*: string                   ## icon image

var
  giving = -1                        # space being exported
  giveToday, giveStyles = true
  givePrivate = false                # include private links too
  taking = false
  took: SpaceFile
  ownJar = true
  savePath = ""
  saveOpen = false
  shareIt = false

proc telling*(url: string): bool =
  ## True if a URL looks private: it contains a key, token or password, or it points to a local network address.
  let i = url.find("://")
  if i < 0: return false
  let h = hostOf(url)
  let rest = url[i + 3 .. ^1]
  let at = rest.find('@')
  let slash = rest.find('/')
  if at > 0 and (slash < 0 or at < slash): return true
  if h == "localhost" or h.endsWith(".local") or h.endsWith(".lan") or h.endsWith(".internal") or h.startsWith("192.168.") or h.startsWith("10.") or h.startsWith("127.") or
     (h.len > 0 and '.' notin h): return true
  if h.startsWith("172."):
    let p = h.split('.')
    if p.len == 4:
      try: (if parseInt(p[1]) in 16 .. 31: return true)
      except ValueError: discard
  let q = url.find({'?', '#'})
  if q < 0: return false
  for x in url[q + 1 .. ^1].toLowerAscii.split({'&', '#', '?', ';'}):
    let k = x.split('=', 1)
    if k.len < 2 or k[1].len < 6: continue
    for w in ["token", "key", "secret", "auth", "session", "sid", "sig", "signature", "password", "passwd", "pwd", "code", "ticket", "invite", "otp", "jwt", "credential"]:
      if k[0] == w or k[0].endsWith("_" & w) or k[0].endsWith("-" & w) or k[0].startsWith(w & "_") or k[0] == "access" & w or k[0] == "api" & w: return true

proc spaceText*(m: Model; i: int; today = true; styles = true; tellingToo = false; photo = ""): string =
  ## Exports space `i` as text, including its photo icon.
  let s = m.spaces[i]
  proc rows(l: seq[Row]): JsonNode =
    result = newJArray()
    var skip = -1
    for r in l:
      if skip >= 0 and r.depth > skip: continue
      skip = -1
      let u = if r.home.len > 0: r.home else: r.url
      if not r.folder and (not u.startsWith("http") or (telling(u) and not tellingToo)): continue
      var j = %*{"name": r.name}
      if r.folder: j["folder"] = %true
      if r.depth > 0: j["depth"] = %r.depth
      if r.title.len > 0 and not r.folder: j["title"] = %r.title
      if u.len > 0: j["url"] = %u
      if r.glyph.len > 0 and not r.glyph.startsWith("photo:"): j["glyph"] = %r.glyph
      if r.feed.len > 0 and (tellingToo or not telling(r.feed)): j["feed"] = %r.feed
      if r.folder and r.feed.len > 0: skip = r.depth       # live folder: its items are loaded from the feed
      result.add j
  var favs = newJArray()
  var hosts: HashSet[string]
  for f in m.favs:
    if s.profile.len > 0 and f.profile == s.profile: favs.add rows(@[f.row])
  var fl = newJArray()
  for x in favs.getElems:
    for y in x: fl.add y
  let (p, t) = (rows(s.pinned), if today: rows(s.today) else: newJArray())
  for l in [p, t, fl]:
    for x in l:
      if x{"url"}.getStr.len > 0: hosts.incl siteOf(hostOf(x{"url"}.getStr))
  var st = newJArray()
  if styles:
    for x in m.styles:
      # do not export scripts, the receiver could not check them
      if siteOf(x.site) in hosts:
        st.add %*{"site": x.site, "dark": x.dark, "hue": x.hue, "gray": x.gray, "font": x.font, "size": x.size, "hidden": x.hidden, "css": x.css, "flat": x.flat}
  var ro = newJArray()
  for x in m.routes:
    if x.space == s.id and x.to == 0: ro.add %*{"site": x.site, "how": x.how}
  $(%*{"qaws-space": 1, "name": s.name, "icon": (if s.icon.startsWith("photo:"): "image" else: s.icon), "photo": photo, "hue": s.hue, "much": s.depthOfColor, "more": s.more,
       "source": s.source, "tone": s.tone, "keeps": s.keeps, "pinned": p, "today": t, "favorites": fl, "styles": st, "routes": ro})

proc spaceOf*(text: string): SpaceFile =
  ## Parses a space file. Only http and https pages are accepted.
  try:
    let j = parseJson(text)
    if j{"qaws-space"}.getInt != 1: return
    proc rows(l: JsonNode; flat = false): seq[Row] =
      var had = 0
      for x in l.getElems:
        var r = Row(folder: x{"folder"}.getBool, depth: clamp(x{"depth"}.getInt, 0, 5), name: x{"name"}.getStr[0 ..< min(300, x{"name"}.getStr.len)], title: x{"title"}.getStr[0 ..< min(500, x{"title"}.getStr.len)],
                    glyph: x{"glyph"}.getStr, feed: x{"feed"}.getStr)
        if r.glyph.startsWith("photo:"): r.glyph = ""
        if not (r.feed.startsWith("https://") or r.feed.startsWith("http://")): r.feed = ""
        let u = x{"url"}.getStr
        if not r.folder:
          if not (u.startsWith("https://") or u.startsWith("http://")) or u.len > 8000: continue
          r.url = u
          r.home = u
        if flat: (r.depth = 0; r.home = ""; if r.folder: continue)
        r.depth = min(r.depth, had)              # at most one level deeper than the parent
        had = if r.folder: r.depth + 1 else: r.depth
        result.add r
        if result.len >= 2000: break
    result.space = Space(name: j{"name"}.getStr, icon: j{"icon"}.getStr("star"), hue: clamp(j{"hue"}.getInt(214), -1, 359), depthOfColor: clamp(j{"much"}.getInt(50), 0, 100),
      source: clamp(j{"source"}.getInt, 0, 4), tone: clamp(j{"tone"}.getInt, 0, 2), keeps: clamp(j{"keeps"}.getInt(-1), -1, 100_000), pinned: rows(j{"pinned"}), today: rows(j{"today"}, flat = true))
    for h in j{"more"}.getElems:
      if result.space.more.len < 2: result.space.more.add clamp(h.getInt, 0, 359)
    if result.space.icon.startsWith("photo:"): result.space.icon = "image"
    result.photo = j{"photo"}.getStr
    for r in rows(j{"favorites"}): result.favs.add r
    for s in j{"styles"}.getElems:
      var x = Style(site: s{"site"}.getStr, on: true, dark: s{"dark"}.getBool, hue: clamp(s{"hue"}.getInt(-1), -1, 359), gray: clamp(s{"gray"}.getInt, 0, 100), font: s{"font"}.getStr,
                    size: clamp(s{"size"}.getInt, 0, 300), css: s{"css"}.getStr, flat: s{"flat"}.getBool)
      for h in s{"hidden"}.getElems: x.hidden.add h.getStr
      if x.site.len > 0 and '*' notin x.site: result.styles.add x
    for r in j{"routes"}.getElems:
      if r{"site"}.getStr.len > 0: result.routes.add Route(site: r{"site"}.getStr, how: clamp(r{"how"}.getInt, 0, 2))
    result.ok = true
  except CatchableError: result.ok = false

proc putIn*(m: var Model; f: SpaceFile; ownJar: bool): int =
  ## Adds the space to the model and returns its index.
  result = m.newSpace(f.space.name, f.space.icon, f.space.hue)
  template s: untyped = m.spaces[result]
  s.depthOfColor = f.space.depthOfColor
  s.more = f.space.more
  s.source = f.space.source
  s.tone = f.space.tone
  s.keeps = f.space.keeps
  if ownJar: s.profile = "space" & $s.id
  template fresh(l: seq[Row]): seq[Row] =
    var o: seq[Row]
    for r0 in l:
      var r = r0
      r.id = m.newId
      r.used = nowSec()
      o.add r
    o
  let (p, t) = (fresh(f.space.pinned), fresh(f.space.today))
  m.spaces[result].pinned = p
  m.spaces[result].today = t
  for r in fresh(f.favs):
    if ownJar: m.favs.add Fav(row: r, profile: m.spaces[result].profile) else: m.spaces[result].pinned.insert(r, 0)
  for x in f.styles:
    var had = false
    for y in m.styles:
      if y.site == x.site: had = true
    if not had: m.styles.add x                 # keep an existing style of the user
  for x in f.routes: m.routes.add Route(site: x.site, how: x.how, space: m.spaces[result].id)

# ---- link lists --------------------------------------------------------------------------------------------

proc linksOf*(text: string): seq[tuple[title, url: string]] =
  ## Finds links in plain text: one per line or inline, Markdown [name](url), and a text line before a URL as its name.
  var had: HashSet[string]
  var before = ""
  for line in text.splitLines:
    let l = line.strip
    var any = false
    var i = 0
    while i < l.len:
      let a = l.find("http", i)
      if a < 0: break
      if not (l.continuesWith("http://", a) or l.continuesWith("https://", a)): (i = a + 4; continue)
      var e = a
      while e < l.len and l[e] notin {' ', '\t', '"', '<', '>', '|', '\\', '`'} and not (l[e] == ')' and a > 0 and l[a - 1] == '('): inc e
      var u = l[a ..< e].strip(leading = false, chars = {'.', ',', ';', '!', ')', ']', '*', '_'})
      if '(' in u and ')' notin u: u.add ')'
      var title = ""
      if a > 1 and l[a - 1] == '(' and l[a - 2] == ']':
        let b = l.rfind('[', last = a - 2)
        if b >= 0: title = l[b + 1 ..< a - 2]
      elif not any and a > 2:
        # "Name: url" or "- Name - url"
        title = l[0 ..< a].strip(chars = {' ', '\t', '-', '*', ':', '|', '>', '\xE2', '\x80', '\x93', '\x94'})
        if title.allCharsInSet({'0'..'9', '.', ')'}): title = ""
      if title.len == 0 and a <= 2 and not any: title = before
      if u.len > 10 and not had.containsOrIncl(u): result.add (title, u)
      any = true
      i = max(e, a + 4)
    before = if any or l.len == 0 or l.len > 200: "" else: l.strip(chars = {'-', '*', '#', ' ', ':'})

proc listOf*(rows: openArray[Row]; name = ""): string =
  ## Exports tabs as a list of names and URLs. `linksOf` can read it again.
  if name.len > 0: result = name & "\n\n"
  for r in rows:
    let u = if r.url.len > 0: r.url else: r.home
    if r.folder or u.len == 0: continue
    result.add r.label & "\n" & u & "\n\n"
  result = result.strip

proc bringLinks*(text, name: string): int =
  ## Adds the links to a new folder in this space. They load when selected.
  let l = linksOf(text)
  if l.len == 0: return 0
  if l.len > 1:
    let f = m.addFolder(m.at, name)
    let at = m.find(f).i
    var rows: seq[Row]
    for (t, u) in l: rows.add Row(id: m.newId, title: (if t.len > 0: t else: shown(u)), url: u, home: u, depth: 1)
    m.spaces[m.at].pinned.insert(rows, at + 1)
    m.spaces[m.at].pinned[at].open = true
  else: newTab(l[0].url)
  changed()
  l.len

# ---- dialogs -----------------------------------------------------------------------------------------------

proc giveSpace*(i: int) =
  giving = i
  giveToday = true
  giveStyles = true
  givePrivate = false

proc takeSpace*(text: string): bool =
  ## A space file was opened: show the preview.
  took = spaceOf(text)
  if not took.ok: return false
  taking = true
  ownJar = true
  true

proc photoText(icon: string): string =
  if not isPhoto(icon): return ""
  try: encode(readFile(photoDir() / icon[PhotoMark.len .. ^1]))
  except CatchableError: ""

proc fileName(s: string): string =
  for c in s: result.add (if c in {'/', '\\', ':', '*', '?', '"', '<', '>', '|', '\n', '\t'}: ' ' else: c)
  result = result.strip
  if result.len == 0: result = "Space"

proc write(path: string): bool =
  if giving notin 0 .. m.spaces.high: return
  try:
    writeFully(path, m.spaceText(giving, giveToday, giveStyles, givePrivate, photoText(m.spaces[giving].icon)))
    result = true
  except CatchableError as e: tell2(tr("Not written:") & " " & e.msg)

proc moveDialogs*() =
  var open = giving in 0 .. m.spaces.high
  if open:
    let i = giving
    dialog(open, "A Space as a File", 460):
      var n, risky = 0
      for l in [m.spaces[i].pinned, (if giveToday: m.spaces[i].today else: @[])]:
        for r in l:
          if r.folder: continue
          inc n
          if telling(if r.home.len > 0: r.home else: r.url): inc risky
      label(m.spaces[i].name, bold = true)
      label("Its color, icon, folders and tabs. No sign-ins, passwords or history: who opens it signs in themselves.", color = pal.soft)
      discard toggle("Today's tabs too", giveToday)
      discard toggle("Its sites' own styles, without scripts", giveStyles)
      if risky > 0:
        discard toggle(trn(risky, "{n} address that may let others in, too", "{n} addresses that may let others in, too"), givePrivate)
        label("They have a key or a ticket in them, or are of your own network.", color = pal.soft)
      label(trn(n - (if givePrivate: 0 else: risky), "{n} tab in the file", "{n} tabs in the file"), color = pal.soft)
      row:
        spring()
        if button("Cancel"): open = false
        if button("Share..."):
          let f = getTempDir() / (fileName(m.spaces[i].name) & ".qaws")
          if write(f): discard share(files = [f])
          open = false
        if button("Save...", isDefault = true, accent = true):
          savePath = fileName(m.spaces[i].name) & ".qaws"
          saveOpen = true
    if not open and not saveOpen: giving = -1
  if filePicker(saveOpen, savePath, fmSave, ["*.qaws"], "Save"):
    if write(savePath): tell2("The space is in the file")
    giving = -1
  dialog(taking, "Bring In a Space", 460):
    var folders, tabs = 0
    for r in took.space.pinned & took.space.today: (if r.folder: inc folders else: inc tabs)
    label(took.space.name, bold = true)
    label(trn(tabs, "{n} tab", "{n} tabs") & (if folders > 0: ", " & trn(folders, "{n} folder", "{n} folders") else: "") &
          (if took.styles.len > 0: ", " & trn(took.styles.len, "{n} site's style", "{n} sites' styles") else: ""), color = pal.soft)
    var hosts: seq[string]
    for r in took.space.pinned & took.space.today & took.favs:
      let h = siteOf(hostOf(r.url))
      if h.len > 0 and h notin hosts: hosts.add h
    if hosts.len > 0: paragraph(hosts[0 ..< min(12, hosts.len)].join(", ") & (if hosts.len > 12: " ..." else: ""), color = pal.soft)
    discard toggle("Its own sign-ins and cookies", ownJar)
    row:
      spring()
      if button("Cancel"): taking = false
      if button("Bring It In", isDefault = true, accent = true):
        taking = false
        let i = m.putIn(took, ownJar)
        if took.photo.len in 1 .. 2_000_000:
          try:
            createDir(photoDir())
            let n = "in" & $m.spaces[i].id & ".png"
            writeWhole(photoDir() / n, decode(took.photo))
            m.spaces[i].icon = PhotoMark & n
          except CatchableError: discard
        tellStyles()
        changed()
        goSpace(i)
        onTop = pnNone
