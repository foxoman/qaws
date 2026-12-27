## A site on the list of what is kept out, however the list writes it.  nim r -d:retroFonts=none tests/test_lists.nim
import ../src/qaws/state

doAssert listHas(StartHosts, "content.ad") and not listHas(StartHosts, "ontent.ad") and not listHas(StartHosts, "nim-lang.org")
doAssert listHas("# a list\n0.0.0.0 ads.test\r\n||track.test^\nplain.test", "ads.test")
doAssert listHas("||track.test^$third-party", "track.test") and listHas("a.test\nplain.test", "plain.test")
doAssert not listHas("0.0.0.0 ads.test.example\n0.0.0.0 my-ads.test\n0.0.0.0 x.ads.test", "ads.test")
echo "test_lists: ok"
