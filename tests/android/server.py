#!/usr/bin/env python3
"""The test pages' server: python3 tests/android/server.py [port] (8080).

Files in parts (Range), as most servers give them. Asked for with ?slow=N, a file comes at N KB a second on each
connection -- as a far or a busy server would --, with ?whole=1 in one piece only, with ?cut=N the connection is
dropped after N KB (once a file), with ?rest=N it falls
silent for a minute after N KB (its first six connections). /big.bin?mb=N is N MB made up as it is read.

Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
"""
import http.server, os, sys, time, urllib.parse, hashlib

SITE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "site")
cuts = set()
rests = {}

def made(n, at, size):
    # (each 16 bytes are their own number, so a part in the wrong place is seen)
    out = b"".join(b"%015d\n" % i for i in range(at // 16, (at + n) // 16 + 1))
    return out[at % 16:at % 16 + n]

class H(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def __init__(self, *a): super().__init__(*a, directory=SITE)
    def log_message(self, f, *a): print(time.strftime("%H:%M:%S"), f % a, self.headers.get("Range", "") if hasattr(self, "headers") else "", flush=True)
    def do_GET(self):
        u = urllib.parse.urlsplit(self.path)
        q = urllib.parse.parse_qs(u.query)
        num = lambda k: int(q.get(k, ["0"])[0])
        path = self.translate_path(u.path)
        big = num("mb") << 20
        if not big and not os.path.isfile(path): return super().do_GET()
        size = big or os.path.getsize(path)
        a, b, rng = 0, size - 1, self.headers.get("Range")
        part = rng and rng.startswith("bytes=") and not num("whole")
        if part:
            x, y = rng[6:].split("-")
            a, b = int(x), int(y) if y else size - 1
        self.send_response(206 if part else 200)
        self.send_header("Content-Type", self.guess_type(path) if not big else "application/octet-stream")
        self.send_header("Content-Length", str(b - a + 1))
        self.send_header("ETag", '"%s"' % hashlib.md5(b"%s %d" % (u.path.encode(), size)).hexdigest())
        if not num("whole"): self.send_header("Accept-Ranges", "bytes")
        if part: self.send_header("Content-Range", "bytes %d-%d/%d" % (a, b, size))
        if big or num("get"): self.send_header("Content-Disposition", 'attachment; filename="%s"' % os.path.basename(u.path))
        self.end_headers()
        slow, cut, rest, sent = num("slow") << 10, num("cut") << 10, num("rest") << 10, 0
        f = None if big else open(path, "rb")
        if f: f.seek(a)
        try:
            while a <= b:
                n = min(b - a + 1, slow if slow else 1 << 18)
                self.wfile.write(made(n, a, size) if big else f.read(n))
                a += n
                sent += n
                if cut and sent >= cut and self.path not in cuts:
                    cuts.add(self.path)
                    self.close_connection = True
                    self.connection.shutdown(2)
                    return
                if rest and sent >= rest:
                    rest = 0
                    rests[self.path] = rests.get(self.path, 0) + 1
                    if rests[self.path] <= 6: time.sleep(60)
                if slow: time.sleep(1)     # (a second's worth at once: many small ones choke the emulator's own link)
        except OSError: self.close_connection = True

if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
    http.server.ThreadingHTTPServer.daemon_threads = True
    http.server.ThreadingHTTPServer(("", port), H).serve_forever()
