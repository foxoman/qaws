package net.foxoman.qaws;

import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.Context;
import android.view.accessibility.AccessibilityManager;

/** Screen readers and other helpers. The engine keeps a second tree of every page for them, made anew
 *  as the page changes: slow, and Android asks for it as soon as any app on the device has an
 *  accessibility service on -- a launcher's gestures, a cleaner, a game's helper. So it is kept only
 *  for what reads or works a page: TalkBack, a braille line, Switch Access, Voice Access.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsHelp {
  private static boolean told;

  /** A page's tree is needed: as the person set it (1 always, 2 never), else when a reader is on. */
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

  /** The engine heard of the reader while the setting still told it to keep out of the way: told once more, when the
   *  setting is in force. */
  static void wake(final boolean on) {
    org.mozilla.geckoview.GeckoPreferenceController.setGeckoPref("accessibility.force_disabled", on ? 0 : 1,
        org.mozilla.geckoview.GeckoPreferenceController.PREF_BRANCH_USER)
        .accept(v -> Qaws.runtime.getSettings().setForceEnableAccessibility(on), x -> Qaws.trouble("reader", x));
  }

  /** Put among the engine's settings; a reader turned on later is heard of at once. */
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
