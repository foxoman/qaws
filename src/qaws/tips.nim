## Tips for features without a visible button. Each is shown once at a suitable moment, and all are listed in the
## settings. Also draws the space name after a switch and the pull to refresh indicator.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, math]
import retroui, retroui/[system, device, allow]
import model, omni, engine, state, look, acts

type
  Tip = tuple[key, glyph, title, text: string; phone, tablet: bool]

const Tips: seq[Tip] = @[
  ("spaces", "layers", "Switch Spaces", "Swipe the sidebar sideways, or tap a space at the bottom of it. Hold a space to change its name, color and icon.", false, true),
  ("spaces", "layers", "Switch Spaces", "Open the tab list and swipe it sideways, or tap a space at the bottom of it. Hold a space to change its name, color and icon.", true, false),
  ("tabs", "panels-top-left", "Hold a Tab", "Pin it, rename it, move it to another space, or open it beside this one.", true, true),
  ("address", "search", "Swipe the Address", "Swipe it sideways for the next tab, or up for all of them. Hold it to copy, share or paste and go.", true, false),
  ("pull", "rotate-cw", "Pull Down to Reload", "Pull the page down from its top and let go.", true, false),
  ("back", "arrow-left", "Tab History", "Hold the Back button to see the pages you came from and go straight to one of them.", true, true),
  ("split", "columns-2", "Two Pages Side by Side", "Drag a tab from the sidebar to the page's edge.", false, true),
  ("link", "external-link", "Hold a Link", "Open it beside the page, in a quick peek, or in another space.", true, true),
  ("film", "picture-in-picture-2", "Automatic Picture in Picture", "Switch tabs while a video plays, and it continues in a small window.", true, true),
  ("article", "book-open", "Read Without Clutter", "The book button shows only the article, and can read it aloud.", true, true),
  ("archive", "archive", "Old Tabs", "Tabs you have not used for a while move to the Archive, in the Library. Pinned tabs stay.", true, true),
  ("bar", "search", "More From the Command Bar", "Type a calculation, the name of a tab, or a setting such as dark or passwords.", true, true),
  ("notes", "notebook-pen", "Notes Beside the Page", "Select text on a page and tap Add to Note. It is saved with the page's address.", true, true),
  ("away", "panel-left", "More Room for the Page", "The first button hides the sidebar and leaves small icons. Tap it again to show the sidebar.", false, true),
  ("sitesearch", "search", "Site Search", "Type a site name in the command bar, tap its button and search there: YouTube, Maps, or a site you visit.", true, true),
  ("answers", "sparkles", "Answers in the Command Bar", "Try 100 usd, 5 km, 72 f, or :fire for an emoji. Enter copies the answer.", true, true),
  ("recent", "history", "Recent Tabs", "Ctrl+Tab shows them with previews. Without a keyboard, type recent tabs in the command bar.", false, true),
  ("part", "scan", "Area Screenshot", "Tap Area on the site card and select a part of the page. Copy it, share it or draw on it.", true, true),
  ("contents", "list", "Page Outline", "Tap Outline on the site card to see the headings and jump between them.", true, true),
  ("several", "check-check", "Select Several Tabs", "Hold a tab and tap Select Tabs to move, share or close several together.", true, true),
  ("qr", "qr-code", "This Page on Your Phone", "Tap QR Code on the site card and scan it with your phone. The frame button in the command bar scans a code.", false, true),
  ("home", "house-plus", "A Site on Your Home Screen", "Tap To Home on the site card to add the site to your home screen.", true, true),
  ("bring", "key-round", "Passwords From Chrome or Firefox", "Type import passwords in the command bar. Qaws reads the file exported by the other browser and deletes it afterwards.", true, true),
  ("letters", "keyboard", "Open Links With the Keyboard", "Press Alt+F and type the letters shown on a link. Hold Shift with the last letter to open it in the background.", false, true),
  ("drop", "upload", "Drag Files Onto a Page", "Put your file manager beside Qaws in split screen and drag files onto the page's upload area.", false, true),
  ("devices", "smartphone", "Tabs From Your Other Devices", "Turn on Your Other Devices in the settings to see their tabs and send tabs to them.", true, true)]

const
  First = when defined(android): 45_000 else: 3000       # delay before the first tip
  Between = when defined(android): 240_000 else: 3000    # minimum time between tips

