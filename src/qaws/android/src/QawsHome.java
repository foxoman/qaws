package net.foxoman.qaws;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Rect;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.graphics.drawable.Icon;
import android.util.Base64;
import org.json.JSONObject;

/** A site put on the device's home screen, with its own name and icon: pressed, Qaws goes to its tab, or opens it.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsHome {
  private QawsHome() { }
  // (a home screen cuts the icon to its own shape: 108 parts are drawn, the 72 in the middle are always seen)
  static final int SIDE = 432, SEEN = 288;

  static Bitmap icon(JSONObject o) {
    Bitmap b = null, out = Bitmap.createBitmap(SIDE, SIDE, Bitmap.Config.ARGB_8888);
    String d = o.optString("icon");
    if (d.startsWith("data:image/")) try {
      byte[] x = Base64.decode(d.substring(d.indexOf(',') + 1), Base64.DEFAULT);
      b = BitmapFactory.decodeByteArray(x, 0, x.length);
    } catch (Throwable x) { }
    Canvas c = new Canvas(out);
    Paint p = new Paint(Paint.FILTER_BITMAP_FLAG | Paint.ANTI_ALIAS_FLAG);
    if (b == null) {
      // (it has none: its first letter)
      c.drawColor(o.optInt("color", 0xFF0A59F7) | 0xFF000000);
      String n = o.optString("name").trim();
      String t = n.length() == 0 ? "?" : n.substring(0, n.offsetByCodePoints(0, 1)).toUpperCase(java.util.Locale.getDefault());
      p.setColor(Color.WHITE);
      p.setTextSize(150);
      p.setTypeface(Typeface.create(Typeface.DEFAULT, Typeface.BOLD));
      p.setTextAlign(Paint.Align.CENTER);
      Rect r = new Rect();
      p.getTextBounds(t, 0, t.length(), r);
      c.drawText(t, SIDE / 2f, SIDE / 2f - r.exactCenterY(), p);
      return out;
    }
    if (o.optBoolean("maskable")) {                             // (made to be cut)
      c.drawBitmap(b, null, new RectF(0, 0, SIDE, SIDE), p);
      return out;
    }
    // (one that fills its square shows to the cut's edge, what is round it in its own color; a drawing with nothing
    // behind it stands smaller, on white)
    int w = b.getWidth(), h = b.getHeight(), m = 2;
    boolean full = true;
    for (int[] q : new int[][] {{m, m}, {w - 1 - m, m}, {m, h - 1 - m}, {w - 1 - m, h - 1 - m}})
      if (Color.alpha(b.getPixel(Math.max(0, q[0]), Math.max(0, q[1]))) < 250) full = false;
    c.drawColor(full ? b.getPixel(Math.min(w - 1, m), Math.min(h - 1, m)) | 0xFF000000 : Color.WHITE);
    float s = full ? SEEN + 8 : SEEN * 0.68f, a = (SIDE - s) / 2;
    c.drawBitmap(b, null, new RectF(a, a, a + s, a + s), p);
    return out;
  }

  /** `o`: url, name, icon (a picture written out), maskable, color. */
  static void put(Activity a, JSONObject o) {
    String url = o.optString("url"), name = o.optString("name").trim();
    boolean ok = false;
    try {
      ShortcutManager m = a.getSystemService(ShortcutManager.class);
      if (url.startsWith("http") && m != null && m.isRequestPinShortcutSupported()) {
        if (name.length() == 0) name = android.net.Uri.parse(url).getHost();
        Intent i = new Intent(Intent.ACTION_MAIN).setComponent(a.getComponentName())
            .putExtra("org.retro.shortcut", "site " + url).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        ok = m.requestPinShortcut(new ShortcutInfo.Builder(a, "site " + url).setShortLabel(name).setLongLabel(name)
            .setIcon(Icon.createWithAdaptiveBitmap(icon(o))).setIntent(i).build(), null);
      }
    } catch (Throwable x) { Qaws.trouble("home screen", x); }
    Qaws.post("homeput", Qaws.j("ok", ok));
  }
}
