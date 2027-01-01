## Command bar: one field for URLs, search, open tabs, history and all browser commands, sorted by relevance.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, sets, math, hashes, times, tables, os, json]
import retroui, retroui/[jobs, system, device, allow]
import model, omni, answers, engine, state, look, acts, setlist, devices, contacts

var
  found: seq[Found]
  foundFor = "\0"
  foundOf = 0
  gathered = ""               ## text `found` was built for
  pick = 0
  moved = false               ## the user chose the row with the arrow keys
  hints: seq[string]
  hintsFor = ""
  hintJob: Job[HttpResponse]
  typed = false               ## the user typed something
  typedAt = 0
  siteNow: Site2             ## active site search, after Tab or a tap on its chip
  siteNear: Site2            ## site suggested for the typed text
  rates: Table[string, float]      # today's exchange rates per USD
  ratesDay, ratesTried = 0'i64
  ratesJob: Job[HttpResponse]
  hearing = false
  heardAt = 0
  hearsAsked = 0
  hearsNow = false
  zone = ""

const MakeSigns = block:
  var l: seq[string]
  for x in Makes: l.add x.glyph
  l

proc ownSites*(): seq[Site2] =
  ## Custom shortcuts as sites.
  for l in prefs.quick: result.add site2Of(l)

proc metSites*(): seq[Site2] =
  for l in prefs.sites: result.add site2Of(l)

proc often(host: string): int =
  ## Visits per site in recent history.
  var i = 0
  for v in history:
    if not inSpace(v.space): continue
    if i > 400: break
    inc i
    if hostOf(v.url) == host: result += v.count

proc nearSite(q: string): Site2 = siteFor(q, ownSites(), metSites(), often)

proc coinNow*(): string =
  ## Home currency: from the settings, else from the device region.
  if prefs.coin.len > 0: return prefs.coin
  # time zone first, then language
  const at = {"Muscat": "omr", "Dubai": "aed", "Riyadh": "sar", "Qatar": "qar", "Kuwait": "kwd", "Bahrain": "bhd", "Kolkata": "inr", "Calcutta": "inr", "Karachi": "pkr", "Dhaka": "bdt",
              "Manila": "php", "Cairo": "egp", "Amman": "jod", "Baghdad": "iqd", "London": "gbp", "Istanbul": "try", "Colombo": "lkr", "Kathmandu": "npr", "Tokyo": "jpy", "Shanghai": "cny"}
  if zone.len == 0: zone = ask("zone")
  for (a, c) in at:
    if zone.endsWith("/" & a): return c
  if zone.startsWith("Europe/") and not zone.endsWith("Moscow"): return "eur"
  let l = systemLanguage()
  let r = if '-' in l: l.split('-')[^1].toUpperAscii elif '_' in l: l.split('_')[^1].toUpperAscii else: ""
  const by = {"OM": "omr", "AE": "aed", "SA": "sar", "QA": "qar", "KW": "kwd", "BH": "bhd", "IN": "inr", "PK": "pkr", "BD": "bdt", "PH": "php", "EG": "egp",
              "JO": "jod", "IQ": "iqd", "GB": "gbp", "DE": "eur", "FR": "eur", "IT": "eur", "ES": "eur", "NL": "eur", "IE": "eur", "TR": "try", "JP": "jpy",
              "CN": "cny", "KR": "krw", "CA": "cad", "AU": "aud", "CH": "chf", "MA": "mad", "TN": "tnd", "DZ": "dzd"}
  for (a, c) in by:
    if a == r: return c
  if l.startsWith("ar"): "omr" else: "usd"

proc ratesFile(): string = dataDir() / "rates.json"

proc askRates(again = 0) =
  ## Loads the daily rates the first time a currency is typed that day. Cached for offline use.
  let today = getTime().toUnix div 43_200
  if rates.len == 0:
    try: rates = ratesOf(readFile(ratesFile()))
    except CatchableError: discard
  let now = getTime().toUnix
  if ratesDay == today or ratesJob != nil or (again == 0 and now - ratesTried < 60): return
  ratesTried = now
  contacted("rates")
  ratesJob = fetch(RatesAt[again], timeoutSec = 12, onDone = proc () =
    let a = ratesJob.value
    ratesJob = nil
    let r = if a.status == 200 and a.body.len < 1_000_000: ratesOf(a.body) else: initTable[string, float]()
    if r.len > 20:
      rates = r
      ratesDay = today
      try: keep(ratesFile(), a.body)
      except CatchableError: discard
      foundFor = "\0"
      ui.redraw = true
    elif again < RatesAt.high: askRates(again + 1))

