package net.foxoman.qaws;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.BitmapShader;
import android.graphics.BlurMaskFilter;
import android.graphics.Canvas;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.net.Uri;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.OutputStream;
import org.json.JSONObject;

/** Pictures made to be given away: a part of a page on the space's own colors, words of a page as a card.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsCards {
  private QawsCards() { }

  static int hex(String s) { return 0xff000000 | (int) Long.parseLong(s.length() == 0 ? "3a6ea5" : s, 16); }

  /** The part of the page drawn round: as it is, and -- "-framed" -- on the space's colors. */
  static void part(final Qaws.Tab t, final JSONObject o) throws Exception {
    if (t.page == null || t.page.display == null) return;
    final double k = t.page.getWidth() / Math.max(1, o.getDouble("vw"));
    int x = (int) Math.max(0, o.getDouble("x") * k), y = (int) Math.max(0, o.getDouble("y") * k);
    int w = (int) Math.min(t.page.getWidth() - x, o.getDouble("w") * k), h = (int) Math.min(t.page.getHeight() - y, o.getDouble("h") * k);
    if (w < 4 || h < 4) return;
    t.page.display.screenshot().source(x, y, w, h).capture().accept(b -> new Thread(() -> {
      try {
        if (b == null) return;
        Bitmap s = b.getConfig() == Bitmap.Config.HARDWARE ? b.copy(Bitmap.Config.ARGB_8888, false) : b;
        String f = o.getString("file");
        write(s, f);
        write(framed(s, hex(o.optString("a")), hex(o.optString("b"))), f.replace(".png", "-framed.png"));
        Qaws.post("parted", Qaws.j("path", f, "w", s.getWidth(), "h", s.getHeight()));
      } catch (Throwable e) { Qaws.trouble("part of a page", e); }
    }).start(), e -> Qaws.trouble("part of a page", e));
  }

  static void write(Bitmap b, String path) throws Exception {
    FileOutputStream o = new FileOutputStream(path);
    b.compress(Bitmap.CompressFormat.PNG, 100, o);
    o.close();
  }

  static void ground(Canvas c, int w, int h, int a, int b) {
    Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.DITHER_FLAG);
    p.setShader(new LinearGradient(0, 0, w, h, a, b, Shader.TileMode.CLAMP));
    c.drawRect(0, 0, w, h, p);
  }

  static void shadow(Canvas c, RectF r, float round, float soft) {
    Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
    p.setColor(0x55000000);
    p.setMaskFilter(new BlurMaskFilter(soft, BlurMaskFilter.Blur.NORMAL));
    c.drawRoundRect(r.left, r.top + soft * 0.4f, r.right, r.bottom + soft * 0.5f, round, round, p);
  }

  static Bitmap framed(Bitmap s, int a, int b) {
    int edge = Math.max(40, Math.min(160, Math.max(s.getWidth(), s.getHeight()) / 12));
    int w = s.getWidth() + 2 * edge, h = s.getHeight() + 2 * edge;
    Bitmap o = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
    Canvas c = new Canvas(o);
    ground(c, w, h, a, b);
    float round = Math.min(28, Math.min(s.getWidth(), s.getHeight()) / 8f);
    RectF r = new RectF(edge, edge, w - edge, h - edge);
    shadow(c, r, round, edge / 3f);
    Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
    BitmapShader q = new BitmapShader(s, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP);
    android.graphics.Matrix m = new android.graphics.Matrix();
    m.setTranslate(edge, edge);
    q.setLocalMatrix(m);
    p.setShader(q);
    c.drawRoundRect(r, round, round, p);
    return o;
  }

  /** Words chosen on a page, as a card: large, with where they are from under them. */
  static void quote(final JSONObject o) {
    new Thread(() -> {
      try {
        String text = o.getString("text").trim(), from = o.optString("title"), site = o.optString("site");
        int w = 1200, edge = 90, in = 70;
        TextPaint big = new TextPaint(Paint.ANTI_ALIAS_FLAG);
        big.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        big.setColor(0xff1b1d23);
        big.setTextSize(text.length() < 90 ? 62 : text.length() < 220 ? 48 : text.length() < 500 ? 38 : 30);
        StaticLayout l = StaticLayout.Builder.obtain(text, 0, text.length(), big, w - 2 * edge - 2 * in)
            .setLineSpacing(0, 1.28f).setAlignment(Layout.Alignment.ALIGN_NORMAL).build();
        TextPaint small = new TextPaint(Paint.ANTI_ALIAS_FLAG);
        small.setColor(0xff6b7080);
        small.setTextSize(27);
        String under = from.length() > 0 ? from + "\n" + site : site;
        StaticLayout u = StaticLayout.Builder.obtain(under, 0, under.length(), small, w - 2 * edge - 2 * in)
            .setMaxLines(3).setEllipsize(android.text.TextUtils.TruncateAt.END).setLineSpacing(0, 1.2f).build();
        int bar = 34, h = 2 * edge + 2 * in + l.getHeight() + bar + u.getHeight();
        Bitmap b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Canvas c = new Canvas(b);
        int a1 = hex(o.optString("a")), b1 = hex(o.optString("b"));
        ground(c, w, h, a1, b1);
        RectF r = new RectF(edge, edge, w - edge, h - edge);
        shadow(c, r, 36, 40);
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        p.setColor(0xffffffff);
        c.drawRoundRect(r, 36, 36, p);
        c.save();
        c.translate(edge + in, edge + in);
        l.draw(c);
        c.translate(0, l.getHeight() + bar);
        u.draw(c);
        c.restore();
        String f = o.getString("file");
        write(b, f);
        write(b, f.replace(".png", "-framed.png"));
        Qaws.post("parted", Qaws.j("path", f, "w", w, "h", h, "card", true));
      } catch (Throwable e) { Qaws.trouble("card", e); }
    }).start();
  }

  /** A picture of the app's own put among the device's. */
  static void save(final Activity a, final String path) {
    new Thread(() -> {
      try {
        String name = "Qaws " + new java.text.SimpleDateFormat("yyyy-MM-dd HH.mm.ss", java.util.Locale.US).format(new java.util.Date()) + ".png";
        Uri u = QawsFiles.place(a, name, "image/png", true);
        OutputStream o = QawsFiles.out(a, u);
        FileInputStream i = new FileInputStream(new File(path));
        byte[] b = new byte[65536];
        int n;
        while ((n = i.read(b)) > 0) o.write(b, 0, n);
        i.close();
        o.close();
        QawsFiles.done(a, u);
        Qaws.post("shot", Qaws.j("uri", u.toString(), "name", name));
      } catch (Throwable x) { Qaws.trouble("picture", x); }
    }).start();
  }
}
