package net.foxoman.qaws;

import android.app.Activity;
import android.app.Fragment;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.provider.OpenableColumns;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import org.json.JSONArray;
import org.json.JSONObject;

/** A file of passwords brought from another browser: picked in the system's own files, read once and straight into
 *  memory -- no copy of it is made anywhere -- and, where the person wants it, deleted when they are in.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
public final class QawsBring extends Fragment {
  static final int MOST = 12 << 20;             // (bytes: a hundred thousand passwords)
  private static String text;                   // (what was read, till the app has taken it)
  private static Uri from;

  /** The system's files opened. (A part of the window of its own, so that the answer comes here.) */
  static void pick(Activity a) {
    drop();
    android.app.FragmentManager m = a.getFragmentManager();
    Fragment was = m.findFragmentByTag("qaws:bring");
    android.app.FragmentTransaction t = m.beginTransaction();
    if (was != null) t.remove(was);
    t.add(new QawsBring(), "qaws:bring").commitAllowingStateLoss();
  }

  @Override public void onCreate(Bundle was) {
    super.onCreate(was);
    if (was != null) return;
    Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
    // (files that say they are a table or a text; how a provider names one differs)
    i.putExtra(Intent.EXTRA_MIME_TYPES, new String[] {"text/*", "application/csv", "application/vnd.ms-excel", "application/octet-stream"});
    try { startActivityForResult(i, 1); } catch (Throwable x) { answer(null, "none"); }
  }

  @Override public void onActivityResult(int asked, int how, Intent d) {
    final Uri u = how == Activity.RESULT_OK && d != null ? d.getData() : null;
    if (u == null) { answer(null, ""); return; }
    final Context c = getActivity().getApplicationContext();
    new Thread(() -> {
      try {
        byte[] b = read(c, u);
        if (b == null) { answer(null, "large"); return; }
        synchronized (QawsBring.class) { text = words(b); from = u; }
        java.util.Arrays.fill(b, (byte) 0);
        answer(c, "");
      } catch (Throwable x) { answer(null, "unread"); }
    }).start();
    try { getFragmentManager().beginTransaction().remove(this).commitAllowingStateLoss(); } catch (Throwable x) { }
  }

  private static void answer(Context c, String why) {
    Qaws.post("brought", Qaws.j("ok", c != null, "why", why, "name", c == null ? "" : name(c, from), "goes", c != null && goes(c, from)));
  }

  private static byte[] read(Context c, Uri u) throws Exception {
    try (InputStream in = c.getContentResolver().openInputStream(u)) {
      ByteArrayOutputStream o = new ByteArrayOutputStream();
      byte[] b = new byte[65536];
      for (int n; (n = in.read(b)) > 0; ) { o.write(b, 0, n); if (o.size() > MOST) return null; }
      return o.toByteArray();
    }
  }

  private static String words(byte[] b) {
    if (b.length > 2 && b[0] == (byte) 0xFF && b[1] == (byte) 0xFE) return new String(b, 2, b.length - 2, StandardCharsets.UTF_16LE);
    if (b.length > 2 && b[0] == (byte) 0xFE && b[1] == (byte) 0xFF) return new String(b, 2, b.length - 2, StandardCharsets.UTF_16BE);
    return new String(b, StandardCharsets.UTF_8);
  }

  private static String name(Context c, Uri u) {
    try (Cursor q = c.getContentResolver().query(u, new String[] {OpenableColumns.DISPLAY_NAME}, null, null, null)) {
      if (q != null && q.moveToFirst()) return q.getString(0);
    } catch (Throwable x) { }
    return "";
  }

  /** (whether the place it lies in lets it be deleted from here) */
  private static boolean goes(Context c, Uri u) {
    try (Cursor q = c.getContentResolver().query(u, new String[] {DocumentsContract.Document.COLUMN_FLAGS}, null, null, null)) {
      return q != null && q.moveToFirst() && (q.getInt(0) & DocumentsContract.Document.FLAG_SUPPORTS_DELETE) != 0;
    } catch (Throwable x) { return false; }
  }

  static synchronized String take() {
    String t = text == null ? "" : text;
    text = null;
    return t;
  }

  static synchronized void drop() { text = null; from = null; }

  /** Kept, all at once; and the file let go of. */
  static void keep(final Context c, final JSONObject o) {
    final Uri u;
    synchronized (QawsBring.class) { u = from; from = null; }
    new Thread(() -> {
      JSONObject r = new JSONObject();
      try {
        JSONArray l = o.optJSONArray("list");
        r = QawsLogins.bring(c, l == null ? new JSONArray() : l, o.optBoolean("over"));
        boolean gone = false;
        if (r.optBoolean("ok") && o.optBoolean("delete") && u != null) {
          try { gone = DocumentsContract.deleteDocument(c.getContentResolver(), u); } catch (Throwable x) { }
          r.put("left", !gone);
        }
      } catch (Throwable x) { Qaws.trouble("bring", x); }
      Qaws.post("broughtin", r);
      Qaws.post("logins", Qaws.j());
    }).start();
  }
}
