## Qaws' model alone: tabs, folders, splits, the archive, what is kept and what is brought in.
import std/[sets, strutils, sequtils, os]
import ../src/qaws/model

proc ids(l: openArray[Row]): seq[RowId] = l.mapIt(it.id)

block tabs:
  var m = start()
  let a = m.addTab("https://a.test/")
  let b = m.addTab("https://b.test/")
  let c = m.addTab("https://c.test/", under = b)
  doAssert m.cur.today.ids == @[b, c, a]
  doAssert m.cur.active == c
  doAssert m.close(c)
  doAssert m.cur.active == a and m.archive[0].row.url == "https://c.test/"
  doAssert m.close(a)
  doAssert m.cur.active == b
  doAssert m.close(b) and m.cur.active == 0 and m.archive.len == 3
  let r = m.restore(1)
  doAssert m.cur.active == r and m.cur.today[0].url == "https://a.test/" and m.archive.len == 2

block pinning:
  var m = start()
  let a = m.addTab("https://a.test/x", "A")
  let f = m.addFolder(0, "Work")
  m.move(a, scPinned, 0, 1, depth = 1)
  doAssert m.cur.pinned.ids == @[f, a] and m.cur.pinned[1].depth == 1 and m.cur.pinned[1].home == "https://a.test/x"
  withRow(m, a, r): r.url = "https://a.test/deep"
  m.cur.active = a
  doAssert not m.close(a)                                    # (pinned: let go of, not gone)
  doAssert m.has(a) and m.cur.active == 0 and m.cur.pinned[1].url == "https://a.test/x"
  m.cur.pinned[0].open = false
  doAssert hidden(m.cur.pinned, 1) and a notin m.order(0)
  m.move(f, scPinned, 0, 1)                                  # (a folder is not put in itself)
  doAssert m.cur.pinned.ids == @[f, a]
  let g = m.addFolder(0, "Other", at = 2)
  m.move(f, scPinned, 0, 3)
  doAssert m.cur.pinned.ids == @[g, f, a]
  m.move(a, scFavorites, 0, 0)
  doAssert m.favs.len == 1 and m.favs[0].row.depth == 0 and m.cur.pinned.ids == @[g, f]
  m.move(a, scToday, 0, 0)
  doAssert m.favs.len == 0 and m.cur.today.ids == @[a] and m.cur.today[0].home == ""
  m.drop(f)
  doAssert m.cur.pinned.ids == @[g]

block splits:
  var m = start()
  var t: seq[RowId]
  for i in 0 .. 4: t.add m.addTab("https://" & $i & ".test/")
  doAssert m.join(t[0], t[1]) and m.join(t[0], t[2], before = true) and m.join(t[1], t[3])
  doAssert m.splits[0].panes == @[t[2], t[0], t[1], t[3]]
  doAssert not m.join(t[0], t[4])                            # (four are the most)
  m.cur.active = t[0]
  m.close(t[0])
  doAssert m.splits[0].panes == @[t[2], t[1], t[3]] and abs(m.splits[0].parts.foldl(a + b) - 1) < 1e-6
  doAssert m.cur.active in m.splits[0].panes
  m.leaveSplit(t[1]); m.leaveSplit(t[2])
  doAssert m.splits.len == 0

block sweeping:
  var m = start()
  let a = m.addTab("https://old.test/")
  let b = m.addTab("https://playing.test/")
  let c = m.addTab("https://new.test/")
  withRow(m, a, r): r.used = nowSec() - 90_000
  withRow(m, b, r): r.used = nowSec() - 90_000
  doAssert m.sweep(12 * 3600, [b].toHashSet) == @[a]
  doAssert not m.has(a) and m.has(b) and m.has(c) and m.archive[0].auto
  doAssert m.sweep(0, initHashSet[RowId]()).len == 0

