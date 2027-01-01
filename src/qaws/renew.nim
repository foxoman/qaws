## In-app updates: checks GitHub releases once a day, then downloads the APK and opens the Android installer when the
## user wants it. Only the request itself is sent. Store builds use -d:qawsStore, which removes this code.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[json, jsonutils, strutils]
import retroui, retroui/[jobs, system, device, allow]
import model, omni, engine, state, look, acts, getlist, setlist, versions, contacts

const
  fromStore* = defined(qawsStore)   ## build for an app store
  Where = when defined(qawsLog): "http://10.0.2.2:8080/update.json" else: Home & "/releases/latest/download/update.json"
  Mine = when defined(arm64) or defined(aarch64): "arm64-v8a" elif defined(amd64): "x86_64" elif defined(arm): "armeabi-v7a" else: ""

type
  RenewState* = enum rsNone, rsLooking, rsNewest, rsFound, rsComing, rsReady, rsFailed

var
  renewing* = rsNone
  newer*: Newer
  renewGot*: int64
  renewWhy* = ""
  packed0 = ""                      # path of the downloaded APK
  lookedFor = -10_000_000

proc openRenew*() =
  setTab = 5
  onTop = pnSettings

proc lookForNewer*(asked = false) =
  ## Checks for an update. `asked` = started by the user, so always show the result.
  if fromStore or renewing in {rsLooking, rsComing, rsReady}: return
  renewing = rsLooking
  lookedFor = ui.now
  contacted("renew")
  var j: Job[HttpResponse]
  j = fetch(Where, timeoutSec = 20, onDone = proc () =
    let a = j.value
    var n: Newer
    try:
      if a.status == 200 and a.body.len < 1_000_000: n = readNewer(a.body, Mine, Home, anywhere = defined(qawsLog))
    except CatchableError: discard
    if a.status in [200, 404]:
      prefs.renewAt = nowSec()
      prefsChanged()
    if n.url.len > 0 and isNewer(n.version, Version):
      newer = n
      renewing = rsFound
      prefs.renewOf = $n.toJson
      # notify once per version, after that only a dot on the settings button
      if asked or prefs.renewSaid != n.version:
        prefs.renewSaid = n.version
        prefsChanged()
        if not asked: tell2("Qaws " & n.version & " " & tr("is available"), openRenew, "Show")
      else: prefsChanged()
    else:
      renewing = if a.status in [200, 404]: rsNewest else: rsFailed
      renewWhy = if a.status in [200, 404]: "" else: tr("GitHub could not be reached. Try again later.")
    ui.redraw = true)

proc renewTend*() =
  ## Daily check, some time after the start.
  if fromStore or not prefs.renew or ui.now < 20_000 or ui.now - lookedFor < 3_600_000 or ui.paused: return
  if nowSec() - prefs.renewAt < 86_400: return
  lookForNewer()

proc bring() =
  ## Downloads the APK, resuming a partial file, then opens the installer.
  renewing = rsComing
  renewGot = 0
  prefs.renewOn = nowSec()
  prefsChanged()
  ask("renew.get", newer.url, newer.sum, $newer.size)

proc renewBack*() =
  ## Back from the Android page for "install unknown apps": continue if it is allowed now.
  if renewing == rsReady and nowSec() - prefs.renewOn < 300: ask("renew.again", packed0)

proc renewTold*(j: JsonNode) =
  case j{"state"}.getStr
  of "going":
    renewing = rsComing
    renewGot = j{"got"}.getBiggestInt
  of "ready":
    renewing = rsReady
    packed0 = j{"path"}.getStr
    ask("renew.install", packed0)
  of "asked":
    # the installer has it, the rest is up to the user
    prefs.renewOn = 0
    prefsChanged()
  of "stopped":
    renewing = rsFound
    prefs.renewOn = 0
    prefsChanged()
  else:
    renewing = rsFailed
    let w = j{"why"}.getStr
    renewWhy = if w == "otherkey": tr("The file has a different signature, so it was deleted.")
               elif w == "older": tr("The file is older than this version of Qaws, so it was deleted.")
               elif w == "damaged": tr("The download was damaged. Try again.") else: tr("The download did not finish. Try again to resume it.")
    troubles.add "renew: " & w
  ui.redraw = true

