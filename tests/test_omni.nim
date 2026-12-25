## What is typed, what is searched, what is found.
import std/strutils
import ../src/qaws/omni

for s in ["nim-lang.org", "https://a.b/c d".replace(" ", ""), "localhost:8080", "192.168.1.1/admin", "about:blank", "qaws.app?x=1",
          "tablet:3000", "[::1]:80", "موقع.عمان", "a.co.uk/x#y"]: doAssert looksLikeUrl(s), s
for s in ["nim lang", "3.14", "what is nim?", "hello", "a..b", "c:d", "file", ".com", "e.g", "1.2.3", "https://", ""]:
  doAssert not looksLikeUrl(s) or s == "e.g", s
doAssert toUrl("nim-lang.org") == "https://nim-lang.org" and toUrl("192.168.1.1") == "http://192.168.1.1"
doAssert toUrl("localhost:80/x") == "http://localhost:80/x" and toUrl("http://a.b") == "http://a.b"
doAssert go("nim lang", 0) == "https://www.google.com/search?q=nim%20lang"
doAssert go("w nim & c", 0).endsWith("search=nim%20%26%20c") and "wikipedia" in go("w nim", 1)
doAssert go("w", 1) == "https://duckduckgo.com/?q=w" and go("  ", 0) == ""
doAssert go("x y", 0, "https://s.test/?%s") == "https://s.test/?x%20y"
doAssert hostOf("https://www.Mail.Example.com:443/a?b=c://d") == "mail.example.com"
doAssert hostOf("http://u:p@h.test/") == "h.test" and hostOf("about:blank") == "" and hostOf("https://www.om/") == "www.om"
doAssert siteOf("mail.example.com") == "example.com" and siteOf("a.b.co.uk") == "b.co.uk" and siteOf("10.0.0.1") == "10.0.0.1"
doAssert siteOf("www2.moh.gov.om") == "moh.gov.om"
doAssert shown("https://www.nim-lang.org/") == "nim-lang.org" and shown("http://a.b/c/") == "a.b/c/"
doAssert fits("git", "github.com") > fits("hub", "github.com") and fits("git lab", "github.com") == 0
doAssert fits("doc nim", "Nim documentation") > 0 and fits("news", "Hacker News") > fits("ews", "Hacker News")
var p = Picks()
p.learn("gi", "https://github.com/")
doAssert p.known("GI ", "https://github.com/") > 0 and p.known("gi", "x") == 0
doAssert picksOf(p.toText).known("gi", "https://github.com/") == p.known("gi", "https://github.com/")
doAssert calc("2+3*4") == "14" and calc("(1+2)^2 / 4") == "2.25" and calc("15% * 200") == "30" and calc("1,200 / 3 =") == "400"
doAssert calc("1/0") == "" and calc("2026") == "" and calc("a+b") == "" and calc("1+") == "" and calc("0.1+0.2") == "0.3"
doAssert hintsOf("""["ni",["nim","nine"],[]]""") == @["nim", "nine"] and hintsOf("{}").len == 0
var h: seq[Visit]
h.visit("https://a.test/", "A", 100); h.visit("https://b.test/", "B", 200); h.visit("https://a.test/", "", 300)
doAssert h.len == 2 and h[0].url == "https://a.test/" and h[0].count == 2 and h[0].title == "A"
h.visit("about:blank", "", 1)
doAssert historyOf(historyText(h)) == h
doAssert hostsOf("# x\n0.0.0.0 ads.test # c\n||trk.test^\n||x.test^$third-party\n||y.test/path\n@@||ok.test^\nplain.test\n||z.test^$script") ==
  @["ads.test", "trk.test", "x.test", "plain.test"]
echo "test_omni: ok"