var
  tipNow = -1                       # visible tip
  tipAt = 0
  nextAt = First
  lookedAt0 = 0
  barsOpened = 0
  barWas = false

proc due(key: string): bool =
  ## True if tip `i` is useful right now.
  let a = activeId()
  let l = live(a)
  case key
  of "spaces": m.spaces.len > 1
  of "tabs": m.cur.today.len >= 2
  of "address": m.cur.today.len >= 2 and a > 0
  of "pull": prefs.pull != 2 and l != nil and l.painted and not l.loading and ui.now - pulledAt > 5000
  of "split": m.cur.today.len >= 3 and m.splits.len == 0
  of "link": l != nil and l.painted and history.len >= 12
  of "film": prefs.follow and l != nil and l.media.playing
  of "article": l != nil and l.article and l.painted
  of "archive": m.archive.len > 0 and m.archive[0].auto
  of "bar": barsOpened >= 4
  of "notes": l != nil and l.article and history.len >= 25
  of "away": prefs.side and history.len >= 30 and not railNow
  of "sitesearch": barsOpened >= 7
  of "answers": barsOpened >= 11
  of "recent": m.cur.today.len >= 4 and history.len >= 40
  of "part": l != nil and l.painted and history.len >= 60
  of "contents": l != nil and l.article and l.long and history.len >= 35
  of "several": m.cur.today.len >= 7
  of "qr": l != nil and l.painted and history.len >= 70
  of "home": l != nil and l.painted and history.len >= 80
  of "bring": history.len >= 8 and prefs.logins
  of "letters": l != nil and l.painted and keysUsed >= 8
  of "drop": l != nil and l.painted and history.len >= 100
  of "devices": not prefs.syncOn and history.len >= 90
  else: false

proc said0(key: string) =
  if key notin prefs.tipsSaid:
    prefs.tipsSaid.add key
    prefsChanged()

proc tipsTend*(quiet: bool) =
  ## Checks from time to time if a tip can be shown. `quiet` = no panel open and no typing.
  if barOpen and not barWas: inc barsOpened
  barWas = barOpen
  if not prefs.tips or not prefs.met or tipNow >= 0 or not quiet or m.cur.private: return
  if ui.now - lookedAt0 < 3000 or ui.now < nextAt: return
  lookedAt0 = ui.now
  for i, t in Tips:
    if t.key in prefs.tipsSaid or not (if phoneNow: t.phone else: t.tablet): continue
    if due(t.key):
      tipNow = i
      tipAt = ui.now
      # shown once only
      said0(t.key)
      ui.redraw = true
      return

proc tipOpen*(): bool = tipNow >= 0

proc tipWaits*() =
  ## Something covers the place of the tip: show it later, for its full time.
  if tipNow >= 0: tipAt = ui.now

proc drawTip*(area: Rect) =
  ## Tip card at the bottom of the page. Closes by itself.
  if tipNow < 0: return
  if ui.now - tipAt > 14_000 or onTop != pnNone or barOpen:
    tipNow = -1
    nextAt = ui.now + Between
    ui.redraw = true
    return
  if ui.now < toastTill and toastText.len > 0:
    # a toast uses the same place, so wait until it is gone and then show the tip for its full time
    tipAt = ui.now
    wakeIn(toastTill - ui.now + 1)
    return
  wakeIn(14_050 - (ui.now - tipAt))
  let t = Tips[tipNow]
  let k = if prefs.motion: animated(1.0, 220, "qaws:tip" & $tipNow, start = 0) else: 1.0
  let w = min(dp(420), area.w - dp(24))
  let st = addr state(idOfLabel("qaws", "tipcard"))
  let h = max(dp(84), st.aux)
  let r = rect(area.x + (area.w - w) div 2, area.y + area.h - h - dp(14) + int((1 - k) * dpf(26)), w, h)
  beginFloating(r)
  notePlaced(r)
  floating(r, 20)
  let ir = rtl(rect(r.x + dp(16), r.y + dp(16), dp(38), dp(38)), r)
  roundRect(ir, dpf(12), withAlpha(pal.accent, if pal.dark: 70 else: 40))
  icon(t.glyph, ir.x + dp(19), ir.y + dp(19), dp(20), pal.accent)
  pushFrame(rect(r.x + dp(66), r.y + dp(13), w - dp(66 + 48), 0))
  let y0 = layoutY()
  label(t.title, bold = true)
  paragraph(tr(t.text), color = pal.soft)
  let used = layoutY() - y0 + dp(24)
  discard popFrame()
  if st.aux != used:
    st.aux = used
    ui.redraw = true
  if iconButton("tipx", "x", "Close", rtl(rect(r.x + w - dp(42), r.y + dp(8), dp(34), dp(34)), r), ink = pal.soft).clicked:
    tipNow = -1
    nextAt = ui.now + Between
  endFloating()

