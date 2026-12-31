## Space export and import, link lists.
import std/[strutils, json]
import ../src/qaws/[model, moves]

for u in ["https://a.test/?token=abcdef123", "https://u:p@a.test/", "http://192.168.1.5/", "http://router/", "https://a.test/#access_token=xxxxxxxxx", "http://172.20.0.1/x",
          "https://a.test/x?invite=ABCDEFGH", "http://nas.local/"]: doAssert telling(u), u
for u in ["https://a.test/", "https://a.test/?q=token+ring", "https://a.test/?page=2&keyword=monkeys", "https://172.217.0.1/", "https://a.test/@name"]: doAssert not telling(u), u

var m = start()
let i = m.newSpace("Work \"A\"", "briefcase", 20, "space9")
m.spaces[i].more = @[40]
m.spaces[i].pinned = @[Row(id: m.newId, folder: true, name: "Docs", open: true), Row(id: m.newId, title: "One", url: "https://one.test/now", home: "https://one.test/", depth: 1),
  Row(id: m.newId, title: "Key", home: "https://k.test/?api_key=1234567890", url: "https://k.test/?api_key=1234567890"),
  Row(id: m.newId, folder: true, name: "News", feed: "https://n.test/rss"), Row(id: m.newId, title: "Item", home: "https://n.test/1", url: "https://n.test/1", depth: 1)]
m.spaces[i].today = @[Row(id: m.newId, title: "T", url: "https://today.test/")]
m.favs = @[Fav(row: Row(id: m.newId, title: "F", url: "https://fav.test/", home: "https://fav.test/"), profile: "space9"), Fav(row: Row(id: m.newId, url: "https://mine.test/", home: "https://mine.test/"))]
m.styles = @[Style(site: "one.test", on: true, dark: true, hue: -1, js: "alert(1)", css: "a{}"), Style(site: "else.test", on: true, hue: -1)]
m.routes = @[Route(site: "one.test", space: m.spaces[i].id)]
let t = m.spaceText(i)
doAssert "api_key" notin t and "alert" notin t and "mine.test" notin t and "n.test/1" notin t and "else.test" notin t
doAssert "api_key" in m.spaceText(i, tellingToo = true) and "today.test" notin m.spaceText(i, today = false)
let f = spaceOf(t)
doAssert f.ok and f.space.name == "Work \"A\"" and f.space.pinned.len == 3 and f.space.pinned[1].depth == 1 and f.space.pinned[1].url == "https://one.test/" and f.styles.len == 1 and f.styles[0].js == ""
var n = start()
let k = n.putIn(f, true)
doAssert n.spaces[k].pinned.len == 3 and n.spaces[k].profile.len > 0 and n.favs.len == 1 and n.favs[0].profile == n.spaces[k].profile and n.routes[0].space == n.spaces[k].id and n.spaces[k].more == @[40]
doAssert fromText(n.toText).spaces[k].pinned.len == 3
doAssert not spaceOf("{}").ok and not spaceOf("x").ok
let bad = spaceOf($(%*{"qaws-space": 1, "name": "B", "pinned": [{"url": "javascript:1"}, {"url": "https://ok.test", "depth": 4}, {"folder": true, "feed": "file:///x", "glyph": "photo:../x"}], "styles": [{"site": "*", "css": "x"}]}))
doAssert bad.ok and bad.space.pinned.len == 2 and bad.space.pinned[0].depth == 0 and bad.space.pinned[1].feed == "" and bad.space.pinned[1].glyph == "" and bad.styles.len == 0

let l = linksOf("""My list
Nim
https://nim-lang.org/

- [Docs](https://nim-lang.org/docs/lib.html), and see https://a.test/x.
1. Hotel: https://h.test/(suite)
https://nim-lang.org/
www.no.test""")
doAssert l.len == 4 and l[0] == ("Nim", "https://nim-lang.org/") and l[1] == ("Docs", "https://nim-lang.org/docs/lib.html") and l[2].url == "https://a.test/x" and l[3] == ("1. Hotel", "https://h.test/(suite)"), $l
let rows = [Row(title: "A", url: "https://a.test/"), Row(folder: true, name: "F"), Row(name: "B", home: "https://b.test/")]
doAssert linksOf(listOf(rows, "Trip")) == @[("A", "https://a.test/"), ("B", "https://b.test/")], $linksOf(listOf(rows, "Trip"))
echo "test_moves: ok"
