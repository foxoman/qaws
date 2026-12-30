#!/usr/bin/env python3
"""Mends the Retro Nim UI kit that Qaws is built with, a few lines, in a copy of it:  python3 tools/kit.py

- **A list that scrolls was a black block** on a OnePlus 15 (issue #1). The kit draws a frame into a picture it keeps, and
  moves the rows of a list there. Its Vulkan gave the shader that moves them 16 bytes of its numbers and not the last
  ones, which say whether rows are counted from the top; for the window's own pictures it gave all 128. What a graphics
  chip has in bytes nobody gave is its own affair: some have zeros there, others the last frame's. The rows are then read
  upside down, or from outside the picture.
- **An empty box's hint stayed under the word being typed.** A phone's keyboard holds a word till it is done, underlined;
  the box is still empty till then, and "Find a setting" was drawn with it.
- **A box that was cleared came back.** The keyboard was not told, and still held the word: "da", cleared, "da" again was
  "dada".

The kit beside Qaws, or the installed one, stays as it is: a copy of its code goes to build/kit with those lines right, and
its folder is printed. What a newer kit has right already is left as it is; with nothing to mend, nothing is printed and
the kit itself is used.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import os, shutil, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
HELD = "ui.focus == id and ui.composing.len > 0"
MENDS = [
    ("vkdirect.nim", """    let bytes = if vdUpright(vdTarget): 128'u32 else: uint32(max(4, vdInfoOf(prog).paramBytes))
    vk.f.cmdPushConstants(cmd, vdLayout, StageVertexFragment, 0, bytes, addr pblock[0])
""", """    # (all of them each time, those not used zero: what was not given is not known)
    vk.f.cmdPushConstants(cmd, vdLayout, StageVertexFragment, 0, 128, addr pblock[0])
"""),
    # a plain box, a search box and its clear button, rich text
    ("widgets.nim", """    if hint.len > 0 and s.len == 0:
      pushClip(inset(r, 2))
""", f"""    if hint.len > 0 and s.len == 0 and not ({HELD}):
      pushClip(inset(r, 2))
"""),
    ("extras.nim", """  if s.len == 0:
    pushClip(inset(er, 1))
""", f"""  if s.len == 0 and not ({HELD}):
    pushClip(inset(er, 1))
"""),
    ("extras.nim", """  let cw = if s.len > 0: r.h else: 0
""", f"""  let cw = if s.len > 0 or ({HELD}): r.h else: 0
"""),
    ("extras.nim", """    if hit.clicked or (ui.focus == id and keyHit(KeyEsc)):
      s = ""
""", """    if hit.clicked or (ui.focus == id and keyHit(KeyEsc)):
      s = ""
      keyboardForgetNext()
"""),
    # a box emptied by the app: the keyboard starts again on it, once it was told that it is empty
    ("widgets.nim", """    if ui.composing.len > 0: keyboardForget()
""", """    if ui.composing.len > 0 or s.len == 0: keyboardForget()
"""),
    ("core.nim", """proc keyboardForget*() =
""", """var forgetIn = 0                 # (the keyboard is to start again at the end of this frame, 1, or of the next, 2)

proc keyboardForgetNext*() =
  ## The box was emptied after it was drawn: the keyboard starts again on it once the next frame told it so.
  forgetIn = 2
  ui.redraw = true

proc keyboardForget*() =
"""),
    ("core.nim", """  when androidApp: discard systemCall("input.reset", "")
""", """  when androidApp: forgetIn = max(forgetIn, 1)
"""),
    ("core.nim", """proc tellAround() =
""", """proc tellAroundNow() =
"""),
    ("core.nim", """proc hasKeys*(): bool = ui.lastId""", """proc tellAround() =
  tellAroundNow()
  if forgetIn == 0: return
  dec forgetIn
  if forgetIn > 0: ui.redraw = true
  else:
    when androidApp:
      # (more of what it said waits: what is round the caret is told after that, and this after it)
      if systemCall("input.said", "") == "-1":
        forgetIn = 1
        ui.redraw = true
      else: discard systemCall("input.reset", "")

proc hasKeys*(): bool = ui.lastId"""),
    ("richedit.nim", """  if placeholder.len > 0 and d.paras.len == 1 and paraLen(d.paras[0]) == 0:
""", """  if placeholder.len > 0 and d.paras.len == 1 and paraLen(d.paras[0]) == 0 and
     not (focused and ui.composing.len > 0):
"""),
]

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
    texts = {}
    for name, wrong, right in MENDS:
        if name not in texts:
            with open(os.path.join(src, "retroui", name), encoding="utf-8") as f: texts[name] = [f.read(), False]
        if texts[name][0].count(wrong) == 1: texts[name] = [texts[name][0].replace(wrong, right), True]
        else: print("tools/kit.py: not in this kit, left as it is:", name, wrong.strip().split("\n")[0][:70], file=sys.stderr)
    if not any(changed for _, changed in texts.values()): return
    shutil.copytree(src, os.path.join(to, "src"))
    for name, (text, changed) in texts.items():
        if changed:
            with open(os.path.join(to, "src", "retroui", name), "w", encoding="utf-8") as f: f.write(text)
    print(os.path.join(to, "src"))

if __name__ == "__main__": main()
