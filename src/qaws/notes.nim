## Notes panel: docked or full page, formatted text, checklists, text and images from pages. Saved automatically while
## typing.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, os, algorithm, times]
import retroui, retroui/[jobs, system, device, picture, richedit, systemfiles, filewidgets]
import model, omni, engine, state, look, acts, keeping

const
  Box = "\xE2\x98\x90"                ## U+2610 empty checkbox, marks a to-do line
  Tick = "\xE2\x98\x91"               ## U+2611 checked box
  Gap = "\xE2\x80\x83"                ## U+2003 after the box, because the fallback font draws it wider than it reports

var
  doc: RichDoc                        ## text of the open note
  docOf = 0                           ## id of that note
  dirtyAt = 0
  title = ""
  find = ""
  picOf = -1                          ## image whose menu is open
  menuOf = 0                          ## note whose menu is open
  downAt = (x: 0, y: 0, on: false, had: false)
  saveOpen, pickOpen = false
  savePath, pickPath = ""
  swept = false
  noteField: Id                       ## id of the text field, to restore the focus after a toolbar button

proc folder(): string = dataDir() / "notes"

proc dress(d: var RichDoc) =
  ## Slightly larger text than the app, and larger checkboxes that are easy to tap.
  # sizes are not saved, `bare` removes them
  for p in d.paras.mitems:
    let has = p.runs.len > 0 and (p.runs[0].text.startsWith(Box) or p.runs[0].text.startsWith(Tick))
    if has and p.runs[0].text.len > Box.len:
      var rest = p.runs[0]
      rest.text = rest.text[Box.len .. ^1]
      p.runs[0].text.setLen(Box.len)
      p.runs[0].style = RichStyle()
      p.runs.insert(rest, 1)
    for k in 0 ..< p.runs.len:
      let s = if has and k == 0 and p.runs[0].text.len == Box.len: 1.5 else: 1.1
      if p.runs[k].style.size != s: p.runs[k].style.size = s

proc bare(d: RichDoc): RichDoc =
  result = RichDoc(paras: d.paras)
  for p in result.paras.mitems:
    for r in p.runs.mitems: r.style.size = 0

proc flush() =
  ## Saves the text of the open note to the model.
  if dirtyAt == 0: return
  dirtyAt = 0
  let i = noteOf(docOf)
  if i < 0: return
  m.notes[i].html = toHtml(bare(doc))
  m.notes[i].text = toPlainText(doc)
  m.notes[i].title = title
  m.notes[i].at = nowSec()
  changed()

beforeKeep = proc () = flush()

proc touched() =
  if dirtyAt == 0: dirtyAt = max(1, ui.now)
  wakeIn(700)

proc docFrom(n: Note): RichDoc =
  result = if n.html.len > 0: richFromHtml(n.html) else: richDoc(n.text)
  result.base.size = 1.1
  dress(result)

proc load(id: int) =
  if docOf == id: return
  flush()
  docOf = id
  let i = noteOf(id)
  doc = if i >= 0: docFrom(m.notes[i]) else: docFrom(Note())
  title = if i >= 0: m.notes[i].title else: ""

proc nameOf(n: Note): string =
  ## Name in the list: title, first line, or linked page.
  if n.title.strip.len > 0: return n.title
  for l in n.text.splitLines:
    let t = l.strip(chars = {' ', '>', '-', '\t'}).multiReplace((Box, ""), (Tick, ""), (Gap, "")).strip
    if t.len > 0: return t
  if n.site.len > 0: n.site else: tr("New Note")

proc gist(n: Note): string =
  ## Preview text after the part used by `nameOf`.
  var named = n.title.strip.len > 0
  for l in n.text.splitLines:
    let t = l.strip(chars = {' ', '>', '-', '\t'})
    if t.len == 0: continue
    if not named:
      named = true
      continue
    result.add (if result.len > 0: "  " else: "") & t.replace(Gap, " ")
    if result.len > 140: return

# ---- adding content ----------------------------------------------------------------------------------------

proc plain(text: string; kind = pkNormal; link = ""): RichPara =
  RichPara(kind: kind, runs: @[RichRun(text: text, style: RichStyle(link: link))])

