#!/usr/bin/env python3
"""The stores' pictures that are not the app itself: the icon without its round corners (a store rounds it) and the
wide one over the page. What they show of the app is a picture of it.

  pip install cairocffi pillow && python3 tools/storeart.py TABLET.png

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import math, os, sys
import cairocffi as cairo
from PIL import Image, ImageDraw, ImageFilter, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "fastlane", "metadata", "android", "en-US", "images")
sys.argv, shot = sys.argv[:1], sys.argv[1]
src = open(os.path.join(HERE, "appicon.py"), encoding="utf-8").read().split('make("icon.png"')[0]
exec(compile(src.replace("__file__", repr(os.path.join(HERE, "appicon.py"))), "appicon.py", "exec"))      # (its `mark`)

def picture(s):
    """A cairo surface as a picture."""
    return Image.frombuffer("RGBA", (s.get_width(), s.get_height()), bytes(s.get_data()), "raw", "BGRa", s.get_stride(), 1).copy()

def ground(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s)
    g = cairo.LinearGradient(0, 0, w, h)
    g.add_color_stop_rgb(0, 0x1D / 255, 0x6B / 255, 0xD0 / 255); g.add_color_stop_rgb(1, 0x10 / 255, 0x46 / 255, 0x93 / 255)
    c.set_source(g); c.paint()
    return s, c

os.makedirs(OUT, exist_ok=True)
s, c = ground(512, 512)
mark(c, 256, 256, 330)
picture(s).save(os.path.join(OUT, "icon.png"))

W, H, K = 1024, 500, 2                       # (made twice as large, then down: clean edges)
s, c = ground(W * K, H * K)
mark(c, 112 * K, 150 * K, 104 * K)
im = picture(s)
# the app, its corner toward the middle
a = Image.open(shot).convert("RGB")
h = 430 * K; a = a.resize((a.width * h // a.height, h), Image.LANCZOS)
m = Image.new("L", a.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, a.width - 1, a.height - 1), 16 * K, fill=255)
x, y = 452 * K, 58 * K
sh = Image.new("L", im.size, 0); sh.paste(110, (x, y + 10 * K, x + a.width, y + a.height + 10 * K))
im = Image.composite(Image.new("RGBA", im.size, (6, 20, 48, 255)), im, sh.filter(ImageFilter.GaussianBlur(18 * K)))
im.paste(a, (x, y), m)
d = ImageDraw.Draw(im)
def font(names, size, weight=None):
    import subprocess
    for n in names:
        p = subprocess.run(["fc-match", "-f", "%{file}|%{family}", n], capture_output=True, text=True).stdout.split("|")
        if n.split(":")[0].lower() in p[1].lower():
            f = ImageFont.truetype(p[0], size * K)
            try:
                if weight: f.set_variation_by_axes([v if a["name"] not in (b"Weight", "Weight") else weight for a, v in zip(f.get_variation_axes(), [a["default"] for a in f.get_variation_axes()])])
            except (OSError, AttributeError): pass
            return f
    raise SystemExit("no font: " + ", ".join(names))
d.text((52 * K, 226 * K), "Qaws", font=font(["Roboto"], 76, 700), fill="white")
d.text((250 * K, 238 * K), "قوس", font=font(["Noto Naskh Arabic:bold", "Amiri:bold", "Noto Sans Arabic:bold"], 58), fill=(255, 255, 255, 225), direction="rtl")
f = font(["Roboto"], 27, 400)
for i, t in enumerate(["A calm browser for tablets,", "phones and folds"]): d.text((56 * K, (336 + i * 38) * K), t, font=f, fill=(255, 255, 255, 235))
im.convert("RGB").resize((W, H), Image.LANCZOS).save(os.path.join(OUT, "featureGraphic.png"))
print("icon.png, featureGraphic.png")
