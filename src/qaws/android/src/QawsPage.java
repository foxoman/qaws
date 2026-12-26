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
final class QawsPage extends SurfaceView implements SurfaceHolder.Callback, ViewParent {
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

  void scrolled(int y) {
    int d = y - lastY;
    lastY = y;
    if (bar <= 0 || d == 0) return;
    float k = bar / 56f;                             // (the bar is 56 of Android's points high, about)
    if ((d > 0) != (sum > 0)) sum = 0;
    sum += d;
    if (!away && sum > 40 * k && y > bar) { away = true; sum = 0; Qaws.post("foot", Qaws.j("k", tab.key, "on", false)); }
    else if (away && (sum < -24 * k || y <= 2)) { away = false; sum = 0; Qaws.post("foot", Qaws.j("k", tab.key, "on", true)); }
  }

  private void give(SurfaceHolder s) {
    if (display == null || w <= 0 || h <= 0) return;
    display.surfaceChanged(new GeckoDisplay.SurfaceInfo.Builder(s.getSurface()).size(w, h).build());
    if (bar > 0) { display.setDynamicToolbarMaxHeight(bar); display.setVerticalClipping(-down); }
    int[] at = new int[2];
    getLocationOnScreen(at);
    display.screenOriginChanged(at[0], at[1]);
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
    if (tab.session != null) tab.session.setFocused(on);
  }

  @Override public boolean onTouchEvent(MotionEvent e) { return pointer(e, this); }

  boolean pointer(MotionEvent e, android.view.View from) {
    if (tab.session == null) return false;
    if (e.getActionMasked() == MotionEvent.ACTION_DOWN) {
      // (each move handed on as the screen feels it, not once a frame with the next frame's drawing)
      if (from != null) from.requestUnbufferedDispatch(e);
      if (!isFocused()) requestFocus();
      tab.atX = e.getX(); tab.atY = e.getY(); tab.atTime = android.os.SystemClock.uptimeMillis();
    }
    if (e.getToolType(0) == MotionEvent.TOOL_TYPE_MOUSE) tab.session.getPanZoomController().onMouseEvent(e);
    else tab.session.getPanZoomController().onTouchEvent(e);
    return true;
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
