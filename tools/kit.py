#!/usr/bin/env python3
"""Mends one line of the Retro Nim UI kit that Qaws is built with, in a copy of it:  python3 tools/kit.py

The kit draws a frame into a picture it keeps, and moves the rows of a list that scrolls there. Its Vulkan gave the
shader that moves them 16 bytes of its numbers and not the last ones, which say whether rows are counted from the
top; for the window's own pictures it gave all 128. What a graphics chip has in bytes nobody gave is its own affair:
some have zeros there, others the last frame's. The rows are then read upside down, or from outside the picture, and a
list that scrolls is a black block (issue #1, a OnePlus 15).

The kit beside Qaws, or the installed one, stays as it is: a copy of its code goes to build/kit with that line right, and
its folder is printed. A kit that has it right already is used as it is, and nothing is printed.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import os, shutil, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
WRONG = """    let bytes = if vdUpright(vdTarget): 128'u32 else: uint32(max(4, vdInfoOf(prog).paramBytes))
    vk.f.cmdPushConstants(cmd, vdLayout, StageVertexFragment, 0, bytes, addr pblock[0])
"""
RIGHT = """    # (all of them each time, those not used zero: what was not given is not known)
    vk.f.cmdPushConstants(cmd, vdLayout, StageVertexFragment, 0, 128, addr pblock[0])
"""

def kit():
    """The kit's src folder: beside this one, else the one nimble has."""
    for p in ("../foxoman/retroui/src", "../retroui/src"):
        d = os.path.normpath(os.path.join(ROOT, p))
        if os.path.isdir(d): return d
    try: out = subprocess.run(["nimble", "path", "retroui"], capture_output=True, text=True).stdout.split("\n")
    except OSError: out = []
    for d in out:
        for q in (d.strip(), os.path.join(d.strip(), "src")):
            if d.strip() and os.path.isfile(os.path.join(q, "retroui.nim")): return q
    sys.exit("no kit: retroui beside this folder, or nimble install retroui")

def main():
    src, to = kit(), os.path.normpath(os.path.join(ROOT, "build", "kit"))
    shutil.rmtree(to, ignore_errors=True)
    text = open(os.path.join(src, "retroui", "vkdirect.nim"), encoding="utf-8").read()
    if WRONG not in text: return
    shutil.copytree(src, os.path.join(to, "src"))
    with open(os.path.join(to, "src", "retroui", "vkdirect.nim"), "w", encoding="utf-8") as f: f.write(text.replace(WRONG, RIGHT))
    print(os.path.join(to, "src"))

if __name__ == "__main__": main()