proc append(d: var RichDoc; l: seq[RichPara]) =
  # append at the end, reuse an empty last line
  while d.paras.len > 0 and d.paras[^1].paraText.strip.len == 0: discard d.paras.pop()
  if d.paras.len > 0: d.paras.add plain("")
  for p in l: d.paras.add p
  d.paras.add plain("")
  let e = RichPos(para: d.paras.high, off: 0)
  richSelect(d, e, e)

proc takeIn() =
  ## Adds text and images captured from pages to their notes.
  if noteAdds.len == 0: return
  let l = noteAdds
  noteAdds.setLen(0)
  for x in l:
    var id = x.id
    if noteOf(id) < 0:
      id = newNote()
      let i = noteOf(id)
      m.notes[i].url = x.url
      m.notes[i].site = x.title
    let i = noteOf(id)
    if x.text.len == 0 and notePicture.len > 0:
      try:
        createDir(folder())
        let to = folder() / $id & "-" & $nowSec() & "-" & $m.notes[i].pics.len & notePicture.splitFile.ext
        copyFully(notePicture, to)
        m.notes[i].pics.add to
      except CatchableError as e: tell2(tr("Could not save:") & " " & e.msg)
      notePicture = ""
      m.notes[i].at = nowSec()
      changed()
      continue
    var add0: seq[RichPara]
    for p in x.text.splitLines:
      if p.strip.len > 0: add0.add plain(p.strip, pkQuote)
    if x.url.len > 0 and not samePage(x.url, m.notes[i].url):
      add0.add plain((if x.title.len > 0: x.title else: shown(x.url)), pkQuote, x.url)
    if id == docOf:
      append(doc, add0)
      dirtyAt = max(1, ui.now)
      flush()
    else:
      var d = docFrom(m.notes[i])
      append(d, add0)
      m.notes[i].html = toHtml(bare(d))
      m.notes[i].text = toPlainText(d)
      m.notes[i].at = nowSec()
    changed()

proc dropNote(id: int) =
  let i = noteOf(id)
  if i < 0: return
  flush()
  let n = m.notes[i]
  m.notes.delete(i)
  if noteId == id: noteId = 0
  if docOf == id: docOf = 0
  changed()
  tell2("Note deleted", proc () = (m.notes.insert(n, min(i, m.notes.len)); changed()))

proc sweep() =
  ## Deletes images of deleted notes. Runs at start, because a deleted note can be restored until then.
  swept = true
  if tabsFrom.how notin {kpGood, kpNone}: return
  try:
    var gone: seq[string]
    for k, f in walkDir(folder()):
      var has = false
      for n in m.notes:
        if f in n.pics: has = true
      if not has: gone.add f
    if gone.len == 0: return
    # a daily copy may still use it
    let days = modelFile()
    discard job(proc (): bool {.gcsafe.} =
      try:
        var texts = ""
        for d in daysOf(days): texts.add readFile(d.file)
        for f in gone:
          if f.extractFilename notin texts: removeFile(f)
      except CatchableError: discard
      true)
  except CatchableError: discard

# ---- checklists --------------------------------------------------------------------------------------------

proc boxed(d: RichDoc; p: int): int =
  ## State of paragraph `p`: 0 normal, 1 to-do, 2 done.
  let t = d.paras[p].paraText
  if t.startsWith(Box): 1 elif t.startsWith(Tick): 2 else: 0

proc strikeAll(d: var RichDoc; p: int; on: bool) =
  let n = d.paras[p].paraText.len
  let from0 = min(n, Box.len + Gap.len)
  if n <= from0: return
  let (a, b) = d.richSelection
  richSelect(d, RichPos(para: p, off: from0), RichPos(para: p, off: n))
  if richState(d).strike != on: richStrike(d)
  richSelect(d, a, b)

