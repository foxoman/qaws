## What is downloaded: the list, a line of it, what a press on one does, and the small card of the last ones
## that the sidebar's button opens.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, strutils, tables, math, times, sets]
import retroui, retroui/[system, device, allow, picture]
import model, omni, engine, state, look, acts

type
  LineHit* = tuple[pressed, done, held: bool]
  FileKind = enum fkApp, fkPicture, fkFilm, fkSound, fkPaper, fkBook, fkPack, fkOther

var
  downId = 0                        # (the one whose menu is open)
  menuAt = 0
  thumbs*: Table[string, string]    ## a file's small picture, by its address ("": it has none, or it is on its way)
  downsOpen*: bool                  ## the small card is open
  cardAt = Rect()
  cardFor = 0                       # (the tab it was opened over: gone to another, it closes)

proc sizeWords*(b: int64): string =
  if b < 0: "" elif b < 1024: $b & " B" elif b < 1024 * 1024: $(b div 1024) & " KB"
  elif b < 1024'i64 * 1024 * 1024: formatFloat(float(b) / 1048576, ffDecimal, 1) & " MB"
  else: formatFloat(float(b) / 1073741824, ffDecimal, 2) & " GB"

proc line*(key, title, detail: string; url = ""; icon0 = ""; glyph = ""; act = ""; actTip = ""; meter = -1.0; right = ""; pic: Bitmap = nil; whole = false): LineHit =
  ## A line of a list: its picture, two lines of words, one button. `whole`: what it says is not cut, but on one line more.
  let small = style(size = 0.88)
  let (detail, more) = if whole: twoLines(detail, cellRoom() - dp(if act.len > 0: 102 else: 62), small) else: (detail, "")
  let r = place(0, twoHigh() + (if more.len > 0: lineHeight(small) else: 0), fill = true)
  let id = idOfLabel("qaws:line", key)
  let h = control(id, r, arListItem, title, detail, focusable = false)
  if pressSeen(h) or (h.hover and canHover()): roundRect(r, dpf(12), onGround(if pressSeen(h): 20 else: 10))
  let ir = rtl(rect(r.x + dp(12), r.y + (r.h - dp(24)) div 2, dp(24), dp(24)), r)
  if pic != nil and pic.w > 0:
    let q = inset(ir, -dp(6))
    beginMask(q, dpf(9))
    drawBitmapCover(q, pic)
    endMask()
  elif glyph.len > 0: icon(glyph, ir.x + dp(12), ir.y + dp(12), dp(20), pal.soft)
  else: drawSite(url, icon0, inset(ir, dp(1)))
  var room = r.w - dp(62)
  var over = false
  if act.len > 0:
    let br = rtl(rect(r.x + r.w - dp(46), r.y + (r.h - dp(38)) div 2, dp(38), dp(38)), r)
    over = mouseIn(br)
    result.done = iconButton("line" & key & act, act, actTip, br, ink = pal.soft, size = 17).clicked
    room -= dp(40)
  if right.len > 0:
    let st = style(size = 0.88)
    let w = textWidth(right, st)
    say(r.x + r.w - w - dp(if act.len > 0: 52 else: 14), midY(r, st), right, pal.soft, st)
    room -= w + dp(10)
  let x = r.x + dp(50)
  say(x, r.y + dp(10), title, pal.ink, w = room)
  say(x, r.y + dp(10) + FontH + dp(2), detail, pal.soft, small, w = room)
  if more.len > 0: say(x, r.y + dp(10) + FontH + dp(2) + lineHeight(small), more, pal.soft, small, w = room)
  if meter >= 0:
    let w = room
    roundRect(rect(x, r.y + r.h - dp(7), w, dp(3)), dpf(1.5), onGround(24))
    roundRect(rtl(rect(x, r.y + r.h - dp(7), int(float(w) * clamp(meter, 0, 1)), dp(3)), rect(x, 0, w, 1)), dpf(1.5), pal.accent)
  result.pressed = h.clicked and not over
  result.held = h.held

