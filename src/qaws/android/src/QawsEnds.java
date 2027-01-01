package net.foxoman.qaws;

import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.content.Context;
import android.os.Build;
import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** Exit reasons of the app and its page processes from Android (11 and newer). Read only for the diagnostics and
 *  never sent. It helps to find rare crashes that I cannot reproduce.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsEnds {
  private static final long Week = 7L * 86400_000;

  /** True if it was a crash or a kill, not a normal exit or an update. */
  private static boolean bad(ApplicationExitInfo x) {
    int why = x.getReason();
    return fell(x) || why == ApplicationExitInfo.REASON_CRASH || why == ApplicationExitInfo.REASON_CRASH_NATIVE
        || why == ApplicationExitInfo.REASON_ANR || why == ApplicationExitInfo.REASON_INITIALIZATION_FAILURE
        || why == ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE;
  }

  /** The native crash handler of the app exits with the signal number as status, so Android reports a normal exit. */
  private static boolean fell(ApplicationExitInfo x) {
    int s = x.getStatus();
    return x.getReason() == ApplicationExitInfo.REASON_EXIT_SELF && (s >= 4 && s <= 8 || s == 11);
  }

  private static String word(ApplicationExitInfo x) {
    if (fell(x)) return "native crash, signal " + x.getStatus();
    switch (x.getReason()) {
      case ApplicationExitInfo.REASON_CRASH: return "Java crash";
      case ApplicationExitInfo.REASON_CRASH_NATIVE: return "native crash";
      case ApplicationExitInfo.REASON_ANR: return "not responding (ANR)";
      case ApplicationExitInfo.REASON_LOW_MEMORY: return "killed, low memory";
      case ApplicationExitInfo.REASON_INITIALIZATION_FAILURE: return "failed to start";
      case ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE: return "killed, excessive resource use";
      case ApplicationExitInfo.REASON_SIGNALED: return "killed by signal " + x.getStatus();
      case ApplicationExitInfo.REASON_EXIT_SELF: return "exited with status " + x.getStatus();
      case ApplicationExitInfo.REASON_USER_REQUESTED: return "closed by the user or an update";
      case ApplicationExitInfo.REASON_USER_STOPPED: return "the user's session ended";
      case ApplicationExitInfo.REASON_DEPENDENCY_DIED: return "a dependency died";
      case ApplicationExitInfo.REASON_PERMISSION_CHANGE: return "a permission was changed";
      case ApplicationExitInfo.REASON_OTHER: return "ended by Android";
      default: return "reason " + x.getReason();
    }
  }

  private static List<ApplicationExitInfo> all(Context c) {
    return ((ActivityManager) c.getSystemService(Context.ACTIVITY_SERVICE)).getHistoricalProcessExitReasons(c.getPackageName(), 0, 0);
  }

  /** Number of app crashes in the last week. */
  static String count(Context c) {
    if (Build.VERSION.SDK_INT < 30) return "";
    int n = 0;
    try {
      long from = System.currentTimeMillis() - Week;
      for (ApplicationExitInfo x : all(c)) if (bad(x) && x.getTimestamp() > from && x.getProcessName().equals(c.getPackageName())) n++;
    } catch (Throwable x) { return ""; }
    return String.valueOf(n);
  }

  /** Last exits, one per line, newest first, followed by the trace of the newest crash. */
  static String list(Context c) {
    if (Build.VERSION.SDK_INT < 30) return "Android tells this from version 11 on";
    StringBuilder b = new StringBuilder();
    try {
      SimpleDateFormat day = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US);
      ApplicationExitInfo fell = null;
      int n = 0;
      for (ApplicationExitInfo x : all(c)) {
        boolean own = x.getProcessName().equals(c.getPackageName());
        if (fell == null && bad(x)) fell = x;
        // page processes killed for memory are normal, list only a few
        if (++n > 12 && !(own && bad(x))) continue;
        if (n > 40) break;
        String p = own ? "Qaws" : x.getProcessName().replace(c.getPackageName(), "").replaceAll("^:", "").replaceAll("(?:_disable_art_image_)?:org\\.mozilla.*", "");
        String more = x.getDescription() == null ? "" : x.getDescription().replace('\n', ' ');
        b.append(day.format(new Date(x.getTimestamp()))).append("  ").append(p).append(": ").append(word(x));
        if (more.length() > 0) b.append(" (").append(more.length() > 160 ? more.substring(0, 160) : more).append(")");
        if (x.getPss() > 0) b.append(", ").append(x.getPss() / 1024).append(" MB");
        b.append(x.getImportance() <= 125 ? ", in sight\n" : ", out of sight\n");
      }
      if (n == 0) return "none";
      if (fell != null) b.append(trace(fell));
    } catch (Throwable x) { b.append(x); }
    return b.toString().trim();
  }

  /** Trace: main thread for an ANR, or function names from a crash tombstone. */
  private static String trace(ApplicationExitInfo x) throws Exception {
    InputStream in = x.getTraceInputStream();
    if (in == null) return "";
    StringBuilder b = new StringBuilder();
    try {
      if (x.getReason() == ApplicationExitInfo.REASON_ANR) {
        BufferedReader r = new BufferedReader(new InputStreamReader(in, "UTF-8"));
        boolean on = false;
        int n = 0;
        for (String l; (l = r.readLine()) != null && n < 45; ) {
          if (!on && l.startsWith("\"main\"")) on = true;
          if (!on) continue;
          if (l.trim().isEmpty()) break;
          b.append(l.length() > 200 ? l.substring(0, 200) : l).append('\n');
          n++;
        }
      } else {
        // the tombstone is a protobuf, so extract the readable strings that look like code locations
        byte[] a = new byte[65536];
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (int k; (k = in.read(a)) > 0 && o.size() < 400_000; ) o.write(a, 0, k);
        StringBuilder w = new StringBuilder();
        int n = 0;
        for (byte v : o.toByteArray()) {
          if (v >= 32 && v < 127) { w.append((char) v); continue; }
          String s = w.toString();
          w.setLength(0);
          if (s.length() < 8 || s.startsWith("/system/fonts") || n >= 40) continue;
          if (s.contains(".so") || s.contains("::") || s.contains("abort") || s.contains("SIG") || s.contains("assert")) { b.append(s.length() > 200 ? s.substring(0, 200) : s).append('\n'); n++; }
        }
      }
    } finally { in.close(); }
    return b.length() == 0 ? "" : "What was going on in the newest fall:\n" + b;
  }
}
