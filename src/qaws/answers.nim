## What the command bar answers by itself, without a page: units and money turned into others, an emoji by
## its name, a new document in one line, the search inside a site -- and what is never sent to a search
## engine as it is typed. No window, no engine: tests/test_answers.nim.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import std/[strutils, tables, math, uri, json, algorithm]
import omni

# ---- numbers ----------------------------------------------------------------------------------------

proc latinDigits*(s: string): string =
  ## Arabic digits as 0..9, and Arabic's own point and comma.
  result = newStringOfCap(s.len)
  var i = 0
  while i < s.len:
    if s[i] == '\xD9' and i + 1 < s.len and s[i + 1] in {'\xA0'..'\xA9'}: (result.add char(ord('0') + ord(s[i + 1]) - 0xA0); i += 2)
    elif s[i] == '\xDB' and i + 1 < s.len and s[i + 1] in {'\xB0'..'\xB9'}: (result.add char(ord('0') + ord(s[i + 1]) - 0xB0); i += 2)
    elif s[i] == '\xD9' and i + 1 < s.len and s[i + 1] == '\xAB': (result.add '.'; i += 2)
    elif s[i] == '\xD9' and i + 1 < s.len and s[i + 1] == '\xAC': i += 2
    else: (result.add s[i]; inc i)

proc neat*(v: float; most = 4): string =
  ## A number as one would write it: six figures that matter, thousands parted.
  if v == 0: return "0"
  let a = abs(v)
  let after = if a >= 100_000: 0 elif a >= 1000: min(most, 2) elif a >= 1: most else: min(10, most + int(-floor(log10(a))) - 1)
  result = formatFloat(v, ffDecimal, max(0, after))
  if '.' in result:
    result = result.strip(leading = false, chars = {'0'})
    if result.endsWith("."): result.setLen(result.len - 1)
  let dot = (let d = result.find('.'); if d < 0: result.len else: d)
  var i = dot - 3
  while i > ord(v < 0):
    result.insert(",", i)
    i -= 3

type Asked2 = tuple[ok: bool; n: float; frm, to: string]

proc parts(q: string): Asked2 =
  ## "5 km in miles", "5km to mi", "12 كم بالميل", "72 f": the number, its unit, the one asked for ("": none said).
  let s = latinDigits(q.strip.toLowerAscii).multiReplace(("°", ""), ("\xD9\x8B", ""))
  var i = 0
  var n = ""
  if i < s.len and s[i] == '-': (n.add '-'; inc i)
  var lead = ""
  while i < s.len and s[i] in {'$'}: (lead.add s[i]; inc i)
  for x in ["€", "£", "¥", "₹"]:
    if s.continuesWith(x, i): (lead = x; i += x.len)
  while i < s.len and (s[i] in {'0'..'9', '.', ','} or (s[i] == ' ' and i + 1 < s.len and s[i + 1] in {'0'..'9'} and n.len > 0)):
    if s[i] notin {',', ' '}: n.add s[i]
    inc i
  if n.len == 0 or n == "-" or n == ".": return
  try: result.n = parseFloat(n)
  except ValueError: return
  var rest = s[i .. ^1].strip
  if lead.len > 0: rest = lead & " " & rest
  if rest.len == 0 or rest.len > 60: return
  for w in [" in ", " to ", " as ", " = ", " إلى ", " الى ", " كم ", " → "]:
    let k = (" " & rest & " ").find(w)
    if w == " كم " and k <= 0: continue        # ("5 كم" is a length; "دولار كم ريال" asks how many)
    if k >= 0:
      let r0 = " " & rest & " "
      result.frm = r0[0 ..< k].strip
      result.to = r0[k + w.len .. ^1].strip
      break
  if result.frm.len == 0:
    # ("بالميل", "بالريال": the word for "in" is one with the unit)
    let k = rest.find(" بال")
    if k > 0:
      result.frm = rest[0 ..< k].strip
      result.to = "ال" & rest[k + " بال".len .. ^1].strip
    else: result.frm = rest
  if result.to.startsWith("ال"): result.to = result.to["ال".len .. ^1]
  if result.frm.startsWith("ال"): result.frm = result.frm["ال".len .. ^1]
  result.ok = result.frm.len > 0

# ---- units --------------------------------------------------------------------------------------------