block spaces:
  var m = start()
  let w = m.newSpace("Work", "bag", 28, "work")
  let a = m.addTab("https://w.test/", space = w)
  m.routes.add Route(site: "w.test", space: m.spaces[w].id)
  doAssert m.spaceFor("mail.w.test") == w and m.spaceFor("now.test") == -1 and m.spaceFor("xw.test") == -1
  m.at = 1
  m.moveSpace(1, 0)
  doAssert m.at == 0 and m.cur.name == "Work"
  doAssert m.dropSpace(0) == @[a] and m.spaces.len == 1 and m.routes.len == 0
  doAssert m.dropSpace(0).len == 0                           # (the last one stays)

block keeping:
  var m = start()
  let a = m.addTab("https://a.test/", "\"A\" & <b> \xD9\x82\xD9\x88\xD8\xB3")
  let b = m.addTab("https://b.test/")
  let p = m.newSpace("Private", "eye", -1)
  m.spaces[p].private = true
  let s1 = m.addTab("https://secret.test/", space = p)
  let s2 = m.addTab("https://secret2.test/", space = p)
  m.join(a, b); m.join(s1, s2)
  m.at = p
  m.styles.add Style(site: "a.test", on: true, hue: -1, hidden: @["#ad"])
  let text = m.toText
  doAssert "secret" notin text                               # (nothing of a private space is kept)
  let n = fromText(text)
  doAssert n.spaces.len == 1 and n.splits.len == 1 and n.at == 0 and n.styles == m.styles
  doAssert n.cur.today[0].title.startsWith("\"A\" & <b>") and n.cur.today.ids == m.spaces[0].today.ids
  doAssert fromText(n.toText).toText == n.toText
  let odd = fromText("""{"spaces":[{"name":"x","active":9,"today":[{"id":3},{"id":3},{"url":"u"}]}],"splits":[{"panes":[3,77]}],"at":5}""")
  doAssert odd.cur.active == 0 and odd.splits.len == 0 and odd.cur.today.ids.toHashSet.len == 3
  let d = getTempDir() / "qaws-test"
  createDir d
  writeFile(d / "q.json", "{broken")
  doAssert load(d / "q.json").spaces.len == 1 and not fileExists(d / "q.json")
  removeDir d

block bringing:
  var m = start()
  let html = """<DL><p><DT><H3>Bar</H3><DL><p><DT><A HREF="https://x.test/?a=1&amp;b=2" ADD_DATE="1">X &amp; Y</A>
    <DT><H3>Deep</H3><DL><p><DT><A HREF="https://y.test/">Y</A></DL><p></DL><p><DT><H3>Empty</H3><DL><p></DL><p>
    <DT><A HREF="javascript:1">no</A></DL><p>"""
  doAssert m.fromBookmarks(html, 0) == 2
  doAssert m.cur.pinned.mapIt((it.label, it.depth)) == @[("Bar", 0), ("X & Y", 1), ("Deep", 1), ("Y", 2)]
  doAssert m.cur.pinned[1].home == "https://x.test/?a=1&b=2"
  var again = start()
  doAssert again.fromBookmarks(m.toBookmarks, 0) == 2
  doAssert again.cur.pinned.mapIt(it.label) == @["Home", "Bar", "X & Y", "Deep", "Y"]
  let arc = """{"sidebar":{"containers":[{"global":{}},{"topAppsContainerIDs":[{"default":true},"T"],
    "spaces":["S",{"id":"S","title":"Studio","containerIDs":["pinned","P","unpinned","U"],"customInfo":{"iconType":{"emoji_v2":"X"}}}],
    "items":["T",{"id":"T","childrenIds":["t1"],"data":{"itemContainer":{}}},"t1",{"id":"t1","data":{"tab":{"savedURL":"https://mail.test/","savedTitle":"Mail"}}},
    "P",{"id":"P","childrenIds":["f"],"data":{"itemContainer":{}}},"f",{"id":"f","title":"Launch","childrenIds":["t2"],"data":{"list":{}}},
    "t2",{"id":"t2","title":"Mine","data":{"tab":{"savedURL":"https://git.test/","savedTitle":"Git"}}},
    "U",{"id":"U","childrenIds":["t3"],"data":{"itemContainer":{}}},"t3",{"id":"t3","title":null,"data":{"tab":{"savedURL":"https://news.test/","savedTitle":"News"}}}]}]}}"""
  var x = start()
  doAssert x.fromArc(arc) == 3
  doAssert x.spaces[1].name == "Studio" and x.spaces[1].pinned.mapIt((it.label, it.depth)) == @[("Launch", 0), ("Mine", 1)]
  doAssert x.spaces[1].today[0].label == "News" and x.spaces[1].today[0].home == "" and x.favs[0].row.label == "Mail"

