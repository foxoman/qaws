package net.foxoman.qaws;

import android.content.ClipData;
import android.content.ClipDescription;
import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.os.SystemClock;
import android.provider.OpenableColumns;
import android.util.Base64;
import android.view.DragAndDropPermissions;
import android.view.DragEvent;
import android.view.View;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.json.JSONObject;

/** Drag and drop onto a page. Text and drags inside the page go to the engine. Files from other apps, for example the
 *  file manager in split screen, go to the page through drop.js, because the engine does not accept them on Android.
 *  The page reads the files in parts, so only one part is in memory here.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsDrop implements View.OnDragListener {
  private static final int PART = 768 * 1024, FILES = 50;
  private static final long MOST = 200L << 20;              // the page keeps the files in memory
  private static final String OWN = "application/x-moz-draganddrop";

  /** One drop: the files and the one that is being read. */
  private static final class Drop {
    final int n;
    final Qaws.Tab tab;                                      // only this page may read the files
    final ArrayList<Uri> files = new ArrayList<Uri>();
    DragAndDropPermissions may;
    InputStream in;
    int at = -1;
    long all;                                                // bytes read so far
    boolean listed, late;                                    // the other app told the names; it did not in time
    // A thread of its own: an app whose files never answer blocks only its own drop.
    final ExecutorService worker = Executors.newSingleThreadExecutor();
    Drop(int n, Qaws.Tab t) { this.n = n; tab = t; }
  }
  private static Drop now;
  private static int count;

  private final Qaws.Tab tab;
  private boolean files, text;
  private long told;

  private QawsDrop(Qaws.Tab t) { tab = t; }

  static void listen(View v, Qaws.Tab t) { v.setOnDragListener(new QawsDrop(t)); }

  @Override public boolean onDrag(View v, DragEvent e) {
    if (tab.session == null || tab.page == null) return false;
    try {
      switch (e.getAction()) {
        case DragEvent.ACTION_DRAG_STARTED: {
          ClipDescription d = e.getClipDescription();
          // a text file also has a text type, so both ways stay possible until the drop
          text = d != null && (d.hasMimeType(OWN) || d.hasMimeType("text/*")) && QawsPage.less == 1f;
          files = d != null && !d.hasMimeType(OWN);
          if (text) engine(e);
          return files || text;
        }
        case DragEvent.ACTION_DRAG_LOCATION:
          if (text) engine(e);
          if (files && tab.port != null && SystemClock.uptimeMillis() - told > 50) {
            told = SystemClock.uptimeMillis();
            Qaws.tell(tab, place(v, e, "drag"));
          }
          return true;
        case DragEvent.ACTION_DROP: {
          Drop d = files ? drop(e) : null;
          if (d != null) { send(v, e, d); return true; }
          off();
          return text ? engine(e) : words(v, e);
        }
        case DragEvent.ACTION_DRAG_EXITED:
          if (text) engine(e);
          off();
          return true;
        case DragEvent.ACTION_DRAG_ENDED:
          if (text) engine(e);
          if (!e.getResult()) off();
          return true;
        default:
          if (text) engine(e);
          return true;
      }
    } catch (Throwable x) { Qaws.trouble("drop", x); return false; }
  }

  /** Text from another app while the page is rendered at a lower scale ("Smoother Pages"). The engine would use the wrong
   *  place, so the page script inserts the text. */
  private boolean words(View v, DragEvent e) throws org.json.JSONException {
    ClipData c = e.getClipData();
    CharSequence s = c == null || c.getItemCount() == 0 ? null : c.getItemAt(0).getText();
    if (s == null || s.length() == 0 || s.length() > 500_000 || tab.port == null) return false;
    Qaws.tell(tab, place(v, e, "drop").put("words", s.toString()));
    return true;
  }

  private boolean engine(DragEvent e) { return tab.session.getPanZoomController().onDragEvent(e); }

  private void off() { if (files && tab.port != null) Qaws.tell(tab, Qaws.j("t", "drag", "off", true)); }

  /** Position as a part of the page's width, the page knows its own size. */
  private static JSONObject place(View v, DragEvent e, String what) {
    double w = Math.max(1, v.getWidth());
    return Qaws.j("t", what, "x", e.getX() / w, "y", e.getY() / w);
  }

  private Drop drop(DragEvent e) {
    ClipData c = e.getClipData();
    if (c == null) return null;
    Drop d = new Drop(++count, tab);
    for (int i = 0; i < c.getItemCount() && d.files.size() < FILES; i++) {
      Uri u = c.getItemAt(i).getUri();
      if (outside(u)) d.files.add(u);
    }
    if (d.files.isEmpty()) return null;
    d.may = Qaws.act.requestDragAndDropPermissions(e);
    return d;
  }

  /** Only files of other apps. With a file: link or an address of Qaws itself, another app could make Qaws give its own
   *  data to a page. */
  static boolean outside(Uri u) {
    if (u == null || !"content".equals(u.getScheme()) || u.getAuthority() == null) return false;
    String a = u.getAuthority();
    a = a.substring(a.lastIndexOf('@') + 1);                 // "10@authority" is a file of another user
    return !a.startsWith(Qaws.app.getPackageName());
  }

  private void send(View v, DragEvent e, final Drop d) {
    final JSONObject o = place(v, e, "drop");
    final Context c = Qaws.app;
    Qaws.ui.postDelayed(() -> {
      if (d.listed) return;
      d.late = true;
      end(d);
      off();
      Qaws.post("dropped", Qaws.j("k", tab.key, "bad", true));
    }, 15_000);
    d.worker.execute(() -> {
      JSONArray l = new JSONArray();
      long all = 0;
      for (Uri u : d.files) {
        String name = null;
        long size = -1;
        try (Cursor q = c.getContentResolver().query(u, new String[] {OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE}, null, null, null)) {
          if (q != null && q.moveToFirst()) { name = q.getString(0); if (!q.isNull(1)) size = q.getLong(1); }
        } catch (Throwable x) { }
        if (name == null || name.length() == 0) name = u.getLastPathSegment() == null ? "file" : u.getLastPathSegment();
        String type = null;
        try { type = c.getContentResolver().getType(u); } catch (Throwable x) { }
        l.put(Qaws.j("name", name.replace('/', '_'), "size", size, "type", type == null ? "" : type));
        all += Math.max(0, size);
      }
      final boolean large = all > MOST;
      Qaws.ui.post(() -> {
        d.listed = true;
        if (d.late) return;
        if (large || tab.port == null) { end(d); off(); if (large) Qaws.post("dropped", Qaws.j("k", tab.key, "large", true)); return; }
        if (now != null) end(now);
        now = d;
        try { o.put("n", d.n).put("files", l); } catch (Throwable x) { }
        Qaws.tell(tab, o);
      });
    });
  }

  /** The page asks for the next part, or reports the end. */
  static void answer(final Qaws.Tab t, JSONObject m) {
    final Drop d = now;
    if (d == null || d.tab != t || d.n != m.optInt("n")) return;
    if (!m.has("file")) {
      end(d);
      Qaws.post("dropped", Qaws.j("k", t.key, "no", m.optBoolean("no")));
      return;
    }
    final int i = m.optInt("file");
    if (i < 0 || i >= d.files.size()) { end(d); return; }
    d.worker.execute(() -> {
      JSONObject o;
      try {
        if (d.at != i) { shut(d); d.at = i; d.in = Qaws.app.getContentResolver().openInputStream(d.files.get(i)); }
        byte[] b = new byte[PART];
        int n = 0, k;
        while (n < PART && (k = d.in.read(b, n, PART - n)) > 0) n += k;
        // the size from the other app can be missing or wrong
        d.all += n;
        if (d.all > MOST) throw new java.io.IOException("too large");
        o = Qaws.j("t", "drop", "n", d.n, "data", Base64.encodeToString(b, 0, n, Base64.NO_WRAP), "end", n < PART);
      } catch (Throwable x) {
        o = Qaws.j("t", "drop", "n", d.n, "bad", true);
        Qaws.ui.post(() -> { end(d); Qaws.post("dropped", Qaws.j("k", t.key, "bad", true, "large", d.all > MOST)); });
      }
      final JSONObject out = o;
      Qaws.ui.post(() -> Qaws.tell(t, out));
    });
  }

  private static void shut(Drop d) {
    if (d.in != null) try { d.in.close(); } catch (Throwable x) { }
    d.in = null;
  }

  private static void end(final Drop d) {
    if (now == d) now = null;
    if (d.worker.isShutdown()) return;
    d.worker.execute(() -> { shut(d); if (d.may != null) { d.may.release(); d.may = null; } });
    d.worker.shutdown();
  }
}
