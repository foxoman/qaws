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

/** The `qaws` command's other end: programs on this device -- a terminal's, with the key the person gave them --
 *  ask for the tabs, open one, read a page. It listens to this device alone, only while the person has it on,
 *  and answers nobody without the key.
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
          } catch (Throwable x) { if (at == s && s.isClosed()) at = null; }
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
    int size = 0;
    while ((h = line(in)).length() > 0) {
      String l = h.toLowerCase();
      if (l.startsWith("authorization: bearer ")) given = h.substring(22).trim();
      else if (l.startsWith("content-length:")) size = Integer.parseInt(h.substring(15).trim());
      else if (l.startsWith("origin:")) origin = h.substring(7).trim();
      else if (l.startsWith("host:")) host = h.substring(5).trim();
    }
    // (a page in a browser may knock here, too: it says where it is from, and is not let in; nor is another name for this device)
    if (!first.startsWith("POST ") || origin.length() > 0 || !(host.equals("127.0.0.1:" + PORT) || host.equals("localhost:" + PORT))) { say(c, 403, "{\"error\":\"not from here\"}"); return; }
    if (key.length() == 0 || !MessageDigest.isEqual(given.getBytes("UTF-8"), key.getBytes("UTF-8"))) { say(c, 401, "{\"error\":\"the key is another one: copy the command from Qaws again\"}"); return; }
    if (size < 0 || size > 1000000) { say(c, 413, "{\"error\":\"too much\"}"); return; }
    ByteArrayOutputStream b = new ByteArrayOutputStream();
    byte[] q = new byte[8192];
    int n;
    while (b.size() < size && (n = in.read(q, 0, Math.min(q.length, size - b.size()))) > 0) b.write(q, 0, n);
    final CountDownLatch done = new CountDownLatch(1);
    final String[] got = {null};
    int id = Qaws.ask(a -> { got[0] = a.optString("text", "{}"); done.countDown(); });
    Qaws.post("serve", Qaws.j("id", id, "body", b.toString("UTF-8")));
    if (!done.await(40, TimeUnit.SECONDS)) { say(c, 504, "{\"error\":\"Qaws did not answer: is it open?\"}"); return; }
    if (got[0].length() == 0) { say(c, 200, ""); return; }
    say(c, 200, got[0]);
  }
}