type Unit = tuple[kind: int; names: string; by: float; short, other: string]
  ## (`by`: how much of its kind's first one it is; `other`: what it is turned into when none is said)

const Units: seq[Unit] = @[
  # lengths, in meters
  (0, "m|meter|meters|metre|metres|متر|امتار|أمتار", 1.0, "m", "ft"), (0, "km|kilometer|kilometers|kilometre|kilometres|كم|كيلومتر|كيلو متر", 1000.0, "km", "mi"),
  (0, "cm|centimeter|centimeters|centimetre|centimetres|سم|سنتيمتر|سنتي", 0.01, "cm", "in"), (0, "mm|millimeter|millimeters|مم|مليمتر", 0.001, "mm", "in"),
  (0, "mi|mile|miles|ميل|اميال|أميال", 1609.344, "mi", "km"), (0, "ft|foot|feet|قدم|اقدام|أقدام", 0.3048, "ft", "m"),
  (0, "in|inch|inches|\"|بوصة|بوصه|انش|إنش", 0.0254, "in", "cm"), (0, "yd|yard|yards|ياردة|يارده", 0.9144, "yd", "m"), (0, "nmi|nautical mile|nautical miles|ميل بحري", 1852.0, "nmi", "km"),
  # weights, in grams
  (1, "g|gram|grams|جرام|غرام|جم|غم", 1.0, "g", "oz"), (1, "kg|kilo|kilos|kilogram|kilograms|كجم|كغ|كغم|كيلو|كيلوجرام|كيلوغرام", 1000.0, "kg", "lb"),
  (1, "mg|milligram|milligrams|ملجم|ملغ|ملغم", 0.001, "mg", "g"), (1, "lb|lbs|pound|pounds|رطل|باوند", 453.59237, "lb", "kg"), (1, "oz|ounce|ounces|اونصة|أونصة|اونصه", 28.349523125, "oz", "g"),
  (1, "t|ton|tons|tonne|tonnes|طن|اطنان|أطنان", 1_000_000.0, "t", "lb"), (1, "st|stone", 6350.29318, "st", "kg"), (1, "tola|تولة|توله", 11.6638038, "tola", "g"),
  # what a vessel holds, in liters
  (2, "l|liter|liters|litre|litres|لتر|لترات", 1.0, "L", "gal"), (2, "ml|milliliter|milliliters|مل|مليلتر", 0.001, "ml", "fl oz"),
  (2, "gal|gallon|gallons|جالون|غالون", 3.785411784, "gal", "L"), (2, "cup|cups|كوب|اكواب|أكواب", 0.24, "cups", "ml"), (2, "fl oz|floz|fluid ounce|fluid ounces", 0.0295735295625, "fl oz", "ml"),
  (2, "tbsp|tablespoon|tablespoons|ملعقة كبيرة|ملعقة طعام", 0.0147867648, "tbsp", "ml"), (2, "tsp|teaspoon|teaspoons|ملعقة صغيرة|ملعقة شاي", 0.00492892159, "tsp", "ml"),
  (2, "pint|pints|pt", 0.473176473, "pt", "ml"), (2, "m3|cubic meter|cubic meters|متر مكعب", 1000.0, "m³", "L"),
  # areas, in square meters
  (3, "m2|sqm|sq m|square meter|square meters|square metre|square metres|متر مربع", 1.0, "m²", "sq ft"), (3, "ft2|sqft|sq ft|square foot|square feet|قدم مربع", 0.09290304, "sq ft", "m²"),
  (3, "km2|sq km|square kilometer|square kilometers|كيلومتر مربع", 1_000_000.0, "km²", "acres"), (3, "acre|acres|فدان", 4046.8564224, "acres", "m²"), (3, "ha|hectare|hectares|هكتار", 10_000.0, "ha", "acres"),
  # speeds, in meters a second
  (4, "km/h|kmh|kph|كم/س|كم/ساعة", 1 / 3.6, "km/h", "mph"), (4, "mph|mi/h|ميل/س", 0.44704, "mph", "km/h"), (4, "m/s|م/ث", 1.0, "m/s", "km/h"), (4, "knot|knots|kn|kt|عقدة|عقده", 0.514444, "knots", "km/h"),
  # what a disk holds, in bytes
  (5, "b|byte|bytes|بايت", 1.0, "B", "KB"), (5, "kb|كيلوبايت", 1000.0, "KB", "MB"), (5, "mb|ميجا|ميجابايت|ميغا|ميغابايت", 1e6, "MB", "GB"), (5, "gb|جيجا|جيجابايت|غيغا|غيغابايت", 1e9, "GB", "MB"),
  (5, "tb|تيرا|تيرابايت", 1e12, "TB", "GB"), (5, "kib", 1024.0, "KiB", "KB"), (5, "mib", 1048576.0, "MiB", "MB"), (5, "gib", 1073741824.0, "GiB", "GB"),
  # time, in seconds
  (6, "s|sec|second|seconds|ثانية|ثانيه|ثواني", 1.0, "s", "min"), (6, "min|mins|minute|minutes|دقيقة|دقيقه|دقائق", 60.0, "min", "h"), (6, "h|hr|hour|hours|ساعة|ساعه|ساعات", 3600.0, "h", "min"),
  (6, "day|days|يوم|ايام|أيام", 86400.0, "days", "h"), (6, "week|weeks|اسبوع|أسبوع|اسابيع|أسابيع", 604800.0, "weeks", "days"), (6, "month|months|شهر|شهور|اشهر|أشهر", 2629746.0, "months", "days"),
  (6, "year|years|سنة|سنه|سنوات|عام", 31556952.0, "years", "days"),
  # strength and pressure
  (7, "hp|horsepower|حصان", 745.699872, "hp", "kW"), (7, "kw|kilowatt|kilowatts|كيلوواط", 1000.0, "kW", "hp"), (7, "w|watt|watts|واط", 1.0, "W", "hp"),
  (8, "bar|بار", 100_000.0, "bar", "psi"), (8, "psi", 6894.757293, "psi", "bar"), (8, "kpa", 1000.0, "kPa", "psi"), (8, "atm", 101_325.0, "atm", "bar"),
  (9, "kcal|calorie|calories|سعرة|سعره|سعرات", 4184.0, "kcal", "kJ"), (9, "kj", 1000.0, "kJ", "kcal"), (9, "kwh|كيلوواط ساعة", 3_600_000.0, "kWh", "kcal"),
  # how warm it is: not a share of anything (worked out apart)
  (20, "c|celsius|centigrade|مئوية|مئويه|درجة مئوية", 0.0, "°C", "°F"), (20, "f|fahrenheit|فهرنهايت", 1.0, "°F", "°C"), (20, "k|kelvin|كلفن", 2.0, "K", "°C")]

