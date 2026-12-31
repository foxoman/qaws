## Parses password exports (CSV) from Chrome, Edge, Firefox, Safari and password managers. The columns are found by
## their names in the first line. Nothing from the file is written to disk.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, tables, unicode]

type
  Brought* = object
    origin*: string                 ## "https://github.com"
    user*, pass*: string
    realm*: string                  ## realm for HTTP authentication (no form)
    form*: string                   ## form action (empty = any on that site)
  Bringing* = object
    list*: seq[Brought]
    apps*: int                      ## entries of Android apps, Chrome exports those too
    less*: int                      ## entries without a password or a web URL
    known*: bool                    ## the needed columns were found, false = not a password file

proc tableOf*(text: string; most = 100_000): seq[seq[string]] =
  ## Splits the file into rows and cells. The separator (comma, semicolon or tab) is detected from the first line.
  var s = text
  if s.startsWith("\xEF\xBB\xBF"): s = s[3 .. ^1]
  var sep = ','
  block:
    var n = [0, 0, 0]
    var quoted = false
    for c in s:
      if c == '"': quoted = not quoted
      elif c in {'\r', '\n'} and not quoted: break
      elif not quoted:
        for i, x in [',', ';', '\t']:
          if c == x: inc n[i]
    if n[1] > n[0] and n[1] >= n[2]: sep = ';' elif n[2] > n[0]: sep = '\t'
  var row: seq[string]
  var cell = ""
  var i = 0
  template closeRow() =
    row.add move cell
    cell = ""
    if row.len > 1 or row[0].len > 0: result.add move row
    row = @[]
  while i < s.len and result.len < most:
    let c = s[i]
    if c == '"' and cell.len == 0:
      # quoted cell: can contain separators, line breaks and doubled quotes
      inc i
      while i < s.len:
        if s[i] == '"':
          if i + 1 < s.len and s[i + 1] == '"': inc i
          else: break
        cell.add s[i]
        inc i
    elif c == sep:
      row.add move cell
      cell = ""
    elif c in {'\r', '\n'}:
      if c == '\r' and i + 1 < s.len and s[i + 1] == '\n': inc i
      closeRow()
    else: cell.add c
    inc i
  if cell.len > 0 or row.len > 0: closeRow()

proc originOf*(address: string): string =
  ## Origin of a URL in the engine's format (empty = not a web URL).
  var a = address.strip
  if a.len == 0 or a.len > 4000: return
  let at = a.find("://")
  var scheme = "https"
  if at > 0:
    scheme = a[0 ..< at].toLowerAscii
    a = a[at + 3 .. ^1]
  else:                                       # "github.com:8443/login" is valid, "mailto:a@b.com" is not
    let head = a.split({'/', '?', '#'}, 1)[0]
    let c = head.find(':')
    if c >= 0 and not head[c + 1 .. ^1].allCharsInSet(Digits): return
  if scheme notin ["http", "https"]: return
  for i, c in a:
    if c in {'/', '?', '#', '\\'}:
      a.setLen(i)
      break
  let who = a.rfind('@')
  if who >= 0: a = a[who + 1 .. ^1]
  a = unicode.toLower(a)
  if (scheme == "https" and a.endsWith(":443")) or (scheme == "http" and a.endsWith(":80")): a.setLen(a.rfind(':'))
  if a.len == 0 or a.len > 253: return
  for c in a:
    if c in {' ', '"', '<', '>', '|', '^', '`', '%', '\0' .. '\31'}: return
  # a host without a dot is on the local network and needs its scheme
  if '.' notin a and ':' notin a and at <= 0 and a != "localhost": return
  scheme & "://" & a

proc plain(name: string): string =
  for c in name.toLowerAscii:
    if c in {'a' .. 'z', '0' .. '9'}: result.add c

proc sitesOf(cell: string): seq[string] =
  ## One entry can have several URLs, separated by lines or commas. A URL can also contain commas.
  for l in cell.splitLines:
    for x in l.split(','):
      let u = x.strip
      if result.len == 0 or "://" in u: result.add u

proc loginsOf*(text: string): Bringing =
  ## Logins for web sites. Duplicates of the same site and username are merged, the last one wins.
  let t = tableOf(text)
  if t.len == 0: return
  const Names = [
    @["url", "website", "loginuri", "uri", "websiteurl", "loginurl", "hostname", "origin", "urls", "webaddress", "address"],
    @["username", "loginusername", "user", "login", "loginname", "userid", "account"],
    @["password", "loginpassword", "pass", "pwd"], @["httprealm"], @["formactionorigin", "formsubmiturl"],
    @["email", "mail", "username2"]]
  var at = [-1, -1, -1, -1, -1, -1]            # column index of URL, username, password, realm, form, second username
  for k, names in Names:
    for n in names:
      if at[k] < 0:
        for i, c in t[0]:
          if at[k] < 0 and plain(c) == n: at[k] = i
  if at[0] < 0 or at[2] < 0: return
  result.known = true
  var places: Table[string, int]
  for l in 1 .. t.high:
    template cell(k: int): string = (if at[k] >= 0 and at[k] < t[l].len: t[l][at[k]] else: "")
    let pass = cell(2)
    let user = if cell(1).len > 0: cell(1) else: cell(5)
    var (any, app) = (false, false)
    for u in sitesOf(cell(0)):
      if u.toLowerAscii.startsWith("android"): app = true
      let o = originOf(u)
      if o.len == 0 or pass.len == 0: continue
      any = true
      let x = Brought(origin: o, user: user, pass: pass, realm: cell(3), form: (if cell(3).len > 0: "" else: originOf(cell(4))))
      let i = places.mgetOrPut(o & "\n" & user, result.list.len)
      if i == result.list.len: result.list.add x else: result.list[i] = x
    if not any:
      if app: inc result.apps else: inc result.less

proc compared*(new: openArray[Brought]; here: openArray[tuple[site, user, pass: string]]): tuple[fresh, other: int] =
  ## Counts new logins, and existing ones with a different password.
  var l: Table[string, string]
  for x in here: l[x.site & "\n" & x.user] = x.pass
  for x in new:
    let k = x.origin & "\n" & x.user
    if k notin l: inc result.fresh
    elif l[k] != x.pass: inc result.other