proc setBox(d: var RichDoc; p, to: int) =
  ## Sets paragraph `p` to normal (0), to-do (1) or done (2).
  let was = boxed(d, p)
  if was == to: return
  let c = d.richCaret
  let t = d.paras[p].paraText
  var had = if was > 0: Box.len else: 0
  if had > 0 and to == 0:
    if t.substr(had).startsWith(Gap): had += Gap.len elif t.len > had and t[had] == ' ': inc had
  let put = case to
            of 1: (if was > 0: Box else: Box & Gap)
            of 2: (if was > 0: Tick else: Tick & Gap)
            else: ""
  if was == 2: strikeAll(d, p, false)
  richReplace(d, RichPos(para: p, off: 0), RichPos(para: p, off: had), put)
  if to == 2: strikeAll(d, p, true)
  let e = RichPos(para: c.para, off: clamp(c.off + (if c.para == p: put.len - had else: 0), 0, d.paras[c.para].paraText.len))
  richSelect(d, e, e)

proc begun(d: var RichDoc; paras0: int) =
  ## Markdown shortcuts while typing: "- " list, "[] " to-do, "# " heading, "> " quote. Enter in a checklist starts a
  ## new item.
  let c = d.richCaret
  let p = c.para
  if d.paras.len == paras0 + 1 and p > 0 and boxed(d, p - 1) > 0 and boxed(d, p) == 0:
    let was = d.paras[p - 1].paraText
    let rest = was.multiReplace((Box, ""), (Tick, ""), (Gap, "")).strip
    if rest.len == 0 and d.paras[p].paraText.len == 0:
      # Enter on an empty item ends the list
      richReplace(d, RichPos(para: p - 1, off: 0), RichPos(para: p, off: 0), "")
    else:
      richReplace(d, RichPos(para: p, off: 0), RichPos(para: p, off: 0), Box & Gap)
      let e = RichPos(para: p, off: Box.len + Gap.len)
      richSelect(d, e, RichPos(para: p, off: d.paras[p].paraText.len))
      if richState(d).strike: richStrike(d)
      richSelect(d, e, e)
    return
  if d.paras[p].kind != pkNormal or c.off notin 2 .. 6: return
  let head = d.paras[p].paraText[0 ..< min(c.off, d.paras[p].paraText.len)]
  template cut() =
    richReplace(d, RichPos(para: p, off: 0), RichPos(para: p, off: head.len), "")
    richSelect(d, RichPos(para: p, off: 0), RichPos(para: p, off: 0))
  case head
  of "- ", "* ":
    cut()
    richList(d, pkBullet)
  of "1. ":
    cut()
    richList(d, pkNumber)
  of "> ":
    cut()
    richList(d, pkQuote)
  of "# ", "## ":
    cut()
    d.paras[p].kind = pkHeading
    d.paras[p].level = if head == "# ": 1 else: 2
  of "[] ", "[ ] ", "[]", "[x] ":
    if head == "[]" : return
    cut()
    richReplace(d, RichPos(para: p, off: 0), RichPos(para: p, off: 0), (if head == "[x] ": Tick else: Box) & Gap)
    let e = RichPos(para: p, off: Box.len + Gap.len)
    richSelect(d, e, e)
  else: discard

# ---- list --------------------------------------------------------------------------------------------------

proc cell(n: Note; on: bool): (bool, bool) =
  ## Note row. Returns (tapped, menu requested).
  let y2 = max(dp(36), dp(14) + FontH)
  let r = place(0, max(dp(66), y2 + lineHeight(style(size = 0.88)) + dp(11)), fill = true)
  let id = idOf("note")
  let h = interact(id, r, focusable = false)
  let name = nameOf(n)
  accessNode(arListItem, name, id = id, r = r)
  if on: roundRect(r, dpf(12), withAlpha(pal.accent, if pal.dark: 70 else: 38))
  elif pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(12), onGround(if pressSeen(h): 24 else: 12))
  let st = style(bold = true)
  let sm = style(size = 0.88)
  let x = r.x + dp(12)
  let w = r.w - dp(24)
  let todo = n.text.count(Box)
  let done = n.text.count(Tick)
  let right = (if todo + done > 0: $done & "/" & $(todo + done) & "   " else: "") & ago(n.at)
  let rw = textWidth(right, sm) + dp(8)
  let pw = if n.pinned: dp(20) else: 0
  if n.pinned: icon("pin", rtl(rect(x, r.y, dp(16), dp(38)), r).x + dp(8), r.y + dp(20), dp(14), pal.accent)
  say(x + pw, r.y + dp(10), name, pal.ink, st, w = w - rw - pw)
  say(x + w - rw, r.y + dp(12), right, pal.soft, sm, w = rw, align = 2)
  let g = n.gist
  let under = if g.len > 0: g elif n.url.len > 0: shown(n.url) else: tr("No text yet")
  say(x, r.y + y2, under, pal.soft, sm, w = w - (if n.pics.len > 0: dp(24) else: 0))
  if n.pics.len > 0: icon("image", rtl(rect(x + w - dp(18), r.y, dp(16), r.h), r).x + dp(8), r.y + y2 + dp(9), dp(15), pal.soft)
  (h.clicked, h.held or (h.hover and ui.rpressed))

