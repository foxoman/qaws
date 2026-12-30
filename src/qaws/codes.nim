## QR codes: one read with the camera, or in a picture, and what it says shown before anything is opened; and a
## page's address shown as one, for a phone to read.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, unicode]
import retroui, retroui/[system, device, allow, picture, jobs, qrcode, scanner, systemfiles, native]
import model, omni, engine, state, look, acts, cards

var
  shown: Bitmap
  shownOf = ""
  picking = false                    # (a picture is being picked, with one in it)
  picked = ""
  looked: Job[string]

proc wifiPart(s, part: string): string =
  ## A part of a code that lets one on to a network ("WIFI:T:WPA;S:Lobby;P:secret;;"), as it was written.
  var i = 5
  while i < s.len:
    let k = s.find(':', i)
    if k < 0: return
    let name = s[i ..< k]
    var v = ""
    i = k + 1
    while i < s.len and s[i] != ';':
      if s[i] == '\\' and i + 1 < s.len: inc i
      v.add s[i]
      inc i
    inc i
    if name == part: return v

proc shut() =
  scanOn = false
  scanned = ""

proc drawScan() =
  if not scanOn: return
  if looked != nil and looked.done:
    scanned = looked.value
    looked = nil
    if scanned.len == 0: tell2("There is no code in this picture")
  card("scan", "Scan a QR Code", 460, scanOn):
    if scanned.len == 0:
      let can = systemAllowed(spCamera)
      case can
      of paYes:
        let got = scannerView("qaws", height = min(dp(340), ui.h * 48 div 100), barcodes = {})
        if got.text.len > 0: scanned = got.text
        space(dp(4))
        label("Hold the code in the frame.", color = pal.soft)
      else:
        paragraph("Qaws needs the camera for this. The picture stays on this device, and nothing of it is kept.", color = pal.soft)
        space(dp(4))
        if can in {paNo, paNone}:
          if button("Open the Device's Settings", accent = true, w = cardW - dp(40), h = dp(44)): openSystemSettings(sspAppDetails)
        elif button("Use the Camera", accent = true, w = cardW - dp(40), h = dp(44)): askSystem(spCamera)
      if button("From a Picture...", w = cardW - dp(40), h = dp(44), enabled = looked == nil): picking = true
    else:
      let s = scanned.strip
      let low = s.toLowerAscii
      let wifi = low.startsWith("wifi:")
      # (an address of the web's, and of nothing else: a code may hold any)
      let page = low.startsWith("http://") or low.startsWith("https://") or (':' notin s and looksLikeUrl(s))
      if wifi:
        let (net, pass) = (wifiPart(s, "S"), wifiPart(s, "P"))
        label(tr("A Wi-Fi network"), color = pal.soft)
        label(net, size = 1.2, bold = true)
        if pass.len > 0: label(tr("Password:") & " " & pass)
        space(dp(6))
        if button("Copy the Password", accent = true, enabled = pass.len > 0, w = cardW - dp(40), h = dp(44)):
          ask("copysecret", pass)
          tell2("Password copied")
          shut()
      else:
        if page: label(hostOf(toUrl(s)), size = 1.2, bold = true)
        paragraph(if s.runeLen > 600: s.runeSubStr(0, 600) & "…" else: s, color = if page: pal.soft else: pal.ink)
        space(dp(6))
        row([-1, -1]):
          if button("Copy", h = dp(44)):
            putClipboardText(s)
            tell2("Copied")
            shut()
          if button(if page: "Open" else: "Search", isDefault = true, accent = true, h = dp(44)):
            newTab(if page: toUrl(s) else: searchUrl(Engines[prefs.engine], s))
            shut()
      if button("Scan Another", w = cardW - dp(40), h = dp(44)): scanned = ""
  if picking:
    if systemFileDialog(picking, picked, false, "qaws-code", ["image/*"]):
      let f = picked
      looked = job(proc (): string {.gcsafe.} =
        {.cast(gcsafe).}:
          let b = loadPicture(f, 1600, 1600)
          if b != nil:
            let l = qrRead(b, most = 1)
            if l.len > 0: result = l[0].text)
      picking = false
  if not scanOn: scanned = ""

proc drawQr() =
  if not qrOn: return
  let a = activeId()
  let u = rowUrl(a)
  if a == 0 or hostOf(u).len == 0:
    qrOn = false
    return
  card("qr", "This Page as a QR Code", 400, qrOn):
    let side = min(cardW - dp(40), max(dp(180), ui.h * 46 div 100))
    if u != shownOf:
      shownOf = u
      shown = nil
      # (a long address: less to mend, and so larger dots)
      let ec = if u.len > 200: qrL else: qrM
      if u.len < 2300:
        let q = qrEncode(u, ec)
        shown = qrBitmap(q, scale = max(2, side div (q.size + 8)))
    if shown == nil: paragraph("This address is too long for one.", color = pal.soft)
    else:
      # (dots of whole points: a camera reads them best so)
      let q = place(0, shown.h, fill = true)
      let r = rect(q.x + (q.w - shown.w) div 2, q.y, shown.w, shown.h)
      drawBitmap(r, shown, dpf(14))
      accessNode(arImage, "QR", u, r = r)
      space(dp(6))
      say(q.x, layoutY(), endOf(hostOf(u), q.w, style(bold = true)), pal.ink, style(bold = true), w = q.w, align = 1)
      say(q.x, layoutY() + FontH + dp(3), tr("Point a phone's camera at it."), pal.soft, style(size = 0.92), w = q.w, align = 1)
      space(2 * FontH + dp(8))
    space(dp(4))
    if button("Copy Link", w = cardW - dp(40), h = dp(44)):
      copyLink(a)
      qrOn = false
  if not qrOn:
    shown = nil
    shownOf = ""

proc drawCodes*() =
  ## (once a frame, with the other cards)
  drawScan()
  drawQr()
