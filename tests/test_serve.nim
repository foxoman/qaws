## The `qaws` command: what it answers, and what it never does.
import std/[json, strutils, os]
import ../src/qaws/[model, state, engine, acts, serve]
putEnv("QAWS_DATA", getTempDir() / "qaws-serve-test"); createDir(getEnv("QAWS_DATA"))
m = start()
let a = m.addTab("https://a.test/", "A\tpage")
let p = m.newSpace("Hidden", "ghost", 0)
m.spaces[p].private = true
let s = m.addTab("https://secret.test/", "S", space = p, front = false)
m.at = 0
var got = ""
proc say(body: string): string =
  got = "(nothing)"
  serve(body, proc (t: string) = got = t)
  got
doAssert "a.test" in say("""{"cmd":"tabs"}""") and "secret" notin got and "Hidden" notin got and "A page" in got
doAssert say("""{"cmd":"close","tab":""" & $s & "}").startsWith("error") and m.has(s)
doAssert say("""{"cmd":"text","tab":""" & $s & "}") == "error: there is no such tab"
doAssert say("""{"cmd":"open","url":"javascript:alert(1)"}""").startsWith("error") and say("""{"cmd":"open","url":"file:///etc/passwd"}""").startsWith("error")
doAssert say("""{"cmd":"open","url":"https://b.test/","space":"Hidden"}""").startsWith("error")
doAssert say("""{"cmd":"open","url":"https://b.test/"}""").startsWith("opened") and "b.test" in say("""{"cmd":"tabs"}""")
doAssert say("x").contains("error") and say("""{"cmd":"rm"}""").startsWith("error")
let t = parseJson(say("""{"jsonrpc":"2.0","id":1,"method":"tools/list"}"""))
doAssert t{"result"}{"tools"}.len == Tools.len and say("""{"jsonrpc":"2.0","method":"notifications/initialized"}""") == ""
doAssert "a.test" in parseJson(say("""{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"tabs"}}""")){"result"}{"content"}[0]{"text"}.getStr
doAssert parseJson(say("""{"jsonrpc":"2.0","id":3,"method":"x"}""")){"error"}{"code"}.getInt == -32601
m.at = p
doAssert say("""{"cmd":"click","what":"x"}""").startsWith("error") and say("""{"cmd":"open","url":"https://c.test"}""").startsWith("error")
doAssert newKey().len == 40 and newKey() != newKey()
let c = command("KEY123")
doAssert "K=KEY123\n" in c and c.count("QAWS") == 2
writeFile(getTempDir() / "qaws-cmd.sh", c)
echo "test_serve: ok"
