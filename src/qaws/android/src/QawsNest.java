package net.foxoman.qaws;

import android.graphics.Point;
import android.graphics.Rect;
import android.os.Bundle;
import android.view.ActionMode;
import android.view.View;
import android.view.ViewParent;
import android.view.accessibility.AccessibilityEvent;

/** A parent of no children. The engine tells a screen reader of what happens in a page through the view it was
 *  given, taken for one that holds others (its own is one): it stops the app when it is not. What it says is handed
 *  on to the view this one is in, as such a view would; nothing else is ever asked of it.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
interface QawsNest extends ViewParent {
  @Override default boolean requestSendAccessibilityEvent(View child, AccessibilityEvent e) {
    ViewParent p = getParent();
    return p != null && p.requestSendAccessibilityEvent(child == null ? (View) this : child, e);
  }
  @Override default void requestTransparentRegion(View c) { }
  @Override default void invalidateChild(View c, Rect r) { }
  @Override default ViewParent invalidateChildInParent(int[] at, Rect r) { return null; }
  @Override default void requestChildFocus(View c, View f) { }
  @Override default void recomputeViewAttributes(View c) { }
  @Override default void clearChildFocus(View c) { }
  @Override default boolean getChildVisibleRect(View c, Rect r, Point o) { return false; }
  @Override default View focusSearch(View v, int dir) { return null; }
  @Override default View keyboardNavigationClusterSearch(View v, int dir) { return null; }
  @Override default void bringChildToFront(View c) { }
  @Override default void focusableViewAvailable(View v) { }
  @Override default boolean showContextMenuForChild(View v) { return false; }
  @Override default boolean showContextMenuForChild(View v, float x, float y) { return false; }
  @Override default ActionMode startActionModeForChild(View v, ActionMode.Callback c) { return null; }
  @Override default ActionMode startActionModeForChild(View v, ActionMode.Callback c, int type) { return null; }
  @Override default void childDrawableStateChanged(View c) { }
  @Override default void requestDisallowInterceptTouchEvent(boolean no) { }
  @Override default boolean requestChildRectangleOnScreen(View c, Rect r, boolean now) { return false; }
  @Override default void childHasTransientStateChanged(View c, boolean has) { }
  @Override default void notifySubtreeAccessibilityStateChanged(View c, View from, int what) { }
  @Override default boolean onStartNestedScroll(View c, View to, int axes) { return false; }
  @Override default void onNestedScrollAccepted(View c, View to, int axes) { }
  @Override default void onStopNestedScroll(View to) { }
  @Override default void onNestedScroll(View to, int x, int y, int ux, int uy) { }
  @Override default void onNestedPreScroll(View to, int x, int y, int[] used) { }
  @Override default boolean onNestedFling(View to, float x, float y, boolean used) { return false; }
  @Override default boolean onNestedPreFling(View to, float x, float y) { return false; }
  @Override default boolean onNestedPrePerformAccessibilityAction(View to, int action, Bundle with) { return false; }
}
