## The files other browsers and the password apps write, read: nim r tests/test_passfile.nim
import std/unittest
import ../src/qaws/passfile

suite "a file of passwords":
  test "Chrome's and Edge's":
    let b = loginsOf("name,url,username,password,note\r\ngithub.com,https://github.com/login,foxoman,\"a,b\"\"c\",\r\n" &
      "App,android://Hk3-x==@com.example.app/,me,secret,\r\nexample.com,http://example.com:8080/,,only-a-word,\"two\nlines\"\r\n")
    check b.known
    check b.list.len == 2
    check b.list[0] == Brought(origin: "https://github.com", user: "foxoman", pass: "a,b\"c")
    check b.list[1].origin == "http://example.com:8080"
    check b.list[1].user == "" and b.list[1].pass == "only-a-word"
    check b.apps == 1 and b.less == 0

  test "Firefox's":
    let b = loginsOf("\"url\",\"username\",\"password\",\"httpRealm\",\"formActionOrigin\",\"guid\",\"timeCreated\",\"timeLastUsed\",\"timePasswordChanged\"\n" &
      "\"https://accounts.firefox.com\",\"a@b.c\",\"pass word \",,\"https://accounts.firefox.com\",\"{1}\",\"1\",\"2\",\"3\"\n" &
      "\"http://router.lan\",\"admin\",\"x\",\"The router\",,\"{2}\",\"1\",\"2\",\"3\"\n")
    check b.list.len == 2
    check b.list[0].form == "https://accounts.firefox.com" and b.list[0].realm == ""
    check b.list[0].pass == "pass word "
    check b.list[1].realm == "The router" and b.list[1].form == ""

  test "Bitwarden's, 1Password's, KeePass's, with a semicolon, with a mark at its head":
    check loginsOf("folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp\n" &
      ",,login,G,,,0,\"https://g.com/a,https://h.com\",u,p,\n").list.len == 2
    check loginsOf("\xEF\xBB\xBFTitle;Url;Username;Password\nG;g.com;u;p\n").list == @[Brought(origin: "https://g.com", user: "u", pass: "p")]
    check loginsOf("Account\tLogin Name\tPassword\tWeb Site\nx\tu\tp\thttps://k.org/x\n").list[0].origin == "https://k.org"
    check loginsOf("type,name,url,email,username,password\nlogin,P,https://p.me,me@p.me,,s\n").list[0].user == "me@p.me"

  test "the same site and name twice is one, the last":
    let b = loginsOf("url,username,password\nhttps://a.com/1,u,old\nhttps://a.com/2,u,new\nhttps://a.com,v,x\n")
    check b.list.len == 2
    check b.list[0].pass == "new"

  test "what is no such file, and lines that are of no use":
    check not loginsOf("").known
    check not loginsOf("<html><body>Bookmarks</body></html>").known
    check not loginsOf("title,url\na,https://a.com\n").known
    let b = loginsOf("url,username,password\n,u,p\nhttps://a.com,u,\nabout:config,u,p\n\n")
    check b.known and b.list.len == 0 and b.less == 3

  test "a quote never closed ends with the file":
    check loginsOf("url,username,password\nhttps://a.com,\"u,p").list.len == 0

  test "addresses":
    check originOf("HTTPS://User@GitHub.com:443/Login?x=1#y") == "https://github.com"
    check originOf("http://a.com:80/") == "http://a.com"
    check originOf("https://a.com:8443/x") == "https://a.com:8443"
    check originOf("github.com:8443/login") == "https://github.com:8443"
    check originOf("http://[::1]:3000/x") == "http://[::1]:3000"
    for x in ["", "mailto:a@b.com", "javascript:alert(1)", "file:///etc/passwd", "a word", "word", "https://", "https://a b.com", "https://a.com%2f@b"]:
      if x != "https://a.com%2f@b": check originOf(x) == ""
    check originOf("https://a.com%2f@b.com") == "https://b.com"
    check originOf("https://مثال.com/x") == "https://مثال.com"

  test "what is here already":
    let b = loginsOf("url,username,password\nhttps://a.com,u,1\nhttps://b.com,u,2\nhttps://c.com,u,3\n")
    check compared(b.list, [("https://a.com", "u", "1"), ("https://b.com", "u", "old")]) == (1, 1)
