package net.foxoman.qaws;

import android.app.Activity;
import android.app.WallpaperColors;
import android.app.WallpaperManager;
import android.graphics.Color;
import android.media.MediaDrm;
import android.os.Build;
import android.view.Display;
import android.view.Surface;
import android.view.View;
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

  // ---- how smoothly a page goes by under a finger, for the speed page: counted, nothing kept of what it was ----
  private static int slid, late;
  private static long slidNs, slidAt, beat;
  private static float slidY, step;

  static void slides(float y, boolean finger) {
    long now = System.nanoTime(), gap = now - slidAt;
    float d = Math.abs(y - slidY), was = step;
    slidAt = now;
    slidY = y;
    step = finger ? d : 0;
    // (only while it goes by quickly: a finger that rests, or creeps, moves nothing for a picture or two)
    if (was < 8 || step < 8 || gap <= 0 || gap > 100_000_000L) return;
    if (beat == 0) try { beat = (long) (1e9 / Math.max(30, display(Qaws.act).getRefreshRate())); } catch (Throwable x) { return; }
    slid++;
    slidNs += gap;
    if (gap > beat * 8 / 5) late++;
  }

  @SuppressWarnings("deprecation")
  static Display display(Activity a) {
    return Build.VERSION.SDK_INT >= 30 ? a.getDisplay() : a.getWindowManager().getDefaultDisplay();
  }

  /** A phone's screen, or a folding phone's shut: its shorter side under 600 of Android's points. */
  static boolean small(Activity a) {
    try {
      android.util.DisplayMetrics m = new android.util.DisplayMetrics();
      display(a).getRealMetrics(m);
      return Math.min(m.widthPixels, m.heightPixels) / m.density < 600;
    } catch (Throwable x) { return false; }
  }

  /** The screen turned for a video that fills it -- "wide" or "tall" --, or left as the person holds it. */
  static void turn(Activity a, String how) {
    int o = how.equals("wide") ? android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
          : how.equals("tall") ? android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT
          : android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED;
    if (a.getRequestedOrientation() != o) a.setRequestedOrientation(o);
  }

  /** The system's bars away -- a film, the full screen --: drawn in from the edge they show for a moment. */
  @SuppressWarnings("deprecation")
  static void bars(Activity a, boolean away) {
    View d = a.getWindow().getDecorView();
    if (Build.VERSION.SDK_INT >= 30) {
      android.view.WindowInsetsController c = d.getWindowInsetsController();
      if (c == null) return;
      int all = android.view.WindowInsets.Type.systemBars();
      if (away) {
        c.setSystemBarsBehavior(android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
        c.hide(all);
      } else c.show(all);
      return;
    }
    int bits = View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY;
    int f = d.getSystemUiVisibility();
    d.setSystemUiVisibility(away ? (f | bits) : (f & ~bits));
  }

  /** A private space or the passwords on the screen: not to be seen in the list of recent apps (`locked`: nor in any
   *  picture. Before Android 13 the one is not to be had without the other). */
  static void secret(Activity a, boolean on, boolean locked) {
    try {
      if (Build.VERSION.SDK_INT >= 33) a.setRecentsScreenshotEnabled(!on);
      if (on && (locked || Build.VERSION.SDK_INT < 33)) a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
      else a.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
    } catch (Throwable x) { Qaws.trouble("private", x); }
  }

  /** While a question is on the screen that lets a site or an app do something, or the passwords are: nothing another
   *  app floats over Qaws is there, and a press through one does not count. */
  static void cover(Activity a, boolean on) {
    try {
      if (Build.VERSION.SDK_INT >= 31) a.getWindow().setHideOverlayWindows(on);
      a.getWindow().getDecorView().setFilterTouchesWhenObscured(on);
    } catch (Throwable x) { Qaws.trouble("cover", x); }
  }

  private static final android.os.Handler later = new android.os.Handler(android.os.Looper.getMainLooper());
  private static int copies;

  /** A password copied: the keyboard and Android are told not to show it, and it is gone a minute later, if nothing
   *  else was copied since. */
  static void copySecret(final android.content.Context c, String text) {
    final android.content.ClipboardManager m = (android.content.ClipboardManager) c.getSystemService(android.content.Context.CLIPBOARD_SERVICE);
    android.content.ClipData d = android.content.ClipData.newPlainText("", text);
    android.os.PersistableBundle b = new android.os.PersistableBundle();
    b.putBoolean("android.content.extra.IS_SENSITIVE", true);
    d.getDescription().setExtras(b);
    m.setPrimaryClip(d);
    final int mine = ++copies;
    final android.content.ClipboardManager.OnPrimaryClipChangedListener other = () -> copies++;
    later.postDelayed(() -> m.addPrimaryClipChangedListener(other), 500);        // (its own is told of, too)
    later.postDelayed(() -> {
      m.removePrimaryClipChangedListener(other);
      if (copies != mine) return;
      try {
        if (Build.VERSION.SDK_INT >= 28) m.clearPrimaryClip(); else m.setPrimaryClip(android.content.ClipData.newPlainText("", ""));
      } catch (Throwable x) { }
    }, 60000);
  }

  static boolean watching, lost, asked;

  /** The network gone and there again, or one that wants to be signed in to: told as it happens. */
  static void network(Activity a) {
    if (watching) return;
    watching = true;
    try {
      final android.net.ConnectivityManager m = (android.net.ConnectivityManager) a.getApplicationContext().getSystemService(android.content.Context.CONNECTIVITY_SERVICE);
      m.registerDefaultNetworkCallback(new android.net.ConnectivityManager.NetworkCallback() {
        @Override public void onLost(android.net.Network n) { lost = true; asked = false; }
        @Override public void onCapabilitiesChanged(android.net.Network n, android.net.NetworkCapabilities c) {
          if (c.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)) {
            if (!asked) { asked = true; Qaws.post("nettrouble", Qaws.j()); }
          } else if (lost && c.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_VALIDATED)) {
            lost = false;
            Qaws.post("netback", Qaws.j());
          }
        }
      });
    } catch (Throwable x) { Qaws.trouble("network", x); }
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
      o.put("slid", slid);
      o.put("slidLate", late);
      o.put("slidMs", slidNs / 1_000_000);
    } catch (Throwable x) { }
    try {
      MediaDrm m = new MediaDrm(new UUID(0xEDEF8BA979D64ACEL, 0xA3C827DCD51D21EDL));
      o.put("drm", "Widevine " + m.getPropertyString(MediaDrm.PROPERTY_VERSION) + " " + m.getPropertyString("securityLevel"));
      if (Build.VERSION.SDK_INT >= 28) m.close(); else m.release();
    } catch (Throwable x) { try { o.put("drm", "none (" + x.getClass().getSimpleName() + ")"); } catch (Throwable y) { } }
    return o.toString();
  }
}