proc tipsPage*() =
  ## List of all tips for the settings page.
  for i, t in Tips:
    if not (if phoneNow: t.phone else: t.tablet): continue
    let r0 = layoutY()
    let q = place(0, 0, fill = true)
    let sid = idOfLabel("qaws:tiprow", t.key)
    let st = addr state(sid)
    let h = max(dp(64), st.aux)
    let r = rect(q.x, r0, q.w, h)
    let ir = rtl(rect(r.x + dp(2), r.y + dp(8), dp(40), dp(40)), r)
    roundRect(ir, dpf(12), withAlpha(pal.accent, if pal.dark: 70 else: 36))
    icon(t.glyph, ir.x + dp(20), ir.y + dp(20), dp(20), pal.accent)
    pushFrame(rect(r.x + dp(58), r.y + dp(4), r.w - dp(62), 0))
    let y0 = layoutY()
    label(t.title, bold = true)
    paragraph(tr(t.text), color = pal.soft)
    let used = layoutY() - y0 + dp(14)
    discard popFrame()
    discard place(0, h, fill = true)
    if st.aux != used:
      st.aux = used
      ui.redraw = true

proc drawSpaceName*(area: Rect) =
  ## Shows the name of the new space for a moment when the sidebar is hidden.
  const Stays = 1100
  let age = ui.now - spaceCame
  if spaceCame == 0 or age > Stays: return
  let t = if not prefs.motion: 1.0 elif age < 140: float(age) / 140 elif age > Stays - 200: float(Stays - age) / 200 else: 1.0
  wakeIn(if age < 140 or age > Stays - 200: 16 else: Stays - 199 - age)
  let st = style(bold = true, size = 1.12)
  let w = min(textWidth(m.cur.name, st) + dp(74), area.w - dp(20))
  let r = rect(area.x + (area.w - w) div 2, area.y + dp(16) - int((1 - t) * dpf(14)), w, dp(50))
  beginFade(int(255 * clamp(t, 0, 1)))
  shadow(r, dpf(25), 0.8)
  roundRect(r, dpf(25), pal.ground)
  let ir = rtl(rect(r.x + dp(18), r.y, dp(22), r.h), r)
  drawSpaceIcon(m.cur, ir.x + dp(11), r.y + r.h div 2, dp(20), pal.accent)
  say(r.x + dp(50), midY(r, st), m.cur.name, pal.ink, st, w = w - dp(66))
  endFade()

proc drawPull*(area: Rect) =
  ## Pull to refresh indicator: distance, and whether releasing will reload.
  let going = ui.now - pulledAt < 700
  if pull.by <= 0 and not going: return
  let far = dp(PullFar)
  let p = if going: 1.0 else: clamp(float(pull.by) / float(far), 0, 1.25)
  let s = dp(44)
  let y = area.y - s + int(float(s + dp(26)) * min(1.0, p) + float(max(0, pull.by - far)) * 0.12)
  let (cx, cy) = (float(area.x + area.w div 2), float(y + s div 2))
  pushClip(area)
  let r = rect(int(cx) - s div 2, y, s, s)
  let a = if going: clamp(float(700 - (ui.now - pulledAt)) / 200, 0, 1) else: 1.0
  beginFade(int(255 * a))
  shadow(r, float(s) / 2, 0.8)
  disc(cx, cy, float(s) / 2, if pull.go or going: pal.accent else: pal.card)
  let ink = if pull.go or going: pal.onAccent else: pal.accent
  if going:
    spin(int(cx), int(cy), dp(22), ink)
    wakeIn(16)
  else:
    let e = -PI / 2 + 1.7 * PI * min(1.0, p)
    arc(cx, cy, dpf(11), -PI / 2, e, dpf(2.4), ink)
    # arrow head
    disc(cx + cos(e) * dpf(11), cy + sin(e) * dpf(11), dpf(2.6), ink)
  endFade()
  popClip()