proc list(r: Rect) =
  ## All notes: for this page first, then pinned, then newest.
  pushFrame(r)
  var seek = ""
  row([-1, 0]):
    searchBox(find, placeholder = tr("Find in Notes"))
    seek = withWord(find)
    if button("New Note", accent = true, h = EditH): startNote()
  let q = sought(seek)
  let here = rowUrl(activeId())
  let host = hostOf(here)
  var l: array[3, seq[int]]
  for i, n in m.notes:
    if q.any and fits(q, n.title) == 0 and fits(q, n.text) == 0 and fits(q, n.site) == 0: continue
    if host.len > 0 and hostOf(n.url) == host: l[0].add i
    elif n.pinned: l[1].add i
    else: l[2].add i
  for g in l.mitems:
    g.sort(proc (a, b: int): int =
      let (x, y) = (m.notes[a], m.notes[b])
      if l[0].len > 0 and x.url != y.url and (samePage(x.url, here) or samePage(y.url, here)): return (if samePage(x.url, here): -1 else: 1)
      cmp(y.at, x.at))
  if m.notes.len == 0:
    space(dp(20))
    emptyState("", tr("No notes yet"), h = dp(170), detail = tr("Notes open next to the page. Select text on a page and tap Add to Note to save it with its source."))
  else:
    var go = 0
    beginScroll(max(dp(60), r.y + r.h - layoutY()), "qaws:notes", framed = false)
    let gapWas = ui.m.gap
    ui.m.gap = dp(2)
    let st = style(bold = true, size = 0.86)
    for k in 0 .. 2:
      if l[k].len == 0: continue
      let name = case k
                 of 0: tr("About This Site")
                 of 1: tr("Pinned")
                 else: tr("Notes")
      if l[0].len + l[1].len > 0:
        let hr = place(0, dp(30), fill = true)
        say(hr.x + dp(12), midY(hr, st) + dp(3), name, pal.soft, st, w = hr.w - dp(24))
      for i in l[k]:
        withId(m.notes[i].id):
          let (go0, menu0) = cell(m.notes[i], m.notes[i].id == noteId)
          if go0: go = m.notes[i].id
          if menu0:
            menuOf = m.notes[i].id
            openPopupMenu("qaws:note", ui.mx, ui.my)
    if l[0].len + l[1].len + l[2].len == 0: emptyState("", tr("Nothing here"), h = dp(120))
    ui.m.gap = gapWas
    endScroll()
    if go > 0: openNotes(go)
  discard popFrame()

# ---- editor ------------------------------------------------------------------------------------------------

proc pictures(i: int; w: int) =
  ## Row of images, tap one for its menu.
  let h = dp(84)
  let all0 = place(0, h, fill = true)
  let r = rect(all0.x + dp(8), all0.y, all0.w - dp(8), h)
  let cw = dp(112)
  let all = m.notes[i].pics.len * (cw + dp(8))
  let sid = idOfLabel("qaws", "notepics")
  let st = addr state(sid)
  let hit = interact(sid, r, focusable = false, drags = all > r.w)
  if hit.dragging: st.aux -= ui.mx - st.scrollY
  st.scrollY = ui.mx
  st.aux = clamp(st.aux, 0, max(0, all - r.w))
  pushClip(r)
  for k, f in m.notes[i].pics:
    let q = rect(r.x + k * (cw + dp(8)) - st.aux, r.y, cw, h)
    if q.x + q.w < r.x or q.x > r.x + r.w: continue
    let b = pictureBitmap(f, cw, h)
    if b != nil: drawBitmap(q, b, dpf(8)) else: roundRect(q, dpf(8), onGround(18))
    if hit.clicked and mouseIn(q):
      picOf = k
      openPopupMenu("qaws:notepic", ui.mx, ui.my)
  popClip()