proc refind() =
  ## Builds the results again, at once.
  foundFor = "\0"
  gathered = "\1"

proc canHear*(): bool = ask("hears") == "1"

proc hear*() =
  ## Voice input with the device's speech recognizer.
  if hearing:
    hearing = false
    ask("hear", "0")
    return
  if systemAllowed(spMicrophone) == paYes:
    hearing = true
    heardAt = ui.now
    ask("hear", "1", (if arabic: "ar-OM" else: ""))
  else: askSystem(spMicrophone)

proc heard*(j: JsonNode) =
  ## Partial or final speech result.
  if not barOpen: return
  let t = j{"text"}.getStr
  if t.len > 0:
    barText = t
    typed = true
    pick = 0
  if j{"end"}.getBool:
    hearing = false
    if t.len == 0 and j{"why"}.getStr.len > 0: tell2("No speech detected")
  ui.redraw = true

proc askHints(q: string) =
  ## Requests search suggestions after a short pause in typing. Never in private spaces.
  if m.cur.private or q.len < 2 or siteNow.url.len > 0 or secretish(q) or q[0] in {':', '!'}: return
  if prefs.ahead:
    # preconnect while the user is still typing
    let to = if looksLikeUrl(q): toUrl(q) else: go(q, prefs.engine, prefs.ownSearch)
    let h = hostOf(to)
    if h.len > 3 and '.' in h: ask("warm", "https://" & h & "/")
  if not prefs.hints or looksLikeUrl(q): return
  let (e, w) = engineOf(q, prefs.engine)
  let u = Engines[e].hints
  if u.len == 0 or w.len == 0: return
  let askedFor = q
  contacted("hints")
  var j: Job[HttpResponse]
  j = job(proc (): HttpResponse {.gcsafe.} = httpRequest("GET", searchUrl(Engine(url: u), w), timeoutSec = 6),
    onDone = proc () =
      if j.value.status == 200 and j.value.body.len < 500_000:
        hints = hintsOf(j.value.body)
        hintsFor = askedFor
        foundFor = "\0", key = "qaws:hints", debounce = 110)
  hintJob = j

var
  copied: tuple[at: int64, url: string]        # link found on the clipboard when the bar opened
  copiedDone: int64                            # already used

