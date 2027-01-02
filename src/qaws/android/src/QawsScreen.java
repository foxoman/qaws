package net.foxoman.qaws;

import android.app.Activity;
import android.app.WallpaperColors;
import android.app.WallpaperManager;
import android.graphics.Color;
import android.media.MediaDrm;
import android.os.Build;
import android.view.Display;
import android.view.Surface;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONObject;

/** Device features: refresh rate, wallpaper colors, system bars, orientation, clipboard, network state and DRM
 *  info.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsScreen {
  private QawsScreen() { }

  static float best = 0;                 // requested refresh rate (0 = system default)
  static boolean told;                   // wallpaper listener is registered

  /** Gives the app's UI a new surface. Android lets the GPU draw on a surface only if nothing else has drawn on it, and
   *  after the GPU was lost the UI was drawn without it for a moment. */
  static void fresh(Activity a) {
    ViewGroup all = a.findViewById(android.R.id.content);
    if (all == null) return;
    for (int i = all.getChildCount() - 1; i >= 0; i--) {
      final View v = all.getChildAt(i);
      if (!(v instanceof SurfaceView)) continue;      // the pages have theirs deeper in the tree
      v.setVisibility(View.INVISIBLE);
      v.postDelayed(new Runnable() { public void run() { v.setVisibility(View.VISIBLE); } }, 50);
      return;
    }
  }

  /** Requests the highest refresh rate for the current resolution. Many tablets stay at 60 Hz if an app does not
   *  ask. */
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

  /** set it on the page surface too, Android 11 and newer use the rate per surface */
  static void rate(Surface s) {
    if (best <= 0 || Build.VERSION.SDK_INT < 30 || s == null || !s.isValid()) return;
    try { s.setFrameRate(best, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT); } catch (Throwable x) { }
  }

  // ---- scroll smoothness for the speed report, only counters ----
  private static int slid, late;
  private static long slidNs, slidAt, beat;
  private static float slidY, step;

  static void slides(float y, boolean finger) {
    long now = System.nanoTime(), gap = now - slidAt;
    float d = Math.abs(y - slidY), was = step;
    slidAt = now;
    slidY = y;
    step = finger ? d : 0;
    // only count fast scrolling, a slow or resting finger does not produce a frame every time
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

  /** Phone screen or folded foldable: smallest width under 600 dp. */
  static boolean small(Activity a) {
    try {
      android.util.DisplayMetrics m = new android.util.DisplayMetrics();
      display(a).getRealMetrics(m);
      return Math.min(m.widthPixels, m.heightPixels) / m.density < 600;
    } catch (Throwable x) { return false; }
  }

  /** Forces the orientation for a fullscreen video ("wide" or "tall"), or resets it. */
  static void turn(Activity a, String how) {
    int o = how.equals("wide") ? android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
          : how.equals("tall") ? android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT
          : android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED;
    if (a.getRequestedOrientation() != o) a.setRequestedOrientation(o);
  }

  /** Hides the system bars for fullscreen. A swipe from the edge shows them for a moment. */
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

  /** Hides the app in the recent apps for private spaces and passwords. `locked` also blocks screenshots. Before
   *  Android 13 only both together are possible. */
  static void secret(Activity a, boolean on, boolean locked) {
    try {
      if (Build.VERSION.SDK_INT >= 33) a.setRecentsScreenshotEnabled(!on);
      if (on && (locked || Build.VERSION.SDK_INT < 33)) a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
      else a.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
    } catch (Throwable x) { Qaws.trouble("private", x); }
  }

  /** Protection against tapjacking for permission prompts and passwords: overlays of other apps are hidden, and
   *  touches through an overlay are ignored. */
  static void cover(Activity a, boolean on) {
    try {
      if (Build.VERSION.SDK_INT >= 31) a.getWindow().setHideOverlayWindows(on);
      a.getWindow().getDecorView().setFilterTouchesWhenObscured(on);
    } catch (Throwable x) { Qaws.trouble("cover", x); }
  }

  private static final android.os.Handler later = new android.os.Handler(android.os.Looper.getMainLooper());
  private static int copies;

  /** Copies a password: marked as sensitive so it is not shown, and cleared after a minute if nothing else was
   *  copied. */
  static void copySecret(final android.content.Context c, String text) {
    final android.content.ClipboardManager m = (android.content.ClipboardManager) c.getSystemService(android.content.Context.CLIPBOARD_SERVICE);
    android.content.ClipData d = android.content.ClipData.newPlainText("", text);
    android.os.PersistableBundle b = new android.os.PersistableBundle();
    b.putBoolean("android.content.extra.IS_SENSITIVE", true);
    d.getDescription().setExtras(b);
    m.setPrimaryClip(d);
    final int mine = ++copies;
    final android.content.ClipboardManager.OnPrimaryClipChangedListener other = () -> copies++;
    later.postDelayed(() -> m.addPrimaryClipChangedListener(other), 500);        // our own change triggers the listener
                                                                                 // too, so add it a bit later
    later.postDelayed(() -> {
      m.removePrimaryClipChangedListener(other);
      if (copies != mine) return;
      try {
        if (Build.VERSION.SDK_INT >= 28) m.clearPrimaryClip(); else m.setPrimaryClip(android.content.ClipData.newPlainText("", ""));
      } catch (Throwable x) { }
    }, 60000);
  }

  static boolean watching, lost, asked;

  /** Reports network changes and captive portals. */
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

  /** Wallpaper colors, main one first: {"from", "colors": [rrggbb...]}. No permission needed. Fallback: the system
   *  accent color (Android 12). */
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

  /** Refresh rate and DRM info for the diagnostics. */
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
