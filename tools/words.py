#!/usr/bin/env python3
"""Says which words of the interface have no Arabic yet: python3 tools/words.py"""
import re, glob, os, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
STR = r'"((?:[^"\\]|\\.)*)"'
have = set(m.group(1) for m in re.finditer(r'\(\s*' + STR + r',\s*"', open("src/qaws/words.nim").read()))
# where words are shown: these calls' strings
CALLS = r'(?:\btr|\btell2|button|menuItem|submenu|label|paragraph|heading|toggle|rowPress|rowSwitch|tableGroup|tableRow|\bsw|\bpick|emptyState|title0|dialog|group|filePicker|head|tool|segmented|told sw|told pick)\b'
seen = {}
for f in sorted(glob.glob("src/qaws/*.nim")) + ["src/qaws.nim"]:
    if f.endswith(("words.nim", "icondata.nim")): continue
    for n, l in enumerate(open(f), 1):
        c = l.split("  # ")[0]
        if re.search(CALLS + r'|iconButton|Acts|about = |hint = |detail = |name = |, "[a-z0-9-]+", "', c) or re.match(r'\s*\(ac|\s*\("', c) or f.endswith("panels.nim") or f.endswith("notes.nim"):
            for m in re.finditer(STR, c):
                t = m.group(1)
                if t in have or not re.search(r'[A-Z][a-z]|[a-z] [a-z]', t): continue
                if re.fullmatch(r'[\w:/.\-+*#?=&%{}<>;|]+', t) and not re.fullmatch(r'[A-Z][a-z]+', t): continue
                if re.search(r'https?://|Ctrl\+|^\\|yyyy|QAWS|<|sans-serif', t): continue
                seen.setdefault(t, f"{os.path.basename(f)}:{n}")
for t, w in seen.items(): print(f"{w}\t{t}")
