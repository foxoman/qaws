## Servers that Qaws or its engine contacts, apart from the sites the user opens. Shown in Settings, Privacy, Qaws
## Connections. tests/test_contacts.nim fails if the code contacts a server that is not in this list. Also prepares the
## text of a problem report.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, uri, unicode, tables]

type
  ContactWhen* = enum cwItself = "On Its Own", cwUse = "When You Use It"
  Contact* = object
    key*, title*: string             ## the title is a setting name if `setting` is true
    host*: string                    ## server, "" = depends on the settings
    about*: string                   ## when, and what is sent
    at*: ContactWhen
    setting*: bool                   ## the row opens the setting with this title

const Contacts*: seq[Contact] = @[
  Contact(key: "renew", title: "Check for Updates", host: "github.com", at: cwItself, setting: true,
    about: "Once a day. Asks for the newest version of Qaws and sends nothing about you."),
  Contact(key: "safe", title: "Warn About Dangerous Sites", host: "safebrowsing.googleapis.com", at: cwItself, setting: true,
    about: "The engine downloads Google's lists of dangerous sites. If an address could be on a list, it sends the first part of its hash, never the address."),
  Contact(key: "engine", title: "Engine Lists", host: "firefox.settings.services.mozilla.com, cdn.mozilla.net", at: cwItself,
    about: "The engine downloads Mozilla's lists of revoked certificates, blocked add-ons and trackers. It sends nothing about the pages you open."),
  Contact(key: "live", title: "Live Folders", at: cwItself,
    about: "Every 30 minutes, the sites your live folders follow. Delete a folder to stop it."),
  Contact(key: "sync", title: "Tabs on Your Other Devices", at: cwItself, setting: true,
    about: "Every two minutes while Qaws is open, your own folder or server. The file is encrypted, its owner cannot read it."),
  Contact(key: "doh", title: "Secure DNS", at: cwItself, setting: true,
    about: "The DNS service you chose gets the names of the sites you open."),
  Contact(key: "hints", title: "Search Suggestions", at: cwUse, setting: true,
    about: "Your search engine gets what you type in the command bar, letter by letter. Never in a private space."),
  Contact(key: "ahead", title: "Preconnect to Links", at: cwUse, setting: true,
    about: "Connects to a site before you open it: links on the page, and the most likely result while you type."),
  Contact(key: "rates", title: "Exchange Rates", host: "cdn.jsdelivr.net", at: cwUse,
    about: "When you type an amount of money in the command bar, twice a day at most. The amount is not sent."),
  Contact(key: "ask", title: "Ask About This Page", at: cwUse,
    about: "The assistant you chose gets the address of the page or the text you selected, and your question."),
  Contact(key: "addons", title: "Add-on Store", host: "addons.mozilla.org", at: cwUse,
    about: "When you install or update an add-on. Sends the name of the add-on."),
  Contact(key: "portal", title: "Connection Check", host: "detectportal.firefox.com", at: cwUse,
    about: "When a page does not open, to find out if the Wi-Fi asks you to sign in."),
  Contact(key: "list", title: "Update Block List", host: "raw.githubusercontent.com", at: cwUse, setting: true,
    about: "Only when you tap it or change the lists. Downloads the block list and the lists you added."),
  Contact(key: "translate", title: "Page Translation", host: "firefox-settings-attachments.cdn.mozilla.net", at: cwUse,
    about: "Once per language, downloads the language file. The page is translated on this device."),
  Contact(key: "lens", title: "Search for This Image", host: "lens.google.com", at: cwUse,
    about: "When you tap it, Google gets the address of the image."),
  Contact(key: "voice", title: "Voice Search", host: "", at: cwUse,
    about: "The speech service of your device gets your voice, on most devices from Google."),
  Contact(key: "drm", title: "DRM Video", host: "www.googleapis.com", at: cwUse, setting: true,
    about: "Before the first protected film, Android asks Google for a certificate of this device.")]