proc unitOf(name: string; kind = -1): int =
  for i, u in Units:
    if kind >= 0 and u.kind != kind: continue
    for n in u.names.split('|'):
      if n == name: return i
    if u.short == name or u.short.toLowerAscii == name: return i
  -1

proc converted*(q: string): string =
  ## "5 km in miles" -> "3.1069 mi" ("": it asks for no such thing). Only a unit after the number is enough:
  ## it is turned into the one most often wanted.
  let a = parts(q)
  if not a.ok: return
  let f = unitOf(a.frm)
  if f < 0: return
  let u = Units[f]
  # (one letter after a number, with nothing asked: too little to go by)
  if a.to.len == 0 and a.frm.len == 1 and a.frm[0] in {'a'..'z'} and a.frm notin ["f", "c"]: return
  let t = if a.to.len > 0: unitOf(a.to, u.kind) else: unitOf(u.other, u.kind)
  if t < 0 or t == f: return
  let v = Units[t]
  if u.kind == 20:
    let c = case u.short
            of "°F": (a.n - 32) / 1.8
            of "K": a.n - 273.15
            else: a.n
    let r = case v.short
            of "°F": c * 1.8 + 32
            of "K": c + 273.15
            else: c
    return neat(r, 1) & " " & v.short
  neat(a.n * u.by / v.by) & " " & v.short

# ---- money ---------------------------------------------------------------------------------------------

type Coin = tuple[code, names: string]