# ---- a file ------------------------------------------------------------------------------------------

proc kindOf(name, mime: string): FileKind =
  let i = name.rfind('.')
  let e = if i < 0: "" else: name[i + 1 .. ^1].toLowerAscii
  case e
  of "apk", "apks", "xapk": fkApp
  of "png", "jpg", "jpeg", "webp", "gif", "avif", "svg", "bmp", "heic", "ico": fkPicture
  of "mp4", "mkv", "webm", "mov", "avi", "m4v", "ts": fkFilm
  of "mp3", "m4a", "ogg", "opus", "flac", "wav", "aac": fkSound
  of "pdf": fkPaper
  of "txt", "md", "html", "htm", "json", "xml", "csv", "log", "epub", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "odt": fkBook
  of "zip", "rar", "7z", "gz", "xz", "zst", "tar", "tgz", "bundle", "deb", "iso": fkPack
  else:
    if mime.startsWith("image/"): fkPicture elif mime.startsWith("video/"): fkFilm elif mime.startsWith("audio/"): fkSound
    elif mime == "application/pdf": fkPaper elif mime.startsWith("text/"): fkBook else: fkOther

const Glyphs: array[FileKind, string] = ["tablet", "image", "film", "music", "file-text", "book-open", "archive", "file-text"]

proc shownHere(d: Down): bool =
  ## Whether the engine shows such a file itself: a picture, a paper, plain words.
  let i = d.name.rfind('.')
  let e = if i < 0: "" else: d.name[i + 1 .. ^1].toLowerAscii
  e in ["png", "jpg", "jpeg", "webp", "gif", "avif", "svg", "bmp", "ico", "pdf", "txt", "md", "json", "xml", "log"] or
    (e.len == 0 and (d.mime in ["application/pdf", "text/plain"] or d.mime.startsWith("image/")))

proc viewHere(d: Down) =
  downsOpen = false
  let n = newTab(d.uri)
  withRow(m, n, r): r.name = d.name

proc openOut(d: Down) =
  # (an app out of the web: whose it is is asked before Android is handed it)
  if kindOf(d.name, d.mime) == fkApp:
    asks.add Asked(kind: "confirm", at: ui.now, text: d.uri & "\t" & d.mime & "\t" & d.name.replace("\t", " "), text2: "install-app",
      j: %*{"title": tr("Install this app?"), "text": d.name & "\n" & tr("From") & " " & (if hostOf(d.url).len > 0: hostOf(d.url) else: tr("an unknown place")) & ". " &
                                                       tr("An app can do more on this device than any page. Install it only if you know who made it.")})
  else: ask("dl.open", d.uri, d.mime, d.name)

proc openDown*(d: Down) =
  ## What a press on a downloaded file does: shown in a tab where the engine can, else in the app for it.
  if shownHere(d): viewHere(d) else: openOut(d)

proc goOn(d: var Down) =
  ## One that rests, or was cut, goes on where it was.
  d.state = "going"
  d.was = d.got
  d.since = ui.now
  d.heard = ui.now
  d.speed = 0
  ask("dl.resume", $d.id, d.uri, d.url)

proc thumbOf(d: Down): Bitmap =
  if d.state != "done" or d.uri.len == 0 or kindOf(d.name, d.mime) notin {fkApp, fkPicture, fkFilm}: return nil
  if not thumbs.hasKey(d.uri):
    if thumbs.len > 400: thumbs.clear()
    thumbs[d.uri] = ""
    ask("dl.thumb", d.uri, d.mime, d.name)
  let p = thumbs[d.uri]
  if p.len > 0: pictureBitmap(p, dp(36), dp(36)) else: nil

proc leftWords(d: Down): string =
  ## How long it will take yet.
  if d.speed < 1000 or d.size <= 0: return ""
  let s = int(float(d.size - d.got) / d.speed) + 1
  if s < 60: $s & " " & tr("s") elif s < 3600: $((s + 59) div 60) & " " & tr("min") else: formatFloat(float(s) / 3600, ffDecimal, 1) & " " & tr("h")

