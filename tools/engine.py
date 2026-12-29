#!/usr/bin/env python3
"""Makes the engine Qaws is built with out of the one Mozilla gives: python3 tools/engine.py ABI

GeckoView as it comes from Mozilla's Maven (its version in src/qaws/android/GECKOVIEW, its fingerprints in
GECKOVIEW.sha256 beside it), with four things done to it, none of which needs the engine itself to be built:

- `JAVA`: a page in an isolated process reaches the device's decoders and its key for protected films, through the
  app's process (src/qaws/android/engine/MediaBroker.java). So pages can be in such processes, which Android lets do
  next to nothing, and films play in them all the same.
- `SCRIPTS`: a page that is closed is let go of whole.
- `UNUSED`: what Qaws never opens is left out: the texts of 97 languages it is not in, the far end of Firefox's
  developer tools, the parts by which a test drives a browser, machine learning, the crash reporter. What is kept is
  looked through for a name of what is not (`LEFT`).
- `bare`: the tables by which a debugger walks back through the engine's functions are left out of its library.

Each change says what it looks for, and stops the build where the engine is another one now: look at it then, and at
whether it is still needed. The result is a folder laid out as a Maven repository, build/engine, and its version is the
engine's with a number more; it is made again only when the engine or this file changed. The changed files are under the
Mozilla Public License 2.0, as those they were.

  python3 tools/engine.py arm64-v8a      ... and says the version (UNWIND=1: with those tables, to follow a crash)
  python3 tools/engine.py --newest       the newest engine Mozilla has given, and whether it is this one
  python3 tools/engine.py --take V       takes version V: writes it down, with its fingerprints

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import glob, hashlib, io, os, re, shutil, struct, subprocess, sys, tempfile, urllib.request, zipfile, zlib

try:
    import deflate
    def pack(b): return deflate.deflate_compress(b, 12)
except ImportError:
    def pack(b):
        c = zlib.compressobj(9, zlib.DEFLATED, -15, 9)
        return c.compress(b) + c.flush()

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OF = os.path.join(HERE, "src/qaws/android")
MOZILLA, GOOGLE = "https://maven.mozilla.org/maven2/", "https://dl.google.com/android/maven2/"
CENTRAL = "https://repo1.maven.org/maven2/"
ABIS = ("arm64-v8a", "x86_64")
UNWIND = os.environ.get("UNWIND", "")

# ---- its Java ------------------------------------------------------------------------------------------------

ISOLATED = "android.os.Process.isIsolated()"
# The engine asks GeckoAppShell.isIsolatedProcess() to know whether a page's process reaches the decoders: through the
# app's process it does now, and the answer is no (`answered`; that class is Mozilla's own for the rest). What asked the
# same for its own ends asks Android.
JAVA = {
    "org/mozilla/gecko/mozglue/GeckoLoader.java": [(
"    if (!GeckoAppShell.isIsolatedProcess()) {", "    if (!" + ISOLATED + ") {")],
    # The app's end of the line, and the page's.
    "org/mozilla/gecko/process/GeckoProcessManager.java": [(
"""    @Override // IProcessManager
    public void getEditableParent(final IGeckoEditableChild child, final long tabId) {
""", """    @Override
    public boolean onTransact(
        final int code, final android.os.Parcel data, final android.os.Parcel reply, final int flags)
        throws RemoteException {
      return org.mozilla.gecko.media.MediaBroker.onTransact(code, data, reply)
          || super.onTransact(code, data, reply, flags);
    }

    @Override // IProcessManager
    public void getEditableParent(final IGeckoEditableChild child, final long tabId) {
""")],
    "org/mozilla/gecko/process/GeckoServiceChildProcess.java": [(
"""  public static ISurfaceAllocator getSurfaceAllocator(final IBinder client) throws RemoteException {
    return sProcessManager.getSurfaceAllocator(client);
  }
""", """  public static ISurfaceAllocator getSurfaceAllocator(final IBinder client) throws RemoteException {
    return sProcessManager.getSurfaceAllocator(client);
  }

  /** (Qaws) The line to the app's process. */
  public static IBinder getParent() {
    return sProcessManager == null ? null : sProcessManager.asBinder();
  }
""")],
    "org/mozilla/gecko/media/RemoteManager.java": [(
"""    private boolean connect() {
""", """    // (Qaws) An isolated process may not bind a service: the app's process has it, and hands it over.
    private boolean connectThroughApp() {
      try {
        final IBinder parent = org.mozilla.gecko.process.GeckoServiceChildProcess.getParent();
        final IBinder service = parent == null ? null : MediaBroker.get(parent, mClient);
        if (service != null) {
          onServiceConnected(null, service);
        }
      } catch (final RemoteException e) {
        Log.e(LOGTAG, "no media service", e);
      }
      return mRemote != null;
    }

    private boolean connect() {
      if (ISOLATED) {
        return connectThroughApp();
      }
"""), (
"""  RemoteConnection mConnection = new RemoteConnection();
""", """  RemoteConnection mConnection = new RemoteConnection();

  private static final boolean ISOLATED = """ + ISOLATED + """;
  private final IBinder mClient = new android.os.Binder();
"""), (
"""  public void binderDied() {
    Log.e(LOGTAG, "remote codec is dead");
""", """  public void binderDied() {
    Log.e(LOGTAG, "remote codec is dead");
    if (ISOLATED) {
      mConnection.unlink(); // (nobody else says that it is gone)
    }
"""), (
"""    mConnection.unlink();
    final Context appCtxt = GeckoAppShell.getApplicationContext();
""", """    mConnection.unlink();
    if (ISOLATED) {
      try {
        MediaBroker.let(org.mozilla.gecko.process.GeckoServiceChildProcess.getParent(), mClient);
      } catch (final RemoteException e) {
        Log.e(LOGTAG, "the app is gone", e);
      }
      return;
    }
    final Context appCtxt = GeckoAppShell.getApplicationContext();
""")],
    # Live streams (HLS) are taken apart in the page's process, which may not ask Android what it can decode, nor be
    # told of the network's changes. What every device decodes is taken as such.
    "org/mozilla/gecko/media/GeckoHlsPlayer.java": [(
"new DefaultBandwidthMeter.Builder(ctx)", "new DefaultBandwidthMeter.Builder(" + ISOLATED + " ? null : ctx)"), (
"""    mTrackSelector = new DefaultTrackSelector(ctx, new AdaptiveTrackSelection.Factory());
""", """    mTrackSelector = new DefaultTrackSelector(ctx, new AdaptiveTrackSelection.Factory());
    if (""" + ISOLATED + """) { // (Qaws) nor what the loudspeakers and the captions are set to
      mTrackSelector.setParameters(
          mTrackSelector
              .buildUponParameters()
              .setPreferredTextLanguages()
              .setConstrainAudioChannelCountToDeviceCapabilities(false));
    }
"""), (
"""            .setBandwidthMeter(bandwidthMeter)
            .build();""", """            .setBandwidthMeter(bandwidthMeter)
            .setUsePlatformDiagnostics(false)
            .build();""")],
    "org/mozilla/gecko/media/GeckoHlsAudioRenderer.java": [(
"""    List<MediaCodecInfo> decoderInfos = null;
""", """    if (""" + ISOLATED + """) { // (Qaws) it may not ask: what every device decodes
      return MimeTypes.AUDIO_AAC.equals(mimeType) || MimeTypes.AUDIO_MPEG.equals(mimeType)
          ? RendererCapabilities.create(
              C.FORMAT_HANDLED,
              RendererCapabilities.ADAPTIVE_NOT_SEAMLESS,
              RendererCapabilities.TUNNELING_NOT_SUPPORTED)
          : RendererCapabilities.create(C.FORMAT_UNSUPPORTED_SUBTYPE);
    }
    List<MediaCodecInfo> decoderInfos = null;
""")],
    "org/mozilla/gecko/media/GeckoHlsVideoRenderer.java": [(
"""    List<MediaCodecInfo> decoderInfos = null;
""", """    if (""" + ISOLATED + """) { // (Qaws) it may not ask: what every device decodes
      if (!MimeTypes.VIDEO_H264.equals(mimeType)) {
        return RendererCapabilities.create(C.FORMAT_UNSUPPORTED_SUBTYPE);
      }
      return RendererCapabilities.create(
          format.width > 1920 || format.height > 1920 ? C.FORMAT_EXCEEDS_CAPABILITIES : C.FORMAT_HANDLED,
          RendererCapabilities.ADAPTIVE_SEAMLESS,
          RendererCapabilities.TUNNELING_NOT_SUPPORTED);
    }

    List<MediaCodecInfo> decoderInfos = null;
""")],
}

# ---- its scripts ---------------------------------------------------------------------------------------------

SCRIPTS = {
    # Each page has a window of the engine's own round it. As the page is closed, that window's script takes its parts
    # down but leaves them, and itself, written down as listeners: engine and script then hold each other for good, some
    # 400 KB for every tab closed or put to sleep. These lines take the listeners back.
    "chrome/geckoview/content/geckoview.js": [(
"""        module.onDestroy();
      });

      this._modules.clear();
""", """        module.onDestroy();
        module.impl?._eventProxy?.unregisterListener();
      });
      WindowEventDispatcher.unregisterListener(this, [
        "GeckoView:UpdateModuleState",
        "GeckoView:UpdateInitData",
        "GeckoView:UpdateSettings",
      ]);

      this._modules.clear();
""")],
}

# ---- what Qaws never opens -----------------------------------------------------------------------------------

LANGUAGES = ("en-US", "ar")          # (those Qaws asks the engine for: state.nim, "locales")
DEVTOOLS, DRIVEN, LEARNS = "chrome/devtools/", "chrome/remote/", "chrome/toolkit/content/global/ml/"
UNUSED = {                           # folder: its address in the engine
    DEVTOOLS + "modules/devtools/": "resource://devtools/",         # Firefox on a computer looking into a page here
    DEVTOOLS: "chrome://devtools/",
    DRIVEN + "content/": "chrome://remote/content/",                # a test driving the browser
    LEARNS: "chrome://global/content/ml/",                          # machine learning
}
NEEDED = (
    DEVTOOLS + "modules/devtools/shared/security/DevToolsSocketStatus.sys.mjs",     # (whether somebody looks in: nobody)
    DRIVEN + "content/shared/AppInfo.sys.mjs",                      # (the error page reads the system's name with it)
    DRIVEN + "content/components/Marionette.sys.mjs", DRIVEN + "content/components/RemoteAgent.sys.mjs",    # (`NOBODY`)
    LEARNS + "AIFeature.sys.mjs", LEARNS + "EngineProcess.sys.mjs", # (the translator is made of these)
)
LEFT = (                             # files that name what is left out, and never ask for it in Qaws
    "chrome/chrome.manifest", "modules/ExtensionParent.sys.mjs", "modules/GeckoViewRemoteDebugger.sys.mjs",
    "modules/URLKeywordAnalyzer.sys.mjs", "modules/URLKeywordStopWords.sys.mjs", "modules/shared/FormAutofillML.sys.mjs",
    "chrome/toolkit/content/extensions/parent/ext-trial-ml.js", "chrome/toolkit/content/global/aboutLogging/aboutLogging.mjs",
    "chrome/toolkit/content/global/contentAreaUtils.js", "moz-src/toolkit/components/ml/",
)
LIBRARIES = ("libcrashhelper.so", "libcrashtools.so")           # (they write down for Mozilla how it fell over)

# A page may ask whether a program drives the browser (navigator.webdriver), and the engine asks these two. Each opened
# a door for one, where a setting or a variable said so. Now there is no door, and the answer is always no.
NOBODY = """/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this file,
 * You can obtain one at http://mozilla.org/MPL/2.0/. */

// (Qaws) Nothing drives this browser from outside.
class Nobody {
  running = false;
  isBrowserAutomationRunning = false;
  debuggerAddress = null;
  helpInfo = "";
  handle() {}
  observe() {}
  startAtRuntime() {
    throw Components.Exception("", Cr.NS_ERROR_NOT_AVAILABLE);
  }
  QueryInterface = ChromeUtils.generateQI([
    "nsICommandLineHandler",
    "nsIObserver",
    "%s",
  ]);
}

export var %s = new Nobody();
export var %sFactory = function () {
  return %s;
};
"""
WHOLE = {DRIVEN + f"content/components/{n}.sys.mjs": NOBODY % ("nsI" + n, n, n, n) for n in ("Marionette", "RemoteAgent")}

def unused(name):
    if name in NEEDED: return False
    if name.startswith(tuple(UNUSED)): return True
    m = re.match(r"(?:chrome|localization)/([a-z]{2,3}(?:-[A-Z]{2})?)/", name)
    return m is not None and m[1] not in LANGUAGES

def text_of(name, b):
    """A file of omni.ja as it goes into Qaws."""
    if name == "res/multilocale.txt": return ",".join(sorted(LANGUAGES)).encode()
    if name.endswith(".manifest"):                                  # (the lines of what is not there)
        out = []
        for l in b.decode().splitlines(True):
            p = l.split()
            if len(p) > 3 and p[0] == "locale" and p[2] not in LANGUAGES: continue
            if len(p) > 1 and p[0] == "manifest" and unused(os.path.normpath(os.path.join(os.path.dirname(name), p[1]))): continue
            out.append(l)
        return "".join(out).encode()
    if name in SCRIPTS: return changed(name, b.decode(), SCRIPTS[name]).encode()
    if name in WHOLE: return WHOLE[name].encode()
    return b

def missed(gone, kept):
    """What is kept and names a file that is not: each is one of `LEFT`, or somebody must look."""
    gone = {n.replace(d, at, 1) for n in gone for d, at in UNUSED.items() if n.startswith(d)}
    says = re.compile(b"(?:" + b"|".join(re.escape(a.encode()) for a in UNUSED.values()) + rb")[\w./-]+")
    bad = []
    for n, b, _ in kept:
        if n.startswith(LEFT) or not n.endswith((".mjs", ".js", ".html", ".xhtml", ".json", ".css")): continue
        bad += [f"{n} names {u}" for u in sorted({m.decode() for m in says.findall(b)}) if u in gone]
    if bad: sys.exit("left out of the engine, and named in what is kept: look at UNUSED and LEFT in tools/engine.py\n" + "\n".join(bad))

def changed(name, text, pairs):
    for was, now in pairs:
        n = text.count(was)
        if n != 1:
            sys.exit(f"the engine's {name} is another one now ({n} times what is looked for): look at it in tools/engine.py\n{was}")
        text = text.replace(was, now)
    return text

def scripts(omni):
    """omni.ja again: laid out as Mozilla's is, its list of files first, and what is read as it starts before the rest."""
    first, p = struct.unpack_from("<I", omni)[0], 4
    files = []
    while omni[p:p + 4] == b"PK\1\2":
        kind = struct.unpack_from("<H", omni, p + 10)[0]
        size, full, nl, xl, cl = struct.unpack_from("<IIHHH", omni, p + 20)
        at = struct.unpack_from("<I", omni, p + 42)[0]
        name = bytes(omni[p + 46:p + 46 + nl])
        q = at + 30 + sum(struct.unpack_from("<HH", omni, at + 26))
        data = bytes(omni[q:q + size])
        files.append((name.decode(), zlib.decompress(data, -15) if kind else data, at < first))
        assert len(files[-1][1]) == full, name
        p += 46 + nl + xl + cl
    missing = [s for s in (*SCRIPTS, *NEEDED) if s not in {f[0] for f in files}]
    if missing or not files: sys.exit("no " + ", ".join(missing or ["files"]) + " in the engine's omni.ja")
    keep = [(n, text_of(n, b), early) for n, b, early in files if not unused(n)]
    missed([n for n, _, _ in files if unused(n)], keep)
    body, listing, early_end = bytearray(), [], 0
    for n, b, early in keep:
        data = pack(b)
        kind = 8
        if len(data) >= len(b): data, kind = b, 0
        head = struct.pack("<HHHHHIII", 20, 0, kind, 0, 0x21, zlib.crc32(b), len(data), len(b))
        listing.append((n.encode(), head, len(body)))
        body += b"PK\3\4" + head + struct.pack("<HH", len(n), 0) + n.encode() + data
        if early: early_end = len(body)
    length = sum(46 + len(n) for n, _, _ in listing)
    start = 4 + length + 22
    out = bytearray(struct.pack("<I", start + early_end))
    for n, head, at in listing:
        out += b"PK\1\2" + struct.pack("<H", 20) + head + struct.pack("<HHHHHII", len(n), 0, 0, 0, 0, 0, start + at) + n
    end = b"PK\5\6" + struct.pack("<HHHHIIH", 0, 0, len(listing), len(listing), length, 4, 0)
    out += end + body + end
    print(f"  scripts: {len(files) - len(keep)} of {len(files)} files left out, {len(omni) / 1e6:.1f} MB now {len(out) / 1e6:.1f}")
    return bytes(out)

# ---- its library ---------------------------------------------------------------------------------------------

def bare(b):
    """libxul.so without .eh_frame: 15 MB that say, for each of its 300,000 functions, how to walk back out of it. The
    engine is built without exceptions and ends at once where Rust panics, so nothing in it ever walks: only a debugger
    does, and Android's crash log. Every address stays what it was. What lay between the constants and the code goes from
    the file, and the segment that held all three is two, the second in the place the list of those tables had: the
    constants, 28 MB of them, are no longer code as well, where somebody breaking in could look for some of use."""
    page = 0x4000
    phoff, shoff = struct.unpack_from("<QQ", b, 32)
    phnum, _, shnum, names = struct.unpack_from("<HHHH", b, 56)
    heads = [list(struct.unpack_from("<IIQQQQQQ", b, phoff + 56 * i)) for i in range(phnum)]            # type flags offset address . size inMemory align
    parts = [list(struct.unpack_from("<IIQQQQIIQQ", b, shoff + 64 * i)) for i in range(shnum)]          # name type flags address offset size ...
    def name(s): p = parts[names][4] + s[0]; return b[p:b.index(b"\0", p)].decode()
    by = {name(s): s for s in parts}
    index, tables, catches = by[".eh_frame_hdr"], by[".eh_frame"], by[".gcc_except_table"]
    first, end = index[4], tables[4] + tables[5]
    one = next(h for h in heads if h[0] == 1)
    listed = next(h for h in heads if h[0] == 0x6474e550)           # (PT_GNU_EH_FRAME)
    if (one[2], one[3]) != (0, 0) or not first < tables[4] < end < one[5] or index[3] != first or catches[5] > 16384 or any(
            first < s[4] < end and s is not tables or s[4] < first < s[4] + s[5] for s in parts if s[1] != 8):
        sys.exit("the engine's libxul.so is laid out another way now, or catches exceptions: look at `bare` in tools/engine.py")
    up, down = -(-first // page) * page, end // page * page
    cut = down - up
    two = [1, one[1], down - cut, down, down, one[5] - down, one[6] - down, one[7]]
    one[1], one[5], one[6] = 4, first, first                        # (read, and no more)
    for h in heads:
        if h[2] >= end: h[2] -= cut
    heads.remove(listed)
    heads.insert(heads.index(one) + 1, two)
    for s in parts:
        if s is index or s is tables: s[:] = [0] * 10
        elif s[4] >= end: s[4] -= cut
    out = bytearray(b[:first] + bytes(up - first) + bytes(end - down) + b[end:])
    struct.pack_into("<Q", out, 40, shoff - cut)
    for i, h in enumerate(heads): struct.pack_into("<IIQQQQQQ", out, phoff + 56 * i, *h)
    for i, s in enumerate(parts): struct.pack_into("<IIQQQQIIQQ", out, shoff - cut + 64 * i, *s)
    print(f"  libxul.so: {len(b) / 1e6:.1f} MB now {len(out) / 1e6:.1f}")
    return bytes(out)

# ---- from Mozilla's Maven ------------------------------------------------------------------------------------

CACHE = os.environ.get("QAWS_ENGINE_CACHE") or os.path.expanduser("~/.cache/qaws/engine")

def get(rel, base=MOZILLA):
    """A file of a Maven repository: from MAVEN_MIRROR, from what was fetched before, else fetched."""
    for d in (os.environ.get("MAVEN_MIRROR"), CACHE):
        if d and os.path.isfile(os.path.join(d, rel)): return os.path.join(d, rel)
    f = os.path.join(CACHE, rel)
    os.makedirs(os.path.dirname(f), exist_ok=True)
    print("  " + base + rel)
    for again in range(3):
        try:
            with urllib.request.urlopen(base + rel, timeout=120) as r, open(f + ".part", "wb") as o: shutil.copyfileobj(r, o)
            os.replace(f + ".part", f)
            return f
        except OSError as e: why = e
    sys.exit(f"cannot get {base + rel}: {why}")

def path(abi, v, end): return f"org/mozilla/geckoview/geckoview-{abi}/{v}/geckoview-{abi}-{v}{end}"
def said(name): return open(os.path.join(OF, name)).read().strip()

def sum_of(f, kind="sha256"):
    with open(f, "rb") as o: return hashlib.file_digest(o, kind).hexdigest()

def right(f):
    """... and it is the one that was written down: what comes over the network is not taken on trust."""
    sums = dict(reversed(l.split(None, 1)) for l in said("GECKOVIEW.sha256").splitlines())
    if sums.get(os.path.basename(f)) != sum_of(f):
        sys.exit(f"{f} is not the file whose fingerprint is in GECKOVIEW.sha256: thrown away? fetch it again, or see --take")
    return f

def newest():
    with urllib.request.urlopen(MOZILLA + "org/mozilla/geckoview/geckoview-arm64-v8a/maven-metadata.xml", timeout=60) as r: x = r.read().decode()
    return max(re.findall(r"<version>([\d.]+)</version>", x), key=lambda v: [int(n) for n in v.split(".")])

def take(v):
    if not re.fullmatch(r"[\d.]+", v): sys.exit("not a version: " + v)
    files = [get(path(a, v, e)) for a in ABIS for e in (".aar", "-sources.jar", ".pom")]
    for f in files:                                                 # (as Mozilla's Maven itself says them)
        rel = path(*re.fullmatch(r"geckoview-(.*)-([\d.]+)(\.aar|-sources\.jar|\.pom)", os.path.basename(f)).groups())
        with urllib.request.urlopen(MOZILLA + rel + ".sha1", timeout=60) as r: theirs = r.read().decode().split()[0]
        if theirs != sum_of(f, "sha1"): sys.exit(f + " did not come whole")
    with open(os.path.join(OF, "GECKOVIEW.sha256"), "w") as o: o.writelines(f"{sum_of(f)}  {os.path.basename(f)}\n" for f in files)
    with open(os.path.join(OF, "GECKOVIEW"), "w") as o: o.write(v + "\n")
    print("GeckoView " + v)

# ---- all of it -----------------------------------------------------------------------------------------------

def answered(b):
    """GeckoAppShell with isIsolatedProcess() saying no: the call of Android's in it, and nothing else, made a constant."""
    pool, p, i = {}, 10, 1
    while i < struct.unpack_from(">H", b, 8)[0]:
        t = b[p]
        if t == 1:
            n = struct.unpack_from(">H", b, p + 1)[0]
            pool[i], size = b[p + 3:p + 3 + n].decode("utf-8", "replace"), 3 + n
        elif t in (7, 8, 16, 19, 20): pool[i], size = struct.unpack_from(">H", b, p + 1), 3
        elif t == 15: size = 4
        else: pool[i], size = struct.unpack_from(">HH", b, p + 1), 9 if t in (5, 6) else 5
        i += 2 if t in (5, 6) else 1
        p += size
    calls = [k for k, v in pool.items() if isinstance(v, tuple) and len(v) == 2 and len(pool.get(v[0], ())) == 1 and
             pool.get(pool[v[0]][0]) == "android/os/Process" and pool[pool[v[1]][0]] == "isIsolated"]
    was = b"\0\0\0\4" + b"\xb8" + struct.pack(">H", calls[0]) + b"\xac" if len(calls) == 1 else b""      # (four bytes: call, return)
    if not was or b.count(was[4:7]) != 1 or b.count(was) != 1:
        sys.exit("the engine's GeckoAppShell.isIsolatedProcess is another one now: look at it in tools/engine.py")
    return b.replace(was, b"\0\0\0\4\0\0\3\xac")                                                       # (nothing, nothing, 0, return)

def java(aar, sources, pom, t):
    """The engine's classes.jar with the changed classes in it, made against itself."""
    sdk = os.environ.get("ANDROID_HOME") or os.path.expanduser("~/Android/Sdk")
    jars = sorted(glob.glob(sdk + "/platforms/*/android.jar"), key=lambda p: [int(n) for n in re.findall(r"\d+", p.split("platforms/")[1])])
    if not jars: sys.exit("no Android SDK: set ANDROID_HOME")
    was, src, out = (os.path.join(t, x) for x in ("was", "src", "out"))
    for d in (was, src, out): os.makedirs(d)
    with zipfile.ZipFile(aar) as z: open(os.path.join(t, "was.jar"), "wb").write(z.read("classes.jar"))
    with zipfile.ZipFile(sources) as z:
        for n, pairs in JAVA.items():
            os.makedirs(os.path.dirname(os.path.join(src, n)), exist_ok=True)
            open(os.path.join(src, n), "w").write(changed(n, z.read(n).decode(), pairs))
    for f in glob.glob(os.path.join(OF, "engine", "*.java")):
        d = os.path.join(src, re.search(r"^package ([\w.]+);", open(f).read(), re.M)[1].replace(".", "/"))
        os.makedirs(d, exist_ok=True)
        shutil.copy(f, d)
    # (what those classes name of others': the versions the engine was made with)
    deps = {m[1]: (m[0], m[2]) for m in re.findall(r"<groupId>([\w.]+)</groupId>\s*<artifactId>([\w-]+)</artifactId>\s*<version>([\w.-]+)</version>\s*<scope>", pom)}
    media = deps["media3-exoplayer"][1]
    for more in ("media3-extractor", "media3-container", "media3-database"): deps[more] = ("androidx.media3", media)
    common = open(get(f"androidx/media3/media3-common/{media}/media3-common-{media}.pom", GOOGLE)).read()
    guava = re.search(r"<artifactId>guava</artifactId>\s*<version>([\w.-]+)</version>", common)[1]
    cp = [os.path.join(t, "was.jar"), jars[-1], get(f"com/google/guava/guava/{guava}/guava-{guava}.jar", CENTRAL)]
    v = deps["kotlin-stdlib"][1]
    cp.append(get(f"org/jetbrains/kotlin/kotlin-stdlib/{v}/kotlin-stdlib-{v}.jar", CENTRAL))
    for a in ("annotation", "collection"):
        v = deps[a][1]
        cp.append(get(f"androidx/{a}/{a}-jvm/{v}/{a}-jvm-{v}.jar", GOOGLE))
    for a, (g, v) in deps.items():
        if g != "androidx.media3" and a != "annotation-experimental": continue
        with zipfile.ZipFile(get(f"{g.replace('.', '/')}/{a}/{v}/{a}-{v}.aar", GOOGLE)) as z: open(os.path.join(t, a + ".jar"), "wb").write(z.read("classes.jar"))
        cp.append(os.path.join(t, a + ".jar"))
    files = [os.path.join(d, f) for d, _, fs in os.walk(src) for f in fs]
    subprocess.run(["javac", "-nowarn", "-g:none", "-source", "17", "-target", "17", "-Xlint:none", "-encoding", "UTF-8", "-implicit:none", "-cp", os.pathsep.join(cp), "-d", out] + files, check=True)
    fresh = {os.path.relpath(os.path.join(d, f), out).replace(os.sep, "/"): os.path.join(d, f) for d, _, fs in os.walk(out) for f in fs}
    tops = {n[:-5] for n in JAVA}
    mended = io.BytesIO()
    with zipfile.ZipFile(os.path.join(t, "was.jar")) as z, zipfile.ZipFile(mended, "w", zipfile.ZIP_DEFLATED) as o:
        for n in z.namelist():
            if n.endswith("/") or (n.endswith(".class") and n[:-6].split("$")[0] in tops): continue
            b = z.read(n)
            if n == "org/mozilla/gecko/GeckoAppShell.class": b = answered(b)
            o.writestr(zipfile.ZipInfo(n, (1980, 2, 1, 0, 0, 0)), b, zipfile.ZIP_DEFLATED)
        for n in sorted(fresh): o.writestr(zipfile.ZipInfo(n, (1980, 2, 1, 0, 0, 0)), open(fresh[n], "rb").read(), zipfile.ZIP_DEFLATED)
    print(f"  Java: {len(fresh)} classes made again")
    return mended.getvalue()

def make(abi):
    v = said("GECKOVIEW")
    own = open(__file__, "rb").read() + b"".join(open(f, "rb").read() for f in sorted(glob.glob(os.path.join(OF, "engine", "*"))))
    mark = hashlib.sha256(own + said("GECKOVIEW.sha256").encode() + UNWIND.encode()).hexdigest()
    now = f"{v}.{int(mark[:6], 16)}"
    repo = os.path.join(HERE, "build", "engine")
    out = os.path.join(repo, path(abi, now, ".aar"))
    if not os.path.isfile(out):
        print(f"The engine, GeckoView {v} for {abi}:")
        aar, sources, pom = right(get(path(abi, v, ".aar"))), right(get(path(abi, v, "-sources.jar"))), open(right(get(path(abi, v, ".pom")))).read()
        shutil.rmtree(os.path.dirname(os.path.dirname(out)), ignore_errors=True)
        os.makedirs(os.path.dirname(out))
        with tempfile.TemporaryDirectory() as t, zipfile.ZipFile(aar) as z, zipfile.ZipFile(out + ".part", "w") as o:
            for i in z.infolist():
                if i.is_dir() or os.path.basename(i.filename) in LIBRARIES: continue
                b = z.read(i)
                if i.filename == "classes.jar": b = java(aar, sources, pom, t)
                elif i.filename == "assets/omni.ja": b = scripts(b)
                elif i.filename.endswith("/libxul.so") and not UNWIND: b = bare(b)
                o.writestr(zipfile.ZipInfo(i.filename, (1980, 2, 1, 0, 0, 0)), b, zipfile.ZIP_STORED if i.filename.endswith(("omni.ja", ".jar", ".so")) else zipfile.ZIP_DEFLATED)
        open(os.path.join(repo, path(abi, now, ".pom")), "w").write(pom.replace(f"<version>{v}</version>", f"<version>{now}</version>", 1))
        os.replace(out + ".part", out)
    print("ENGINE " + now)

if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["--newest"]:
        n = newest()
        print(n, "same" if n == said("GECKOVIEW") else "new")
    elif a[:1] == ["--take"] and len(a) == 2: take(a[1])
    elif len(a) == 1 and a[0] in ABIS: make(a[0])
    else: sys.exit(__doc__)
