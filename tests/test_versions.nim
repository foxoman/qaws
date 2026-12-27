## Which release is newer, and what is taken from what it says of itself.  nim r tests/test_versions.nim
import std/[json, strutils]
import ../src/qaws/versions

const Home = "https://github.com/foxoman/qaws"
let sum = "ab".repeat(32)

for (a, b) in [("1.3.1", "1.3.0"), ("1.10.0", "1.9.9"), ("2.0", "1.99.99"), ("v1.3.1", "1.3.0"), ("1.3.0.1", "1.3.0")]:
  doAssert isNewer(a, b), a & " > " & b
  doAssert not isNewer(b, a), b & " < " & a
for (a, b) in [("1.3.0", "1.3.0"), ("1.3", "1.3.0"), ("", "1.0.0"), ("nonsense", "1.0.0"), ("99999999999999999999.0", "99999999999999999999.0")]:
  doAssert not isNewer(a, b), a & " is not after " & b

proc told(url: string; s = sum; page = Home & "/releases/tag/v9.0.0"): string =
  $(%*{"version": "9.0.0", "notes": "Better.", "page": page, "files": {"arm64-v8a": {"url": url, "size": 5, "sha256": s}}})

let good = Home & "/releases/download/v9.0.0/qaws-9.0.0-arm64-v8a.apk"
doAssert readNewer(told(good), "arm64-v8a", Home) == Newer(version: "9.0.0", notes: "Better.", url: good, sum: sum,
                                                          page: Home & "/releases/tag/v9.0.0", size: 5)
doAssert readNewer(told(good), "x86_64", Home).url == ""                        # (none for this device)
doAssert readNewer(told(good, "12"), "arm64-v8a", Home).url == ""               # (no measure, no package)
doAssert readNewer(told(good, "zz".repeat(32)), "arm64-v8a", Home).url == ""
doAssert readNewer(told("https://example.com/qaws.apk"), "arm64-v8a", Home).url == ""
doAssert readNewer(told(Home & ".example.com/releases/download/x.apk"), "arm64-v8a", Home).url == ""
doAssert readNewer(told(good, page = "https://example.com"), "arm64-v8a", Home).page == Home & "/releases"
doAssert readNewer("{}", "arm64-v8a", Home).url == ""
echo "versions: ok"