proc downWords(d: Down): string =
  case d.state
  of "going":
    result = sizeWords(d.got) & (if d.size > 0: " / " & sizeWords(d.size) else: "")
    if d.heard > 0 and ui.now - d.heard > 5000: result.add "   " & tr("Waiting for the site")
    else:
      if d.speed > 0: result.add "   " & sizeWords(int64(d.speed)) & "/" & tr("s")
      let l = leftWords(d)
      if l.len > 0: result.add "   " & l
      if d.heard > 0: wakeIn(5001 - (ui.now - d.heard))
  of "paused": result = tr("Paused") & "   " & sizeWords(d.got) & (if d.size > 0: " / " & sizeWords(d.size) else: "")
  of "done": result = sizeWords(d.size) & (if d.url.len > 0: "   " & hostOf(d.url) else: "")
  of "stopped": result = tr("Stopped")
  of "missing": result = tr("The file was moved or deleted. Press to download it again")
  else: result = tr(if d.uri.len > 0 and d.got > 0: "Interrupted. Press to resume" else: "Failed. Press to try again")

proc again(d: Down) =
  if d.url.len > 0: ask("fetch", d.url, "0")

proc downLine*(i: int; key: string) =
  ## One download, `downs[i]`: pressed, it is opened, or goes on.
  let d = downs[i]
  let going = d.state == "going"
  let act = if going and d.parts: "pause" elif going: "circle-stop" elif d.state == "paused": "play" else: "ellipsis"
  let x = line(key & $d.id, d.name, downWords(d), glyph = Glyphs[kindOf(d.name, d.mime)], pic = thumbOf(d), act = act,
               actTip = (if going and d.parts: "Pause" elif going: "Stop" elif d.state == "paused": "Go On" else: "More"),
               right = (if d.state == "done" and d.when0 > 0: ago(d.when0) else: ""),
               meter = (if going or d.state == "paused": (if d.size > 0: float(d.got) / float(d.size) else: 0.02) else: -1.0))
  template menu() =
    downId = d.id
    menuAt = ui.now
    openPopupMenu("qaws:download", ui.mx, ui.my)
  if x.held: menu()
  elif x.pressed:
    case d.state
    of "done": openDown(d)
    of "going": discard
    of "paused": goOn(downs[i])
    of "missing", "stopped": again(d)
    else: (if d.uri.len > 0 and d.got > 0: goOn(downs[i]) else: again(d))
  elif x.done:
    if going and d.parts: ask("dl.pause", $d.id)
    elif going: ask("dl.cancel", $d.id, "")
    elif d.state == "paused": goOn(downs[i])
    else: menu()

proc downsMenu*() =
  ## What can be done with one.
  var gone = -1
  popupMenu "qaws:download":
    for i in 0 ..< downs.len:
      if downs[i].id != downId: continue
      let d = downs[i]
      if d.state == "done":
        if shownHere(d):
          if menuItem("Open in a Tab"): viewHere(d)
        if menuItem("Open With an App"): openOut(d)
        if menuItem("Share"): ask("dl.share", d.uri, d.mime, d.name)
        if menuItem("Open the Folder"): ask("dl.folder")
        menuSeparator()
      elif d.state in ["paused", "failed"] and d.uri.len > 0:
        if menuItem("Go On"): goOn(downs[i])
      if d.state in ["going", "paused"]:
        if menuItem("Stop"):
          ask("dl.cancel", $d.id, d.uri)
          if d.state == "paused": gone = i
      if menuItem("Copy Link", enabled = d.url.len > 0): putClipboardText(d.url)
      if d.state != "going":
        if d.url.len > 0 and menuItem("Download Again"): again(d)
        if d.uri.len > 0 and menuItem("Delete the File"):
          ask("dl.delete", d.uri)
          gone = i
        if menuItem("Remove From the List"): gone = i
  if gone >= 0:
    downs.delete(gone)
    dirtyDowns = max(1, ui.now)

