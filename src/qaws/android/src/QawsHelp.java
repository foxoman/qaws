package net.foxoman.qaws;

import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.Context;
import android.view.accessibility.AccessibilityManager;

/** Accessibility. The engine maintains a second tree of each page for accessibility services, which is slow.
 *  Android enables it for any service, also for launchers, cleaners or game tools. Qaws enables it only for
 *  services that read or control pages: TalkBack, braille displays, Switch Access and Voice Access.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsHelp {
  private static boolean told;

  /** True if the accessibility tree is needed: from the setting (1 always, 2 never), else if a screen reader is on. */
  static boolean wanted(Context c) {
    int how = Qaws.config.optInt("helpers", 0);
    if (how > 0) return how == 1;
    try {
      AccessibilityManager m = (AccessibilityManager) c.getSystemService(Context.ACCESSIBILITY_SERVICE);
      if (m == null || !m.isEnabled()) return false;
      if (m.isTouchExplorationEnabled()) return true;
      if (!m.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_BRAILLE).isEmpty()) return true;
      for (AccessibilityServiceInfo i : m.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)) {
        String id = i.getId() == null ? "" : i.getId().toLowerCase(java.util.Locale.ROOT);
        for (String w : new String[] {"talkback", "voiceaccess", "voiceassist", "switchaccess", "screenreader", "selecttospeak", "accessibility.reader", "commentary"})
          if (id.contains(w)) return true;
      }
    } catch (Throwable x) { }
    return false;
  }

  /** The engine was notified about the screen reader while the setting still blocked it, so notify it again after
   *  the change. */
  static void wake(final boolean on) {
    org.mozilla.geckoview.GeckoPreferenceController.setGeckoPref("accessibility.force_disabled", on ? 0 : 1,
        org.mozilla.geckoview.GeckoPreferenceController.PREF_BRANCH_USER)
        .accept(v -> Qaws.runtime.getSettings().setForceEnableAccessibility(on), x -> Qaws.trouble("reader", x));
  }

  /** Adds the engine setting and watches for a screen reader that is turned on later. */
  static void set(final Context c) {
    try {
      if (Qaws.config.optJSONObject("prefs") != null) Qaws.config.optJSONObject("prefs").put("accessibility.force_disabled", wanted(c) ? 0 : 1);
      if (told) return;
      told = true;
      AccessibilityManager m = (AccessibilityManager) c.getSystemService(Context.ACCESSIBILITY_SERVICE);
      if (m != null) m.addTouchExplorationStateChangeListener(on -> { if (Qaws.runtime != null) { set(c); Qaws.apply(); wake(wanted(c)); } });
    } catch (Throwable x) { }
  }
}
