## A page through the engine, nothing else: what it says, on the screen (tests/android/README).
import std/json
import retroui
import ../../src/qaws/engine
var log: seq[string]
var began = 0
onSay = proc (event: string; j: JsonNode) =
  let s = event & " " & $j
  echo "PROBE ", s
  log.add s
  if log.len > 12: log.delete(0)
config = %*{"tracking": 2, "prefs": {"gfx.webrender.all": true}}
app "Probe", 1000, 700:
  if ui.frameNo < 3: startEngine()
  if lives.len == 0: openTab(1, "http://10.0.2.2:8080/index.html")
  if hotkeyPressed("Ctrl+L") or button("Reload"): tell(1, "reload", "0")
  let r = place(0, max(dp(200), remainingH() - dp(150)), fill = true)
  drawPage(1, r, clear = true)
  padsOff()
  if not isActive(1) and lives[1].started:
    setActive(1, true, front = true)
  for s in log: label s