proc tools(r: Rect; i: int) =
  ## Formatting toolbar above the keyboard.
  let b = dp(38)
  let all = 9
  let step = min(b + dp(4), (r.w - b) div (all - 1))
  var x = r.x
  template at0(): Rect = (let q = rtl(rect(x, r.y + (r.h - b) div 2, b, b), r); x += step; q)
  let s = richState(doc)
  let k = richParaKind(doc)
  let p = doc.richCaret.para
  let bx = boxed(doc, p)
  template tool(key, glyph, tip: string; on0: bool; body: untyped) =
    block:
      let q = at0()
      if on0: roundRect(q, dpf(10), withAlpha(pal.accent, if pal.dark: 80 else: 44))
      if iconButton(key, glyph, tip, q, ink = if on0: pal.accent else: pal.ink).clicked:
        body
        dress(doc)
        touched()
        ui.focus = noteField
  tool("ntodo", "list-checks", "Checklist", bx > 0):
    let (a, z) = doc.richSelection
    for y in a.para .. z.para: setBox(doc, y, if bx > 0: 0 else: 1)
  tool("nhead", "heading", "Heading", k == pkHeading):
    let (a, z) = doc.richSelection
    for y in a.para .. z.para:
      doc.paras[y].kind = if k == pkHeading: pkNormal else: pkHeading
      doc.paras[y].level = if k == pkHeading: 0 else: 1
  tool("nbold", "bold", "Bold", s.bold): richBold(doc)
  tool("nlist", "list", "List", k == pkBullet): richList(doc, pkBullet)
  tool("npaste", "clipboard", "Paste", false):
    # paste button, no context menu needed
    let t = getClipboardText().replace("\r", "")
    if t.len > 0: richInsert(doc, t) else: tell2("The clipboard is empty")
  tool("nlink", (if s.link.len > 0: "external-link" else: "link"), (if s.link.len > 0: "Open This Link" else: "Link"), s.link.len > 0):
    if s.link.len > 0: newTab(toUrl(s.link)) else: richAskLink(doc)
  if iconButton("nundo", "undo-2", "Undo", at0(), ink = pal.soft, enabled = richCanUndo(doc)).clicked:
    richUndo(doc)
    touched()
  if iconButton("nredo", "redo-2", "Redo", at0(), ink = pal.soft, enabled = richCanRedo(doc)).clicked:
    richRedo(doc)
    touched()
  let ar = at0()
  roundRect(ar, dpf(10), pal.accent)
  if iconButton("nadd", "plus", "Add to This Note", ar, ink = pal.onAccent).clicked: openPopupMenu("qaws:noteadd", ar.x, ar.y)
  discard i

