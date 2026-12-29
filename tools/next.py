#!/usr/bin/env python3
"""The next small version for a newer engine:  python3 tools/next.py

What .github/workflows/engine.yml does once `tools/engine.py --take` has written the engine down: the last number of
the version one more, everywhere it stands, and a few lines on it in the changelog and for the stores.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
at = lambda p: os.path.join(ROOT, p)
def text(p): return open(at(p), encoding="utf-8").read()
def keep(p, s):
    with open(at(p), "w", encoding="utf-8") as f: f.write(s)

was = re.search(r'^  Version\* = "(\d+)\.(\d+)\.(\d+)"', text("src/qaws/state.nim"), re.M)
old, new = ".".join(was.groups()), f"{was[1]}.{was[2]}.{int(was[3]) + 1}"
engine = text("src/qaws/android/GECKOVIEW").strip()
number, built = engine.split(".")[0], re.search(r"\.(\d{4})(\d{2})(\d{2})\d*$", engine)
of = f"{built[1]}-{built[2]}-{built[3]}" if built else engine

for p, line in (("src/qaws/state.nim", '  Version* = "%s"'), ("qaws.nimble", 'version       = "%s"'), ("src/qaws/android/assets/qaws/manifest.json", '"version": "%s"')):
    s = text(p)
    assert s.count(line % old) == 1, p
    keep(p, s.replace(line % old, line % new))
log = text("CHANGELOG.md")
assert log.startswith("# Changelog\n\n## " + old), "the changelog does not begin with " + old
keep("CHANGELOG.md", log.replace("# Changelog\n\n", f"""# Changelog

## {new}

A newer engine

- Firefox's engine {number}, of {of}: what Mozilla mended in it since, holes in its safety first.

""", 1))
code = "%d%02d%02d" % (int(was[1]), int(was[2]), int(was[3]) + 1)
for lang, words in (("en-US", f"• Firefox's engine {number}, of {of}, with what Mozilla mended in it since"),
                    ("ar", f"• محرك فايرفوكس {number} بتاريخ {of}، بما أصلحته موزيلا فيه منذ الإصدار السابق")):
    keep(f"fastlane/metadata/android/{lang}/changelogs/{code}.txt", words + "\n")
print(new)
