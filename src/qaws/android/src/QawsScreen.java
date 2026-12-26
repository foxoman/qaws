package net.foxoman.qaws;

import android.app.Activity;
import android.app.WallpaperColors;
import android.app.WallpaperManager;
import android.graphics.Color;
import android.media.MediaDrm;
import android.os.Build;
import android.view.Display;
import android.view.Surface;
import android.view.WindowManager;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONObject;

/** What Qaws asks of the tablet itself: its fastest screen, its wallpaper's colors, what its video
 *  protection is.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsScreen {
  private QawsScreen() { }

  static float best = 0;                 // (the rate asked for; 0: the system's own choice)
  static boolean told;                   // (the wallpaper's changes are listened to)

  /** The screen's fastest rate at its size now, asked for: many tablets keep to 60 pictures a second
   *  for an app that says nothing. */
  static void smooth(Activity a, boolean on) {
    try {
      Display d = display(a);
      if (d == null) return;
      Display.Mode now = d.getMode(), to = now;
      if (on)
        for (Display.Mode m : d.getSupportedModes())
          if (m.getPhysicalWidth() == now.getPhysicalWidth() && m.getPhysicalHeight() == now.getPhysicalHeight() &&
              m.getRefreshRate() > to.getRefreshRate() + 0.5f) to = m;
      best = on ? to.getRefreshRate() : 0;
      WindowManager.LayoutParams p = a.getWindow().getAttributes();
      int id = on ? to.getModeId() : 0;
      if (p.preferredDisplayModeId == id) return;
      p.preferredDisplayModeId = id;
      a.getWindow().setAttributes(p);
    } catch (Throwable x) { Qaws.trouble("screen rate", x); }
  }

  /** (a page's own surface says it too: Android 11 and later go by each) */
  static void rate(Surface s) {
    if (best <= 0 || Build.VERSION.SDK_INT < 30 || s == null || !s.isValid()) return;
    try { s.setFrameRate(best, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT); } catch (Throwable x) { }
  }

  @SuppressWarnings("deprecation")
  static Display display(Activity a) {
    return Build.VERSION.SDK_INT >= 30 ? a.getDisplay() : a.getWindowManager().getDefaultDisplay();
  }

  /** The wallpaper's colors, the main one first: {"from", "colors": [rrggbb...]}. The system gives
   *  them without a permission; where it does not, the accent it made of them (Android 12). */
  static String wallpaper(final Activity a) {
    JSONArray l = new JSONArray();
    String from = "";
    try {
      if (Build.VERSION.SDK_INT >= 27) {
        WallpaperManager w = WallpaperManager.getInstance(a);
        WallpaperColors c = w.getWallpaperColors(WallpaperManager.FLAG_SYSTEM);
        if (c != null) {
          from = "wallpaper";
          put(l, c.getPrimaryColor());
          put(l, c.getSecondaryColor());
          put(l, c.getTertiaryColor());
        }
        if (!told) {
          told = true;
          w.addOnColorsChangedListener((q, which) -> Qaws.post("wallpaper", Qaws.j()), Qaws.ui);
        }
      }
      if (l.length() == 0 && Build.VERSION.SDK_INT >= 31) {
        from = "accent";
        for (int id : new int[] {android.R.color.system_accent1_500, android.R.color.system_accent2_500, android.R.color.system_accent3_500})
          l.put(hex(a.getColor(id)));
      }
    } catch (Throwable x) { Qaws.trouble("wallpaper", x); }
    return Qaws.j("from", from, "colors", l).toString();
  }

  private static void put(JSONArray l, Color c) { if (c != null) l.put(hex(c.toArgb())); }
  private static String hex(int c) { return String.format("%06x", c & 0xffffff); }

  /** For the diagnostics: the screen's rate, and how protected video is played here. */
  static String facts(Activity a) {
    JSONObject o = Qaws.j();
    try {
      Display d = display(a);
      float top = 0;
      for (Display.Mode m : d.getSupportedModes()) top = Math.max(top, m.getRefreshRate());
      o.put("rate", Math.round(d.getRefreshRate()));
      o.put("top", Math.round(top));
    } catch (Throwable x) { }
    try {
      MediaDrm m = new MediaDrm(new UUID(0xEDEF8BA979D64ACEL, 0xA3C827DCD51D21EDL));
      o.put("drm", "Widevine " + m.getPropertyString(MediaDrm.PROPERTY_VERSION) + " " + m.getPropertyString("securityLevel"));
      if (Build.VERSION.SDK_INT >= 28) m.close(); else m.release();
    } catch (Throwable x) { try { o.put("drm", "none (" + x.getClass().getSimpleName() + ")"); } catch (Throwable y) { } }
    return o.toString();
  }
}