block liveFolders:
  let rss = """<rss><channel><title>News</title><link>https://a.test/</link>
    <item><title><![CDATA[One &amp; two]]></title><link>https://a.test/1</link><description>x</description></item>
    <item><title>Three &#8217;s</title><guid isPermaLink="true">https://a.test/3</guid></item>
    <item><title></title><link>https://a.test/none</link></item></channel></rss>"""
  let l = feedOf(rss)
  doAssert l == @[("One & two", "https://a.test/1"), ("Three \u2019s", "https://a.test/3")], $l
  let atom = """<feed xmlns="http://www.w3.org/2005/Atom"><entry><title type="html">A &lt;b&gt;bold&lt;/b&gt; one</title>
    <link rel="self" href="https://b.test/self"/><link rel="alternate" type="text/html" href="https://b.test/p?a=1&amp;b=2"/></entry></feed>"""
  doAssert feedOf(atom) == @[("A bold one", "https://b.test/p?a=1&b=2")], $feedOf(atom)
  doAssert feedOf("<html>nothing") == @[]
  doAssert feedIn("<head><link rel=alternate type=\"application/rss+xml\" href=\"/feed.xml\"></head>", "https://c.test/blog/x") == "https://c.test/feed.xml"
  doAssert feedIn("<head></head>", "https://c.test/") == ""
  var m = start()
  let f = m.addFolder(0, "News")
  m.withRow(f, r): r.feed = "https://a.test/feed"
  doAssert m.fill(f, l).len == 0
  doAssert m.spaces[0].pinned.len == 3 and m.spaces[0].pinned[1].depth == 1
  let kept = m.spaces[0].pinned[2].id
  let gone = m.fill(f, [("New", "https://a.test/9"), ("Three", "https://a.test/3")])
  doAssert gone.len == 1 and m.spaces[0].pinned.len == 3 and m.spaces[0].pinned[2].id == kept
  let m2 = fromText(m.toText)
  doAssert m2.spaces[0].pinned[0].feed == "https://a.test/feed" and m2.spaces[0].pinned[1].title == "New"

block tidying:
  var m = start()
  for u in ["https://a.test/1", "https://b.test/1", "https://a.test/2", "https://a.test/1", "https://www.b.test/2"]: discard m.addTab(u, front = false)
  let t = m.tidy(0)
  doAssert t.same.len == 1
  var h: seq[string]
  for r in m.spaces[0].today: h.add r.url[8 .. ^1].replace("www.", "")[0 .. 0]
  doAssert h in [@["a", "a", "a", "b", "b"], @["b", "b", "a", "a", "a"]], $h

block colors:
  var m = start()
  m.spaces[0].more = @[20, 300]
  m.spaces[0].source = 2
  m.spaces[0].tone = 1
  m.easels.add Easel(id: m.newId, title: "Plan", at: 5)
  m.later.add Later(id: m.newId, url: "https://a.test/", title: "A", words: 9)
  let n = fromText(m.toText)
  doAssert n.spaces[0].more == @[20, 300] and n.spaces[0].source == 2 and n.spaces[0].tone == 1
  doAssert n.easels[0].title == "Plan" and n.later[0].words == 9 and n.nextId >= m.nextId