const Coins: seq[Coin] = @[
  ("omr", "omani rial|omani rials|rial|rials|ريال عماني|ريال عمانى|ريال"), ("usd", "$|dollar|dollars|us dollar|دولار|دولارات|دولار امريكي|دولار أمريكي"),
  ("eur", "€|euro|euros|يورو"), ("gbp", "£|pound sterling|sterling|quid|جنيه استرليني|جنيه إسترليني"), ("aed", "dirham|dirhams|درهم|درهم اماراتي|درهم إماراتي"),
  ("sar", "saudi riyal|saudi rial|riyal|riyals|ريال سعودي"), ("qar", "qatari riyal|ريال قطري"), ("kwd", "kuwaiti dinar|دينار كويتي|دينار"), ("bhd", "bahraini dinar|دينار بحريني"),
  ("inr", "₹|rupee|rupees|indian rupee|روبية|روبيه|روبية هندية"), ("pkr", "pakistani rupee|روبية باكستانية"), ("bdt", "taka|تاكا"), ("lkr", "sri lankan rupee"), ("npr", "nepali rupee"),
  ("php", "peso|philippine peso|بيزو"), ("egp", "egyptian pound|جنيه|جنيه مصري"), ("jod", "jordanian dinar|دينار اردني|دينار أردني"), ("iqd", "iraqi dinar|دينار عراقي"),
  ("lbp", "lebanese pound|ليرة لبنانية"), ("syp", "syrian pound|ليرة سورية"), ("yer", "yemeni rial|ريال يمني"), ("sdg", "sudanese pound|جنيه سوداني"), ("mad", "moroccan dirham|درهم مغربي"),
  ("tnd", "tunisian dinar|دينار تونسي"), ("dzd", "algerian dinar|دينار جزائري"), ("lyd", "libyan dinar|دينار ليبي"), ("irr", "iranian rial|ريال ايراني|ريال إيراني"), ("tzs", "tanzanian shilling"), ("kes", "kenyan shilling"),
  ("try", "turkish lira|lira|ليرة تركية|ليرة"), ("jpy", "¥|yen|ين"), ("cny", "yuan|rmb|يوان"), ("krw", "won|وون"), ("thb", "baht|بات"), ("myr", "ringgit|رينجيت"), ("idr", "rupiah|روبية اندونيسية"),
  ("sgd", "singapore dollar"), ("hkd", "hong kong dollar"), ("aud", "australian dollar"), ("nzd", "new zealand dollar"), ("cad", "canadian dollar|دولار كندي"), ("chf", "swiss franc|franc|فرنك"),
  ("sek", "swedish krona"), ("nok", "norwegian krone"), ("dkk", "danish krone"), ("pln", "zloty"), ("czk", "czech koruna"), ("huf", "forint"), ("ron", "romanian leu"), ("rub", "ruble|rubles|روبل"), ("uah", "hryvnia"),
  ("zar", "rand"), ("ngn", "naira"), ("brl", "real|reais"), ("mxn", "mexican peso"), ("vnd", "dong"), ("btc", "bitcoin|بيتكوين"), ("eth", "ether|ethereum")]

proc coinOf*(name: string): string =
  let n = name.strip.toLowerAscii
  for c in Coins:
    if c.code == n: return c.code
    for x in c.names.split('|'):
      if x == n: return c.code

type Money* = tuple[ok: bool; n: float; frm, to: string]

proc moneyIn*(q: string; mine = "omr"): Money =
  ## "100 usd in omr", "100 دولار": what is to be changed, and into what (`mine`: the person's own; from it, dollars, or from those euros).
  let a = parts(q)
  if not a.ok: return
  let f = coinOf(a.frm)
  if f.len == 0: return
  let t = if a.to.len > 0: coinOf(a.to) elif f == mine: (if mine == "usd": "eur" else: "usd") else: mine
  if t.len == 0 or t == f: return
  (true, a.n, f, t)

proc changedMoney*(a: Money; rates: Table[string, float]): string =
  ## ... changed by the day's rates, each what a dollar is ("": one of them is not known).
  if not a.ok: return
  let (f, t) = (rates.getOrDefault(a.frm), rates.getOrDefault(a.to))
  if f <= 0 or t <= 0: return
  let v = a.n / f * t
  let three = a.to in ["omr", "kwd", "bhd", "jod", "tnd", "iqd", "lyd"]
  neat(v, if three: 3 elif abs(v) < 1: 4 else: 2) & " " & a.to.toUpperAscii

proc ratesOf*(text: string): Table[string, float] =
  ## The day's rates, from {"date": ..., "usd": {"omr": 0.38, ...}}.
  try:
    let j = parseJson(text)
    for k, v in j{"usd"}.getFields:
      if k.len == 3 and v.kind in {JFloat, JInt}: result[k] = v.getFloat
    if result.len > 0: result["usd"] = 1.0
  except CatchableError: discard

