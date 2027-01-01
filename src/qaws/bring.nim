## Imports passwords from the CSV file exported by Chrome, Edge, Firefox or a password manager (passfile.nim). Shows a
## summary before saving, and can delete the CSV afterwards because it is not encrypted.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/json
import retroui, retroui/[system, device]
import model, engine, state, look, acts, cards, passfile

var
  waits = false                     # file picker open, or reading the file
  got: Bringing
  had: seq[bool]                    # already saved, by site and username
  fresh, other = 0                  # new logins, and existing ones with a different password
  gotName = ""
  goes = false                      # the file can be deleted
  over = false
  wipe = true
  into = false                      # saving

proc shut() =
  bringOn = false
  waits = false
  into = false
  got = Bringing()
  gotName = ""
  ask("bring.drop")

proc counted() =
  ## Finds entries that are already saved.
  (fresh, other) = (0, 0)
  let now = try: parseJson(ask("logins")) except CatchableError: newJArray()
  var l: seq[tuple[site, user, pass: string]]
  for o in now: l.add (o{"origin"}.getStr, o{"user"}.getStr, o{"pass"}.getStr)
  (fresh, other) = compared(got.list, l)

proc onBrought*(event: string; j: JsonNode) =
  ## Result from the Java side.
  if event == "brought":
    waits = false
    if not j{"ok"}.getBool:
      case j{"why"}.getStr
      of "none": tell2("There is no app to choose a file with")
      of "large": tell2("This file is too large")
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
      tell2("The passwords could not be saved")
      return
    let n = j{"added"}.getInt + j{"changed"}.getInt
    loginsChanged = true
    if j{"left"}.getBool: tell2(tr("Passwords saved:") & " " & $n & ". " & tr("The file could not be deleted. Delete it yourself"))
    else: tell2(tr("Passwords saved:") & " " & $n, proc () = act(acPasswords), "Show")

proc drawBring*() =
  ## called once per frame, with the other cards
  if not bringOn: return
  card("bring", "Import Passwords", 480, bringOn):
    template wide(): int = cardW - dp(40)
    if into:
      spin(cardR.x + cardR.w div 2, place(0, dp(90), fill = true).y + dp(45), dp(28), pal.accent)
    elif got.list.len > 0:
      label(tr("Passwords in the file:") & " " & $got.list.len, size = 1.2, bold = true)
      if gotName.len > 0: label(gotName, color = pal.soft)
      space(dp(4))
      if fresh < got.list.len:
        paragraph(tr("New:") & " " & $fresh & (if other > 0: ".  " & tr("Different from the saved ones:") & " " & $other else: "") & ".", color = pal.soft)
      if got.apps > 0: paragraph(tr("Skipped (apps, not sites):") & " " & $got.apps & ".", color = pal.soft)
      space(dp(4))
      if other > 0: discard tableSwitch(tr("Replace the Saved Ones That Differ"), over)
      if goes: discard tableSwitch(tr("Delete the File After the Import"), wipe, subtitle = tr("Anyone who opens it can read all passwords."))
      else: paragraph("Delete the file yourself afterwards. Anyone who opens it can read all passwords.", color = pal.soft)
      space(dp(8))
      let n = fresh + (if over: other else: 0)
      if button(if n > 0: "Import" else: "Nothing New, Delete the File", isDefault = true, accent = true, w = wide(), h = dp(46), enabled = n > 0 or (goes and wipe)):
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
        paragraph(if got.known: "There are no website passwords in this file." else: "This is not a password file. It should be a CSV file exported by a browser or a password manager.", color = badColor())
        space(dp(6))
      paragraph("Export the passwords in the other browser, then choose the file here. Nothing leaves this device.")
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