echo "test_model: ok"

# ---- where links go ----
block:
  var m = start()
  let a = m.newSpace("Work", "briefcase", 20)
  template rule(s: string; h = 0; t = 0) = m.routes.add Route(site: s, space: m.spaces[a].id, how: h, to: t)
  rule "github.com/foxoman"; rule "docs.google.com"; rule("invoice", 1, 2); rule("https://www.exact.test/a?b=1", 2, 3); rule("gone.test"); m.routes[^1].space = 999
  doAssert m.ruleFor("https://github.com/foxoman/qaws") == 0 and m.ruleFor("https://github.com/foxomanx") == -1 and m.ruleFor("https://GitHub.com/foxoman") == 0
  doAssert m.ruleFor("https://docs.google.com/document/d/1") == 1 and m.ruleFor("https://google.com/") == -1
  doAssert m.ruleFor("http://x.test/Invoice/7") == 2 and m.ruleFor("https://exact.test/a?b=1") == 3 and m.ruleFor("https://exact.test/a") == -1
  doAssert m.ruleFor("https://gone.test/") == -1
  doAssert m.spaceFor("docs.google.com") == a and m.spaceFor("x.test") == -1
  m.routes[1].off = true
  m.spaces[a].keeps = 0
  let b = fromText(m.toText)
  doAssert b.routes == m.routes and b.spaces[a].keeps == 0 and b.spaces[0].keeps == -1
  doAssert b.ruleFor("https://docs.google.com/x") == -1

# ---- a space with a time of its own; a tab kept awake ----
block:
  var m = start()
  let a = m.newSpace("Slow", "leaf", 20)
  m.spaces[a].keeps = 0
  let x = m.addTab("https://a.test/", space = 0)
  let y = m.addTab("https://b.test/", space = a, front = false)
  let z = m.addTab("https://c.test/", space = 0, front = false)
  for id in [x, y, z]: withRow(m, id, r): r.used = 1
  withRow(m, z, r): r.awake = true
  m.spaces[0].active = 0; m.spaces[a].active = 0
  doAssert m.sweep(3600, initHashSet[RowId]()) == @[x] and not m.has(x) and m.has(y) and m.has(z)
  doAssert fromText(m.toText).spaces[0].today[0].awake

# ---- projects at GitHub and GitLab; unread counts ----
block:
  doAssert forgeAt("https://github.com/foxoman/retroui") == forgeAt("https://github.com/foxoman/retroui/pulls") and forgeAt("https://github.com/foxoman") == ""
  doAssert "/issues?" in forgeAt("https://github.com/nim-lang/Nim/issues?q=x") and forgeAt("https://gitlab.com/a/b/c/-/issues") == "https://gitlab.com/api/v4/projects/a%2Fb%2Fc/issues?state=opened&order_by=updated_at&per_page=20"
  let l = forgeOf("""[{"number":3,"title":"One","html_url":"https://github.com/a/b/pull/3","state":"open","draft":true,"merged_at":null},
    {"number":2,"title":"Two","html_url":"https://github.com/a/b/pull/2","state":"closed","merged_at":"2026-01-01"},{"iid":9,"title":"L","web_url":"https://gitlab.com/a/b/-/issues/9","state":"opened"},{"title":"bad","html_url":"javascript:1"}]""")
  doAssert l.len == 3 and l[0].mark == "draft" and l[1].mark == "merged" and l[2] == ("#9 L", "https://gitlab.com/a/b/-/issues/9", "open")
  doAssert forgeOf("{}").len == 0 and forgeOf("rubbish").len == 0
  doAssert countIn("(3) Inbox") == 3 and countIn("Inbox (12) - me@x") == 12 and countIn("[2] Chat") == 2 and countIn("Dune (2021)") == 0 and countIn("f(3)") == 0 and countIn("(99+) X") == 99 and countIn("Inbox") == 0
echo "test_model, 1.4: ok"
