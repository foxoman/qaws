#!/usr/bin/env python3
"""Collects the files of a release: python3 tools/release.py DIST

Copies to DIST: the APK, the Google Play bundle if it was built, the native library with symbols for reading crash
reports, and update.json, which the app downloads to find a new version (version, what is new, APK URL, size and
SHA-256).

--check   only checks that the version is the same in all files and at the top of the changelog

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import hashlib, json, os, re, shutil, sys, zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
at = lambda *p: os.path.join(ROOT, *p)
text = lambda *p: open(at(*p), encoding="utf-8").read()

state = text("src", "qaws", "state.nim")
version = re.search(r'^  Version\* = "(.*)"', state, re.M).group(1)
home = re.search(r'^  Home\* = "(.*)"', state, re.M).group(1)

def notes():
    """Changelog section of this version."""
    m = re.search(r"^## %s\b[^\n]*\n(.*?)(?=^## |\Z)" % re.escape(version), text("CHANGELOG.md"), re.M | re.S)
    if not m: sys.exit("CHANGELOG.md has no entry for " + version)
    return m.group(1).strip()

def told(n):
    """Only its headings, shown in the app. The full text is on the release page."""
    h = [l.strip() for l in n.splitlines() if l and l[0] not in "-# \t"]
    s = ""
    for l in h:
        if len(s) + len(l) > 380: break
        s += ("\n" if s else "") + l
    return s

def check():
    other = {"qaws.nimble": r'^version\s*=\s*"(.*)"', "src/qaws/android/assets/qaws/manifest.json": r'"version":\s*"(.*)"'}
    for f, r in other.items():
        v = re.search(r, text(*f.split("/")), re.M).group(1)
        if v != version: sys.exit("%s says %s, state.nim %s" % (f, v, version))
    if not told(notes()): sys.exit("the changelog entry has no headings")
    print("version", version)

def main():
    check()
    if "--check" in sys.argv: return
    dist = sys.argv[1]
    os.makedirs(dist, exist_ok=True)
    files = {}
    for abi, short in (("arm64-v8a", "arm64"), ("x86_64", "x86_64")):
        apk = "qaws-%s-%s.apk" % (version, short)
        if not os.path.isfile(at("build", apk)): continue
        shutil.copy(at("build", apk), dist)
        b = open(at("build", apk), "rb").read()
        files[abi] = {"url": "%s/releases/download/v%s/%s" % (home, version, apk), "size": len(b), "sha256": hashlib.sha256(b).hexdigest()}
        names = at("build", apk[:-4] + "-symbols")
        if os.path.isdir(names):
            with zipfile.ZipFile(os.path.join(dist, apk[:-4] + "-symbols.zip"), "w", zipfile.ZIP_DEFLATED) as z:
                for d, _, l in os.walk(names):
                    for f in l: z.write(os.path.join(d, f), os.path.relpath(os.path.join(d, f), at("build")))
    if "arm64-v8a" not in files: sys.exit("no APK for arm64 in build/")
    aab = "qaws-%s-play.aab" % version
    if os.path.isfile(at("build", aab)): shutil.copy(at("build", aab), dist)
    n = notes()
    with open(os.path.join(dist, "update.json"), "w", encoding="utf-8") as f:
        json.dump({"version": version, "notes": told(n), "page": "%s/releases/tag/v%s" % (home, version), "files": files}, f, ensure_ascii=False, indent=1)
    a = files["arm64-v8a"]
    with open(os.path.join(dist, "notes.md"), "w", encoding="utf-8") as f:
        f.write(n + "\n\n---\n\n**Install:** download `qaws-%s-arm64.apk` (%.0f MB) for Android 8 or newer. It updates an existing installation, "
                "and Qaws 1.3.0 or newer also finds it by itself.\nThe `.aab` file is only for Google Play.\n\nSHA-256 of the APK: `%s`\n" % (version, a["size"] / 1e6, a["sha256"]))
    for f in sorted(os.listdir(dist)): print("%12d  %s" % (os.path.getsize(os.path.join(dist, f)), f))

main()
