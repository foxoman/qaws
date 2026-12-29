## "Video on This Device": what it can play, really tried -- a film of a blink decoded, a key for a protected one
## asked for -- beside what the device says of itself. For the day a film does not start: where it stops, and whose
## it is to mend.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, json]
import retroui, retroui/[system, device]
import model, engine, state, look, acts, cards

proc hdcpWords(): string =
  case filmCheck.hdcp
  of "own": tr("None")
  of "none": tr("Not protected")
  of "": tr("Not known")
  else: "HDCP " & filmCheck.hdcp

proc filmText*(): string =
  ## ... for the diagnostics ("": never looked at).
  if filmCheck.at == 0: return
  proc said(n: int; why: string): string = (if n > 0: "yes" elif n < 0: "no (" & why & ")" else: "not known")
  result = "Films: plays " & said(filmCheck.film, filmCheck.filmWhy) & ", key " & said(filmCheck.key, filmCheck.keyWhy) &
    ", Widevine " & filmCheck.version & " " & filmCheck.level & " on the device and L3 in Qaws, screen " &
    (if filmCheck.hdcp.len > 0: filmCheck.hdcp else: "?") & ", decoders"
  for c in filmCheck.codecs: result.add " " & c.name & "=" & ["none", "processor", "chip"][clamp(c.has, 0, 2)]

proc lookNow() =
  filmCheck = FilmCheck(at: max(1, ui.now))
  ask("film.look")
  if prefs.drm: ask("film.try")

proc drawFilms*() =
  ## (once a frame, with the other cards)
  if not filmOn: return
  if filmCheck.at == 0: lookNow()
  card("films", "Video on This Device", 480, filmOn):
    template fact(title, words: string; mark = 0; about = "") =
      ## (`mark`: 1 good, -1 not, 2 still looking)
      let two = about.len > 0
      let r = place(0, dp(if two: 58 else: 44), fill = true)
      let s = style(bold = true, size = 0.95)
      let mw = min(r.w * 6 div 10, textWidth(words, s) + dp(2))
      let mx = r.x + r.w - (if mark != 0: dp(28) else: 0) - mw
      say(r.x, r.y + dp(if two: 7 else: 11), tr(title), pal.ink, w = mx - r.x - dp(10))
      say(mx, r.y + dp(if two: 7 else: 11), words, if mark < 0: badColor() else: pal.ink, s, w = mw, align = 2)
      if two: say(r.x, r.y + dp(9) + FontH, tr(about), pal.soft, style(size = 0.86), w = r.w)
      if mark != 0:
        let ir = rtl(rect(r.x + r.w - dp(20), r.y + dp(if two: 7 else: 11), dp(20), FontH), r)
        if mark == 2: spin(ir.x + dp(10), ir.y + ir.h div 2, dp(16), pal.soft)
        else: icon(if mark > 0: "check" else: "x", ir.x + dp(10), ir.y + ir.h div 2, dp(17), if mark > 0: pal.accent else: badColor())
      accessNode(arLabel, tr(title), words, id = idOfLabel("qaws:film", title), r = r)
      fill(rect(r.x, r.y + r.h - 1, r.w, 1), onGround(16))
    proc how(n: int): int = (if n == 0: 2 else: n)
    if not prefs.drm:
      paragraph("Protected video is turned off in the settings. Paid films and series need it.", color = pal.soft)
      if button("Turn It On", accent = true, w = cardW - dp(40), h = dp(44)):
        prefs.drm = true
        prefsChanged()
        lookNow()
    fact("Plays video", (if filmCheck.film > 0: tr("Yes") elif filmCheck.film < 0: tr("No") else: "..."), how(filmCheck.film))
    if prefs.drm:
      fact("Unlocks protected video", (if filmCheck.key > 0: tr("Yes") elif filmCheck.key < 0: tr("No") else: "..."), how(filmCheck.key))
      fact("Protection in Qaws", "Widevine L3", about = "Many services keep HD for their own app.")
    fact("Protection in the device", (if filmCheck.level.len > 0: "Widevine " & filmCheck.level elif filmCheck.told: tr("None") else: "..."), about = "What a service's own app can use.")
    fact("Connected screens (HDCP)", (if filmCheck.told: hdcpWords() else: "..."), about = "Sites that ask get this answer.")
    for c in filmCheck.codecs:
      fact(c.name, tr(["No", "In software", "In hardware"][clamp(c.has, 0, 2)]))
    space(dp(8))
    if filmCheck.key < 0 and prefs.drm:
      paragraph("No key came. The first one needs the internet: check the connection and try again.", color = pal.soft)
      space(dp(4))
    row([-1, -1]):
      if button("Copy", h = dp(44)):
        putClipboardText("Qaws " & Version & "\n" & filmText())
        tell2("Copied")
      if button("Try Again", h = dp(44), enabled = filmCheck.film != 0 and (filmCheck.key != 0 or not prefs.drm)): lookNow()
