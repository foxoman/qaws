package net.foxoman.qaws;

import android.app.Activity;
import android.content.Context;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.os.PowerManager;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.concurrent.atomic.AtomicLong;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.GeckoWebExecutor;
import org.mozilla.geckoview.WebRequest;
import org.mozilla.geckoview.WebResponse;

/** A download into the Downloads folder. The engine's stream reads from the start. If the server supports ranges,
 *  extra connections load parts from the end until they meet. Every part must match the file (length and ETag),
 *  otherwise they stop and the engine's stream reads the whole file. The progress of each part is saved every few
 *  seconds, so a paused or interrupted download can resume, also after a restart.
 *
 *  The extra connections send no cookies. If the file needs a login, the tab is private or DNS over HTTPS is on, the
 *  parts are loaded through the engine too.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsGet {
  static final int MANY = 5;                       // extra connections
  static final long SMALL = 3 << 20;               // below this size one connection is faster
  static final HashMap<Integer, QawsGet> all = new HashMap<Integer, QawsGet>();
  private static PowerManager.WakeLock lock;

  final Context c;
  int id;
  String url = "", name = "", mime = "", mark = "", uri = "";
  long size = -1;
  boolean priv;
  long piece;                                      // part size (0 = no parts)
  long[] at;                                       // bytes done of each part
  boolean[] taken;
  final AtomicLong got = new AtomicLong();
  volatile boolean off, rest, plain = true;        // cancelled, paused, plain connections allowed
  volatile boolean proven;                         // the server accepted a range request, so more can start
  volatile String why = "";
  int working, tries;
  ParcelFileDescriptor file;
  volatile FileChannel to;
  private boolean over;                            // finished, ignore the remaining threads
  private final ArrayList<Object> lines = new ArrayList<Object>();   // open connections, to close them on pause or
                                                                     // cancel

  QawsGet(Context c) { this.c = c; }

  void tell(String state) {
    long g = got.get();
    Qaws.post("download", Qaws.j("id", id, "url", url, "name", name, "mime", mime, "size", state.equals("done") ? g : size, "got", g,
        "state", state, "uri", uri, "parts", at != null, "why", why));
  }

  // ---- start ----

  /** Starts from an engine response: its body is the file. */
  static void begin(final Activity a, final WebResponse r, final String name, final String mime, final boolean priv) {
    final QawsGet g = new QawsGet(a.getApplicationContext());
    g.id = QawsFiles.next++;
    g.url = r.uri;
    g.name = name;
    g.mime = mime;
    g.priv = priv;
    try { g.size = Long.parseLong(QawsFiles.header(r, "Content-Length").trim()); } catch (Throwable x) { }
    if (r.body == null) { g.tell("failed"); return; }
    r.setReadTimeoutMillis(120000);
    String enc = QawsFiles.header(r, "Content-Encoding"), can = QawsFiles.header(r, "Accept-Ranges");
    boolean parts = g.size >= SMALL && r.uri.startsWith("http") && (enc == null || enc.equals("identity")) && (can == null || !can.equals("none"));
    g.mark = markOf(QawsFiles.header(r, "ETag"), QawsFiles.header(r, "Last-Modified"));
    if (parts) g.divide();
    synchronized (all) { all.put(g.id, g); }
    g.tell("going");
    final InputStream in = r.body;
    new Thread(new Runnable() { public void run() {
      g.line(in, true);
      try { g.ready(); } catch (Throwable x) { g.why = String.valueOf(x); g.end("failed"); return; }
      if (g.at == null) { g.whole(in); return; }
      g.join(1);
      g.workers(1);
      g.front(in);
      g.leave();
    }}, "Qaws download").start();
    watch(g);
  }

  static String markOf(String tag, String date) {
    // a weak ETag does not guarantee identical bytes
    return tag != null && !tag.startsWith("W/") ? tag : date != null ? date : "";
  }

  void divide() {
    piece = Math.max(1 << 20, Math.min(16 << 20, size / 24));
    int n = (int) ((size + piece - 1) / piece);
    at = new long[n];
    taken = new boolean[n];
  }

  long length(int i) { return Math.min(piece, size - i * piece); }

  void ready() throws Exception {
    if (uri.length() == 0) uri = QawsFiles.place(c, name, QawsFiles.kind(name, mime).equals("*/*") ? mime : QawsFiles.kind(name, mime), false).toString();
    Uri u = Uri.parse(uri);
    file = "file".equals(u.getScheme())
        ? ParcelFileDescriptor.open(new File(u.getPath()), ParcelFileDescriptor.MODE_READ_WRITE | ParcelFileDescriptor.MODE_CREATE)
        : c.getContentResolver().openFileDescriptor(u, "rw");
    to = new FileOutputStream(file.getFileDescriptor()).getChannel();
  }

  // ---- without parts ----

  private void whole(InputStream in) {
    try {
      ByteBuffer b = ByteBuffer.allocate(1 << 18);
      long p = 0;
      int k;
      while ((k = in.read(b.array())) > 0) {
        if (off || rest) break;
        b.limit(k).position(0);
        while (b.hasRemaining()) p += to.write(b, p);
        b.clear();
        got.set(p);
      }
      if (!off && !rest && size > 0 && p < size) throw new IOException("connection lost");
      end(off ? "stopped" : rest ? "failed" : "done");
    } catch (Throwable x) {
      why = String.valueOf(x.getMessage());
      end(off ? "stopped" : "failed");
    } finally { try { in.close(); } catch (Throwable x) { } }
  }

  // ---- with parts ----

  /** Next free part: from the start for the engine's stream, from the end for the others (-1 = none). */
  private synchronized int take(boolean front) {
    if (off || rest) return -1;
    if (front) {
      for (int i = 0; i < at.length; i++) if (at[i] < length(i)) { if (taken[i]) return -1; taken[i] = true; return i; }
      return -1;
    }
    for (int i = at.length - 1; i >= 0; i--) if (!taken[i] && at[i] < length(i)) { taken[i] = true; return i; }
    return -1;
  }

  private synchronized void give(int i) { if (i >= 0) taken[i] = false; }

  private void front(InputStream in) {
    int i = -1;
    try {
      long read = 0;
      byte[] b = new byte[1 << 18];
      while (true) {
        i = take(true);
        if (i < 0) {
          // The next part is taken by another connection. Stop here only if range requests are proven to work.
          if (off || rest || !left() || proven) return;
          Thread.sleep(15);
          continue;
        }
        // this stream cannot seek, so it cannot continue a part started by another one
        if (i * piece + at[i] != read) return;
        while (at[i] < length(i)) {
          if (off || rest) return;
          int k = in.read(b, 0, (int) Math.min(b.length, length(i) - at[i]));
          if (k < 0) throw new IOException("connection lost");
          put(i, b, k);
          read += k;
        }
        give(i);
      }
    } catch (Throwable x) { why = String.valueOf(x.getMessage()); }
    finally {
      give(i);
      try { in.close(); } catch (Throwable x) { }
      // this stream is done or was cut: help with the remaining parts
      if (!off && !rest && left()) workers(1);
    }
  }

  private void put(int i, byte[] b, int k) throws IOException {
    ByteBuffer w = ByteBuffer.wrap(b, 0, k);
    long p = i * piece + at[i];
    while (w.hasRemaining()) p += to.write(w, p);
    at[i] += k;
    got.addAndGet(k);
  }

  private synchronized boolean left() {
    for (int i = 0; i < at.length; i++) if (at[i] < length(i)) return true;
    return false;
  }

  private void workers(int n) {
    for (int k = 0; k < n; k++) {
      join(1);
      new Thread(new Runnable() { public void run() {
        try { work(); } finally { leave(); }
      }}, "Qaws download").start();
    }
  }

  private void work() {
    int i;
    int bad = 0;
    while ((i = take(false)) >= 0) {
      try {
        part(i);
        bad = 0;
      } catch (Refused x) {
        // rejected or a different file: use the engine with cookies, or give up
        give(i);
        if (plain) { plain = false; continue; }
        why = x.getMessage();
        return;
      } catch (Throwable x) {
        give(i);
        why = String.valueOf(x.getMessage());
        // network error: retry a few times with longer waits
        if (off || rest || ++bad > 6) return;
        try { Thread.sleep(400L << Math.min(bad, 5)); } catch (InterruptedException y) { return; }
        continue;
      }
      give(i);
    }
  }

  static final class Refused extends Exception { Refused(String s) { super(s); } }

  private void part(int i) throws Exception {
    long from = i * piece + at[i], end = i * piece + length(i) - 1;
    HttpURLConnection h = null;
    InputStream in;
    if (plain && !priv && Qaws.config.optInt("doh", 0) == 0) {
      h = (HttpURLConnection) new URL(url).openConnection();
      h.setConnectTimeout(15000);
      h.setReadTimeout(30000);
      h.setRequestProperty("Range", "bytes=" + from + "-" + end);
      h.setRequestProperty("Accept-Encoding", "identity");
      String as = Qaws.seenAs(url);
      h.setRequestProperty("User-Agent", as.length() > 0 ? as : GeckoSession.getDefaultUserAgent());
      line(h, true);
      int code = h.getResponseCode();
      if (code == 429 || code >= 500) { h.disconnect(); throw new IOException("server error " + code); }
      check(code, h.getHeaderField("Content-Range"), markOf(h.getHeaderField("ETag"), h.getHeaderField("Last-Modified")));
      in = h.getInputStream();
    } else {
      WebRequest q = new WebRequest.Builder(url).addHeader("Range", "bytes=" + from + "-" + end).build();
      WebResponse r;
      try { r = new GeckoWebExecutor(Qaws.runtime).fetch(q, priv ? GeckoWebExecutor.FETCH_FLAGS_PRIVATE : GeckoWebExecutor.FETCH_FLAGS_NONE).poll(40000); }
      catch (Throwable x) { throw new IOException(String.valueOf(x.getMessage())); }
      if (r == null || r.body == null) throw new IOException("no response");
      if (r.statusCode == 429 || r.statusCode >= 500) { r.body.close(); throw new IOException("server error " + r.statusCode); }
      try { check(r.statusCode, QawsFiles.header(r, "Content-Range"), markOf(QawsFiles.header(r, "ETag"), QawsFiles.header(r, "Last-Modified"))); }
      catch (Refused x) { r.body.close(); throw x; }
      r.setReadTimeoutMillis(30000);
      in = r.body;
      line(in, true);
    }
    try {
      byte[] b = new byte[1 << 17];
      while (at[i] < length(i)) {
        if (off || rest) return;
        int k = in.read(b, 0, (int) Math.min(b.length, length(i) - at[i]));
        if (k < 0) throw new IOException("connection lost");
        put(i, b, k);
      }
    } finally {
      line(h != null ? h : in, false);
      try { in.close(); } catch (Throwable x) { }
      if (h != null && (off || rest)) h.disconnect();
    }
  }

  private void line(Object o, boolean on) { synchronized (lines) { if (on) lines.add(o); else lines.remove(o); } }

  /** Closes all connections, otherwise a silent server would block the threads for a minute. */
  private void hangUp() {
    final Object[] l;
    synchronized (lines) { l = lines.toArray(); lines.clear(); }
    new Thread(new Runnable() { public void run() {
      for (Object o : l) try {
        if (o instanceof HttpURLConnection) ((HttpURLConnection) o).disconnect(); else ((InputStream) o).close();
      } catch (Throwable x) { }
    }}).start();
  }

  private void check(int code, String range, String its) throws Refused {
    if (code != 206 || range == null || !range.endsWith("/" + size)) throw new Refused("server error " + code);
    if (mark.length() > 0 && its.length() > 0 && !mark.equals(its)) throw new Refused("the file has changed");
    boolean first;
    synchronized (this) { first = !proven; proven = true; }
    if (first) workers(MANY - 1);
  }

  // ---- end ----

  private synchronized void join(int n) { working += n; }

  private void leave() {
    synchronized (this) { if (--working > 0) return; }
    if (off) { end("stopped"); return; }
    if (!left()) { end("done"); return; }
    end(rest ? "paused" : "failed");
  }

  private void end(String state) {
    synchronized (this) { if (over) return; over = true; }
    try { if (to != null) to.close(); if (file != null) file.close(); } catch (Throwable x) { }
    to = null;
    file = null;
    synchronized (all) { all.remove(id); }
    if (state.equals("done")) {
      try { QawsFiles.done(c, Uri.parse(uri)); } catch (Throwable x) { why = String.valueOf(x); }
      card().delete();
    } else if (state.equals("stopped") || at == null) {
      if (uri.length() > 0) QawsFiles.delete(c, uri);
      card().delete();
      uri = "";
    } else keep(at);
    tell(state);
    wake(c);
  }

  // ---- pause and resume ----

  private static File folder(Context c) { File d = new File(c.getFilesDir(), "downs"); d.mkdirs(); return d; }
  private File card() { return new File(folder(c), Integer.toHexString(uri.hashCode()) + ".json"); }

  private void keep(long[] far) {
    File f = card(), t = new File(f.getPath() + ".new");
    try (FileOutputStream o = new FileOutputStream(t)) {
      JSONArray l = new JSONArray();
      for (long x : far) l.put(x);
      o.write(Qaws.j("url", url, "name", name, "mime", mime, "mark", mark, "uri", uri, "size", size, "piece", piece, "at", l).toString().getBytes("UTF-8"));
      o.getFD().sync();
    } catch (Throwable x) { return; }
    t.renameTo(f);
  }

  /** Saves the progress, so the download can resume if the app is killed. */
  private void still() {
    FileChannel t = to;
    if (t == null || at == null || uri.length() == 0) return;
    long[] far = at.clone();
    try { t.force(false); } catch (IOException x) { return; }     // flush the data before saving the progress
    synchronized (this) { if (!over) keep(far); }
  }

  static void pause(int id) {
    QawsGet g;
    synchronized (all) { g = all.get(id); }
    if (g == null) return;
    g.rest = true;
    if (g.at == null || g.to == null) return;
    g.end("paused");
    g.hangUp();
  }

  static void cancel(int id, Context c, String uri) {
    QawsGet g;
    synchronized (all) { g = all.get(id); }
    if (g != null) {
      g.off = true;
      if (g.to != null) { g.end("stopped"); g.hangUp(); }
      return;
    }
    // paused download removed: delete the partial file
    if (uri.length() > 0) {
      QawsFiles.delete(c, uri);
      new File(folder(c), Integer.toHexString(uri.hashCode()) + ".json").delete();
    }
  }

  /** Resumes the download of file `uri` with the new id `id`. Returns false if there is no saved progress. */
  static boolean resume(Context c, int id, String uri) {
    File f = new File(folder(c), Integer.toHexString(uri.hashCode()) + ".json");
    if (uri.length() == 0 || !f.exists()) return false;
    final QawsGet g = new QawsGet(c);
    try {
      byte[] b = new byte[(int) f.length()];
      try (FileInputStream in = new FileInputStream(f)) { int n = 0, k; while (n < b.length && (k = in.read(b, n, b.length - n)) > 0) n += k; }
      JSONObject o = new JSONObject(new String(b, "UTF-8"));
      g.id = id;
      g.url = o.getString("url"); g.name = o.getString("name"); g.mime = o.optString("mime"); g.mark = o.optString("mark");
      g.uri = o.getString("uri"); g.size = o.getLong("size"); g.piece = o.getLong("piece");
      JSONArray l = o.getJSONArray("at");
      g.at = new long[l.length()];
      g.taken = new boolean[g.at.length];
      long sum = 0;
      for (int i = 0; i < g.at.length; i++) { g.at[i] = l.getLong(i); sum += g.at[i]; }
      g.got.set(sum);
      g.ready();
    } catch (Throwable x) { f.delete(); return false; }
    synchronized (all) { all.put(id, g); }
    g.tell("going");
    g.workers(2);
    watch(g);
    return true;
  }

  /** Reports the progress four times a second and holds a wake lock. */
  private static void watch(final QawsGet g) {
    wake(g.c);
    Qaws.ui.postDelayed(new Runnable() {
      long was = -1, kept = 0;
      int beat = 0;
      public void run() {
        synchronized (all) { if (all.get(g.id) != g) return; }
        long n = g.got.get();
        if (++beat % 12 == 0 && n != kept) {
          kept = n;
          new Thread(new Runnable() { public void run() { g.still(); }}).start();
        }
        if (n != was) { was = n; g.tell("going"); }
        Qaws.ui.postDelayed(this, 250);
      }
    }, 250);
  }

  private static synchronized void wake(Context c) {
    boolean on;
    synchronized (all) { on = !all.isEmpty(); }
    try {
      if (on && (lock == null || !lock.isHeld())) {
        lock = ((PowerManager) c.getSystemService(Context.POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "qaws:download");
        lock.acquire(60 * 60 * 1000L);
      } else if (!on && lock != null && lock.isHeld()) lock.release();
    } catch (Throwable x) { }
  }
}
