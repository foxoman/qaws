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

/** The fast way for fingers: a see-through panel over a page's place, a window of its own, so the
 *  system hands every touch, wheel turn and hover straight to the engine with the time it was made
 *  -- the app's own frame is not waited for, and a fling is as fast as the finger was. It never has
 *  the keyboard. The app takes it away while something of its own lies over the page (a menu, the
 *  command bar, the selection's buttons): the kit then hands the page the presses nothing took.
 *
 *  It is also where a screen reader finds the page: a window of its own is read as one, beside the app's controls,
 *  and a finger that feels its way over the page is over this.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPad extends View implements QawsNest {
  static final HashMap<String, QawsPad> pads = new HashMap<String, QawsPad>();
  final Qaws.Tab tab;
  WindowManager.LayoutParams lp;
  boolean added, pressed, leave;
  int less;                          // (how much of the page's foot something of the app's lies over)

  QawsPad(Activity a, Qaws.Tab t) {
    super(a);
    tab = t;
    setDefaultFocusHighlightEnabled(false);
  }

  @Override public boolean onTouchEvent(MotionEvent e) {
    int m = e.getActionMasked();
    if (m == MotionEvent.ACTION_DOWN) {
      pressed = true;
      Qaws.post("pressed", Qaws.j("k", tab.key));             // (the app gives the page the keyboard)
    }
    boolean r = tab.page != null && tab.page.pointer(e, this);
    if (m == MotionEvent.ACTION_UP || m == MotionEvent.ACTION_CANCEL) {
      pressed = false;
      if (leave) { leave = false; hide(); }                   // (asked away in the middle of a press)
    }
    return r;
  }
  @Override public boolean onGenericMotionEvent(MotionEvent e) {
    return tab.page != null && tab.page.onGenericMotionEvent(e);
  }
  @Override public boolean onHoverEvent(MotionEvent e) {
    // (a finger that feels its way over the page, with a screen reader on: what is under it is read out)
    // (a screen that takes a pen too says so of a finger as well, and the engine then does not know it for one)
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

  /** What is in the page told through this panel. Only while a reader is on: the engine never lets go of a page
   *  that had this, closed or not. */
  void read() {
    if (reads || tab.session == null || !Qaws.readers().isEnabled()) return;
    reads = true;
    setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);
    tab.session.getAccessibility().setView(this);
  }

  /** (the panel's name is the one a reader gives the window: the page's) */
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

  /** pad (key, on, x, y, w, h, less): the window's own pixels. */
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
    // (where the page's own view is on the screen, less the window's own place: a freeform window)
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

  /** (the page laid out anew: its panel with it) */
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

  // (the app's own shortcuts while a page has the keyboard: Ctrl, Alt or Meta with a key, F keys,
  // Back -- the app says which it takes in its settings; the rest are the page's)
  static final int CTRL = 1, ALT = 2, SHIFT = 4, META = 8;

  static boolean tabbed;                 // (Ctrl+Tab was pressed: the app is told as Ctrl is let go of)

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
