package net.foxoman.qaws;

import android.content.Context;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import org.mozilla.geckoview.GeckoDisplay;

/** Surface view of a tab: a GeckoDisplay renders into it below the app surface, which is transparent there. The kit
 *  places it (glueView) and forwards touches that no control used. While nothing covers the page, `QawsPad` gets
 *  them directly from the system. Also the input view for the keyboard.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPage extends SurfaceView implements SurfaceHolder.Callback, GeckoDisplay.NewSurfaceProvider {
  final Qaws.Tab tab;
  GeckoDisplay display;
  boolean drawn;                                   // has a surface, so a snapshot is possible
  String holdOut = "";                             // site of a pinned tab, links to other sites are sent to the app
  int w, h;

  QawsPage(Context c, Qaws.Tab t) {
    super(c);
    tab = t;
    getHolder().addCallback(this);
    setFocusable(true);
    setFocusableInTouchMode(true);
    // Android's default focus highlight made the whole page gray after a key press
    setDefaultFocusHighlightEnabled(false);
  }

  private boolean over;

  /** Moves the page above the others (peek, picture in picture) or back. The order of two surfaces on the same
   *  level is not defined, on some tablets the page behind was above the peek. So use a higher level, which takes
   *  effect when the surface is created again. */
  void over(boolean on) {
    if (on == over) return;
    over = on;
    setZOrderMediaOverlay(on);
    getHolder().setFormat(on ? android.graphics.PixelFormat.RGBX_8888 : android.graphics.PixelFormat.OPAQUE);
  }

  void take(GeckoDisplay d) {
    display = d;
    if (drawn) give(getHolder());
  }

  GeckoDisplay let() {
    left.remove(this);
    GeckoDisplay d = display;
    if (d != null && drawn) d.surfaceDestroyed();
    display = null;
    return d;
  }

  // ---- render scale ---- 100%, or less with the "Smoother" setting (`Qaws.points`). The surface is smaller, the
  // display hardware scales it up, and all coordinates are converted.
  static float less = 1f;
  private boolean fitted;

  void fit() {
    int vw = getWidth(), vh = getHeight();
    if (less == 1f) { if (fitted) { fitted = false; getHolder().setSizeFromLayout(); } }
    else if (vw > 0 && vh > 0) { fitted = true; getHolder().setFixedSize(Math.round(vw * less), Math.round(vh * less)); }
  }

  @Override protected void onSizeChanged(int nw, int nh, int ow, int oh) {
    super.onSizeChanged(nw, nh, ow, oh);
    if (less != 1f) fit();
    if (ow > 0 && android.os.Build.VERSION.SDK_INT <= 30) { removeCallbacks(settle); postDelayed(settle, 300); }
  }

  // Up to Android 11, the surface can stay at its old place when the window and the view change their size together, for
  // example when split screen starts. Android places it again when the view moves, so move it by a pixel and back.
  private final Runnable settle = () -> {
    setTranslationX(1);
    postDelayed(() -> setTranslationX(0), 50);
  };

  private void origin() {
    if (display == null) return;
    int[] at = new int[2];
    getLocationOnScreen(at);
    display.screenOriginChanged(Math.round(at[0] * less), Math.round(at[1] * less));
  }

  /** Converts event `e` to surface coordinates. It must be a new event, not a transformed one, because the engine
   *  calculates the page position from raw and local coordinates, and Android transforms only the local ones. */
  private MotionEvent fine(MotionEvent e) {
    int n = e.getPointerCount(), past = e.getHistorySize();
    float ox = e.getRawX() - e.getX(), oy = e.getRawY() - e.getY();
    MotionEvent.PointerProperties[] who = new MotionEvent.PointerProperties[n];
    MotionEvent.PointerCoords[] at = new MotionEvent.PointerCoords[n];
    for (int i = 0; i < n; i++) { e.getPointerProperties(i, who[i] = new MotionEvent.PointerProperties()); at[i] = new MotionEvent.PointerCoords(); }
    MotionEvent m = null;
    for (int t = 0; t <= past; t++) {
      for (int i = 0; i < n; i++) {
        if (t < past) e.getHistoricalPointerCoords(i, t, at[i]); else e.getPointerCoords(i, at[i]);
        at[i].x = (at[i].x + ox) * less;
        at[i].y = (at[i].y + oy) * less;
      }
      long when = t < past ? e.getHistoricalEventTime(t) : e.getEventTime();
      if (m == null) m = MotionEvent.obtain(e.getDownTime(), when, e.getAction(), n, who, at, e.getMetaState(), e.getButtonState(),
          e.getXPrecision(), e.getYPrecision(), e.getDeviceId(), e.getEdgeFlags(), e.getSource(), e.getFlags());
      else m.addBatch(when, at, e.getMetaState());
    }
    m.offsetLocation(-ox * less, -oy * less);
    return m;
  }

  // ---- bottom bar on a phone ---- The page has the full window height, the bar covers its bottom and hides while
  // scrolling. The engine knows the bar, so fixed footers stay above it and move with it.
  int bar, down;                                   // bar height and hidden part, in screen pixels
  private int lastY, sum;                          // scroll position, and distance in the current direction
  private boolean away;

  void foot(int b, int d) {
    int cut = cut();
    boolean other = b != bar;
    bar = b;
    down = d;
    if (other || d == 0) { away = false; sum = 0; }
    else if (d >= b) away = true;
    if (display != null) {
      if (other) display.setDynamicToolbarMaxHeight(Math.round(b * less));
      display.setVerticalClipping(-Math.round(d * less));
    }
    if (cut != cut()) QawsPad.follow(tab);
  }

  /** bottom area without touch while the bar is visible */
  int cut() { return bar > 0 && down < bar ? bar : 0; }

  // ---- snapshot ---- A tab shows its last snapshot while the page loads, after sleep or an app start. It is taken
  // once when the page is left, scaled down and saved on a worker thread. Never while the page is in use.
  private boolean there;                           // was scrolled since it was opened
  private long otherAt;                            // time of the last navigation, 0 once the new page is visible

  void other() { otherAt = android.os.SystemClock.uptimeMillis(); }
  void here() { otherAt = 0; }

  /** Page is left: take the snapshot if enabled, then run `then`, which may release the surface. */
  void leave(final Runnable then) {
    final String of = tab.url, to = tab.picture;
    final int width = Math.min(w, 960);
    if (to.length() > 0 && drawn && tab.painted && !tab.full && of.length() > 0 && width >= 64 && h >= 64 && getVisibility() == VISIBLE &&
        getHolder().getSurface().isValid() && (otherAt == 0 || android.os.SystemClock.uptimeMillis() - otherAt > 1500)) try {
      final android.graphics.Bitmap b = android.graphics.Bitmap.createBitmap(width, (int) ((long) h * width / w), android.graphics.Bitmap.Config.ARGB_8888);
      android.view.PixelCopy.request(this, b, code -> {
        if (code == android.view.PixelCopy.SUCCESS) { tab.pictured = of; QawsFiles.keepLook(b, to, tab.key); }
        else b.recycle();
        if (then != null) then.run();
      }, Qaws.ui);
      return;
    } catch (Throwable x) { }
    // the new page was not painted yet, so the image would show the old one
    else if (to.length() > 0 && !tab.pictured.equals(of) && !of.startsWith("about:")) QawsFiles.keepLook(null, to, tab.key);
    if (then != null) then.run();
  }

  // ---- color at the top of the page ---- The toolbar uses the color of the page top. theme-color is often wrong
  // (image headers, gradients, overlays), so it is measured from the rendered page.
  private int tone = -1;
  private long movedAt;
  private boolean soon;                            // measurement is scheduled
  private final Runnable toning = new Runnable() { public void run() {
    long rest = android.os.SystemClock.uptimeMillis() - movedAt;
    if (rest < 150) { Qaws.ui.postDelayed(this, 160 - rest); return; }
    soon = false;
    takeTone();
  }};
  private final Runnable toneAgain = new Runnable() { public void run() { takeTone(); } };

  private void takeTone() {
    if (!drawn || !tab.painted || tab.url.startsWith("about:") || getVisibility() != VISIBLE || w < 64 || h < 64 || !getHolder().getSurface().isValid()) return;
    final android.graphics.Bitmap b = android.graphics.Bitmap.createBitmap(16, 1, android.graphics.Bitmap.Config.ARGB_8888);
    try {
      android.view.PixelCopy.request(this, new android.graphics.Rect(0, 1, w, 3), b, code -> {
        if (code != android.view.PixelCopy.SUCCESS) return;
        // most frequent color of the line, to ignore text and logos
        int best = 0, most = 0;
        for (int i = 0; i < 16; i++) {
          int c = b.getPixel(i, 0), n = 0;
          for (int k = 0; k < 16; k++) if (near(c, b.getPixel(k, 0))) n++;
          if (n > most) { most = n; best = c; }
        }
        best &= 0xFFFFFF;
        if (most < 6 || best == tone) return;
        tone = best;
        Qaws.post("tone", Qaws.j("k", tab.key, "r", best >> 16, "g", (best >> 8) & 255, "b", best & 255));
      }, Qaws.ui);
    } catch (Throwable x) { }
  }

  private static boolean near(int a, int b) {
    return Math.abs((a >> 16 & 255) - (b >> 16 & 255)) + Math.abs((a >> 8 & 255) - (b >> 8 & 255)) + Math.abs((a & 255) - (b & 255)) < 14;
  }

  /** Measures the top color after the page is stable. `anew` = new page: measure again later, because header images
   *  load last. */
  void moved(boolean anew) {
    if (!tab.active) return;
    movedAt = android.os.SystemClock.uptimeMillis();
    if (!soon) { soon = true; Qaws.ui.postDelayed(toning, 160); }
    if (anew) { Qaws.ui.removeCallbacks(toneAgain); Qaws.ui.postDelayed(toneAgain, 3000); }
  }

  void scrolled(int y) {
    int d = y - lastY;
    lastY = y;
    if (y > 0 && !there) { there = true; Qaws.post("there", Qaws.j("k", tab.key)); }
    if (d != 0) moved(false);
    if (bar <= 0 || d == 0) return;
    float k = bar / 56f;                             // the bar is about 56 dp high
    if ((d > 0) != (sum > 0)) sum = 0;
    sum += d;
    if (!away && sum > 40 * k && y > bar) { away = true; sum = 0; Qaws.post("foot", Qaws.j("k", tab.key, "on", false)); }
    else if (away && (sum < -24 * k || y <= 2)) { away = false; sum = 0; Qaws.post("foot", Qaws.j("k", tab.key, "on", true)); }
  }

  private void give(SurfaceHolder s) {
    if (display == null || w <= 0 || h <= 0) return;
    GeckoDisplay.SurfaceInfo.Builder b = new GeckoDisplay.SurfaceInfo.Builder(s.getSurface()).size(w, h).newSurfaceProvider(this);
    if (android.os.Build.VERSION.SDK_INT >= 29) b.surfaceControl(getSurfaceControl());
    display.surfaceChanged(b.build());
    watch();
    if (tab.painted) { given = android.os.SystemClock.uptimeMillis(); Qaws.ui.removeCallbacks(firstLook); Qaws.ui.postDelayed(firstLook, 8); }
    if (bar > 0) { display.setDynamicToolbarMaxHeight(Math.round(bar * less)); display.setVerticalClipping(-Math.round(down * less)); }
    origin();
  }

  // ---- fast tab switching ---- A hidden page can keep its surface and is visible on the next frame. That costs about
  // 50 MB on a tablet, so only the last used pages keep it, depending on the memory. The others get a new one, which
  // takes a few frames.
  private static final java.util.ArrayList<QawsPage> left = new java.util.ArrayList<QawsPage>();
  private static int most = -1;

  private static boolean eased;

  /** Memory is short: hidden pages keep no image until there is room again. */
  static void ease(boolean on) {
    eased = on;
    if (on) lessThan(0);
  }

  private static int most() {
    if (eased) return 0;
    if (most < 0) try {
      android.app.ActivityManager.MemoryInfo m = new android.app.ActivityManager.MemoryInfo();
      ((android.app.ActivityManager) Qaws.app.getSystemService(Context.ACTIVITY_SERVICE)).getMemoryInfo(m);
      double gb = m.totalMem / 1e9;
      most = gb >= 10 ? 3 : gb >= 7 ? 2 : gb >= 4.5 ? 1 : 0;
    } catch (Throwable x) { most = 1; }
    return most;
  }

  /** page becomes visible or hidden */
  void inSight(boolean on) {
    left.remove(this);
    if (on) {
      if (getVisibility() != VISIBLE) setVisibility(VISIBLE);
      else if (drawn && tab.painted)
        // still has its last image: ready after two frames
        android.view.Choreographer.getInstance().postFrameCallback(a -> android.view.Choreographer.getInstance().postFrameCallback(b -> {
          if (tab.active && drawn) Qaws.post("shown", Qaws.j("k", tab.key));
        }));
      return;
    }
    left.add(this);
    lessThan(most());
  }

  /** Releases the surfaces of all hidden pages except the last `n`. */
  static void lessThan(int n) {
    while (left.size() > n) {
      QawsPage p = left.remove(0);
      if (p.display == null) continue;
      p.setVisibility(GONE);
      Qaws.post("bare", Qaws.j("k", p.tab.key));
    }
  }

  // The engine does not report the first frame on a new surface, so poll four pixels every few milliseconds. This way
  // the snapshot is removed right away.
  private long given;
  private final android.graphics.Bitmap four = android.graphics.Bitmap.createBitmap(2, 2, android.graphics.Bitmap.Config.ARGB_8888);
  private final Runnable firstLook = new Runnable() { public void run() {
    if (!drawn || display == null || getVisibility() != VISIBLE || !getHolder().getSurface().isValid()) return;
    try {
      android.view.PixelCopy.request(QawsPage.this, four, code -> {
        if (code == android.view.PixelCopy.SUCCESS) Qaws.post("shown", Qaws.j("k", tab.key));
        else if (android.os.SystemClock.uptimeMillis() - given < 1500) Qaws.ui.postDelayed(firstLook, 8);
      }, Qaws.ui);
    } catch (Throwable x) { }
  }};

  // ---- black page recovery ---- The surface can be lost when the window is recreated or the GPU driver is not ready,
  // then the engine asks for a new one. Also check the real pixels: if the engine reports a painted page but the
  // surface is empty, create a new surface.
  private int healed, missed;                      // number of recoveries and failed checks since the last visible
                                                   // frame

  @Override public void requestNewSurface() {
    Qaws.ui.post(new Runnable() { public void run() { anew("asked"); } });
  }

  private void anew(String why) {
    if (getVisibility() != VISIBLE || display == null) return;
    Qaws.post("trouble", Qaws.j("where", "page surface", "what", why + ", made again (" + healed + ")"));
    // hide and show: Android creates a new surface
    setVisibility(INVISIBLE);
    setVisibility(VISIBLE);
  }

  private final Runnable look2 = new Runnable() { public void run() { seen(); } };

  void watch() {
    Qaws.ui.removeCallbacks(look2);
    if (healed < 4) Qaws.ui.postDelayed(look2, 700 + 500 * healed);
  }

  /** Checks if the surface has any content. */
  private void seen() {
    if (!drawn || display == null || !tab.active || !tab.painted || !tab.url.startsWith("http") || getVisibility() != VISIBLE || !getHolder().getSurface().isValid()) return;
    final android.graphics.Bitmap b = android.graphics.Bitmap.createBitmap(12, 12, android.graphics.Bitmap.Config.ARGB_8888);
    try {
      android.view.PixelCopy.request(this, b, code -> {
        boolean nothing = code == android.view.PixelCopy.ERROR_SOURCE_NO_DATA;
        if (!nothing && code == android.view.PixelCopy.SUCCESS) {
          nothing = true;
          for (int y = 0; y < 12 && nothing; y++) for (int x = 0; x < 12; x++) if ((b.getPixel(x, y) & 0xFFFFFF) != 0) { nothing = false; break; }
          // all black: fine if the engine's own screenshot is black too
          if (nothing) { ownPicture(); return; }
        }
        if (nothing) heal("empty"); else healed = missed = 0;
      }, Qaws.ui);
    } catch (Throwable x) { }
  }

  private void ownPicture() {
    if (display == null || !drawn) return;
    display.screenshot().aspectPreservingSize(48).capture().accept(p -> {
      if (p == null) return;
      android.graphics.Bitmap q = p.getConfig() == android.graphics.Bitmap.Config.HARDWARE ? p.copy(android.graphics.Bitmap.Config.ARGB_8888, false) : p;
      for (int y = 0; y < q.getHeight(); y += 2) for (int x = 0; x < q.getWidth(); x += 2)
        if ((q.getPixel(x, y) & 0xFFFFFF) != 0) { heal("black"); return; }
      healed = missed = 0;
    }, x -> { });
  }

  private void heal(String why) {
    if (healed >= 4) return;
    // check twice, slow devices may still be drawing
    if (++missed < 2) { watch(); return; }
    missed = 0;
    healed++;
    anew(why);
    // a new surface did not help: close and reopen the session
    if (healed >= 3 && tab.session != null) { tab.session.setActive(false); tab.session.setActive(true); }
    watch();
  }

  @Override public void surfaceCreated(SurfaceHolder s) { }
  @Override public void surfaceChanged(SurfaceHolder s, int format, int width, int height) {
    w = width;
    h = height;
    drawn = true;
    QawsScreen.rate(s.getSurface());
    give(s);
  }
  @Override public void surfaceDestroyed(SurfaceHolder s) {
    drawn = false;
    if (display != null) display.surfaceDestroyed();
  }

  @Override protected void onLayout(boolean changed, int l, int t, int r, int b) {
    super.onLayout(changed, l, t, r, b);
    QawsPad.follow(tab);
    origin();
  }

  @Override protected void onFocusChanged(boolean on, int dir, android.graphics.Rect from) {
    super.onFocusChanged(on, dir, from);
    if (!on) letters(false);
    tab.lost = !on && tab.held;
    if (tab.session != null && !tab.lost) tab.session.setFocused(on);
  }

  @Override public boolean onTouchEvent(MotionEvent e) { return pointer(e, this); }

  boolean pointer(MotionEvent e, android.view.View from) {
    if (tab.session == null) return false;
    int did = e.getActionMasked();
    if (did == MotionEvent.ACTION_UP || did == MotionEvent.ACTION_CANCEL) moved(false);
    if (did == MotionEvent.ACTION_DOWN) {
      // send every touch sample at once instead of one batch per frame
      if (from != null) from.requestUnbufferedDispatch(e);
      if (!isFocused()) requestFocus();
      tab.atX = e.getX(); tab.atY = e.getY(); tab.atTime = android.os.SystemClock.uptimeMillis();
      if (mayPull(e)) return true;
    } else if (pull != 0) pulling(e, did);
    MotionEvent m = less == 1f ? e : fine(e);
    if (e.getToolType(0) == MotionEvent.TOOL_TYPE_MOUSE) tab.session.getPanZoomController().onMouseEvent(m);
    else tab.session.getPanZoomController().onTouchEvent(m);
    return true;
  }

  // ---- pull to refresh ---- Only if the page did not use the touch itself (map, inner scroll area) and allows
  // overscroll.
  private int pull;                                // 0 no, 1 waiting for the engine, 2 possible, 3 pulling
  private float pullX, pullY;

  private boolean mayPull(MotionEvent e) {
    pull = 0;
    if (lastY > 2 || tab.full || tab.popup || !Qaws.cfg("pull", false) || e.getToolType(0) == MotionEvent.TOOL_TYPE_MOUSE) return false;
    pull = 1;
    pullX = e.getX(); pullY = e.getY();
    tab.session.getPanZoomController().onTouchEventForDetailResult(less == 1f ? e : fine(e)).accept(d -> {
      if (pull != 1) return;
      boolean may = d != null && d.handledResult() != org.mozilla.geckoview.PanZoomController.INPUT_RESULT_HANDLED_CONTENT
          && (d.scrollableDirections() & org.mozilla.geckoview.PanZoomController.SCROLLABLE_FLAG_TOP) == 0
          && (d.overscrollDirections() & org.mozilla.geckoview.PanZoomController.OVERSCROLL_FLAG_VERTICAL) != 0;
      pull = may ? 2 : 0;
    }, x -> { pull = 0; });
    return true;
  }

  private void pulling(MotionEvent e, int did) {
    float k = getResources().getDisplayMetrics().density, dx = e.getX() - pullX, dy = e.getY() - pullY;
    if (e.getPointerCount() > 1 || lastY > 2) { stopPull(false, 0); return; }
    if (did == MotionEvent.ACTION_MOVE) {
      if (pull == 2 && dy > 22 * k) {
        if (dy < 1.7f * Math.abs(dx)) { pull = 0; return; }
        pull = 3;
      }
      if (pull == 3) Qaws.post("pull", Qaws.j("k", tab.key, "by", (int) Math.max(0, dy - 22 * k)));
    } else if (did == MotionEvent.ACTION_UP || did == MotionEvent.ACTION_CANCEL) stopPull(did == MotionEvent.ACTION_UP, dy - 22 * k);
  }

  private void stopPull(boolean done, float by) {
    if (pull == 3) Qaws.post("pull", Qaws.j("k", tab.key, "up", true, "done", done, "by", (int) Math.max(0, by)));
    pull = 0;
  }

  @Override public boolean onGenericMotionEvent(MotionEvent e) {
    if (tab.session == null) return false;
    tab.session.getPanZoomController().onMotionEvent(less == 1f ? e : fine(e));
    return true;
  }
  @Override public boolean onHoverEvent(MotionEvent e) {
    if (tab.session == null) return false;
    tab.session.getPanZoomController().onMotionEvent(less == 1f ? e : fine(e));
    return true;
  }

  // ---- Link Letters ---- While the letters are shown, the keys choose one of them. They are taken before the engine and
  // the keyboard app, so the page's own shortcuts do not see them. Key codes do not depend on the layout, so it also works
  // with an Arabic keyboard.
  void letters(boolean on) {
    if (on == tab.letters) return;
    tab.letters = on;
    if (!on) Qaws.tell(tab, Qaws.j("t", "letters"));
  }

  private boolean letterKey(int code, KeyEvent e) {
    if (!tab.letters) return false;
    if (code != KeyEvent.KEYCODE_BACK && e.isSystem()) return false;           // volume and the like
    // some keyboards send an unknown key with every report
    if (code == KeyEvent.KEYCODE_UNKNOWN || KeyEvent.isModifierKey(code) || e.getAction() != KeyEvent.ACTION_DOWN) return true;
    boolean plain = !e.isCtrlPressed() && !e.isAltPressed() && !e.isMetaPressed();
    if (plain && code >= KeyEvent.KEYCODE_A && code <= KeyEvent.KEYCODE_Z)
      Qaws.tell(tab, Qaws.j("t", "letters", "c", String.valueOf((char) ('a' + code - KeyEvent.KEYCODE_A)), "shift", e.isShiftPressed()));
    else if (plain && code == KeyEvent.KEYCODE_DEL) Qaws.tell(tab, Qaws.j("t", "letters", "c", "back"));
    else {
      letters(false);
      // the same shortcut, Esc and Back only close the letters
      return code == KeyEvent.KEYCODE_ESCAPE || code == KeyEvent.KEYCODE_BACK || (code == KeyEvent.KEYCODE_F && e.isAltPressed());
    }
    return true;
  }

  /** Taps the page at a point given as a part of its width. A real touch: the page may open windows or start media, which
   *  a script may not. */
  void tapAt(double x, double y) {
    final float px = (float) (x * getWidth()), py = (float) (y * getWidth());
    final long at = android.os.SystemClock.uptimeMillis();
    touch(at, at, MotionEvent.ACTION_DOWN, px, py);
    Qaws.ui.postDelayed(() -> touch(at, android.os.SystemClock.uptimeMillis(), MotionEvent.ACTION_UP, px, py), 50);
  }

  private void touch(long down, long when, int what, float x, float y) {
    if (tab.session == null) return;
    MotionEvent.PointerProperties[] who = {new MotionEvent.PointerProperties()};
    who[0].toolType = MotionEvent.TOOL_TYPE_FINGER;
    MotionEvent.PointerCoords[] at = {new MotionEvent.PointerCoords()};
    at[0].x = x; at[0].y = y; at[0].pressure = 1; at[0].size = 1;
    MotionEvent e = MotionEvent.obtain(down, when, what, 1, who, at, 0, 0, 1, 1, 0, 0, android.view.InputDevice.SOURCE_TOUCHSCREEN, 0);
    pointer(e, null);
    e.recycle();
  }

  @Override public boolean onKeyPreIme(int code, KeyEvent e) {
    if (letterKey(code, e)) return true;
    return tab.session != null && tab.session.getTextInput().onKeyPreIme(code, e);
  }
  @Override public boolean onKeyDown(int code, KeyEvent e) {
    if (QawsPad.appKey(code, e, true)) return true;           // app shortcuts first
    return tab.session != null && tab.session.getTextInput().onKeyDown(code, e);
  }
  @Override public boolean onKeyUp(int code, KeyEvent e) {
    if (QawsPad.appKey(code, e, false)) return true;
    return tab.session != null && tab.session.getTextInput().onKeyUp(code, e);
  }
  @Override public boolean onKeyLongPress(int code, KeyEvent e) {
    return tab.session != null && tab.session.getTextInput().onKeyLongPress(code, e);
  }
  @Override public boolean onKeyMultiple(int code, int n, KeyEvent e) {
    return tab.session != null && tab.session.getTextInput().onKeyMultiple(code, n, e);
  }
  @Override public boolean onCheckIsTextEditor() { return tab.session != null; }
  @Override public InputConnection onCreateInputConnection(EditorInfo out) {
    return tab.session == null ? null : tab.session.getTextInput().onCreateInputConnection(out);
  }
}
