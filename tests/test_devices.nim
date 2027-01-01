## Tab sync between two devices through an encrypted file in a folder.
import std/[os, strutils, json, times]
import retroui, retroui/[vault, jobs]
import ../src/qaws/[model, state, engine, devices]

var m0 = start()
discard m0.addTab("https://a.test/x", "A page")
discard m0.addTab("about:blank", "none")
let p = m0.newSpace("Hidden", "ghost", 0)
m0.spaces[p].private = true
discard m0.addTab("https://secret.test/", "S", space = p)
let t = deviceText("d1", "Tablet", m0, 100, proc (id: int): float = 0.5)
doAssert "secret" notin t and "about:" notin t
let d = deviceOf(t)
doAssert d.name == "Tablet" and d.tabs.len == 1 and d.tabs[0].title == "A page" and d.tabs[0].far == 0.5 and d.tabs[0].space == m0.spaces[0].name
doAssert deviceOf("""{"tabs":[{"u":"javascript:alert(1)"},{"u":"file:///etc"},{"u":"https://ok.test"}]}""").tabs.len == 1

# two devices with the same folder
putEnv("RETRO_SECRETS_DIR", getTempDir() / "qaws-secrets-test")
let dir = getTempDir() / "qaws-devices-test"
removeDir(dir); createDir(dir); createDir(dir / "shared"); createDir(dir / "me")
putEnv("QAWS_DATA", dir / "me")
let k = newVaultKey("blue camel dune")
proc phone(me: string; at: int64; url = "https://b.test/"): string =
  k.seal($(%*{"v": 1, "id": "d2", "name": "Phone", "at": at, "tabs": [{"t": "B", "u": url, "s": "Home", "at": 5, "f": 0.25}],
    "sent": [{"to": me, "u": "https://sent.test/", "t": "Sent", "k": "k1", "at": nowSec(), "f": 0.0}]}))
writeFile(dir / "shared" / "d2.qawstabs", phone("nobody", nowSec() - 60))
writeFile(dir / "shared" / "d3.qawstabs", newVaultKey("other words").seal("{}"))
writeFile(dir / "shared" / "d4.qawstabs", k.seal("{}"))                          # no id
writeFile(dir / "shared" / "junk.qawstabs", "not sealed")
writeFile(dir / "shared" / "empty.qawstabs", "")
writeFile(dir / "shared" / "huge.qawstabs", 'x'.repeat(6_000_000))
m = m0
prefs.syncId = "old"                      # the id of another device, from copied data
var came: seq[string]
onSent = proc (url, title, frm: string; far: float) = came.add url & " " & frm
proc settle() =
  for i in 0 ..< 400:
    if not syncBusy(): break
    sleep(20)
    for h in beginFrameHooks: h()
beginSync(dir / "shared", "blue camel dune", "Tablet")
settle()
doAssert syncWhy == "", syncWhy
let me = prefs.syncId
doAssert me.len > 0 and me != "old"
doAssert others.len == 1 and came.len == 0, $others
# a sync app keeps an older copy and a copy of this device's own file after a conflict
writeFile(dir / "shared" / "d2.qawstabs", phone(me, nowSec()))
writeFile(dir / "shared" / "d2.sync-conflict.qawstabs", phone(me, nowSec() - 500, "https://old.test/"))
writeFile(dir / "shared" / (me & ".sync-conflict.qawstabs"), readFile(dir / "shared" / (me & ".qawstabs")))
look(true)
settle()
doAssert others.len == 1 and others[0].name == "Phone" and others[0].tabs[0].url == "https://b.test/" and came == @["https://sent.test/ Phone"], $others
let mine = readFile(dir / "shared" / (me & ".qawstabs"))
doAssert isSealed(mine) and "a.test" notin mine
doAssert deviceOf(vaultKeyFor(mine, "blue camel dune").unseal(mine)).tabs.len == 1
sendTab(others[0], "https://to.test/", "To you", 0.7)
settle()
let again = readFile(dir / "shared" / (me & ".qawstabs"))
doAssert parseJson(vaultKeyFor(again, "blue camel dune").unseal(again)){"sent"}[0]{"u"}.getStr == "https://to.test/"
doAssert came.len == 1                    # a received tab is not received again
echo "test_devices: ok"
