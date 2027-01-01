## The list of servers Qaws contacts is complete, and the text of a problem report.
##   nim r tests/test_contacts.nim
import std/[os, strutils, sequtils, uri, sets, unicode]
import ../src/qaws/[contacts, words]

proc arabicOf(s: string): string =
  for (en, ar) in Arabic:
    if en == s: return ar

let root = currentSourcePath().parentDir / ".."

# ---- every server in the code that is used for a request is on the page ----
# files with requests, and the lines that hold addresses for them
var hosts: HashSet[string]
for f in ["acts.nim", "answers.nim", "bar.nim", "model.nim", "pages.nim", "panels.nim", "renew.nim", "devices.nim"]:
  for l in lines(root / "src" / "qaws" / f):
    if "newTab(" in l and "lens" notin l: continue                 # opened as a page, by the user
    if "qawsLog" in l or "Site2(" in l or "docs.new" in l or ".new\"" in l or "##" in l: continue
    if "Helpers" in l or "chatgpt.com" in l or "google.com/search" in l or "github.com/new" in l or "duckduckgo" in l: continue
    var at = 0
    while true:
      at = l.find("\"http", at)
      if at < 0: break
      let e = l.find('"', at + 1)
      if e < 0: break
      let h = parseUri(l[at + 1 ..< e]).hostname
      if '.' in h and "example" notin h: hosts.incl h
      at = e + 1
doAssert hosts.len >= 8, $hosts
for h in hosts: doAssert h in Known or Contacts.anyIt(it.host == h), h & " is not in contacts.nim"

# ---- the rows ----
var keys: HashSet[string]
for c in Contacts:
  doAssert not keys.containsOrIncl(c.key), c.key
  for s in [c.title, c.about]: doAssert arabicOf(s).len > 0, "no Arabic text: " & s
  doAssert c.about.endsWith(".") and c.about.len <= 170, c.about
# a request in the code is counted under a key that exists
for f in walkFiles(root / "src" / "qaws" / "*.nim"):
  for l in lines(f):
    let i = l.find("contacted(\"")
    if i < 0 or l.strip.startsWith("proc"): continue
    let k = l[i + 11 ..< l.find('"', i + 11)]
    doAssert k in keys, k & " in " & f.extractFilename

# ---- addresses are removed from error text ----
doAssert noAddresses("could not load https://bank.test/a?b=1 twice") == "could not load [address] twice"
doAssert noAddresses("x(\"http://a.test/q\"), y") == "x(\"[address]\"), y"
doAssert noAddresses("moz-extension://1-2/a and content://x/y") == "[address] and [address]"
doAssert noAddresses("java.lang.Error: org.mozilla.X at 5:30") == "java.lang.Error: org.mozilla.X at 5:30"
doAssert noAddresses("open: /storage/emulated/0/Download/tax.pdf failed") == "open: [file] failed"
doAssert noAddresses("://") == "://" and noAddresses("") == "" and noAddresses("a  b") == "a  b"

# ---- the report ----
const Home = "https://github.com/foxoman/qaws"
proc query(u, name: string): string =
  for (k, v) in decodeQuery(parseUri(u).query):
    if k == name: return v
let small = Problem(what: "The picture stays black\nI pressed Play & waited", site: "https://film.test/?a=1&b=2", device: "Tablet, Android 12", facts: "Qaws 1.10.0\nEngine: 162")
let (u, short) = issueUrl(small, Home)
doAssert u.startsWith(Home & "/issues/new?template=problem.yml&") and not short
doAssert query(u, "title") == "The picture stays black" and query(u, "what") == small.what and query(u, "site") == small.site
doAssert query(u, "facts") == small.facts and query(u, "device") == small.device
# the form has these fields
let form = readFile(root / ".github" / "ISSUE_TEMPLATE" / "problem.yml")
for f in ["what", "site", "device", "facts"]: doAssert ("id: " & f) in form, f
# long texts are shortened at a whole letter, and the address stays short enough for GitHub
for (w, f) in [("word ".repeat(3000), "line\n".repeat(4000)), ("قوس ".repeat(3000), "x".repeat(50_000)), ("a", "ب".repeat(9000)), ("", "")]:
  let (long, cut0) = issueUrl(Problem(what: w, site: "https://a.test/" & "ق".repeat(900), device: "D", facts: f), Home)
  doAssert encodeUrl(long, usePlus = false).len <= IssueMost, $encodeUrl(long, usePlus = false).len
  doAssert cut0 or f.len == 0
  doAssert validateUtf8(query(long, "what")) < 0 and validateUtf8(query(long, "facts")) < 0
doAssert cut("قوس", 3) == "ق" and cut("abc", 10) == "abc" and cut("abc", 0) == ""
doAssert mailUrl(small, "a@b.test").startsWith("mailto:a@b.test?subject=Qaws%3A%20The%20picture") and "%26" in mailUrl(small, "a@b.test")
doAssert small.whole.contains("Site: https://film.test/") and Problem(what: "x", device: "D").whole == "x\n\nDevice: D\n"
echo "contacts: ok, ", hosts.len, " servers in the code"
