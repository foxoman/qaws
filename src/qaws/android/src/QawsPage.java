package net.foxoman.qaws;

import android.content.Context;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import org.mozilla.geckoview.GeckoDisplay;

/** The surface a tab is drawn on: GeckoDisplay into it, under the app's own picture (the app leaves
 *  its place see-through). The kit lays it out (glueView) and gives it the presses no control of the
 *  app took; `QawsPad` over it takes them straight from the system while nothing of the app covers
 *  the page. The keyboard -- on the screen or a real one -- types into this view.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPage extends SurfaceView implements SurfaceHolder.Callback {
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

  private void give(SurfaceHolder s) {
    if (display == null || w <= 0 || h <= 0) return;
    display.surfaceChanged(new GeckoDisplay.SurfaceInfo.Builder(s.getSurface()).size(w, h).build());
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