proc renewCard*() =
  ## Update section in the settings.
  if fromStore: return
  case renewing
  of rsFound, rsComing, rsReady:
    tableGroup "":
      let r = place(0, dp(58), fill = true)
      let ir = rtl(rect(r.x + dp(14), r.y + dp(9), dp(40), dp(40)), r)
      drawMark(float(ir.x) + dpf(20), float(ir.y) + dpf(20), dpf(36), pal.accent)
      say(r.x + dp(68), r.y + dp(10), "Qaws " & newer.version, pal.ink, style(bold = true, size = 1.08), w = r.w - dp(80))
      say(r.x + dp(68), r.y + dp(32), tr("Installed:") & " " & Version & "   " & sizeWords(newer.size), pal.soft, style(size = 0.86), w = r.w - dp(80))
    if newer.notes.len > 0: paragraph(newer.notes, color = pal.soft)
    if renewing == rsComing:
      let r = place(0, dp(30), fill = true)
      roundRect(rect(r.x, r.y + dp(4), r.w, dp(6)), dpf(3), onGround(24))
      let p = if newer.size > 0: float(renewGot) / float(newer.size) else: 0.0
      roundRect(rtl(rect(r.x, r.y + dp(4), int(float(r.w) * clamp(p, 0, 1)), dp(6)), rect(r.x, r.y, r.w, dp(6))), dpf(3), pal.accent)
      say(r.x, r.y + dp(14), sizeWords(renewGot) & " / " & sizeWords(newer.size), pal.soft, style(size = 0.84), w = r.w)
      row([-1]):
        if button("Stop", h = dp(46)): ask("renew.stop")
    elif renewing == rsReady:
      row([-1]):
        if button("Install", accent = true, h = dp(46)): ask("renew.install", packed0)
      paragraph("Android asks for confirmation, then replaces this version. Your tabs and sign-ins are kept.", color = pal.soft)
    else:
      row([-1, -1]):
        if button("Download and Install", accent = true, h = dp(46)): bring()
        if button("What's New", h = dp(46)): newTab(if newer.page.startsWith(Home): newer.page else: Home & "/releases")
    space(dp(6))
  else: discard

proc renewWords*(): string =
  case renewing
  of rsLooking: tr("Checking...")
  of rsNewest: tr("Up to date")
  of rsFailed: tr("Could not check")
  of rsFound, rsComing, rsReady: newer.version & " " & tr("is available")
  of rsNone: Version

proc renewed*() =
  ## First start after an update: show it once. A pending update is resumed, because some devices close the app when the
  ## install permission is granted.
  if prefs.lastVersion == Version:
    if fromStore or prefs.renewOf.len == 0: return
    try: newer.fromJson(parseJson(prefs.renewOf), Joptions(allowMissingKeys: true, allowExtraKeys: true))
    except CatchableError: newer = Newer()
    if newer.url.len > 0 and isNewer(newer.version, Version):
      renewing = rsFound
      if nowSec() - prefs.renewOn < 300:
        openRenew()
        bring()
    return
  let was = prefs.lastVersion
  prefs.lastVersion = Version
  prefs.renewOf = ""
  prefs.renewOn = 0
  # Migration: ten minutes was the old default, now it depends on the memory. A custom value is kept.
  if was.len > 0 and isNewer("1.4.1", was) and prefs.sleep == 10: prefs.sleep = -1
  prefsChanged()
  if was.len > 0 and prefs.met: tell2(tr("Qaws was updated to") & " " & Version, proc () = newTab(Home & "/blob/main/CHANGELOG.md"), "What's New")
