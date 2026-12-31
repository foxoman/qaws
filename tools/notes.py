#!/usr/bin/env python3
"""Updates the text of the published GitHub releases from CHANGELOG.md:  python3 tools/notes.py [--dry]

Only the release notes are replaced. The install part with the checksum below them stays as it is. Needs the GitHub CLI
(gh auth login). --dry prints the new text and changes nothing.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "foxoman/qaws"
log = open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8").read()
gh = lambda *a, text=None: subprocess.run(["gh", *a], input=text, capture_output=True, text=True, check=True, encoding="utf-8").stdout

releases = json.loads(gh("api", f"repos/{REPO}/releases?per_page=100"))
number = lambda r: [int(n) for n in re.findall(r"\d+", r["tag_name"])]
for r in sorted(releases, key=number):
    tag = r["tag_name"]
    part = re.search(r"^## %s\n(.*?)(?=^## |\Z)" % re.escape(tag[1:]), log, re.M | re.S)
    if not part:
        print(tag, "is not in the changelog, skipped")
        continue
    # everything from the last horizontal line on is the install part, written by release.py
    old = r["body"].replace("\r\n", "\n")
    tail = old[old.rindex("\n---\n"):] if "\n---\n" in old else ""
    for was, now in (("on Android 8 or newer. It installs over the Qaws you have; one that is 1.3.0 or newer finds this by itself.",
                      "for Android 8 or newer. It updates an existing installation, and Qaws 1.3.0 or newer also finds it by itself."),
                     ("**Install:** `", "**Install:** download `"),
                     ("The `.aab` is for Google Play, not to install.", "The `.aab` file is only for Google Play.")): tail = tail.replace(was, now)
    new = part.group(1).strip() + "\n" + tail
    if new.strip() == old.strip(): print(tag, "is up to date")
    elif "--dry" in sys.argv: print(f"===== {tag}\n{new}")
    else:
        gh("api", "-X", "PATCH", f"repos/{REPO}/releases/{r['id']}", "--input", "-", text=json.dumps({"body": new, "make_latest": "false" if r is not max(releases, key=number) else "true"}))
        print(tag, "updated")
