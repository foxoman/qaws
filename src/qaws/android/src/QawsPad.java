package net.foxoman.qaws;

import android.app.Activity;
import android.graphics.PixelFormat;
import android.os.Build;
import android.view.Gravity;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.PointerIcon;
import android.view.View;
import android.view.WindowManager;
import java.util.HashMap;

/** Touch overlay above a page: a transparent window, so the system sends touch, wheel and hover events directly to
 *  the engine with their original timestamps, without waiting for an app frame. It never takes the keyboard focus.
 *  The app removes it while its own UI covers the page (menu, command bar, selection toolbar), then the kit
 *  forwards unused touches to the page.
 *
 *  Screen readers also find the page through this window.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPad extends View implements QawsNest {
  static final HashMap<String, QawsPad> pads = new HashMap<String, QawsPad>();
  final Qaws.Tab tab;
  WindowManager.LayoutParams lp;
  boolean added, pressed, leave;
  int less;                          // height at the bottom covered by the app

  QawsPad(Activity a, Qaws.Tab t) {
    super(a);
    tab = t;
    setDefaultFocusHighlightEnabled(false);
    QawsDrop.listen(this, t);
  }

  @Override public boolean onTouchEvent(MotionEvent e) {
    int m = e.getActionMasked();
    if (m == MotionEvent.ACTION_DOWN) {
      pressed = true;
      Qaws.post("pressed", Qaws.j("k", tab.key));             // the app gives the page the keyboard focus
    }
    boolean r = tab.page != null && tab.page.pointer(e, this);
    if (m == MotionEvent.ACTION_UP || m == MotionEvent.ACTION_CANCEL) {
      pressed = false;
      if (leave) { leave = false; hide(); }                   // removal was requested during a touch
    }
    return r;
  }
  @Override public boolean onGenericMotionEvent(MotionEvent e) {
    return tab.page != null && tab.page.onGenericMotionEvent(e);
  }
  @Override public boolean onHoverEvent(MotionEvent e) {
    // Hover with a screen reader on: read the element under the finger. Screens with pen support also report the pen
    // source for a finger, which the engine does not accept, so set it to touchscreen.
    if (reads && tab.session != null && (e.getSource() & InputDevice.SOURCE_TOUCHSCREEN) == InputDevice.SOURCE_TOUCHSCREEN) {
      MotionEvent f = MotionEvent.obtain(e);
      f.setSource(InputDevice.SOURCE_TOUCHSCREEN);
      boolean r = tab.session.getAccessibility().onMotionEvent(f);
      f.recycle();
      if (r) return true;
    }
    return tab.page != null && tab.page.onHoverEvent(e);
  }

  boolean reads;

  /** Exposes the page content to accessibility. Only while a screen reader is on, because the engine leaks a page
   *  once this was used. */
  void read() {
    if (reads || tab.session == null || !Qaws.readers().isEnabled()) return;
    reads = true;
    setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);
    tab.session.getAccessibility().setView(this);
  }

  /** the window title is read out, so use the page title */
  static void name(Qaws.Tab t) {
    QawsPad p = pads.get(t.key);
    if (p == null || p.lp == null || !p.reads || t.title.length() == 0 || t.title.contentEquals(p.lp.getTitle())) return;
    p.lp.setTitle(t.title);
    if (p.added) try { Qaws.act.getWindowManager().updateViewLayout(p, p.lp); } catch (Throwable x) { }
  }

  void hide() {
    if (!added) return;
    try { Qaws.act.getWindowManager().removeViewImmediate(this); } catch (Throwable x) { }
    added = false;
  }

  /** pad (key, on, x, y, w, h, less): in window pixels. */
  static void place(Activity a, Qaws.Tab t, String[] args) {
    if (t == null) return;
    QawsPad p = pads.get(t.key);
    boolean on = args.length >= 6 && args[1].equals("1") && t.page != null;
    if (!on) {
      if (p != null) { if (p.pressed) p.leave = true; else p.hide(); }
      return;
    }
    if (p == null) {
      p = new QawsPad(a, t);
      pads.put(t.key, p);
      p.lp = new WindowManager.LayoutParams(WindowManager.LayoutParams.TYPE_APPLICATION_PANEL,
          WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL |
          WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN |
          WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS | WindowManager.LayoutParams.FLAG_SPLIT_TOUCH,
          PixelFormat.TRANSPARENT);
      p.lp.gravity = Gravity.TOP | Gravity.LEFT;
      p.lp.setTitle("Qaws touch");
      if (Build.VERSION.SDK_INT >= 28)
        p.lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
    }
    p.leave = false;
    if (args.length >= 7) p.less = Integer.parseInt(args[6]);
    // screen position of the page view minus the window position, for freeform windows
    int[] at = new int[2], win = new int[2];
    t.page.getLocationOnScreen(at);
    a.getWindow().getDecorView().getLocationOnScreen(win);
    int w = t.page.getWidth(), h = t.page.getHeight() - Math.max(t.page.cut(), p.less);
    if (w <= 0 || h <= 0) return;
    boolean same = p.lp.x == at[0] - win[0] && p.lp.y == at[1] - win[1] && p.lp.width == w && p.lp.height == h;
    if (p.added && same) return;
    p.lp.x = at[0] - win[0];
    p.lp.y = at[1] - win[1];
    p.lp.width = w;
    p.lp.height = h;
    p.lp.token = a.getWindow().getDecorView().getWindowToken();
    if (p.lp.token == null) return;
    try {
      if (p.added) a.getWindowManager().updateViewLayout(p, p.lp);
      else {
        a.getWindowManager().addView(p, p.lp);
        p.added = true;
        p.read();
        name(t);
      }
    } catch (Throwable x) { Qaws.trouble("touch panel", x); }
  }

  /** page was resized: resize the overlay too */
  static void follow(final Qaws.Tab t) {
    final QawsPad p = pads.get(t.key);
    if (p != null && p.added) Qaws.ui.post(new Runnable() { public void run() {
      if (p.added && !p.leave) place(Qaws.act, t, new String[] {t.key, "1", "", "", "", ""});
    }});
  }

  static void off(Qaws.Tab t) {
    QawsPad p = pads.remove(t.key);
    if (p != null) p.hide();
  }

  static void icon(Qaws.Tab t, PointerIcon i) {
    QawsPad p = pads.get(t.key);
    if (p != null) p.setPointerIcon(i);
    if (t.page != null) t.page.setPointerIcon(i);
  }

  // App shortcuts while a page has the focus: Ctrl, Alt or Meta combinations, F keys and Back. The app sends the list,
  // all other keys go to the page.
  static final int CTRL = 1, ALT = 2, SHIFT = 4, META = 8;

  static boolean tabbed;                 // Ctrl+Tab was pressed, so report when Ctrl is released

  static boolean appKey(int code, KeyEvent e, boolean down) {
    if (!down && tabbed && (code == KeyEvent.KEYCODE_CTRL_LEFT || code == KeyEvent.KEYCODE_CTRL_RIGHT)) {
      tabbed = false;
      Qaws.post("keyup", Qaws.j("name", "Ctrl"));
      return false;
    }
    int m = (e.isCtrlPressed() ? CTRL : 0) | (e.isAltPressed() ? ALT : 0) | (e.isShiftPressed() ? SHIFT : 0) |
            (e.isMetaPressed() ? META : 0);
    org.json.JSONArray ks = Qaws.config.optJSONArray("keys");
    if (ks == null) return false;
    for (int i = 0; i < ks.length(); i++) {
      org.json.JSONArray k = ks.optJSONArray(i);
      if (k != null && k.optInt(0) == code && k.optInt(1) == m) {
        if (down && code == KeyEvent.KEYCODE_TAB && (m & CTRL) != 0) tabbed = true;
        if (down && (e.getRepeatCount() == 0 || code == KeyEvent.KEYCODE_TAB)) Qaws.post("key", Qaws.j("name", k.optString(2)));
        return true;
      }
    }
    return false;
  }
}