const RatesAt* = ["https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.min.json",
                  "https://latest.currency-api.pages.dev/v1/currencies/usd.min.json"]
  ## Where the day's rates are (free for all, CC0): the second where the first does not answer.

# ---- a new document ------------------------------------------------------------------------------------

type Make* = tuple[name, also, url, glyph: string]

const Makes*: seq[Make] = @[
  ("New Google Doc", "document word write مستند", "https://docs.new", "file-text"), ("New Google Sheet", "spreadsheet excel table جدول", "https://sheets.new", "table"),
  ("New Google Slides", "presentation deck powerpoint عرض شرائح", "https://slides.new", "presentation"), ("New Google Form", "survey quiz استبيان نموذج", "https://forms.new", "list-checks"),
  ("New Google Meet", "call video meeting اجتماع مكالمة", "https://meet.new", "video"), ("New Google Calendar Event", "appointment date موعد تقويم", "https://cal.new", "calendar"),
  ("New Word Document", "microsoft office doc مستند وورد", "https://word.new", "file-text"), ("New Excel Workbook", "microsoft office sheet اكسل جدول", "https://excel.new", "table"),
  ("New PowerPoint", "microsoft office slides عرض بوربوينت", "https://powerpoint.new", "presentation"),
  ("New GitHub Repository", "code project repo مشروع", "https://github.com/new", "git-branch"), ("New Gist", "github code snippet", "https://gist.github.com/", "code"),
  ("New Notion Page", "note wiki ملاحظة", "https://notion.new", "notebook-pen"), ("New Figma Design", "drawing ui تصميم", "https://figma.new", "pen-tool"), ("New Canva Design", "poster picture تصميم", "https://design.new", "image")]

# ---- searching inside a site ---------------------------------------------------------------------------

type Site2* = object
  ## A site that can be searched from the command bar.
  word*, name*, url*: string           ## (the short word, "%s" in the address where the words go)

const KnownSites*: seq[Site2] = @[
  Site2(word: "yt", name: "YouTube", url: "https://www.youtube.com/results?search_query=%s"), Site2(word: "w", name: "Wikipedia", url: "https://en.wikipedia.org/w/index.php?search=%s"),
  Site2(word: "wa", name: "ويكيبيديا", url: "https://ar.wikipedia.org/w/index.php?search=%s"), Site2(word: "gh", name: "GitHub", url: "https://github.com/search?q=%s"),
  Site2(word: "maps", name: "Google Maps", url: "https://www.google.com/maps/search/%s"), Site2(word: "img", name: "Google Images", url: "https://www.google.com/search?udm=2&q=%s"),
  Site2(word: "tr", name: "Google Translate", url: "https://translate.google.com/?text=%s"), Site2(word: "drive", name: "Google Drive", url: "https://drive.google.com/drive/search?q=%s"),
  Site2(word: "mail", name: "Gmail", url: "https://mail.google.com/mail/u/0/#search/%s"), Site2(word: "r", name: "Reddit", url: "https://www.reddit.com/search/?q=%s"),
  Site2(word: "x", name: "X", url: "https://x.com/search?q=%s"), Site2(word: "a", name: "Amazon", url: "https://www.amazon.com/s?k=%s"), Site2(word: "ae", name: "Amazon.ae", url: "https://www.amazon.ae/s?k=%s"),
  Site2(word: "noon", name: "noon", url: "https://www.noon.com/search?q=%s"), Site2(word: "bk", name: "Booking.com", url: "https://www.booking.com/searchresults.html?ss=%s"),
  Site2(word: "trip", name: "Tripadvisor", url: "https://www.tripadvisor.com/Search?q=%s"), Site2(word: "in", name: "LinkedIn", url: "https://www.linkedin.com/search/results/all/?keywords=%s"),
  Site2(word: "so", name: "Stack Overflow", url: "https://stackoverflow.com/search?q=%s"), Site2(word: "mdn", name: "MDN", url: "https://developer.mozilla.org/en-US/search?q=%s"),
  Site2(word: "nim", name: "Nim Packages", url: "https://nimble.directory/search?query=%s"), Site2(word: "npm", name: "npm", url: "https://www.npmjs.com/search?q=%s"),
  Site2(word: "imdb", name: "IMDb", url: "https://www.imdb.com/find/?q=%s"), Site2(word: "nf", name: "Netflix", url: "https://www.netflix.com/search?q=%s"),
  Site2(word: "sp", name: "Spotify", url: "https://open.spotify.com/search/%s"), Site2(word: "ytm", name: "YouTube Music", url: "https://music.youtube.com/search?q=%s"),
  Site2(word: "play", name: "Google Play", url: "https://play.google.com/store/search?q=%s"), Site2(word: "fd", name: "F-Droid", url: "https://search.f-droid.org/?q=%s"),
  Site2(word: "amo", name: "Firefox Add-ons", url: "https://addons.mozilla.org/en-US/firefox/search/?q=%s"), Site2(word: "hn", name: "Hacker News", url: "https://hn.algolia.com/?q=%s"),
  Site2(word: "p", name: "Pinterest", url: "https://www.pinterest.com/search/pins/?q=%s"), Site2(word: "q", name: "Quran.com", url: "https://quran.com/search?q=%s"), Site2(word: "ddg", name: "DuckDuckGo", url: "https://duckduckgo.com/?q=%s")]

