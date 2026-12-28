## What a site is told of the browser it is seen in.  nim r tests/test_names.nim
import std/[json, strutils]
import ../src/qaws/names

const day = 86_400'i64
const start = 1_788_825_600'i64                          # 8 September 2026
doAssert chromeNow(0) == 153 and chromeNow(start) == 153 and chromeNow(start + 20 * day) == 153
doAssert chromeNow(start + 21 * day) == 154
doAssert chromeNow(1_798_416_000) == 160                 # 28 December 2026
doAssert chromeNow(start + 40_000 * day) == 257          # (it stops)

let now = 1_798_416_000'i64
doAssert seenText(SeenOwn, now, "162.0.2", "x", false) == ""
doAssert "Windows NT 10.0" in seenText(SeenChrome, now, "162.0.2", "", false) and "Chrome/160.0.0.0" in seenText(SeenChrome, now, "162.0.2", "", false)
doAssert "Edg/160" in seenText(SeenEdge, now, "", "", false)
doAssert " Mobile" in seenText(SeenChromePhone, now, "", "", true) and " Mobile" notin seenText(SeenChromePhone, now, "", "", false)
doAssert seenText(SeenFirefox, now, "163.0.1", "", false).endsWith("rv:163.0) Gecko/20100101 Firefox/163.0")
doAssert seenText(SeenWords, now, "", "  My\nown ", false) == "My own"
for who in 1 .. 6: doAssert seenText(who, now, "162.0", "", true).startsWith("Mozilla/5.0 (")
doAssert SeenNames.len == SeenWords + 1

var l: seq[SeenBy]
l.setSeen("bank.om", SeenChrome, SeenOwn)
doAssert l.seenAs("www.bank.om", SeenOwn) == SeenChrome and l.seenAs("bank.om", SeenOwn) == SeenChrome
doAssert l.seenAs("mybank.om", SeenOwn) == SeenOwn and l.seenAs("", SeenOwn) == SeenOwn
l.setSeen("pay.bank.om", SeenOwn, SeenOwn)                # (a part of a site told something else)
doAssert l.len == 2 and l.seenAs("pay.bank.om", SeenOwn) == SeenOwn and l.seenAs("x.bank.om", SeenOwn) == SeenChrome
l.setSeen("bank.om", SeenOwn, SeenOwn)
l.setSeen("pay.bank.om", SeenOwn, SeenOwn)
doAssert l.len == 0, "nothing is kept for a site that is told what all are"
l.setSeen("bank.om", SeenOwn, SeenChrome)                 # (every site another, this one Qaws itself)
doAssert l.seenAs("bank.om", SeenChrome) == SeenOwn and l.seenAs("else.om", SeenChrome) == SeenChrome

# (null, and not nothing at all: they are written into what the engine is sent)
for s in [seenText(SeenSafari, now, "", "", false), "", "Chrome/"]: doAssert $(%*{"hints": hints(s)}) == """{"hints":null}"""
let h = hints(seenText(SeenEdge, now, "", "", false))
doAssert "\"Microsoft Edge\";v=\"160\"" in h["sec-ch-ua"].getStr and h["sec-ch-ua-mobile"].getStr == "?0" and h["sec-ch-ua-platform"].getStr == "\"Windows\""
doAssert hints(seenText(SeenChromePhone, now, "", "", true))["sec-ch-ua-mobile"].getStr == "?1"
doAssert computer(SeenChrome) and not computer(SeenChromePhone) and not computer(SeenOwn)
echo "names: ok"
