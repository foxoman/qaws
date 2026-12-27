package net.foxoman.qaws;

import android.content.Context;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewParent;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import org.mozilla.geckoview.GeckoDisplay;

/** The surface a tab is drawn on: GeckoDisplay into it, under the app's own picture (the app leaves
 *  its place see-through). The kit lays it out (glueView) and gives it the presses no control of the
 *  app took; `QawsPad` over it takes them straight from the system while nothing of the app covers
 *  the page. The keyboard -- on the screen or a real one -- types into this view.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPage extends SurfaceView implements SurfaceHolder.Callback, ViewParent, GeckoDisplay.NewSurfaceProvider {
  final Qaws.Tab tab;
  GeckoDisplay display;
  boolean drawn;                                   // (it has a surface: a picture of it can be taken)
  String holdOut = "";                             // (a pinned tab's site: links out of it are the app's)
  int w, h;

  QawsPage(Context c, Qaws.Tab t) {
    super(c);
    tab = t;
    getHolder().addCallback(this);
    setFocusable(true);
    setFocusableInTouchMode(true);
    // (Android's own veil over what has the keys, once a key was pressed: the whole page looked gray)
    setDefaultFocusHighlightEnabled(false);
  }

  private boolean over;

  /** Over the other pages (a peek, a small window), or among them. Two pages' surfaces lie in no order
   *  one can count on -- on some tablets the page behind came out over the peek --, so one of them is
   *  put a layer higher; its surface is made anew, which is when its layer is taken. */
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

  // ---- the phone's bar over the page's foot ----
  // The page is laid out once, as high as the window: the bar lies over its foot and goes down as one reads
  // on. The engine knows of it -- what a page fixes to its own foot stands on the bar, and goes with it.
  int bar, down;                                   // (its height, how much of it is down: the screen's pixels)
  private int lastY, sum;                          // (where the page is scrolled to, how far it went one way)
  private boolean away;

  void foot(int b, int d) {
    int cut = cut();
    boolean other = b != bar;
    bar = b;
    down = d;
    if (other || d == 0) { away = false; sum = 0; }
    else if (d >= b) away = true;
    if (display != null) {
      if (other) display.setDynamicToolbarMaxHeight(b);
      display.setVerticalClipping(-d);
    }
    if (cut != cut()) QawsPad.follow(tab);
  }

  /** (how much of the page's foot takes no finger: the bar's, until it is all down) */
  int cut() { return bar > 0 && down < bar ? bar : 0; }

  // ---- how it looks, kept ----
  // A tab gone to again -- after a sleep, or as the app starts -- is shown as it was last seen, at once, while
  // its page comes. The picture is taken a second after the page was last moved, touched or loaded, small and
  // off this thread, and written once: as the tab is left.
  private android.graphics.Bitmap look;
  private boolean finger, there;                   // (a finger is on it; it was seen scrolled since it was opened)
  private final Runnable taking = new Runnable() { public void run() { takeLook(); } };

  // ---- its color at its top, as it is on the screen ----
  // (the page's own script says what the color should be; a header that is a picture, a gradient, or lies over
  // others is another matter. What is seen is looked at: the bar over the page and the page are then one)
  private int tone = -1;
  private final Runnable toning = new Runnable() { public void run() { takeTone(); } };

  private void takeTone() {
    if (!drawn || !tab.painted || tab.url.startsWith("about:") || getVisibility() != VISIBLE || w < 64 || h < 64 || !getHolder().getSurface().isValid()) return;
    final android.graphics.Bitmap b = android.graphics.Bitmap.createBitmap(16, 1, android.graphics.Bitmap.Config.ARGB_8888);
    try {
      android.view.PixelCopy.request(this, new android.graphics.Rect(0, 1, w, 3), b, code -> {
        if (code != android.view.PixelCopy.SUCCESS) return;
        // (the color most of the line has: not the letter or the logo that is in it)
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

  void moved() {
    if (!tab.active) return;
    // (and again as it comes to rest: a page fills itself in, a header's picture comes last)
    Qaws.ui.removeCallbacks(toning);
    for (int after : new int[] {160, 1500, 4000, 10000}) Qaws.ui.postDelayed(toning, after);
    if (tab.picture.length() == 0) return;
    Qaws.ui.removeCallbacks(taking);
    Qaws.ui.postDelayed(taking, 1000);
  }

  private void takeLook() {
    if (finger || !drawn || display == null || !tab.active || tab.full || tab.url.length() == 0) return;
    final int width = Math.min(w, 960);
    if (width < 64 || h < 64) return;
    final String of = tab.url;
    display.screenshot().aspectPreservingSize(width).capture().accept(b -> {
      if (b != null && of.equals(tab.url)) { look = b; tab.pictured = of; }
    }, x -> { });
  }

  /** (the tab left, or the app: what was taken last written) */
  void keepLook() {
    Qaws.ui.removeCallbacks(taking);
    final android.graphics.Bitmap b = look;
    look = null;
    if (tab.picture.length() == 0) return;
    if (b != null) QawsFiles.keepLook(b, tab.picture, tab.key);
    // (left before the page it went to was seen: the picture there is of another)
    else if (!tab.pictured.equals(tab.url) && !tab.url.startsWith("about:")) QawsFiles.keepLook(null, tab.picture, tab.key);
  }

  void other() { look = null; }

  void scrolled(int y) {
    int d = y - lastY;
    lastY = y;
    if (y > 0 && !there) { there = true; Qaws.post("there", Qaws.j("k", tab.key)); }
    if (d != 0) moved();
    if (bar <= 0 || d == 0) return;
    float k = bar / 56f;                             // (the bar is 56 of Android's points high, about)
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
    if (bar > 0) { display.setDynamicToolbarMaxHeight(bar); display.setVerticalClipping(-down); }
    int[] at = new int[2];
    getLocationOnScreen(at);
    display.screenOriginChanged(at[0], at[1]);
  }

  // ---- a page gone to again, there at once ----
  // A page out of sight keeps its surface, with the last picture on it: gone to again it is there with the next
  // frame. But that is two or three pictures as large as the page, some 50 MB on a tablet -- so only the pages
  // left last keep theirs, by the device's memory; the others' is made again, a few frames later.
  private static final java.util.ArrayList<QawsPage> left = new java.util.ArrayList<QawsPage>();
  private static int most = -1;

  private static int most() {
    if (most < 0) try {
      android.app.ActivityManager.MemoryInfo m = new android.app.ActivityManager.MemoryInfo();
      ((android.app.ActivityManager) Qaws.app.getSystemService(Context.ACTIVITY_SERVICE)).getMemoryInfo(m);
      double gb = m.totalMem / 1e9;
      most = gb >= 10 ? 3 : gb >= 7 ? 2 : gb >= 4.5 ? 1 : 0;
    } catch (Throwable x) { most = 1; }
    return most;
  }

  /** (on the screen now, or not any more) */
  void inSight(boolean on) {
    left.remove(this);
    if (on) {
      if (getVisibility() != VISIBLE) setVisibility(VISIBLE);
      else if (drawn && tab.painted)
        // (with its last picture on it: there once Android has put it back in its place, two frames on)
        android.view.Choreographer.getInstance().postFrameCallback(a -> android.view.Choreographer.getInstance().postFrameCallback(b -> {
          if (tab.active && drawn) Qaws.post("shown", Qaws.j("k", tab.key));
        }));
      return;
    }
    left.add(this);
    lessThan(most());
  }

  /** Of the pages out of sight, all but the last `n` without their surface. */
  static void lessThan(int n) {
    while (left.size() > n) {
      QawsPage p = left.remove(0);
      if (p.display == null) continue;
      p.setVisibility(GONE);
      Qaws.post("bare", Qaws.j("k", p.tab.key));
    }
  }

  // (the engine does not say when a page is on its new surface: looked at each few milliseconds, four of its
  // points, till there is a picture. What the app has over it goes then, not a quarter second later)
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

  // ---- never a black page ----
  // The engine may find the surface it was given gone or taken -- the window's own was just made again, the
  // graphics card's driver was not ready -- and asks for another. And what is really on the screen is looked at:
  // a page the engine says it has drawn, where nothing was, is given a new surface too.
  private int healed, missed;                      // (how often, since the last time something was seen; looked at in vain)

  @Override public void requestNewSurface() {
    Qaws.ui.post(new Runnable() { public void run() { anew("asked"); } });
  }

  private void anew(String why) {
    if (getVisibility() != VISIBLE || display == null) return;
    Qaws.post("trouble", Qaws.j("where", "page surface", "what", why + ", made again (" + healed + ")"));
    // (hidden and shown: Android makes a new one)
    setVisibility(INVISIBLE);
    setVisibility(VISIBLE);
  }

  private final Runnable look2 = new Runnable() { public void run() { seen(); } };

  void watch() {
    Qaws.ui.removeCallbacks(look2);
    if (healed < 4) Qaws.ui.postDelayed(look2, 700 + 500 * healed);
  }

  /** Is there a picture on the page's surface? */
  private void seen() {
    if (!drawn || display == null || !tab.active || !tab.painted || !tab.url.startsWith("http") || getVisibility() != VISIBLE || !getHolder().getSurface().isValid()) return;
    final android.graphics.Bitmap b = android.graphics.Bitmap.createBitmap(12, 12, android.graphics.Bitmap.Config.ARGB_8888);
    try {
      android.view.PixelCopy.request(this, b, code -> {
        boolean nothing = code == android.view.PixelCopy.ERROR_SOURCE_NO_DATA;
        if (!nothing && code == android.view.PixelCopy.SUCCESS) {
          nothing = true;
          for (int y = 0; y < 12 && nothing; y++) for (int x = 0; x < 12; x++) if ((b.getPixel(x, y) & 0xFFFFFF) != 0) { nothing = false; break; }
          // (all black: a page may be -- if the engine's own picture of it is black too)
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
    // (looked at twice: a slow device may be drawing it just now)
    if (++missed < 2) { watch(); return; }
    missed = 0;
    healed++;
    anew(why);
    // (a new surface did not do: the page let go of and taken up again)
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
    if (display == null) return;
    int[] at = new int[2];
    getLocationOnScreen(at);
    display.screenOriginChanged(at[0], at[1]);
  }

  @Override protected void onFocusChanged(boolean on, int dir, android.graphics.Rect from) {
    super.onFocusChanged(on, dir, from);
    tab.lost = !on && tab.held;
    if (tab.session != null && !tab.lost) tab.session.setFocused(on);
  }

  @Override public boolean onTouchEvent(MotionEvent e) { return pointer(e, this); }

  boolean pointer(MotionEvent e, android.view.View from) {
    if (tab.session == null) return false;
    int did = e.getActionMasked();
    if (did == MotionEvent.ACTION_UP || did == MotionEvent.ACTION_CANCEL) { finger = false; moved(); }
    if (did == MotionEvent.ACTION_DOWN) {
      finger = true;
      // (each move handed on as the screen feels it, not once a frame with the next frame's drawing)
      if (from != null) from.requestUnbufferedDispatch(e);
      if (!isFocused()) requestFocus();
      tab.atX = e.getX(); tab.atY = e.getY(); tab.atTime = android.os.SystemClock.uptimeMillis();
      if (mayPull(e)) return true;
    } else if (pull != 0) pulling(e, did);
    if (e.getToolType(0) == MotionEvent.TOOL_TYPE_MOUSE) tab.session.getPanZoomController().onMouseEvent(e);
    else tab.session.getPanZoomController().onTouchEvent(e);
    return true;
  }

  // ---- drawn down at its top: it loads again ----
  // The page is asked first: one that takes the finger for something of its own -- a map, a list inside it --,
  // or says it may not be drawn past its end, is left alone.
  private int pull;                                // (0 no; 1 not known yet; 2 it may be; 3 it is drawn down)
  private float pullX, pullY;

  private boolean mayPull(MotionEvent e) {
    pull = 0;
    if (lastY > 2 || tab.full || tab.popup || !Qaws.cfg("pull", false) || e.getToolType(0) == MotionEvent.TOOL_TYPE_MOUSE) return false;
    pull = 1;
    pullX = e.getX(); pullY = e.getY();
    tab.session.getPanZoomController().onTouchEventForDetailResult(e).accept(d -> {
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
    tab.session.getPanZoomController().onMotionEvent(e);
    return true;
  }
  @Override public boolean onHoverEvent(MotionEvent e) {
    if (tab.session == null) return false;
    tab.session.getPanZoomController().onMotionEvent(e);
    return true;
  }

  // ---- a parent of no children ----
  // The engine tells a screen reader of what happens in a page through its view, taken for a view that
  // holds others (its own is one): `sendEvent` stops the app when it is not. Handed on to the view this
  // one is in, as such a view would; nothing else is ever asked of it.
  @Override public boolean requestSendAccessibilityEvent(View child, android.view.accessibility.AccessibilityEvent e) {
    ViewParent p = getParent();
    return p != null && p.requestSendAccessibilityEvent(child == null ? this : child, e);
  }
  @Override public void requestTransparentRegion(View c) { }
  @Override public void invalidateChild(View c, android.graphics.Rect r) { }
  @Override public ViewParent invalidateChildInParent(int[] at, android.graphics.Rect r) { return null; }
  @Override public void requestChildFocus(View c, View f) { }
  @Override public void recomputeViewAttributes(View c) { }
  @Override public void clearChildFocus(View c) { }
  @Override public boolean getChildVisibleRect(View c, android.graphics.Rect r, android.graphics.Point o) { return false; }
  @Override public View focusSearch(View v, int dir) { return null; }
  @Override public View keyboardNavigationClusterSearch(View v, int dir) { return null; }
  @Override public void bringChildToFront(View c) { }
  @Override public void focusableViewAvailable(View v) { }
  @Override public boolean showContextMenuForChild(View v) { return false; }
  @Override public boolean showContextMenuForChild(View v, float x, float y) { return false; }
  @Override public android.view.ActionMode startActionModeForChild(View v, android.view.ActionMode.Callback c) { return null; }
  @Override public android.view.ActionMode startActionModeForChild(View v, android.view.ActionMode.Callback c, int type) { return null; }
  @Override public void childDrawableStateChanged(View c) { }
  @Override public void requestDisallowInterceptTouchEvent(boolean no) { }
  @Override public boolean requestChildRectangleOnScreen(View c, android.graphics.Rect r, boolean now) { return false; }
  @Override public void childHasTransientStateChanged(View c, boolean has) { }
  @Override public void notifySubtreeAccessibilityStateChanged(View c, View from, int what) { }
  @Override public boolean onStartNestedScroll(View c, View to, int axes) { return false; }
  @Override public void onNestedScrollAccepted(View c, View to, int axes) { }
  @Override public void onStopNestedScroll(View to) { }
  @Override public void onNestedScroll(View to, int x, int y, int ux, int uy) { }
  @Override public void onNestedPreScroll(View to, int x, int y, int[] used) { }
  @Override public boolean onNestedFling(View to, float x, float y, boolean used) { return false; }
  @Override public boolean onNestedPreFling(View to, float x, float y) { return false; }
  @Override public boolean onNestedPrePerformAccessibilityAction(View to, int action, android.os.Bundle with) { return false; }

  @Override public boolean onKeyPreIme(int code, KeyEvent e) {
    return tab.session != null && tab.session.getTextInput().onKeyPreIme(code, e);
  }
  @Override public boolean onKeyDown(int code, KeyEvent e) {
    if (QawsPad.appKey(code, e, true)) return true;           // (the app's shortcuts first)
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