proc write(r: Rect; i: int) =
  ## Editor for note `i` in `r`.
  let id = m.notes[i].id
  load(id)
  let bar = dp(50)
  pushFrame(rect(r.x, r.y, r.w, r.h - bar))
  let gapWas = ui.m.gap
  ui.m.gap = dp(4)
  let flat = ControlStyle(face: paint(pal.card, pal.card), selected: paint(pal.card, pal.card), border: pal.card, ink: pal.ink, radius: 8)
  # title
  let hint = if m.notes[i].site.len > 0: m.notes[i].site else: tr("Title")
  styled(fieldStyle, flat):
    aboveKeys:
      if edit(title, w = r.w, h = dp(44), hint = hint, style = style(bold = true, size = 1.3)): touched()
  # linked page
  if m.notes[i].url.len > 0:
    let q = place(0, dp(32), fill = true)
    let words = shown(m.notes[i].url)
    let w = min(q.w - dp(8), textWidth(words, style(size = 0.9)) + dp(62))
    let c = rtl(rect(q.x + dp(6), q.y, w, dp(30)), q)
    let h = control(idOfLabel("qaws", "notepage"), c, arButton, "Open the Page", focusable = false)
    roundRect(c, dpf(15), onGround(if h.down: 34 else: 14))
    drawSite(m.notes[i].url, "", rtl(rect(c.x + dp(8), c.y + dp(7), dp(16), dp(16)), c))
    say(c.x + dp(30), midY(c, style(size = 0.9)), words, pal.ink, style(size = 0.9), w = w - dp(60))
    if iconButton("notepagex", "x", "Remove the Page Link", rtl(rect(c.x + w - dp(28), c.y + dp(2), dp(26), dp(26)), c), ink = pal.soft, size = 13, radius = 13).clicked:
      m.notes[i].url = ""
      m.notes[i].site = ""
      changed()
    elif h.clicked and not samePage(rowUrl(activeId()), m.notes[i].url):
      # go to its open tab, or open a new one
      var to = 0
      for s in m.spaces:
        for t in s.today & s.pinned:
          if to == 0 and samePage(t.url, m.notes[i].url): to = t.id
      if to > 0: show(to) else: newTab(m.notes[i].url)
  if m.notes[i].pics.len > 0: pictures(i, r.w)
  # text
  let er = rect(r.x, layoutY(), r.w, max(dp(60), r.y + r.h - bar - layoutY()))
  let paras0 = doc.paras.len
  let t0 = ui.theme
  ui.theme.field = pal.card
  ui.theme.line = pal.card
  ui.theme.edge = pal.card
  ui.theme.fieldText = pal.ink
  if noteFocus:
    noteFocus = false
    takeKeys()
    focusFirstText()
  if ui.pressed and mouseIn(er) and canInput() and ui.popup == 0: downAt = (ui.mx, ui.my, true, richFocused(doc))
  var did = false
  # the editor draws its link dialog itself, which covers the whole screen on a phone and needs padding
  let padWas = ui.m.pad
  if phoneWindow() and ui.dialogTop != 0: ui.m.pad = dp(16)
  aboveKeys: did = richEdit(doc, er.h, key = "qaws:note", placeholder = tr("Write here"))
  ui.m.pad = padWas
  ui.theme = t0
  # no border, the whole sheet is the editor
  roundFrame(inset(er, -1), dpf(12), dpf(3), pal.card)
  noteField = if richFocused(doc): ui.focus else: noteField
  if did:
    touched()
    begun(doc, paras0)
    dress(doc)
  # tap on a checkbox toggles it
  if downAt.on and not ui.mouseDown:
    let tap = abs(ui.mx - downAt.x) + abs(ui.my - downAt.y) < dp(12)
    downAt.on = false
    let (a, b) = doc.richSelection
    if tap and a == b and a.off <= Box.len and boxed(doc, a.para) > 0:
      setBox(doc, a.para, if boxed(doc, a.para) == 1: 2 else: 1)
      dress(doc)
      touched()
      if not downAt.had:
        # toggling a checkbox must not open the keyboard
        ui.focus = Id(0)
        ui.takesText = false
        ui.editsText = false
  if richClickedLink(doc).len > 0: newTab(toUrl(richClickedLink(doc)))
  ui.m.gap = gapWas
  discard popFrame()
  tools(rect(r.x + dp(4), r.y + r.h - bar + dp(4), r.w - dp(8), bar - dp(4)), i)
  if dirtyAt > 0 and ui.now - dirtyAt > 600: flush()

