#!/usr/bin/env python3
"""Bumps the patch version for an engine update: python3 tools/next.py

Used by .github/workflows/engine.yml after `tools/engine.py --take`. Updates the version in all files and adds the
changelog entry and the store notes.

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
assert log.startswith("# Changelog\n\n## " + old), "the changelog does not start with " + old
keep("CHANGELOG.md", log.replace("# Changelog\n\n", f"""# Changelog

## {new}

Engine update

- Updated the Firefox engine to {number} ({of}) with the latest security and bug fixes from Mozilla.

""", 1))
code = "%d%02d%02d" % (int(was[1]), int(was[2]), int(was[3]) + 1)
for lang, words in (("en-US", f"• Updated the Firefox engine to {number} ({of}) with the latest security and bug fixes"),
                    ("ar", f"• تحديث محرك فايرفوكس إلى {number} ({of}) مع آخر إصلاحات الأمان والأخطاء")):
    keep(f"fastlane/metadata/android/{lang}/changelogs/{code}.txt", words + "\n")
print(new)
