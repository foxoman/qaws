## What the command bar answers by itself.
import std/[strutils, tables]
import ../src/qaws/[answers, omni]

doAssert converted("5 km in miles") == "3.1069 mi" and converted("5km to mi") == "3.1069 mi", converted("5 km in miles")
doAssert converted("72 f") == "22.2 °C" and converted("100 c in f") == "212 °F" and converted("0 k in c").startsWith("-273.")
doAssert converted("1 gb in mb") == "1,000 MB" and converted("3 hours in minutes") == "180 min"
doAssert converted("٥ كم بالميل") == "3.1069 mi", converted("٥ كم بالميل")
doAssert converted("5 كم") == "3.1069 mi" and converted("10 كغ إلى رطل") == "22.0462 lb"
doAssert converted("5 m") == "" and converted("5 apples") == "" and converted("km") == "" and converted("5 km in kg") == ""
doAssert converted("120 km/h in mph") == "74.5645 mph" and converted("2026") == ""
doAssert converted("1500 sq ft in m2") == "139.3546 m²", converted("1500 sq ft in m2")
let rates = ratesOf("""{"date":"2026-12-27","usd":{"omr":0.3845,"eur":0.9,"inr":85.0,"xx":1,"aed":3.6725}}""")
doAssert rates.len == 5 and changedMoney(moneyIn("100 usd in omr"), rates) == "38.45 OMR"
doAssert changedMoney(moneyIn("100 دولار"), rates) == "38.45 OMR" and changedMoney(moneyIn("$100"), rates) == "38.45 OMR"
doAssert changedMoney(moneyIn("10 omr"), rates) == "26.01 USD", changedMoney(moneyIn("10 omr"), rates)
doAssert changedMoney(moneyIn("50 ريال عماني إلى درهم"), rates) == "477.57 AED", changedMoney(moneyIn("50 ريال عماني إلى درهم"), rates)
doAssert changedMoney(moneyIn("5 gbp"), rates) == "" and not moneyIn("5 km").ok and not moneyIn("usd").ok
doAssert latinDigits("١٢٫٥") == "12.5" and neat(1234567.0) == "1,234,567" and neat(-1234.5) == "-1,234.5" and neat(0.0001234) == "0.0001234"
doAssert siteFor("yt", [], []).name == "YouTube" and siteFor("git", [], []).name == "GitHub" and siteFor("y", [], []).name == ""
doAssert siteFor("youtube.com", [], []).name == "YouTube" and siteFor("two words", [], []).name == ""
let own = @[Site2(word: "yt", name: "Mine", url: "https://m.test/?q=%s")]
doAssert siteFor("yt", own, []).name == "Mine" and searchIn(own[0], "a b&c") == "https://m.test/?q=a%20b%26c" and homeOf(own[0]) == "https://m.test/"
doAssert site2Of("yt\thttps://a.test/%s").name == "a.test" and site2Of(toLine(own[0])) == own[0]
let b = bang("cats !yt", [], [])
doAssert b.ok and b.site.name == "YouTube" and b.words == "cats" and bang("!zz cats", [], []).site.url.startsWith("https://duckduckgo.com/?q=%21zz") and not bang("hey!", [], []).ok and not bang("!yt", [], []).ok
let g = begun("yt cats and dogs", [], [])
doAssert g.ok and g.site.name == "YouTube" and g.words == "cats and dogs" and not begun("yt", [], []).ok and not begun("yt ", [], []).ok and not begun("cats yt", [], []).ok
doAssert wordFor("www.example.com", []) == "exam" and wordFor("ab.io", []) == "ab"
doAssert searched("https://www.google.com/search?q=nim%20lang&hl=en") == "nim lang" and searched("https://duckduckgo.com/?q=a+b") == "a b"
doAssert searched("https://www.google.com/maps/search/x?q=1") == "" and searched("https://nim-lang.org/?q=x") == ""
for s in ["me@mail.test", "mail me@mail.test", "https://a.test/x", "4111 1111 1111 1111", "+968 9123 4567", "Pa55word!x", "ghp_a1b2c3d4e5f6g7h8i9j0k", "٩١٢٣٤٥٦٧٨"]: doAssert secretish(s), s
for s in ["nim lang", "weather in sohar", "2026 calendar", "what's new in nim 2.4?", "iphone 17 pro", "C++20", "سعر الذهب اليوم", "covid-19"]: doAssert not secretish(s), s
doAssert emojiAsked(":fire") == "fire" and emojiAsked("fire emoji") == "fire" and emojiAsked("ايموجي نار") == "نار" and emojiAsked("fire") == "" and emojiAsked(":80") == ""
doAssert emojiFor("fire")[0].sign == "🔥" and emojiFor("نار")[0].sign == "🔥" and emojiFor("oman")[0].sign == "🇴🇲" and emojiFor("hotel")[0].sign == "🏨"
for x in Makes: doAssert x.url.startsWith("https://")
echo "test_answers: ok"
