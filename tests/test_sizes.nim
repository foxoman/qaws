## The person's large text: how much of it makes everything larger, how much the letters alone.
import ../src/qaws/[look, omni]

# (nothing asked for: nothing changed, at any size)
for w in [320, 360, 412, 800, 1280]: doAssert larger(100, w) == (1.0, 100) and larger(85, w) == (1.0, 85)
# (a little larger: the letters take it)
doAssert larger(115, 412) == (1.0, 115)
# (a tablet has room for all of it)
let t = larger(200, 800)
doAssert t.text == 115 and abs(t.all * 1.15 - 2) < 0.01
# (a phone keeps 330 points, and its letters grow by half at most)
for w in [320, 360, 390, 412, 480]:
  for p in [130, 150, 200, 300]:
    let g = larger(p, w)
    doAssert g.all >= 1 and float(w) / g.all >= min(float(w), 329.9) and g.text in 100 .. 150, $g
    doAssert g.all * float(g.text) / 100 <= float(p) / 100 + 0.02

# (days, times and letters as a page may write them)
doAssert dateIn("2026-02-31", 2000, 1, 1) == (2026, 2, 28) and dateIn("2028-02-31T10:00", 2000, 1, 1) == (2028, 2, 29)
doAssert dateIn("2026-12", 2000, 1, 1) == (2026, 12, 1) and dateIn("x", 2000, 1, 2) == (2000, 1, 2) and dateIn("2026-13-01", 1, 1, 1) == (1, 1, 1)
doAssert timeIn("14:30") == (14, 30) and timeIn("24:00") == (12, 0) and timeIn("") == (12, 0)
doAssert cut("\u0642\u0648\u0633", 3) == "\u0642" and cut("abc", 5) == "abc" and "\u0642\u0648\u0633"[ends("\u0642\u0648\u0633", 3) .. ^1] == "\u0633"
echo "sizes: ok"
