#!/usr/bin/env python3
"""Makes src/qaws/icondata.nim: the line icons the app names, as short lines on a 24 x 24 grid.

  npm i lucide-static && python3 tools/icons.py node_modules/lucide-static/icons

Lucide's icons (ISC licence, THIRD-PARTY.md) are drawn with one round pen 2 wide: an icon is its
pen's path alone, cut here into straight pieces a 128th of a unit exact. The app draws each at the
size it needs (src/qaws/icons.nim) -- no icon font."""
import sys, os, math
from svgelements import SVG, Path, Shape, Line, Close, Move

NAMES = """panel-left panel-right arrow-left arrow-right rotate-cw x plus search globe link copy share-2 sliders-horizontal lock
lock-open shield shield-check shield-off star pin pin-off folder folder-open folder-plus archive download history settings puzzle
columns-2 rows-2 maximize-2 minimize-2 eye eye-off venetian-mask moon sun monitor type languages book-open zap palette image camera
printer file-text trash-2 ellipsis chevron-down chevron-right chevron-left chevron-up check play pause skip-forward skip-back
picture-in-picture-2 volume-2 volume-x house briefcase heart music code gamepad-2 plane shopping-bag graduation-cap coffee leaf flame
circle key-round user bell map-pin mic video clipboard scissors gauge sparkles notebook-pen external-link info triangle-alert
corner-down-left arrow-up-right layers calendar mail cookie wifi-off undo-2 keyboard layout-grid tablet paintbrush import upload
route clock circle-stop battery-charging hard-drive send square-pen list-filter move text-cursor-input car dumbbell utensils
film newspaper rocket cat pen highlighter eraser square minus move-up-right redo-2 rss panels-top-left hand laptop
heading bold list list-checks text-quote captions check-check clipboard-list clipboard-paste git-branch pen-tool presentation
rotate-ccw rows-3 scan smartphone table wifi wrench
qr-code scan-qr-code house-plus monitor-play contact""".split()

def pieces(path):
    out = []
    for sub in Path(path).as_subpaths():
        p = Path(sub)
        pts = []
        for seg in p:
            if isinstance(seg, Move):
                pts.append((seg.end.x, seg.end.y)); continue
            if isinstance(seg, (Line, Close)):
                if seg.end is not None: pts.append((seg.end.x, seg.end.y))
                continue
            n = max(3, min(24, int(seg.length(error=1e-3) / 0.55) + 2))
            for i in range(1, n + 1):
                q = seg.point(i / n); pts.append((q.x, q.y))
        clean = []
        for q in pts:
            t = (round(q[0] * 128), round(q[1] * 128))
            if not clean or clean[-1] != t: clean.append(t)
        if len(clean) == 1: clean.append(clean[0])     # (a dot)
        if clean: out.append(clean)
    return out

def main(folder):
    rows = []
    for n in NAMES:
        svg = SVG.parse(os.path.join(folder, n + ".svg"))
        lines = []
        for e in svg.elements():
            if isinstance(e, Shape): lines += pieces(Path(e))
        rows.append((n, lines))
    with open(os.path.join(os.path.dirname(__file__), "..", "src", "qaws", "icondata.nim"), "w") as f:
        f.write("## Made by tools/icons.py from Lucide's icons (ISC licence): edit that, not this.\n")
        f.write("## Each: its name, and its pen's lines -- x and y in 128ths of a 24 x 24 grid, -1 between two lines.\n\n")
        f.write("type IconData* = tuple[name: string, pts: seq[int16]]\n\nconst Icons*: seq[IconData] = @[\n")
        for n, lines in rows:
            flat = []
            for k, l in enumerate(lines):
                if k: flat.append(-1)
                for x, y in l: flat += [x, y]
            body = ", ".join(str(v) for v in flat)
            f.write(f'  ("{n}", @[{flat[0]}\'i16, {", ".join(str(v) for v in flat[1:])}]),\n')
        f.write("]\n")
    print(len(rows), "icons")
main(sys.argv[1])
