package net.foxoman.qaws;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.security.MessageDigest;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.json.JSONObject;

/** Local server for the `qaws` command. Listens on localhost only while the setting is on, and every request needs
 *  the key.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsServe {
  private QawsServe() { }

  static final int PORT = 8377;
  static ServerSocket at;
  static String key = "";

  static synchronized void set(String k) {
    key = k;
    if (k.length() == 0) {
      ServerSocket s = at;
      at = null;
      if (s != null) try { s.close(); } catch (Throwable x) { }
      return;
    }
    if (at != null) return;
    try {
      final ServerSocket s = new ServerSocket(PORT, 8, InetAddress.getByAddress(new byte[] {127, 0, 0, 1}));
      at = s;
      final ExecutorService some = Executors.newFixedThreadPool(3);
      new Thread(() -> {
        while (at == s) {
          try {
            final Socket c = s.accept();
            some.execute(() -> { try { one(c); } catch (Throwable x) { } finally { try { c.close(); } catch (Throwable x) { } } });
          } catch (Throwable x) {
            if (at == s && s.isClosed()) at = null;
            // for example too many open files: wait, do not loop at full speed
            try { Thread.sleep(200); } catch (InterruptedException y) { }
          }
        }
        some.shutdown();
      }, "qaws command").start();
    } catch (Throwable x) { Qaws.trouble("command", x); Qaws.post("served", Qaws.j("no", true)); }
  }

  private static String line(InputStream in) throws Exception {
    StringBuilder b = new StringBuilder();
    int c;
    while ((c = in.read()) >= 0 && c != '\n') { if (c != '\r') b.append((char) c); if (b.length() > 8000) throw new Exception("too long"); }
    return b.toString();
  }

  private static void say(Socket c, int code, String text) throws Exception {
    byte[] b = text.getBytes("UTF-8");
    OutputStream o = c.getOutputStream();
    o.write(("HTTP/1.1 " + code + (code == 200 ? " OK" : " No") + "\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: " + b.length +
             "\r\nConnection: close\r\n\r\n").getBytes("UTF-8"));
    o.write(b);
    o.flush();
  }

  private static void one(final Socket c) throws Exception {
    c.setSoTimeout(10000);
    InputStream in = new java.io.BufferedInputStream(c.getInputStream());
    String first = line(in), h, given = "", origin = "", host = "";
    int size = 0, lines = 0;
    while ((h = line(in)).length() > 0) {
      if (++lines > 100) throw new Exception("too many headers");
      String l = h.toLowerCase();
      if (l.startsWith("authorization: bearer ")) given = h.substring(22).trim();
      else if (l.startsWith("content-length:")) size = Integer.parseInt(h.substring(15).trim());
      else if (l.startsWith("origin:")) origin = h.substring(7).trim();
      else if (l.startsWith("host:")) host = h.substring(5).trim();
    }
    // Web pages can also send requests to localhost: reject everything with an Origin header or with another Host name
    // (DNS rebinding).
    if (!first.startsWith("POST ") || origin.length() > 0 || !(host.equals("127.0.0.1:" + PORT) || host.equals("localhost:" + PORT))) { say(c, 403, "{\"error\":\"not allowed\"}"); return; }
    if (key.length() == 0 || !MessageDigest.isEqual(given.getBytes("UTF-8"), key.getBytes("UTF-8"))) { say(c, 401, "{\"error\":\"wrong key, copy the install command from Qaws again\"}"); return; }
    if (size < 0 || size > 1000000) { say(c, 413, "{\"error\":\"request too large\"}"); return; }
    ByteArrayOutputStream b = new ByteArrayOutputStream();
    byte[] q = new byte[8192];
    int n;
    while (b.size() < size && (n = in.read(q, 0, Math.min(q.length, size - b.size()))) > 0) b.write(q, 0, n);
    final CountDownLatch done = new CountDownLatch(1);
    final String[] got = {null};
    int id = Qaws.ask(a -> { got[0] = a.optString("text", "{}"); done.countDown(); });
    Qaws.post("serve", Qaws.j("id", id, "body", b.toString("UTF-8")));
    if (!done.await(40, TimeUnit.SECONDS)) { say(c, 504, "{\"error\":\"no response, is Qaws open?\"}"); return; }
    if (got[0].length() == 0) { say(c, 200, ""); return; }
    say(c, 200, got[0]);
  }
}