proc site2Of*(line: string): Site2 =
  ## A site as it is kept: "word\tname\taddress" -- or, as before 1.4, "word\taddress".
  let p = line.split('\t')
  if p.len == 3: Site2(word: p[0], name: p[1], url: p[2])
  elif p.len == 2: Site2(word: p[0], name: hostOf(p[1]).replace("www.", ""), url: p[1])
  else: Site2()

proc toLine*(s: Site2): string = s.word & "\t" & s.name & "\t" & s.url

proc searchIn*(s: Site2; words: string): string = s.url.replace("%s", encodeUrl(words.strip, usePlus = false))

proc homeOf*(s: Site2): string =
  ## The site itself, with nothing looked for.
  let h = hostOf(s.url)
  if h.len > 0: "https://" & h & "/" else: s.url

proc siteFor*(typed: string; own, met: openArray[Site2]; frequent: proc (host: string): int = nil): Site2 =
  ## The site what is typed begins: by its word, whole; by its name or its address, two letters at least. The
  ## person's own first, then those met as they browsed, then the well-known ones.
  let q = typed.strip.toLowerAscii
  if q.len == 0 or ' ' in q: return
  template eachSite(body: untyped) =
    for it {.inject.} in own: body
    for it {.inject.} in KnownSites: body
    for it {.inject.} in met: body
  eachSite:
    if "%s" in it.url and it.word.toLowerAscii == q: return it
  if q.len < 2: return
  var best = -1
  eachSite:
    if "%s" in it.url:
      let h = hostOf(it.url).replace("www.", "")
      if h.startsWith(q) or it.name.toLowerAscii.startsWith(q) or q == h:
        let n = 1 + (if frequent != nil: frequent(h) else: 0)
        if n > best: (best = n; result = it)

proc bang*(q: string; own, met: openArray[Site2]): tuple[ok: bool; site: Site2; words: string] =
  ## "!yt cats", "cats !yt": the words looked for there. A mark not known goes to DuckDuckGo, which has thousands.
  var word = ""
  var rest: seq[string]
  for w in q.splitWhitespace:
    if word.len == 0 and w.len > 1 and w[0] == '!' and w[1 .. ^1].allCharsInSet({'a'..'z', 'A'..'Z', '0'..'9'}): word = w[1 .. ^1].toLowerAscii
    else: rest.add w
  if word.len == 0 or rest.len == 0: return
  let words = rest.join(" ")
  for l in [@own, @KnownSites, @met]:
    for s in l:
      if s.word.toLowerAscii == word and "%s" in s.url: return (true, s, words)
  (true, Site2(word: word, name: "!" & word, url: "https://duckduckgo.com/?q=%21" & word & "%20%s"), words)

proc begun*(q: string; own, met: openArray[Site2]): tuple[ok: bool; site: Site2; words: string] =
  ## "yt cats": begun with a site's short word. Offered after the search for all of it: many such words are words too.
  let p = q.strip.split(' ', maxsplit = 1)
  if p.len < 2 or p[1].strip.len == 0: return
  let word = p[0].toLowerAscii
  for l in [@own, @KnownSites, @met]:
    for s in l:
      if s.word.toLowerAscii == word and "%s" in s.url: return (true, s, p[1].strip)