const Known* = ["cdn.jsdelivr.net", "latest.currency-api.pages.dev", "detectportal.firefox.com", "raw.githubusercontent.com", "github.com",
  "api.github.com", "gitlab.com", "lens.google.com", "adguardteam.github.io", "small.oisd.nl", "malware-filter.gitlab.io"]
  ## Servers in the code that belong to a row above: fallbacks, live folders and optional lists.

var requests*: CountTable[string]      ## requests of the app since it was started, by key

proc contacted*(key: string) = requests.inc key
  ## Counts a request of the app. Call it where the request starts.

# ---- report a problem ----------------------------------------------------------------------------------

proc noAddresses*(s: string): string =
  ## Removes web addresses and file paths of the user from error text.
  for w in s.split(' '):
    if result.len > 0: result.add ' '
    let i = w.find("://")
    if i > 0 and w[max(0, i - 1)] in Letters:
      var a = i
      while a > 0 and w[a - 1] in Letters + Digits + {'-', '+', '.'}: dec a
      var z = i
      while z < w.len and w[z] notin {'"', '\'', ')', ']', '>', ',', ';', '\n', '\t'}: inc z
      result.add w[0 ..< a] & "[address]" & noAddresses(w[z .. ^1])
    else:
      # files of the user, their names can be private
      let f = max(w.find("/storage/"), w.find("/sdcard/"))
      result.add if f >= 0: w[0 ..< f] & "[file]" else: w

proc cut*(s: string; most: int): string =
  ## The start of `s` with at most `most` bytes, without half a letter at the end.
  if s.len <= most: return s
  var n = max(0, most)
  while n > 0 and (ord(s[n]) and 0xC0) == 0x80: dec n
  s[0 ..< n]

proc enc(s: string): string = encodeUrl(s, usePlus = false)

proc weight(s: string): int =
  ## Length of `s` in the address of GitHub's sign-in page, which contains the address of the form, encoded twice.
  s.enc.enc.len

proc fitted(s: string; room: int): string =
  ## The start of `s` with a weight of at most `room`.
  var used = 0
  for r in s.runes:
    let e = weight($r)
    if used + e > room: return
    used += e
    result.add r

type Problem* = object
  what*, site*, device*, facts*: string

proc title*(r: Problem): string =
  let l = r.what.strip.splitLines
  result = if l.len > 0: l[0].strip else: ""
  if result.runeLen > 70: result = result.runeSubStr(0, 67).strip & "..."

proc whole*(r: Problem): string =
  ## The report as text, for the clipboard or an e-mail.
  result = r.what.strip & "\n"
  if r.site.len > 0: result.add "\nSite: " & r.site
  result.add "\nDevice: " & r.device & "\n"
  if r.facts.len > 0: result.add "\n" & r.facts.strip & "\n"

const IssueMost* = 6300
  ## Measured on GitHub: signed out, a longer address is dropped and the form opens empty after the sign-in.

proc issueUrl*(r: Problem; home: string): tuple[url: string; short: bool] =
  ## GitHub's form for a bug report with the fields filled in. `short` = not everything fitted, the rest belongs on the
  ## clipboard. The field names are the ids in .github/ISSUE_TEMPLATE/problem.yml.
  const Note = "\n[shortened, the full text is on the clipboard]"
  result.url = home & "/issues/new?template=problem.yml&title=" & enc(r.title)
  template field(name, text: string; most: int) =
    if text.len > 0:
      let room = min(most, IssueMost - enc(result.url).len - name.len - 6)
      if weight(text) <= room: result.url.add "&" & name & "=" & enc(text)
      else:
        result.short = true
        if room > weight(Note) + 40: result.url.add "&" & name & "=" & enc(fitted(text, room - weight(Note)) & Note)
  field("site", r.site, 700)
  field("device", r.device, 300)
  field("what", r.what.strip, 3200)
  field("facts", r.facts.strip, IssueMost)

proc mailUrl*(r: Problem; to: string): string =
  "mailto:" & to & "?subject=" & enc("Qaws: " & r.title) & "&body=" & enc(cut(r.whole, 20_000))