proc lookCopied() =
  let t = ask("copied").split('\t', 1)
  copied = (0'i64, "")
  if t.len < 2: return
  let at = try: parseBiggestInt(t[0]).int64 except ValueError: 0
  # only offer links copied within the last hour
  if at == copiedDone or epochTime().int64 - at div 1000 > 3600: return
  let a = activeId()
  if t[1].len > 0 and a > 0 and rowUrl(a) == t[1]: return
  copied = (max(at, 1), t[1])

proc gather(q: string) =
  ## Builds the results for `q`.
  found.setLen(0)
  let t = epochTime().int64
  let words = q.strip
  let empty = words.len == 0
  let sq = sought(words)
  var had: HashSet[string]
  siteNear = Site2()
  if siteNow.url.len > 0:
    # site search: its own search and matching history
    if not empty: found.add Found(kind: fkGo, title: words, detail: searchIn(siteNow, words), score: 300)
    else: found.add Found(kind: fkGo, title: siteNow.name, detail: homeOf(siteNow), score: 300)
    let h = hostOf(siteNow.url)
    var n = 0
    for v in history:
      if n > 40: break
      if not inSpace(v.space) or hostOf(v.url) != h: continue
      let f = if empty: 0.5 else: max(fits(sq, v.title), fitsUrl(sq, v.url))
      if f > 0:
        inc n
        found.add Found(kind: fkHistory, title: (if v.title.len > 0: v.title else: shown(v.url)), detail: v.url, score: f * 3 + recent(v.at, t, v.count))
    found.rank(if fingers(): 7 else: 8)
    return
  if not empty:
    let sum = calc(latinDigits(words))
    if sum.len > 0: found.add Found(kind: fkCalc, title: sum, detail: words, score: 200)
    let turned = converted(words)
    if turned.len > 0: found.add Found(kind: fkCalc, title: turned, detail: words, score: 190)
    let money = moneyIn(words, coinNow())
    if money.ok:
      askRates()
      let v = changedMoney(money, rates)
      if v.len > 0: found.add Found(kind: fkCalc, title: v, detail: words, score: 195)
    let em = emojiAsked(words)
    if em.len > 0:
      for i, e in emojiFor(em): found.add Found(kind: fkEmoji, title: e.sign & "  " & e.names.split(' ')[0 .. min(2, e.names.count(' '))].join(" "), detail: e.sign, score: 180 - float(i))
    let b = bang(words, ownSites(), metSites())
    if b.ok: found.add Found(kind: fkGo, title: b.words & "  " & b.site.name, detail: searchIn(b.site, b.words), score: 170)
    let g = begun(words, [], metSites())
    if g.ok: found.add Found(kind: fkGo, title: g.words & "  " & g.site.name, detail: searchIn(g.site, g.words), score: 39)
    if ' ' notin words:
      siteNear = nearSite(words)
      if siteNear.url.len > 0 and prefs.quick.len + 2 > 0:
        found.add Found(kind: fkSite, title: siteNear.name, detail: toLine(siteNear), score: (if words.toLowerAscii == siteNear.word: 14.0 else: 7.5))
    if words.len >= 3:
      for i, x in Makes:
        let f = max(fits(sq, tr(x.name)), max(fits(sq, x.name), fits(sq, x.also) * 0.8))
        if f > 0: found.add Found(kind: fkGo, title: tr(x.name), detail: x.url, icon: x.glyph, score: f * 4.2 + picks.known(words, x.url))
    let url = looksLikeUrl(words)
    let (e, w) = engineOf(words, prefs.engine)
    let (qu, qw) = quickTo(words, prefs.quick)
    if qu.len > 0: found.add Found(kind: fkGo, title: qw, detail: qu, score: 160)
    if not url and words.len >= 12 and ' ' in words and (words.endsWith("?") or words.endsWith("؟")):
      # a question: offer the assistant
      found.add Found(kind: fkGo, title: tr("Ask") & " " & Helpers[clamp(prefs.helper, 0, Helpers.high)][0], detail: askUrl(words), score: 30)
    if url: found.add Found(kind: fkGo, title: shown(toUrl(words)), detail: toUrl(words), score: 120)
    found.add Found(kind: fkSearch, title: w, detail: Engines[e].name, id: e, score: if url: 7.0 elif w != words: 100.0 else: 40.0)
  # open tabs of all spaces
  template tab(r: Row; s: int; k: FoundKind; bonus: float) =
    if not r.folder and not (s == m.at and r.id == activeId() and empty):
      let f = max(fits(sq, r.label), fitsUrl(sq, r.url) * 0.9)
      if f > 0:
        let u = if r.url.len > 0: r.url else: r.home
        found.add Found(kind: k, title: r.label, detail: (if s != m.at and s >= 0: m.spaces[s].name else: shown(u)), icon: r.icon, id: r.id,
          score: f * 6 + bonus + recent(r.used, t, 2) + picks.known(words, u) + (if s == m.at: 1.0 else: 0.0))
        had.incl u
  for f in m.favs: tab(f.row, -1, fkFav, 3.0)
  for s in 0 ..< m.spaces.len:
    if hiddenHere(s): continue
    for r in m.spaces[s].today: tab(r, s, fkTab, 3.2)
    for r in m.spaces[s].pinned: tab(r, s, fkPinned, 2.4)
  if not empty:
    # history
    var n = 0
    for v in history:
      if n > 240: break
      if (sq.marks and not v.marks) != 0 or not inSpace(v.space) or v.url in had: continue
      let f = max(fits(sq, v.title), fitsUrl(sq, v.url))
      if f > 0:
        inc n
        found.add Found(kind: fkHistory, title: (if v.title.len > 0: v.title else: shown(v.url)), detail: v.url,
          score: f * 3.2 + recent(v.at, t, v.count) * 2.2 + picks.known(words, v.url) - (if v.url.len > 90: 2.0 else: 0.0))
    # commands
    for i, a in Acts:
      let f = max(fits(sq, tr(a.name)), max(fits(sq, a.name), fits(sq, a.also) * 0.8))
      if f > 0: found.add Found(kind: fkAction, title: a.name, detail: a.keys, icon: a.icon, id: i, score: f * 4.6 + picks.known(words, "act:" & a.name) +
        # the name starts with the typed text: show it before the web search
        (if words.len >= 4 and (a.name.toLowerAscii.startsWith(words.toLowerAscii) or tr(a.name).startsWith(words)): 110.0 else: 0.0))
    for i, x in AllSettings:
      # already listed as a command
      if x.title == "Import Passwords...": continue
      let f = settingFits(sq, x)
      if f > 0: found.add Found(kind: fkSetting, title: x.title, detail: SetTabs[x.tab], icon: "settings", id: i, score: f * 3.4 + picks.known(words, "set:" & x.title) +
        (if words.toLowerAscii == x.title.toLowerAscii.strip(chars = {'.'}) or words == tr(x.title) or (words.len >= 10 and x.title.toLowerAscii.startsWith(words.toLowerAscii)): 90.0 else: 0.0))
    for i in 0 ..< m.spaces.len:
      let f = fits(sq, m.spaces[i].name)
      if f > 0 and i != m.at: found.add Found(kind: fkSpace, title: m.spaces[i].name, id: i, score: f * 5)
    for i, x in m.notes:
      let f = fits(sq, x.title)
      if f > 0: found.add Found(kind: fkNote, title: (if x.title.len > 0: x.title else: tr("Note")), id: i, score: f * 4)
    var k = 0
    for a in m.archive:
      if k >= 40: break
      if not inSpace(a.space) or a.row.url in had: continue
      let f = fits(sq, a.row.label)
      if f > 0:
        inc k
        found.add Found(kind: fkArchive, title: a.row.label, detail: shown(a.row.url), icon: a.row.icon, id: a.row.id, score: f * 2.4)
    if hintsFor == words:
      for i, h in hints:
        if h.toLowerAscii != words.toLowerAscii: found.add Found(kind: fkHint, title: h, score: 13.0 - float(i) * 0.8)
  else:
    if copied.at != 0 and barFor == 0:
      found.add Found(kind: fkCopied, title: tr("The Link You Copied"), detail: copied.url, icon: "clipboard-paste", score: 60)
    for i in [acSettings, acAddons, acNewSpace]:
      for k, a in Acts:
        if a.kind == i: found.add Found(kind: fkAction, title: a.name, detail: a.keys, icon: a.icon, id: k, score: 0.2)
  # tabs from the user's other devices
  for d in others:
    for x in d.tabs:
      let f = if empty: 0.0 else: max(fits(sq, x.title), fitsUrl(sq, x.url) * 0.9)
      if f > 0 and x.url notin had: found.add Found(kind: fkFar, title: (if x.title.len > 0: x.title else: shown(x.url)), detail: x.url, icon: d.name, score: f * 4.6 + recent(x.at, t, 1))
  # remove duplicates of the same page, keep the best one
  var best: Table[string, int]
  for i, f in found:
    if f.kind notin {fkFav, fkTab, fkPinned}: continue
    let u = rowUrl(f.id)
    let k = best.getOrDefault(u, -1)
    if k < 0 or found[k].score < f.score: best[u] = i
  var one = newSeqOfCap[Found](found.len)
  for i, f in found:
    if f.kind notin {fkFav, fkTab, fkPinned} or best.getOrDefault(rowUrl(f.id), i) == i: one.add f
  found = one
  found.rank(if fingers(): 7 else: 8)

proc sure(q: string): string =
  ## The page to preload before Enter: a site visited often, or a complete URL. Never a URL with a query or one that
  ## could change something.
  if found.len == 0 or q.len < 2: return
  let f = found[0]
  if f.kind notin {fkHistory, fkGo}: return
  let u = f.detail
  if not u.startsWith("https://") or '?' in u or '#' in u or u.len > 160: return
  let low = u.toLowerAscii
  for w in ["logout", "log-out", "signout", "sign-out", "logoff", "delete", "remove", "unsubscribe", "checkout", "cart", "/pay", "confirm", "download"]:
    if w in low: return
  var n = 0
  for v in history:
    if inSpace(v.space) and (v.url == u or v.url == u & "/"): n += v.count
  let host = hostOf(u).replace("www.", "")
  if (f.kind == fkGo and n >= 1) or (n >= 3 and (host.startsWith(q.toLowerAscii) or picks.known(q, u) > 0)): result = u

var fieldId: Id

proc wordsNow(): string =
  ## Text of the field, including what the phone keyboard is still composing.
  if barOpen: withWord(fieldId, barText) else: barText

proc take(f: Found; behind: bool) =
  let q = wordsNow().strip
  let a = barFor
  barOpen = false
  template to(u: string) =
    if a > 0 and not behind:
      withRow(m, a, r): r.url = u
      let l = live(a)
      show(a)
      if l != nil and l.started and not l.asleep: go(a, u)
      changed()
    else: newTab(u, front = not behind)
  # private space: do not learn from the input
  proc learn(what: string) =
    if m.cur.private: return
    picks.learn(q, what)
    dirtyPicks = max(1, ui.now)
  siteNow = Site2()
  case f.kind
  of fkSite:
    # not opened: search instead, if there are words
    barOpen = true
    siteNow = site2Of(f.detail)
    barText = ""
    typed = false
    refind()
    pick = 0
  of fkEmoji:
    putClipboardText(f.detail)
    tell2(tr("Copied") & "  " & f.detail)
  of fkFar:
    learn(f.detail)
    to(f.detail)
  of fkGo:
    if f.icon.len > 0: learn(f.detail)
    to(f.detail)
  of fkSearch: to(if prefs.ownSearch.len > 0 and f.id == prefs.engine: go(q, prefs.engine, prefs.ownSearch) else: searchUrl(Engines[f.id], f.title))
  of fkHint: to(searchUrl(Engines[prefs.engine], f.title))
  of fkCopied:
    let t = getClipboardText().strip
    copiedDone = copied.at
    if t.len > 0: to(go(t, prefs.engine, prefs.ownSearch))
  of fkTab, fkFav, fkPinned:
    learn(rowUrl(f.id))
    show(f.id)
  of fkHistory:
    learn(f.detail)
    to(f.detail)
  of fkArchive: comeBack(f.id)
  of fkAction:
    learn("act:" & f.title)
    act(Acts[f.id].kind)
  of fkSetting:
    learn("set:" & f.title)
    openSetting(f.id)
  of fkSpace: goSpace(f.id)
  of fkNote: startNote(f.id)
  of fkCalc:
    putClipboardText(f.title)
    tell2("Copied")

proc drawBar*() =
  ## Draws the command bar.
  if not barOpen:
    dropAhead()
    if hearing: hear()
    return
  let id = idOfLabel("qaws", "bar")
  if barFresh:
    refind()
    pick = 0
    moved = false
    typed = false
    typedAt = 0
    hints.setLen(0)
    siteNow = Site2()
    lookCopied()
  let was = ui.curDialog
  ui.curDialog = id
  ui.dialogTopNow = id
  dialogFocus(id)
  pushLayer(LayerDialog)
  let t = animated(1.0, 140, "qaws:bar:" & $barFor, start = 0)
  fill(rect(0, 0, ui.w, ui.h), color(0, 0, 0, int(float(if pal.dark: 110 else: 56) * t)))
  # phone: the bar sits above the keyboard with the best result closest to the thumb
  let low = phoneNow
  let fh = dp(if low: 60 else: 58)
  let rh = dp(if low: 48 elif fingers(): 50 else: 44)
  if ui.composing.len > 0 and ui.focus == fieldId: typed = true
  let q = wordsNow()
  let ask = if typed or barFor == 0: q else: ""       # editing a URL: show the default list until the user types
  var gone = false                                    # a listed tab was closed or archived
  for f in found:
    if f.kind in {fkTab, fkFav, fkPinned} and not m.has(f.id): gone = true
  # New results for the same text, like search suggestions, wait while a finger is down: the rows would move under it.
  let holds = ask == gathered and not gone and (ui.mouseDown or ui.pressed or ui.released)
  if holds and ask != foundFor: wakeIn(50)
  elif ask != foundFor or foundOf != m.spaces.len or gone:
    let chosen = if moved and ask == gathered and pick in 0 ..< found.len: found[pick] else: Found()
    foundFor = ask
    gathered = ask
    foundOf = m.spaces.len
    gather(ask)
    # No row is selected until the user types or moves: when editing an address, and on a phone.
    pick = if not typed and ((barFor != 0 and barText.len > 0) or (phoneNow and ask.len == 0 and siteNow.url.len == 0)): -1 else: 0
    moved = false
    if chosen.title.len > 0:
      for i, f in found:
        if f.kind == chosen.kind and f.id == chosen.id and f.title == chosen.title and f.detail == chosen.detail:
          pick = i
          moved = true
          break
    if typed: typedAt = ui.now
  if typedAt > 0 and barFor == 0:
    # typing paused and the target is clear: preload it
    if ui.now - typedAt < 180: wakeIn(181 - (ui.now - typedAt))
    else:
      typedAt = 0
      let u = sure(ask.strip)
      if u.len > 0 and siteNow.url.len == 0: loadAhead(u) else: dropAhead()
  let kb = keyboardRect()
  let w = if low: min(dp(600), ui.w) else: min(dp(700), ui.w - dp(32))
  let bottom = if kb.h > 0: kb.y else: ui.h
  let topY = clamp(ui.h div 7, ui.safe.top + dp(12), dp(150))
  let topY2 = if kb.h > 0: min(topY, ui.safe.top + dp(20)) else: topY
  let foot = if kb.h > 0: 0 else: ui.safe.bottom
  let n = if low: clamp((bottom - ui.safe.top - fh - foot - dp(40)) div rh, 0, found.len)
          else: clamp((bottom - topY2 - fh - dp(20)) div rh, 0, found.len)
  let h = fh + (if n > 0: n * rh + dp(14) else: 0) + (if low: foot else: 0)
  let r = if low: rect((ui.w - w) div 2, bottom - h + int((1 - t) * dpf(24)), w, h)
          else: clearOfFold(rect((ui.w - w) div 2, topY2 + int((1 - t) * dpf(-10)), w, h))
  notePlaced(r)
  if low: sheet(r, 20) else: floating(r, 20)
  let fy = if low: r.y + r.h - foot - fh else: r.y
  if accessOn: accessBegin(arDialog, "Command bar", r, id, {asModal})
  # input field
  var leaveSite, enterSite = false
  let icoR = rtl(rect(r.x + dp(20), fy, dp(20), fh), r)
  if siteNow.url.len > 0: drawSite(homeOf(siteNow), "", rect(icoR.x, fy + (fh - dp(20)) div 2, dp(20), dp(20)))
  elif pick in 0 ..< found.len and found[pick].kind in {fkGo, fkHistory, fkTab, fkPinned, fkFav, fkArchive, fkFar} and typed and found[pick].icon notin MakeSigns:
    let f = found[pick]
    let its = case f.kind
              of fkGo, fkHistory, fkFar: f.detail
              of fkArchive: "https://" & f.detail
              else: rowUrl(f.id)
    drawSite(its, (if f.kind == fkFar: "" else: f.icon), rect(icoR.x, fy + (fh - dp(20)) div 2, dp(20), dp(20)))
  else: icon(if barFor > 0: "globe" else: "search", icoR.x + dp(10), fy + fh div 2, dp(20), pal.soft)
  # chips: the active site search before the text, the suggested one after it (tap or Tab)
  let small0 = style(bold = true, size = 0.9)
  let inW = if siteNow.url.len > 0: min(textWidth(siteNow.name, small0) + dp(24), r.w div 3) else: 0
  let chip = if siteNow.url.len == 0 and siteNear.url.len > 0 and typed: tr("Search") & " " & siteNear.name else: ""
  let chipW = if chip.len > 0: min(textWidth(chip, small0) + dp(if phoneNow or not canHover(): 24 else: 62), r.w div 2) else: 0
  if hearsAsked != 2: (if hearsAsked == 0: hearsNow = canHear()); hearsAsked = 2
  let micW = if hearsNow and (q.len == 0 or hearing): dp(44) else: 0
  # QR scanner button, for handheld devices
  let scanW = if q.len == 0 and not hearing and siteNow.url.len == 0 and not canHover(): dp(44) else: 0
  let fx = r.x + dp(48) + (if inW > 0: inW + dp(8) else: 0)
  let fieldW = r.w - dp(60) - (if inW > 0: inW + dp(8) else: 0) - (if chipW > 0: chipW + dp(6) else: 0) - micW - scanW
  if inW > 0:
    let ir = rtl(rect(r.x + dp(48), fy + (fh - dp(32)) div 2, inW, dp(32)), r)
    let hit = control(idOfLabel("qaws", "barsite"), ir, arButton, siteNow.name, focusable = false)
    roundRect(ir, dpf(16), withAlpha(pal.accent, if hit.down: 90 else: 46))
    say(ir.x, midY(ir, small0), siteNow.name, pal.ink, small0, w = ir.w, align = 1)
    if hit.clicked: leaveSite = true
  if chipW > 0:
    let cr = rtl(rect(r.x + r.w - dp(12) - chipW, fy + (fh - dp(34)) div 2, chipW, dp(34)), r)
    let hit = control(idOfLabel("qaws", "barchip"), cr, arButton, chip, focusable = false)
    roundRect(cr, dpf(17), onGround(if hit.down: 40 elif hit.hover and canHover(): 28 else: 18))
    say(cr.x + dp(12), midY(cr, small0), chip & (if phoneNow or not canHover(): "" else: "  Tab"), pal.soft, small0, w = cr.w - dp(20))
    if hit.clicked: enterSite = true
  if micW > 0:
    let mr = rtl(rect(r.x + r.w - dp(8) - dp(40), fy + (fh - dp(40)) div 2, dp(40), dp(40)), r)
    if hearing:
      let p = 0.5 + 0.5 * sin(float(ui.now - heardAt) / 260)
      disc(float(mr.x + mr.w div 2), float(mr.y + mr.h div 2), dpf(15) + p * dpf(4), withAlpha(pal.accent, 70))
      wakeIn(33)
    if iconButton("barmic", "mic", "Speak", mr, ink = if hearing: pal.accent else: pal.soft, on = hearing).clicked: hear()
  if scanW > 0:
    let sr = rtl(rect(r.x + r.w - dp(8) - micW - dp(40), fy + (fh - dp(40)) div 2, dp(40), dp(40)), r)
    if iconButton("barscan", "scan-qr-code", "Scan a QR Code", sr, ink = pal.soft).clicked:
      barOpen = false
      act(acScan)
  pushFrame(rect(fx, fy + dp(8), fieldW, 0))
  let bare = ControlStyle(face: paint(pal.card, pal.card), selected: paint(pal.card, pal.card), ink: pal.ink, radius: 10)
  styled(fieldStyle, bare):
    var did = false
    # URL keyboard: no auto space after a dot and no autocorrect
    textKeyboard((if siteNow.url.len > 0: kbText else: kbUrl), (if siteNow.url.len > 0: keSearch else: keGo), kcNone)
    accessName(tr("Search or enter an address"))
    if not barFresh: ui.focus = fieldId
    aboveKeys: did = edit(barText, w = fieldW, h = fh - dp(16), hint = (if q.len > 0: "" elif hearing: tr("Listening...") elif siteNow.url.len > 0: tr("Search words") else: tr("Search or enter an address")), style = style(size = if low: 1.08 else: 1.2))
    if did:
      typed = true
      pick = 0
      askHints(barText.strip)
  let fid = ui.lastId
  fieldId = fid
  if barFresh:
    barFresh = false
    var st = state(fid)                         # select the whole URL so typing replaces it
    st.anchor = 0
    st.caret = barText.len
    state(fid) = st
  elif ui.focus != fid: (ui.focus = fid; ui.redraw = true)
  discard popFrame()
  if leaveSite or (siteNow.url.len > 0 and barText.len == 0 and not typed and canInput() and keyHit(KeyBackspace)):
    siteNow = Site2()
    refind()
  elif siteNow.url.len > 0 and barText.len == 0: typed = false
  if canInput():
    ui.takesEnter = true
    if keyHit(KeyEsc) or backPressed(): (if siteNow.url.len > 0: (siteNow = Site2(); refind()) else: barOpen = false)
    elif enterSite or (chipW > 0 and ui.key == KeyTab and keyHit(KeyTab)):
      siteNow = siteNear
      siteNear = Site2()
      barText = ""
      typed = false
      refind()
      pick = 0
    elif keyHit(if low: KeyUp else: KeyDown) or (ui.key == KeyTab and keyHit(KeyTab)): (pick = (if n > 0: (pick + 1) mod n else: 0); moved = true)
    elif keyHit(if low: KeyDown else: KeyUp): (pick = (if n > 0: (max(pick, 0) + n - 1) mod n else: 0); moved = true)
    elif keyHit(KeyEnter):
      if pick in 0 ..< n: take(found[pick], CtrlPressed in ui.mods)
      elif barText.strip.len > 0: take(Found(kind: fkGo, detail: go(barText, prefs.engine, prefs.ownSearch)), false)
      else: barOpen = false
    elif ui.pressed and not mouseIn(r) and takeAnyPress(): barOpen = false
  # results
  if n > 0: fill(rect(r.x + dp(14), (if low: fy else: r.y + fh), r.w - dp(28), max(1, dp(1))), withAlpha(pal.ink, 22))
  var y = if low: fy - dp(7) - rh else: r.y + fh + dp(7)
  for k in 0 ..< n:
    if not barOpen: break
    let f = found[k]
    let rr = rect(r.x + dp(8), y, r.w - dp(16), rh - dp(2))
    let hit = interact(accessSubId(id, k), rr, focusable = false)
    if hit.hover and canHover() and ui.mouseMoved: pick = k
    let on = k == pick
    if on: roundRect(rr, dpf(12), pal.accent)
    elif pressSeen(hit): roundRect(rr, dpf(12), onGround(18))
    let ink = if on: pal.onAccent else: pal.ink
    let dim = if on: withAlpha(pal.onAccent, 190) else: pal.soft
    let ir = rtl(rect(rr.x + dp(12), rr.y + (rr.h - dp(18)) div 2, dp(18), dp(18)), rr)
    template sign(s: string) = icon(s, ir.x + dp(9), ir.y + dp(9), dp(18), ink)
    case f.kind
    of fkGo:
      if f.icon.len > 0: sign(f.icon) elif siteNow.url.len > 0: sign("search") else: sign("globe")
    of fkSite: drawSite(homeOf(site2Of(f.detail)), "", ir)
    of fkEmoji: sign("copy")
    of fkFar: drawSite(f.detail, "", ir)
    of fkSearch, fkHint: sign("search")
    of fkCalc: sign("copy")
    of fkCopied: sign(f.icon)
    of fkAction, fkSetting: sign(f.icon)
    of fkSpace: drawSpaceIcon(m.spaces[clamp(f.id, 0, m.spaces.high)], ir.x + dp(9), ir.y + dp(9), dp(18), ink)
    of fkNote: sign("notebook-pen")
    of fkHistory: drawSite(f.detail, "", ir)
    of fkArchive: drawSite("https://" & f.detail, f.icon, ir)
    else: drawSite(rowUrl(f.id), f.icon, ir)
    let small = style(size = 0.9)
    let kind = case f.kind
               of fkTab, fkPinned, fkFav: (if phoneNow and textScale() > 120: "" else: tr("Switch to Tab"))     # name first
               of fkSearch: tr("Search") & " " & f.detail
               of fkAction: (if phoneNow: "" else: f.detail)
               of fkSpace: tr("Space")
               of fkSetting: tr("Settings")
               of fkArchive: tr("Archive")
               of fkHistory: ""
               of fkCalc, fkEmoji: tr("Copy")
               of fkSite: tr("Search This Site")
               of fkFar: f.icon
               of fkNote: tr("Note")
               else: ""
    let kw = if kind.len > 0: textWidth(kind, small) + dp(18) else: dp(10)
    let room = rr.w - dp(42) - kw
    let title = if f.kind in {fkAction, fkSetting}: tr(f.title) elif f.kind == fkSite: tr("Search") & " " & f.title else: f.title
    let tw = min(room, textWidth(title))
    let x0 = rr.x + dp(42)
    say(x0, midY(rr), title, ink, w = room)
    let more = case f.kind
               of fkHistory, fkFar: shown(f.detail)
               of fkCalc: f.detail
               of fkCopied: shown(f.detail)
               of fkTab, fkPinned, fkFav, fkArchive: f.detail
               else: ""
    if more.len > 0 and room - tw > dp(60):
      let mr = room - tw - dp(12)
      say(x0 + tw + dp(12), midY(rr, small), more, dim, small, w = mr)
    if kind.len > 0: say(rr.x + rr.w - kw, midY(rr, small), kind, dim, small, w = kw - dp(10), align = 2)
    if accessOn: accessNode(arListItem, title, kind, id = accessSubId(id, k), r = rr, states = (if on: {asSelected} else: {}))
    if hit.clicked: take(f, false)
    elif hit.held: take(f, true)
    y += (if low: -rh else: rh)
  if accessOn: accessEnd()
  popLayer()
  ui.curDialog = was
  if not barOpen: ui.redraw = true