proc wordFor*(host: string; taken: openArray[Site2]): string =
  ## A short word for a site met: its name, or as much of it as nobody else has.
  let p = siteOf(host.replace("www.", "")).split('.')
  let name = if p.len > 0: p[0] else: host
  result = name
  for n in 2 .. name.len:
    let w = name[0 ..< n]
    var free = true
    for l in [@KnownSites, @taken]:
      for s in l:
        if s.word == w: free = false
    if free and n >= min(4, name.len): return w

proc searched*(url: string): string =
  ## The words looked for, of a search engine's own page of answers ("": it is another page). (Google's pictures,
  ## maps and the like say theirs too.)
  let h = hostOf(url)
  let key = if h.startsWith("google.") or h in ["bing.com", "duckduckgo.com", "search.brave.com", "ecosia.org", "html.duckduckgo.com"]: "q"
            elif h == "startpage.com": "query" elif h == "search.yahoo.com": "p" elif h.startsWith("yandex."): "text" else: ""
  if key.len == 0: return
  let i = url.find('?')
  if i < 0: return
  let path = parseUri(url).path
  if h.startsWith("google.") and path != "/search": return
  for x in url[i + 1 .. ^1].split('#')[0].split('&'):
    if x.startsWith(key & "="):
      try: return decodeUrl(x[key.len + 1 .. ^1]).strip
      except CatchableError: return ""

# ---- what is never sent --------------------------------------------------------------------------------

proc secretish*(q: string): bool =
  ## What is typed may be a thing one would not tell a search engine: an address, an e-mail, a password, a
  ## card's or a person's number. Nothing of it is sent for suggestions.
  let s = latinDigits(q.strip)
  if s.len == 0: return
  let low = s.toLowerAscii
  if "://" in s or low.startsWith("about:") or low.startsWith("file:") or low.startsWith("javascript:"): return true
  var digits, letters = 0
  for c in s:
    if c in {'0'..'9'}: inc digits elif c in {'a'..'z', 'A'..'Z'}: inc letters
  # (long numbers: a card, a phone, a civil number)
  if digits >= 8 and digits * 10 >= s.len * 7: return true
  for w in s.splitWhitespace:
    let at = w.find('@')
    if at > 0 and w.find('.', at) > at: return true
    if w.len >= 8:
      var up, down, dig, sign = 0
      for c in w:
        if c in {'A'..'Z'}: up = 1 elif c in {'a'..'z'}: down = 1 elif c in {'0'..'9'}: dig = 1 elif c.ord in 33 .. 126 and c notin {'-', '.', ',', '\'', '"', '?', '/', '(', ')', ':', ';'}: sign = 1
      if up + down + dig + sign >= 3 and dig + sign >= 1: return true
      # (a key of a service's: twenty letters and digits with no word in them)
      if w.len >= 20 and dig == 1 and w.allCharsInSet({'a'..'z', 'A'..'Z', '0'..'9', '_', '-'}): return true
  false

# ---- emoji by name -------------------------------------------------------------------------------------

const EmojiText = staticRead("emoji.txt")

type Emoji* = tuple[sign, names: string]

let emojis: seq[Emoji] = block:
  var l: seq[Emoji]
  for x in EmojiText.splitLines:
    let i = x.find(' ')
    if i > 0 and x[0] != '#': l.add (x[0 ..< i], x[i + 1 .. ^1])
  l

proc emojiAsked*(q: string): string =
  ## What emoji is asked for: ":fire", "fire emoji", "ايموجي نار" ("": none is).
  let s = q.strip
  if s.len > 1 and s[0] == ':' and s[1] notin {' ', '/', '0'..'9'}: return s[1 .. ^1].strip(chars = {':', ' '})
  let low = s.toLowerAscii
  for w in ["emoji", "إيموجي", "ايموجي"]:
    if low.startsWith(w & " "): return s[w.len + 1 .. ^1].strip
    if low.endsWith(" " & w): return s[0 ..< s.len - w.len - 1].strip

proc emojiFor*(q: string; most = 8): seq[Emoji] =
  ## The emoji that go by that name, the likeliest first.
  let a = sought(q)
  var l: seq[(float, int)]
  for i, e in emojis:
    let f = fits(a, e.names)
    if f > 0: l.add (-f - (if e.names.startsWith(q.toLowerAscii): 2.0 else: 0.0), i)
  l.sort()
  for k in 0 ..< min(most, l.len): result.add emojis[l[k][1]]