proc head(r: Rect; i: int; large: bool) =
  ## Header of the panel: back, expand, menu, close.
  let b = dp(38)
  var x = r.x
  var e = r.x + r.w
  template atS(): Rect = (let q = rtl(rect(x, r.y, b, b), r); x += b + dp(2); q)
  template atE(): Rect = (e -= b; let q = rtl(rect(e, r.y, b, b), r); e -= dp(2); q)
  if i >= 0 and not (large and not narrowNow):
    if iconButton("nback", if arabic: "arrow-right" else: "arrow-left", "All Notes", atS(), ink = pal.soft).clicked: openNotes(0)
  if iconButton("nx", "x", "Close", atE(), ink = pal.soft).clicked: toggleNotes()
  if not narrowNow and activeId() > 0:
    if iconButton("nlarge", if large: "columns-2" else: "maximize-2", if large: "Beside the Page" else: "Large", atE(), ink = pal.soft).clicked:
      flush()
      if large:
        onTop = pnNone
        noteSide = true
      else:
        noteSide = false
        onTop = pnNote
  if i >= 0:
    let mr = atE()
    if iconButton("nmore", "ellipsis", "More", mr, ink = pal.soft).clicked:
      menuOf = m.notes[i].id
      openPopupMenu("qaws:note", mr.x, mr.y + b)
    if iconButton("nnew", "square-pen", "New Note", atE(), ink = pal.soft).clicked: startNote()
  let st = style(bold = true, size = 1.15)
  let words = if i < 0 or large: tr("Notes") else: ""
  say(x + dp(6), midY(rect(x, r.y, dp(10), b), st), words, pal.ink, st, w = max(dp(10), e - x - dp(10)))

proc notesColumn*(r: Rect; large: bool) =
  ## Draws the notes in `r`: list or editor. `large` = both side by side.
  if not swept: sweep()
  roundRect(r, dpf(12), pal.card)
  var i = if noteId > 0: noteOf(noteId) else: -1
  if noteId > 0 and i < 0: noteId = 0
  let a = rect(r.x + dp(12), r.y + dp(8), r.w - dp(24), r.h - dp(16))
  # panel was touched: take the keyboard focus from the page
  if ui.pressed and mouseIn(r): takeKeys()
  head(rect(a.x, a.y, a.w, dp(38)), i, large)
  let body = rect(a.x, a.y + dp(46), a.w, a.h - dp(46))
  if large and not narrowNow:
    let lw = min(dp(330), body.w * 2 div 5)
    list(rtl(rect(body.x, body.y, lw, body.h), body))
    let line0 = rtl(rect(body.x + lw + dp(11), body.y, max(1, dp(1)), body.h), body)
    fill(line0, withAlpha(pal.ink, 24))
    var wr = rect(body.x + lw + dp(24), body.y, body.w - lw - dp(24), body.h)
    let ww = min(wr.w, dp(760))
    wr = rtl(rect(wr.x + (wr.w - ww) div 2, wr.y, ww, wr.h), body)
    if i >= 0: write(wr, i)
    else:
      pushFrame(rect(wr.x, wr.y + wr.h div 3, wr.w, dp(160)))
      emptyState("", tr("Choose a note, or create one"), h = dp(100))
      discard popFrame()
  elif i >= 0: write(body, i)
  else: list(body)

proc notesGone*() =
  ## panel closed: save the note
  flush()

# ---- menus -------------------------------------------------------------------------------------------------

proc textOf(n: Note): string =
  let t = nameOf(n)
  t & "\n" & (if n.url.len > 0: n.url & "\n" else: "") & "\n" & n.text.replace(Gap, " ")

