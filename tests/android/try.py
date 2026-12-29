#!/usr/bin/env python3
"""Qaws tried on a device or an emulator, by itself:  python3 tests/android/try.py build/qaws-VERSION-x86_64.apk

For a build with DEBUG=1, which says what it does in Android's log. A page is opened and must be drawn; it answers a
press; it draws in 3D (WebGL); a film plays (VP9 and H.264, through the device's decoder); a key for a protected one can be asked for; the pages
are in isolated processes; none fell over. Says what did not, and ends with 1. Needs adb and, for the films, ffmpeg.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import http.server, os, re, shutil, subprocess, sys, tempfile, threading, time

ID, PORT = "net.foxoman.qaws", 8399
SLOW = float(os.environ.get("SLOW", "1"))                       # (an emulator with no KVM: SLOW=6)
told, asked = [], threading.Event()

PAGE = b"""<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width"><title>Try</title>
<body style="font:20px sans-serif"><h1>A page</h1><button id=b style="position:fixed;inset:0;opacity:.01" onclick="say('press')">press</button>
<video id=v muted playsinline loop width=320></video><script>
const say=t=>fetch('/say?'+encodeURIComponent(t)), v=document.getElementById('v');
async function film(name,url){v.src=url;let ok=false;try{await v.play();const t=v.currentTime;
  for(let i=0;i<60&&!ok;i++){await new Promise(r=>setTimeout(r,500));ok=v.currentTime>t+1&&v.getVideoPlaybackQuality().totalVideoFrames>2}}catch(e){say(name+' '+e.name)}
  say(name+(ok?' plays':' does not play'))}
(async()=>{say('open');
const c=document.createElement('canvas'),g=c.getContext('webgl2')||c.getContext('webgl');
if(g){g.clearColor(0,1,0,1);g.clear(g.COLOR_BUFFER_BIT);const p=new Uint8Array(4);g.readPixels(0,0,1,1,g.RGBA,g.UNSIGNED_BYTE,p);say('3d '+p)}else say('no 3d');
try{const a=await navigator.requestMediaKeySystemAccess('com.widevine.alpha',[{initDataTypes:['cenc'],videoCapabilities:[{contentType:'video/mp4; codecs="avc1.42E01E"'}]}]);
  await a.createMediaKeys();say('key ready')}catch(e){say('key '+e.name)}
await film('vp9','/f.webm');await film('h264','/f.mp4');say('end')})()</script>"""

class H(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_GET(s):
        p = s.path.split("?")[0]
        if p == "/say":
            told.append(http.server.urllib.parse.unquote(s.path[5:]))
            print("   ", told[-1], flush=True)
            b, k = b"", "text/plain"
        elif p.startswith("/f."):
            f = os.path.join(FILMS, p[1:])
            b, k = open(f, "rb").read() if os.path.isfile(f) else b"", "video/" + p[3:]
        else: b, k = PAGE, "text/html"
        a, z, r = 0, len(b) - 1, s.headers.get("range")
        if r and b:
            m = re.match(r"bytes=(\d+)-(\d*)", r)
            a, z = int(m[1]), int(m[2] or z)
            s.send_response(206)
            s.send_header("content-range", f"bytes {a}-{z}/{len(b)}")
        else: s.send_response(200)
        s.send_header("content-type", k)
        s.send_header("accept-ranges", "bytes")
        s.send_header("content-length", str(z - a + 1))
        s.end_headers()
        s.wfile.write(b[a:z + 1])

def adb(*a, **k): return subprocess.run([shutil.which("adb") or os.environ["ANDROID_HOME"] + "/platform-tools/adb", *a], capture_output=True, text=True, errors="replace", timeout=600, **k).stdout
def until(what, seconds):
    end = time.time() + seconds * SLOW
    while time.time() < end:
        r = what()
        if r: return r
        time.sleep(1)
    return False

FILMS = tempfile.mkdtemp()
if shutil.which("ffmpeg"):
    for f, how in (("f.webm", "-c:v libvpx-vp9 -b:v 150k"), ("f.mp4", "-c:v libx264 -profile:v baseline -movflags +faststart")):
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i", "testsrc=s=320x180:r=10", "-t", "20", "-pix_fmt", "yuv420p", "-g", "20", *how.split(), os.path.join(FILMS, f)], check=True)
threading.Thread(target=http.server.ThreadingHTTPServer(("0.0.0.0", PORT), H).serve_forever, daemon=True).start()

bad = []
def must(ok, what):
    print(("  ok   " if ok else "  NOT  ") + what, flush=True)
    if not ok: bad.append(what)

if len(sys.argv) > 1: must("Success" in adb("install", "-r", "-d", sys.argv[1]), "installed")
adb("reverse", f"tcp:{PORT}", f"tcp:{PORT}")
adb("shell", "am", "force-stop", ID)
adb("logcat", "-c")
adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", f"http://127.0.0.1:{PORT}/try", "-n", ID + "/org.retro.RetroActivity")
log = lambda: adb("logcat", "-d", "-s", "uirelays:I", "AndroidRuntime:E", "DEBUG:F")
must(until(lambda: "open" in told, 60), "a page opens")
must(until(lambda: "QAWS < paint" in log(), 30), "it is drawn")
must("3d 0,255,0,255" in told, "it draws in 3D")
must(until(lambda: any(t.startswith("key") for t in told), 30) and "key ready" in told, "a key for protected films can be asked for")
if os.listdir(FILMS):
    until(lambda: "end" in told, 90)
    for f in ("vp9", "h264"): must(f + " plays" in told, f + " plays")
size = re.search(r"(\d+)x(\d+)", adb("shell", "wm", "size"))
for _ in range(4):
    adb("shell", "input", "tap", str(int(size[1]) * 2 // 3), str(int(size[2]) // 2))
    if until(lambda: "press" in told, 5): break
must("press" in told, "a press reaches the page")
must(re.search(r"u\d+_i\d+\s.*" + re.escape(ID), adb("shell", "ps", "-A", "-o", "USER,NAME")) is not None, "its pages are in isolated processes")
l = log()
must("FATAL EXCEPTION" not in l and "QAWS < gone" not in l and "signal " not in l, "nothing fell over")
if bad:
    print("\n".join([x for x in l.splitlines() if re.search(r"QAWS < (gone|trouble|error)|FATAL|Error|\tat ", x) and "settings" not in x][-60:]))
    sys.exit("did not: " + ", ".join(bad))
