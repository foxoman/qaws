#!/usr/bin/env python3
"""Draws the app's icon: assets/icon.png (whole), icon-fg.png (its front layer, Android 8 and later).

  pip install cairocffi && python3 tools/appicon.py"""
import math, os
import cairocffi as cairo
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
def mark(c, cx, cy, size):
    u = size / 100; y = cy + 20 * u
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_source_rgb(1, 1, 1)
    c.set_line_width(11 * u); c.new_path(); c.arc(cx, y, 34.5 * u + 0, math.pi * 1.07, math.pi * 1.93); c.stroke()
    ex, ey = 34 * u, y - 7.6 * u
    c.set_line_width(3.4 * u); c.move_to(cx - ex, ey); c.line_to(cx, y + 20 * u); c.line_to(cx + ex, ey); c.stroke()
    c.set_line_width(6 * u); c.move_to(cx, y + 20 * u); c.line_to(cx, y - 54 * u); c.stroke()
    c.move_to(cx - 11 * u, y - 43 * u); c.line_to(cx, y - 54 * u); c.line_to(cx + 11 * u, y - 43 * u); c.stroke()
def make(name, n, size, back=True, dy=0):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n); c = cairo.Context(s)
    if back:
        r = n * 0.23; c.new_sub_path()
        for x, y, a in ((n - r, r, -0.5), (n - r, n - r, 0), (r, n - r, 0.5), (r, r, 1)): c.arc(x, y, r, a * math.pi, (a + 0.5) * math.pi)
        c.close_path(); c.set_source_rgb(0x18 / 255, 0x5F / 255, 0xBE / 255); c.fill()
    mark(c, n / 2, n / 2 + dy, size); s.write_to_png(os.path.join(HERE, name))
make("icon.png", 512, 330)
make("icon-fg.png", 432, 190, back=False)