proc noteMenus*() =
  ## Menus for notes and images, and handling of content sent from pages.
  takeIn()
  popupMenu "qaws:note":
    let i = noteOf(menuOf)
    if i >= 0:
      if menuItem(if m.notes[i].pinned: "Unpin Note" else: "Pin Note"):
        m.notes[i].pinned = not m.notes[i].pinned
        changed()
      if m.notes[i].url.len > 0:
        if menuItem("Open the Page"): newTab(m.notes[i].url)
      elif activeId() > 0 and not privateRow(activeId()):
        if menuItem("Link to This Page"):
          m.notes[i].url = rowUrl(activeId())
          m.notes[i].site = rowTitle(activeId())
          changed()
      menuSeparator()
      if menuItem("Share"):
        flush()
        discard share(text = textOf(m.notes[i]), files = m.notes[i].pics, title = nameOf(m.notes[i]))
      if menuItem("Copy"):
        flush()
        putClipboardText(textOf(m.notes[i]))
        tell2("Copied")
      if menuItem("Save as a File..."):
        flush()
        savePath = nameOf(m.notes[i])[0 ..< min(40, nameOf(m.notes[i]).len)].multiReplace(("/", "-"), (":", " "), ("\\", "-"), ("?", ""), ("*", "")) & ".html"
        saveOpen = true
      if menuItem("Duplicate Note"):
        flush()
        var n = m.notes[i]
        n.id = m.newId
        n.at = nowSec()
        n.pics.setLen(0)
        m.notes.insert(n, 0)
        openNotes(n.id)
        changed()
      menuSeparator()
      if menuItem("Delete Note"): dropNote(m.notes[i].id)
  popupMenu "qaws:noteadd":
    let a = activeId()
    let open0 = a > 0
    if menuItem("Selected Text on the Page", enabled = sel.on and sel.text.strip.len > 0):
      addToNote(sel.text)
      sel.on = false
    if menuItem("Page Link", enabled = open0):
      append(doc, @[plain(rowTitle(a), link = rowUrl(a))])
      touched()
    if menuItem("Page Screenshot", enabled = open0 and onTop == pnNone):
      noteSnap = noteId
      tell(a, "snap", capturePath(), "1600")
    if menuItem("Image from the Device..."): pickOpen = true
    menuSeparator()
    if menuItem("Links to All Open Tabs", enabled = m.cur.today.len > 0):
      var l: seq[RichPara]
      for t in m.cur.today: l.add RichPara(kind: pkBullet, runs: @[RichRun(text: t.label, style: RichStyle(link: t.url))])
      append(doc, l)
      touched()
    if menuItem(if richParaKind(doc) == pkQuote: "Remove Quote" else: "Quote"):
      richList(doc, pkQuote)
      dress(doc)
      touched()
    if menuItem("Date and Time"):
      richInsert(doc, now().format("yyyy-MM-dd HH:mm") & " ")
      touched()
  popupMenu "qaws:notepic":
    let i = noteOf(noteId)
    if i >= 0 and picOf in 0 .. m.notes[i].pics.high:
      let f = m.notes[i].pics[picOf]
      if menuItem("Draw on Image"):
        let c = capturePath()
        try:
          copyFully(f, c)
          startEasel(picture = c)
        except CatchableError: discard
      if menuItem("Share"): discard share(files = [f])
      if menuItem("Save in Pictures"):
        tell2(if copyToShared(f).len > 0: "Saved in Pictures" else: "The image could not be saved")
      if menuItem("Remove"):
        m.notes[i].pics.delete(picOf)
        changed()
  if saveOpen or savePath.len > 0:
    if filePicker(saveOpen, savePath, fmSave, ["*.html"], "Save Note"):
      let i = noteOf(menuOf)
      if i >= 0:
        try:
          let n = m.notes[i]
          writeFully(savePath, "<!doctype html><meta charset=\"utf-8\"><title>" & nameOf(n).multiReplace(("&", "&amp;"), ("<", "&lt;")) &
            "</title><body style=\"font:17px/1.6 sans-serif;max-width:46em;margin:3em auto;padding:0 1em\"><h1>" & nameOf(n).multiReplace(("&", "&amp;"), ("<", "&lt;")) & "</h1>" &
            (if n.url.len > 0: "<p><a href=\"" & n.url.multiReplace(("&", "&amp;"), ("\"", "&quot;")) & "\">" & shown(n.url) & "</a></p>" else: "") &
            (if n.html.len > 0: n.html else: toHtml(richDoc(n.text))))
          tell2("Saved")
        except CatchableError as e: tell2(tr("Could not save:") & " " & e.msg)
    if not saveOpen: savePath = ""
  if pickOpen or pickPath.len > 0:
    if filePicker(pickOpen, pickPath, fmOpen, ["*.jpg", "*.jpeg", "*.png", "*.webp", "*"], "Add Image"):
      if pickPath.splitFile.ext.toLowerAscii in [".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"]:
        notePicture = pickPath
        noteAdds.add (noteId, "", "", "")
      else: tell2("This file is not an image")
    if not pickOpen: pickPath = ""
