#!/usr/bin/env python3
"""Packs an APK or a bundle again as small as it goes: python3 tools/pack.py APP.apk KEY.pem CERT.der

Every compressed entry deflated anew at the highest level (with libdeflate where it is there: pip install
deflate; else zlib's), what must lie uncompressed left as it is; then aligned to 16 KB pages and signed with
the same key. What is in it does not change by a byte, but for two of the engine's libraries that are left out --
they write down how it fell over, for Mozilla, and Qaws sends nothing (src/qaws/android/manifest.txt) -- and for six
lines more in one of its scripts (`mended`): a page that is closed is let go of whole. Needs the Android SDK's
zipalign and apksigner; for a bundle the JDK's jarsigner.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net"""
import glob, os, re, secrets, struct, subprocess, sys, tempfile, zipfile, zlib

try:
    import deflate
    def pack(b): return deflate.deflate_compress(b, 12)
except ImportError:
    def pack(b):
        c = zlib.compressobj(9, zlib.DEFLATED, -15, 9)
        return c.compress(b) + c.flush()

LEFT_OUT = ("/libcrashhelper.so", "/libcrashtools.so")

# Each page has a window of the engine's own round it. As the page is closed, that window's script takes its parts
# down but leaves them, and itself, written down as listeners: engine and script then hold each other for good, some
# 400 KB for every tab closed or put to sleep. These lines take the listeners back (Mozilla Public License 2.0, as
# the file they are in).
SCRIPT = "chrome/geckoview/content/geckoview.js"
WAS = b"""        module.onDestroy();
      });

      this._modules.clear();
"""
NOW = b"""        module.onDestroy();
        module.impl?._eventProxy?.unregisterListener();
      });
      WindowEventDispatcher.unregisterListener(this, [
        "GeckoView:UpdateModuleState",
        "GeckoView:UpdateInitData",
        "GeckoView:UpdateSettings",
      ]);

      this._modules.clear();
"""

def mended(omni):
    """The engine's own files (its list of them first, then the files), that one script changed where it lies."""
    d, p = bytearray(omni), 4
    while d[p:p + 4] == b"PK\1\2":
        size, full, nl, xl, cl = struct.unpack_from("<IIHHH", d, p + 20)
        at = struct.unpack_from("<I", d, p + 42)[0]
        if d[p + 46:p + 46 + nl] == SCRIPT.encode():
            q = at + 30 + sum(struct.unpack_from("<HH", d, at + 26))
            text = zlib.decompress(bytes(d[q:q + size]), -15)
            if NOW in text: return omni
            assert text.count(WAS) == 1, "the engine's " + SCRIPT + " is another one now: look at `mended` in tools/pack.py"
            text = re.sub(rb"(?m)^ *//.*\n", b"", text.replace(WAS, NOW))          # (room for them: the lines of comment)
            data = pack(text)
            assert len(data) <= size, f"{SCRIPT}: {len(data)} bytes, {size} of room"
            d[q:q + size] = data + bytes(size - len(data))
            for o in (p + 16, at + 14): struct.pack_into("<III", d, o, zlib.crc32(text), len(data), len(text))
            return bytes(d)
        p += 46 + nl + xl + cl
    raise SystemExit("no " + SCRIPT + " in omni.ja")

def again(src, dst):
    out, central, n = open(dst, "wb"), [], 0
    with zipfile.ZipFile(src) as z:
        for i in z.infolist():
            if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".MF", ".EC")): continue
            if i.filename.endswith(LEFT_OUT): continue
            was = raw = z.read(i)
            if i.filename.endswith("assets/omni.ja"): raw = mended(was)
            name = i.filename.encode()
            data, kind = raw, 0
            if i.compress_type == zipfile.ZIP_DEFLATED:
                data, kind = pack(raw), 8
                if raw is was and i.compress_size <= len(data):          # (what was there is no larger: that)
                    with open(src, "rb") as f:
                        f.seek(i.header_offset + 26)
                        a, b = struct.unpack("<HH", f.read(4))
                        f.seek(i.header_offset + 30 + a + b)
                        data = f.read(i.compress_size)
                assert zlib.decompress(data, -15) == raw, i.filename
            at = out.tell()
            head = struct.pack("<HHHHHIII", 20, 0x800 if any(c > 127 for c in name) else 0, kind, 0, 0x21, zlib.crc32(raw), len(data), len(raw))
            out.write(b"PK\3\4" + head + struct.pack("<HH", len(name), 0) + name + data)
            central.append(b"PK\1\2" + struct.pack("<H", 20) + head + struct.pack("<HHHHHII", len(name), 0, 0, 0, 0, 0, at) + name)
            n += 1
    at = out.tell()
    size = sum(out.write(c) for c in central)
    out.write(b"PK\5\6" + struct.pack("<HHHHIIH", 0, 0, n, n, size, at, 0))
    out.close()

def tool(name):
    l = sorted(glob.glob(os.path.join(os.environ.get("ANDROID_HOME", ""), "build-tools", "*", name)))
    return l[-1] if l else name

def pem(cert, t):
    out = os.path.join(t, "c.pem")
    form = "PEM" if open(cert, "rb").read(11) == b"-----BEGIN " else "DER"
    subprocess.run(["openssl", "x509", "-inform", form, "-in", cert, "-out", out], check=True)
    return out

def signed(a, key, cert, t):
    """A bundle, signed as a .jar is."""
    p12, c, word = os.path.join(t, "k.p12"), os.path.join(t, "c.aab"), secrets.token_hex(12)
    subprocess.run(["openssl", "pkcs12", "-export", "-inkey", key, "-in", pem(cert, t), "-name", "key", "-passout", "pass:" + word, "-out", p12], check=True)
    subprocess.run(["jarsigner", "-keystore", p12, "-storetype", "PKCS12", "-storepass", word, "-digestalg", "SHA-256", "-sigalg", "SHA256withRSA",
                    "-sigfile", "CERT", "-signedjar", c, a, "key"], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(["jarsigner", "-verify", c], check=True, stdout=subprocess.DEVNULL)
    return c

def main(apk, key, cert):
    was = os.path.getsize(apk)
    with tempfile.TemporaryDirectory() as t:
        a, b, c = (os.path.join(t, x) for x in ("a.apk", "b.apk", "c.apk"))
        again(apk, a)
        if apk.endswith(".aab"): c = signed(a, key, cert, t)
        else:
            subprocess.run([tool("zipalign"), "-P", "16", "4", a, b], check=True)
            k8 = os.path.join(t, "k.pk8")
            subprocess.run(["openssl", "pkcs8", "-topk8", "-nocrypt", "-outform", "DER", "-in", key, "-out", k8], check=True)
            subprocess.run([tool("apksigner"), "sign", "--key", k8, "--cert", pem(cert, t), "--v1-signing-enabled", "false", "--v4-signing-enabled", "false",
                            "--out", c, b], check=True)
            subprocess.run([tool("apksigner"), "verify", c], check=True)
        with open(c, "rb") as f: data = f.read()
        with open(apk, "wb") as f: f.write(data)
    print(f"Packed: {was / 1e6:.1f} MB, now {os.path.getsize(apk) / 1e6:.1f} MB")

main(*sys.argv[1:4])
