## "Bring Passwords": those kept in Chrome, Edge, Firefox or a password app, by the file each of them writes
## (passfile.nim). How many there are is said before anything is kept; and the file, which anybody can read, is
## deleted after it where the person leaves that on.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/json
import retroui, retroui/[system, device]
import model, engine, state, look, acts, cards, passfile

var
  waits = false                     # (the system's files are open, or the file is being read)
  got: Bringing
  had: seq[bool]                    # (which of them are here already, by site and name)
  fresh, other = 0                  # (new ones; here with another password)
  gotName = ""
  goes = false                      # (the file can be deleted from here)
  over = false
  wipe = true
  into = false                      # (being kept)

proc shut() =
  bringOn = false
  waits = false
  into = false
  got = Bringing()
  gotName = ""
  ask("bring.drop")

proc counted() =
  ## What of the file is here already.
  (fresh, other) = (0, 0)
  let now = try: parseJson(ask("logins")) except CatchableError: newJArray()
  var l: seq[tuple[site, user, pass: string]]
  for o in now: l.add (o{"origin"}.getStr, o{"user"}.getStr, o{"pass"}.getStr)
  (fresh, other) = compared(got.list, l)

proc onBrought*(event: string; j: JsonNode) =
  ## What the device's side says of it.
  if event == "brought":
    waits = false
    if not j{"ok"}.getBool:
      case j{"why"}.getStr
      of "none": tell2("There is no app here to pick a file with")
      of "large": tell2("This file is too large for passwords")
      of "unread": tell2("This file could not be read")
      else: discard
      return
    if not bringOn:
      ask("bring.drop")
      return
    got = loginsOf(ask("bring.text"))
    gotName = j{"name"}.getStr
    goes = j{"goes"}.getBool
    (over, wipe) = (false, true)
    if got.list.len > 0: counted()
  else:
    shut()
    if not j{"ok"}.getBool:
      tell2("They could not be kept on this device")
      return
    let n = j{"added"}.getInt + j{"changed"}.getInt
    loginsChanged = true
    if j{"left"}.getBool: tell2(tr("Passwords kept:") & " " & $n & ". " & tr("The file could not be deleted: delete it yourself"))
    else: tell2(tr("Passwords kept:") & " " & $n, proc () = act(acPasswords), "Show")

proc drawBring*() =
  ## (once a frame, with the other cards)
  if not bringOn: return
  card("bring", "Bring Passwords", 480, bringOn):
    template wide(): int = cardW - dp(40)
    if into:
      spin(cardR.x + cardR.w div 2, place(0, dp(90), fill = true).y + dp(45), dp(28), pal.accent)
    elif got.list.len > 0:
      label(tr("Passwords in the file:") & " " & $got.list.len, size = 1.2, bold = true)
      if gotName.len > 0: label(gotName, color = pal.soft)
      space(dp(4))
      if fresh < got.list.len:
        paragraph(tr("New here:") & " " & $fresh & (if other > 0: ".  " & tr("Here with another password:") & " " & $other else: "") & ".", color = pal.soft)
      if got.apps > 0: paragraph(tr("Of apps, not of sites, and so left out:") & " " & $got.apps & ".", color = pal.soft)
      space(dp(4))
      if other > 0: discard tableSwitch(tr("Take the File's Where They Differ"), over)
      if goes: discard tableSwitch(tr("Delete the File Afterwards"), wipe, subtitle = tr("Whoever opens it can read them all."))
      else: paragraph("Delete the file yourself afterwards: whoever opens it can read every password.", color = pal.soft)
      space(dp(8))
      let n = fresh + (if over: other else: 0)
      if button(if n > 0: "Keep Them in Qaws" else: "Nothing New: Delete the File", isDefault = true, accent = true, w = wide(), h = dp(46), enabled = n > 0 or (goes and wipe)):
        into = true
        var l = newJArray()
        for x in got.list: l.add %*{"origin": x.origin, "user": x.user, "pass": x.pass, "realm": x.realm, "form": x.form}
        ask("logins.bring", $(%*{"list": l, "over": over, "delete": goes and wipe}))
        got = Bringing()
      if button("Another File...", w = wide(), h = dp(44)):
        got = Bringing()
        waits = true
        ask("bring.pick")
    else:
      if gotName.len > 0:
        paragraph(if got.known: "There are no passwords of sites in this file." else: "This is not a file of passwords. It is a table (CSV), with a line for each.", color = badColor())
        space(dp(6))
      paragraph("The other browser writes them into a file, and Qaws reads it. Nothing leaves this device.")
      space(dp(4))
      for (name, how) in [("Chrome", "Settings, Google Password Manager, Settings, Export Passwords. Save the file to Downloads."),
                          ("Firefox", "On a computer: Passwords in the menu, the three dots, Export Passwords. Then move the file to this device."),
                          ("Password apps", "Export in their settings, as CSV.")]:
        label(name, bold = true)
        paragraph(how, color = pal.soft)
        space(dp(4))
      space(dp(4))
      if button("Choose the File...", isDefault = true, accent = true, w = wide(), h = dp(46), enabled = not waits):
        waits = true
        ask("bring.pick")
  if not bringOn: shut()