proc downsGoing*(): tuple[n: int; share: float] =
  ## How many are on their way, and how far they are together.
  for d in downs:
    if d.state == "going":
      inc result.n
      result.share += (if d.size > 0: float(d.got) / float(d.size) else: 0.3)
  if result.n > 0: result.share /= float(result.n)

proc downsButton*(key: string; r: Rect) =
  ## The sidebar's button for them: a ring as they come, a dot when one came that was not looked at.
  let (n, share) = downsGoing()
  if iconButton(key, "download", "Downloads", r, ink = (if n > 0 or downsNew: pal.accent else: pal.soft), on = downsOpen).clicked:
    downsOpen = not downsOpen
    cardAt = r
    cardFor = activeId()
    downsNew = false
  if n > 0:
    let c = (float(r.x + r.w div 2), float(r.y + r.h div 2))
    arc(c[0], c[1], dpf(16), -PI / 2, -PI / 2 + 2 * PI * max(0.04, share), dpf(2.2), pal.accent)
  elif downsNew: disc(float(r.x + r.w) - dpf(8), float(r.y) + dpf(8), dpf(4), pal.accent)

proc drawDowns*(whole: Rect) =
  ## The card of the last ones, by the button that opened it.
  if downsOpen and activeId() != cardFor: downsOpen = false
  if not downsOpen: return
  let w = min(dp(400), whole.w - dp(16))
  let n = min(downs.len, 5)
  let most = whole.h - dp(24)
  let h = min(most, dp(58) + (if n == 0: dp(120) else: n * (twoHigh() + ui.m.gap)) + dp(62))
  let x = clamp(cardAt.x + cardAt.w div 2 - w div 2, whole.x + dp(8), whole.x + whole.w - w - dp(8))
  # (over its button, or under it where that is near the top)
  let above = cardAt.y - h - dp(8)
  let y = if above >= whole.y + dp(8): above else: max(whole.y + dp(8), whole.y + whole.h - h - dp(12))
  let r = rect(x, y, w, h)
  beginFloating(r)
  notePlaced(r)
  floating(r, 20)
  let st = style(bold = true, size = 1.12)
  let tr0 = rect(r.x + dp(18), r.y + dp(8), r.w - dp(36), dp(44))
  say(tr0.x, midY(tr0, st), tr("Downloads"), pal.ink, st, w = tr0.w - dp(90))
  if iconButton("downsx", "x", "Close", rtl(rect(r.x + r.w - dp(48), r.y + dp(11), dp(38), dp(38)), r), ink = pal.soft).clicked: downsOpen = false
  if iconButton("downsfolder", "folder-open", "Open the Folder", rtl(rect(r.x + r.w - dp(88), r.y + dp(11), dp(38), dp(38)), r), ink = pal.soft).clicked: ask("dl.folder")
  pushFrame(rect(r.x + dp(8), r.y + dp(54), r.w - dp(16), 0))
  beginScroll(h - dp(54 + 62), "qaws:downs", framed = false)
  if n == 0: emptyState("", tr("Nothing here"), h = dp(110), detail = tr("What you download goes to the device's Downloads."))
  for i in 0 ..< n:
    if i < downs.len: downLine(i, "c")
  endScroll()
  discard popFrame()
  let br = rect(r.x + dp(14), r.y + r.h - dp(56), r.w - dp(28), dp(44))
  let hb = control(idOfLabel("qaws", "downsall"), br, arButton, "Show All", focusable = false)
  roundRect(br, dpf(14), onGround(if hb.down: 34 else: 16))
  say(br.x, midY(br), tr("Show All"), pal.ink, w = br.w, align = 1)
  if hb.clicked:
    downsOpen = false
    openLib(ltDownloads)
  endFloating()
  if ui.popup == 0 and ui.now - menuAt > 200 and canInput() and ui.pressed and not over(r) and not over(cardAt): downsOpen = false
