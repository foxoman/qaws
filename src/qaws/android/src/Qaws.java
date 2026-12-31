package net.foxoman.qaws;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.RectF;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.util.Base64;
import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.AllowOrDeny;
import org.mozilla.geckoview.ContentBlocking;
import org.mozilla.geckoview.GeckoPreferenceController;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoRuntimeSettings;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.GeckoSessionSettings;
import org.mozilla.geckoview.SlowScriptResponse;
import org.mozilla.geckoview.StorageController;
import org.mozilla.geckoview.TranslationsController;
import org.mozilla.geckoview.WebExtension;
import org.mozilla.geckoview.WebNotification;
import org.mozilla.geckoview.WebNotificationDelegate;
import org.mozilla.geckoview.WebRequestError;
import org.mozilla.geckoview.WebResponse;
import org.retro.RetroGlue;

/** Qaws' engine: Mozilla's GeckoView (Firefox's) for the browser's tabs. One GeckoRuntime; a
 *  GeckoSession a tab, its picture drawn into a surface under the app's own (QawsPage), its events
 *  told to the app as small JSON texts (`post`), the app's commands taken by `call`.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
public final class Qaws {
  private Qaws() { }

  static final String EXT = "{5d1f0b52-6c1a-4b6e-9a3e-71c0a0a5b7e1}";   // (the built-in extension)
  static final Handler ui = new Handler(Looper.getMainLooper());
  static final HashMap<String, Tab> tabs = new HashMap<String, Tab>();
  static Activity act;
  static Context app;                              // (the app's, there before its window is)
  static GeckoRuntime runtime;
  static WebExtension own;
  static WebExtension.Port back;                  // (its background page)
  static JSONObject config = new JSONObject();    // (what the app set: speed, privacy, words)
  static final HashMap<String, String> kept = new HashMap<String, String>();  // (rules, block, inject)
  static final HashMap<Integer, Asked> asked = new HashMap<Integer, Asked>();
  static int nextAsk = 1, nextWindow = 1;

  /** Something the engine waits for the app to answer. */
  interface Asked { void answer(JSONObject a) throws Exception; }

  /** A tab: its session, the surface it is drawn on, what is known of it. */
  static final class Tab {
    String key = "";
    GeckoSession session;
    QawsPage page;
    WebExtension.Port port;
    GeckoSession.SessionState state;
    GeckoSession.SelectionActionDelegate.Selection selection;
    org.mozilla.geckoview.MediaSession media;
    String profile = "", ua = "", url = "", find = "", title = "";
    String local;                         // (a file of the device's it shows, whose bytes it was given)
    String picture = "", pictured = "";   // (the file the page is kept in as it looks: "" for none; which page that is)
    boolean priv, desktop, js = true, tracking = true, active, popup, full, painted;
    boolean failed;                       // (what it shows is the app's word for why the page did not come)
    boolean held, lost;                   // (it is not told that it lost the keyboard; it did, and does not know yet)
    float zoom = 1f, atX, atY;            // (atX, atY: where it was last pressed)
    long atTime;
    final ArrayList<JSONObject> waiting = new ArrayList<JSONObject>();
    final ArrayList<GeckoSession.PermissionDelegate.ContentPermission> perms = new ArrayList<GeckoSession.PermissionDelegate.ContentPermission>();   // (what its site may, as last told)
  }

  // ---- told to the app ----------------------------------------------------------------------------

  static JSONObject j(Object... kv) {
    JSONObject o = new JSONObject();
    try { for (int i = 0; i + 1 < kv.length; i += 2) o.put((String) kv[i], kv[i + 1]); } catch (Throwable x) { }
    return o;
  }

  static void post(String event, JSONObject o) {
    try { RetroGlue.post("qaws", event, o.toString()); } catch (Throwable x) { }
  }

  static void trouble(String where, Throwable x) {
    post("trouble", j("where", where, "what", String.valueOf(x)));
  }

  /** `a` waits for the app's answer: its number, told with what is asked. */
  static int ask(Asked a) {
    synchronized (asked) {
      int id = nextAsk++;
      asked.put(id, a);
      return id;
    }
  }

  static boolean cfg(String name, boolean or) { return config.optBoolean(name, or); }

  // ---- the runtime --------------------------------------------------------------------------------

  /** Speed's settings, given to the engine before it starts (its own configuration file). */
  static String startFile(Context c) {
    try {
      JSONObject prefs = config.optJSONObject("prefs");
      if (prefs == null || prefs.length() == 0) return null;
      // (its crash reporter off: Qaws sends Mozilla nothing, and it would be a process of its own -- manifest.txt)
      StringBuilder b = new StringBuilder("env:\n  MOZ_CRASHREPORTER_DISABLE: \"1\"\nprefs:\n");
      Iterator<String> it = prefs.keys();
      while (it.hasNext()) {
        String k = it.next();
        Object v = prefs.get(k);
        b.append("  ").append(k).append(": ");
        if (v instanceof String) b.append('"').append(((String) v).replace("\\", "\\\\").replace("\"", "\\\"")).append('"');
        else b.append(v);
        b.append('\n');
      }
      pointsNow = points(c);
      if (!pointsNow.equals("-1.0")) b.append("  layout.css.devPixelsPerPx: \"").append(pointsNow).append("\"\n");
      File f = new File(c.getFilesDir(), "engine.yaml");
      FileOutputStream o = new FileOutputStream(f);
      o.write(b.toString().getBytes("UTF-8"));
      o.close();
      return f.getAbsolutePath();
    } catch (Throwable x) { trouble("settings file", x); return null; }
  }

  static int etp() {
    int l = config.optInt("tracking", 2);
    return l == 0 ? ContentBlocking.EtpLevel.NONE : l == 1 ? ContentBlocking.EtpLevel.DEFAULT : ContentBlocking.EtpLevel.STRICT;
  }

  static int scheme() {
    int s = config.optInt("scheme", 0);
    return s == 1 ? GeckoRuntimeSettings.COLOR_SCHEME_LIGHT : s == 2 ? GeckoRuntimeSettings.COLOR_SCHEME_DARK
                  : GeckoRuntimeSettings.COLOR_SCHEME_SYSTEM;
  }

  static int httpsMode() {
    int m = config.optInt("https", 1);
    return m == 0 ? GeckoRuntimeSettings.ALLOW_ALL : m == 1 ? GeckoRuntimeSettings.HTTPS_ONLY_PRIVATE : GeckoRuntimeSettings.HTTPS_ONLY;
  }

  static boolean met;                              // (the app's window has come for the engine)
  static String begunWith = "";                    // (the settings it was made with, as text)

  /** What the engine was told last, kept: the next start has it before the app's own part is there. */
  static File keptConfig(Context c) { return new File(c.getFilesDir(), "engine.json"); }

  static String read(File f) {
    try (java.io.FileInputStream in = new java.io.FileInputStream(f)) {
      byte[] b = new byte[(int) f.length()];
      int n = 0, k;
      while (n < b.length && (k = in.read(b, n, b.length - n)) > 0) n += k;
      return new String(b, 0, n, "UTF-8");
    } catch (Throwable x) { return ""; }
  }

  static void keep(final Context c, final String text) {
    if (text.equals(begunWith) || text.length() == 0) return;
    begunWith = text;
    new Thread(new Runnable() { public void run() {
      try {
        File f = keptConfig(c), t = new File(f.getPath() + ".new");
        FileOutputStream o = new FileOutputStream(t);
        o.write(text.getBytes("UTF-8"));
        o.close();
        t.renameTo(f);
      } catch (Throwable x) { trouble("settings kept", x); }
    }}).start();
  }

  /** The engine begun as the app's process is (QawsStart), with what it was told the last time: its own
   *  threads load it while the app's window is made -- not after it. */
  static void early(Context c) {
    File mark = new File(c.getFilesDir(), "early");
    // (the last time it did not come to its end: this once in the old order)
    if (mark.exists()) { mark.delete(); return; }
    // (kept by an older Qaws, which told its engine other things: this once in the old order too)
    try {
      if (keptConfig(c).lastModified() < c.getPackageManager().getPackageInfo(c.getPackageName(), 0).lastUpdateTime) return;
    } catch (Throwable x) { return; }
    String text = read(keptConfig(c));
    if (text.length() == 0) return;
    try {
      config = new JSONObject(text);
      mark.createNewFile();
      begunWith = text;
      make(c);
    } catch (Throwable x) { trouble("early start", x); }
  }

  // ---- how finely pages are drawn ----
  // The screen's own points, 160 of them an inch for each of a page's; where the screen has become another since
  // the engine began, that one's; and for "Smoother" in the settings 85 of 100 of them each way -- a quarter less
  // to draw --, the page's surface as much smaller and spread over its place by the screen's own hardware.
  static int dpi, dpiFirst;

  static String points(Context a) {
    if (dpiFirst == 0) dpi = dpiFirst = a.getResources().getConfiguration().densityDpi;
    // (not with a screen reader: it is told where things are in the screen's own points)
    android.view.accessibility.AccessibilityManager m = (android.view.accessibility.AccessibilityManager) a.getSystemService(Context.ACCESSIBILITY_SERVICE);
    QawsPage.less = cfg("less", false) && !(m != null && m.isTouchExplorationEnabled()) ? 0.85f : 1f;
    return QawsPage.less == 1f && dpi == dpiFirst ? "-1.0" : String.valueOf(dpi / 160f * QawsPage.less);
  }

  private static String pointsNow = "";

  /** (the pages with it, where they are: the engine asks how fine the screen is once for a page) */
  static void points() {
    float was = QawsPage.less;
    String p = points(app);
    if (runtime == null || p.equals(pointsNow)) return;
    pointsNow = p;
    GeckoPreferenceController.setGeckoPref("layout.css.devPixelsPerPx", p,
        GeckoPreferenceController.PREF_BRANCH_DEFAULT).accept(v -> { }, x -> trouble("screen", x));
    if (was != QawsPage.less) for (Tab t : tabs.values()) if (t.page != null) t.page.fit();
  }

  /** The app's window is there: the engine made, if it is not yet; then all that needs the window. */
  static void start(Activity a) {
    if (met) return;
    met = true;
    act = a;
    // (the keyboard is asked for by a box, never by the system: a page has the keys, and Android on a large
    // screen opened the keyboard for it each time one came back to Qaws)
    a.getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        | android.view.WindowManager.LayoutParams.SOFT_INPUT_STATE_UNCHANGED);
    String now = config.toString();
    boolean had = runtime != null;
    if (!had) make(a.getApplicationContext());
    else if (!now.equals(begunWith)) apply();
    keep(a.getApplicationContext(), now);
    ui.postDelayed(new Runnable() { public void run() { new File(act.getFilesDir(), "early").delete(); } }, had ? 4000 : 0);
    QawsScreen.smooth(a, cfg("smooth", true));
    // (a phone shut or unfolded, a screen set larger: its size and how fine it is, told when Android has them)
    app.registerComponentCallbacks(new android.content.ComponentCallbacks() {
      @Override public void onConfigurationChanged(android.content.res.Configuration c) {
        // (as it is handed over: the window's own resources may still be the old ones)
        if (c.densityDpi == dpi || c.densityDpi <= 0) return;
        dpi = c.densityDpi;
        post("shape", j());
        points();
      }
      @Override public void onLowMemory() { }
    });
    // (left for another app, or for the list of them: how its pages look is taken while they are still on the screen)
    a.getApplication().registerActivityLifecycleCallbacks(new android.app.Application.ActivityLifecycleCallbacks() {
      @Override public void onActivityPaused(Activity x) {
        if (x == act) for (Tab t : tabs.values()) if (t.page != null && t.active) t.page.leave(null);
      }
      @Override public void onActivityCreated(Activity x, android.os.Bundle b) { }
      @Override public void onActivityStarted(Activity x) { }
      @Override public void onActivityResumed(Activity x) { }
      @Override public void onActivityStopped(Activity x) { }
      @Override public void onActivitySaveInstanceState(Activity x, android.os.Bundle b) { }
      @Override public void onActivityDestroyed(Activity x) { }
    });
    post("ready", j("version", org.mozilla.geckoview.BuildConfig.MOZILLA_VERSION));
  }

  /** The engine keeps its own scripts ready made, and goes by its version for whether they still hold; Qaws's build
   *  mends one of them (tools/engine.py), so those kept from before this Qaws was installed are thrown away. */
  private static void freshScripts(Context a) {
    long since = new File(a.getPackageCodePath()).lastModified();
    File[] homes = new File(a.getFilesDir(), "mozilla").listFiles();
    if (homes == null) return;
    for (File h : homes) {
      File[] kept = new File(h, "startupCache").listFiles();
      if (kept == null) continue;
      for (File f : kept) if (f.getName().startsWith("s") && f.lastModified() < since) f.delete();     // (scriptCache, startupCache)
    }
  }

  static void make(Context a) {
    app = a;
    QawsHelp.set(a);
    GeckoRuntimeSettings.Builder b = new GeckoRuntimeSettings.Builder()
        .aboutConfigEnabled(true)
        .extensionsWebAPIEnabled(true)            // (addons.mozilla.org's own Install button works)
        // (a process for the add-ons, some 45 MB, once there is one: Qaws's own small part needs none)
        .extensionsProcessEnabled(cfg("addons", true))
        .javaScriptEnabled(cfg("js", true))
        .webFontsEnabled(cfg("webfonts", true))
        .enterpriseRootsEnabled(cfg("roots", false))
        .remoteDebuggingEnabled(false)            // (its far end is not in Qaws's engine: tools/engine.py)
        .consoleOutput(false)
        .forceUserScalableEnabled(cfg("alwayszoom", true))
        .globalPrivacyControlEnabled(cfg("gpc", true))
        .loginAutofillEnabled(cfg("logins", true))
        .lowMemoryDetection(true)
        // Pages run in Android's isolated processes: one that a page has broken into reaches nothing of the
        // device, nor of Qaws. They start from a process that has the engine loaded already (Android 10 on), and
        // so share its memory. What films need comes to them through this process (tools/engine.py).
        .isolatedProcessEnabled(cfg("isolated", true))
        .appZygoteProcessEnabled(cfg("isolated", true))
        .preferredColorScheme(scheme())
        .allowInsecureConnections(httpsMode())
        .fontSizeFactor((float) config.optDouble("fontsize", 1.0))
        .automaticFontSizeAdjustment(false)
        .contentBlocking(new ContentBlocking.Settings.Builder()
            .enhancedTrackingProtectionLevel(etp())
            .strictSocialTrackingProtection(etp() == ContentBlocking.EtpLevel.STRICT)
            .cookieBehavior(ContentBlocking.CookieBehavior.ACCEPT_FIRST_PARTY_AND_ISOLATE_OTHERS)
            .cookiePurging(true)
            .queryParameterStrippingEnabled(cfg("stripparams", true))
            .safeBrowsing(cfg("safebrowsing", true) ? ContentBlocking.SafeBrowsing.DEFAULT : ContentBlocking.SafeBrowsing.NONE)
            .build());
    JSONArray langs = config.optJSONArray("locales");
    if (langs != null && langs.length() > 0) {
      String[] l = new String[langs.length()];
      for (int i = 0; i < l.length; i++) l[i] = langs.optString(i);
      b.locales(l);
    }
    int doh = config.optInt("doh", 0);
    if (doh > 0) {
      b.trustedRecursiveResolverMode(doh == 1 ? GeckoRuntimeSettings.TRR_MODE_FIRST : GeckoRuntimeSettings.TRR_MODE_ONLY)
       .trustedRecursiveResolverUri(config.optString("dohurl", "https://mozilla.cloudflare-dns.com/dns-query"));
    }
    String file = startFile(a);
    if (file != null) b.configFilePath(file);
    GeckoRuntimeSettings settings = b.build();
    // (the sites one signs in to have a process of their own, the rest share a few: an ad's frame does not start
    // a process while its page loads)
    settings.setWebContentIsolationStrategy(cfg("isolate", false) ? GeckoRuntimeSettings.STRATEGY_ISOLATE_EVERYTHING
                                                                  : GeckoRuntimeSettings.STRATEGY_ISOLATE_HIGH_VALUE);
    freshScripts(a);
    runtime = GeckoRuntime.create(a, settings);
    runtime.setAutocompleteStorageDelegate(QawsLogins.delegate(a));
    runtime.setWebNotificationDelegate(new WebNotificationDelegate() {
      @Override public void onShowNotification(final WebNotification n) {
        int id = ask(new Asked() { public void answer(JSONObject x) {
          if (x.optBoolean("click")) n.click(); else n.dismiss();
        }});
        post("notify", j("id", id, "title", n.title == null ? "" : n.title, "text", n.text == null ? "" : n.text,
                         "from", n.source == null ? "" : n.source, "tag", n.tag));
        n.show();
      }
    });
    runtime.setServiceWorkerDelegate(new GeckoRuntime.ServiceWorkerDelegate() {
      @Override public GeckoResult<GeckoSession> onOpenWindow(String url) {
        return GeckoResult.fromValue(window(null, url, "window").session);
      }
    });
    runtime.setDelegate(new GeckoRuntime.Delegate() { @Override public void onShutdown() { post("shutdown", j()); } });
    QawsAddons.start(runtime);
    runtime.getWebExtensionController().ensureBuiltIn("resource://android/assets/qaws/", EXT).accept(e -> {
      own = e;
      e.setMessageDelegate(new WebExtension.MessageDelegate() {
        @Override public void onConnect(WebExtension.Port p) {
          back = p;
          p.setDelegate(new WebExtension.PortDelegate() {
            @Override public void onPortMessage(Object m, WebExtension.Port q) {
              if (!(m instanceof JSONObject)) return;
              String w = ((JSONObject) m).optString("t");
              if (w.equals("ruled")) ruled();
              else if (w.equals("hdcp")) QawsFilm.answer(((JSONObject) m).optInt("n"));
              else {
                if (w.equals("tried") && ((JSONObject) m).optString("what").equals("key")) QawsFilm.tried();
                post("back", (JSONObject) m);
              }
            }
            @Override public void onDisconnect(WebExtension.Port q) { if (back == q) back = null; }
          });
          synchronized (kept) { for (Map.Entry<String, String> x : kept.entrySet()) if (!x.getKey().equals("block") || !asRuled(x.getValue())) tellBack(x.getValue()); }
          ui.postDelayed(Qaws::ruleMark, 25000);
        }
      }, "qawsBack");
      for (Tab t : tabs.values()) attach(t);
    }, err -> trouble("own extension", err));
    runtime.warmUp();
  }

  // ---- the list of what is kept out, not in the way of a start ----
  // (the engine keeps the rules itself: told of them as they were the last time, it would only look them all up
  // while the first page waits for it. Then it is asked later)
  private static android.content.SharedPreferences mine() { return app.getSharedPreferences("qaws", 0); }

  private static String withVersion(String text) {
    try { return app.getPackageManager().getPackageInfo(app.getPackageName(), 0).versionName + " " + text; } catch (Throwable x) { return text; }
  }

  static boolean asRuled(String text) {
    return text != null && text.contains("\"on\":true") && withVersion(text).equals(mine().getString("ruled", ""));
  }

  static void ruled() {
    String s;
    synchronized (kept) { s = kept.get("block"); }
    if (s != null && !asRuled(s)) mine().edit().putString("ruled", withVersion(s)).apply();
  }

  static void ruleMark() {
    if (back == null || own == null || own.metaData == null || own.metaData.baseUrl == null) return;
    String s;
    synchronized (kept) { s = kept.get("block"); }
    if (s != null && asRuled(s)) tellBack(s);                        // (are they still there?)
    if (s == null || !s.contains("\"on\":true")) return;
    String id = own.metaData.baseUrl.replace("moz-extension://", "").replace("/", "");
    GeckoPreferenceController.getGeckoPref("extensions.dnr.lastStoreUpdateTag." + id).accept(p -> {
      Object v = p == null ? null : p.getValue();
      if (v == null || String.valueOf(v).length() == 0) tellBack("{\"t\":\"mark\"}");
    }, x -> tellBack("{\"t\":\"mark\"}"));
  }

  static void tellBack(String text) {
    if (back == null || text == null) return;
    try { back.postMessage(new JSONObject(text)); } catch (Throwable x) { trouble("rules", x); }
  }

  // ---- a tab ----------------------------------------------------------------------------------------

  /** Whether the site of `url` is told this is a computer: as the person set it for that site, else
   *  as for all of them. (A few refuse a tablet that says it is a computer: Netflix.) */
  static boolean asComputer(String url) {
    if (url != null && url.startsWith("http")) {
      if (listed("tablet", url)) return false;
      if (listed("laptop", url)) return true;
    }
    return cfg("computer", true);
  }

  static boolean listed(String name, String url) {
    JSONArray l = config.optJSONArray(name);
    if (l == null || l.length() == 0) return false;
    String h = null;
    try { h = Uri.parse(url).getHost(); } catch (Throwable x) { }
    if (h == null) return false;
    for (int i = 0; i < l.length(); i++) {
      String s = l.optString(i);
      if (h.equals(s) || h.endsWith("." + s)) return true;
    }
    return false;
  }

  /** The browser the site of `url` is told this is, as that one's own line; "" for this one's (names.nim). */
  static String seenAs(String url) {
    JSONObject n = config.optJSONObject("names");
    if (n == null || url == null || !url.startsWith("http")) return "";
    String best = n.optString("all", ""), h = null;
    JSONArray l = n.optJSONArray("sites");
    if (l == null || l.length() == 0) return best;
    try { h = Uri.parse(url).getHost(); } catch (Throwable x) { }
    if (h == null) return best;
    int most = 0;
    for (int i = 0; i < l.length(); i++) {
      JSONArray one = l.optJSONArray(i);
      String s = one == null ? "" : one.optString(0);
      if (s.length() > most && (h.equals(s) || h.endsWith("." + s))) { most = s.length(); best = one.optString(1); }
    }
    return best;
  }

  /** The tab's name for the site it goes to, before it goes there. */
  static void name(Tab t, String url) {
    if (t.session == null || url == null || !url.startsWith("http")) return;
    String as = seenAs(url);
    if (!as.equals(t.ua)) {
      t.ua = as;
      t.session.getSettings().setUserAgentOverride(as.length() == 0 ? null : as);
    }
    boolean d = asComputer(url);
    if (d == t.desktop) return;
    t.desktop = d;
    t.session.getSettings().setUserAgentMode(d ? GeckoSessionSettings.USER_AGENT_MODE_DESKTOP : GeckoSessionSettings.USER_AGENT_MODE_MOBILE);
  }

  static GeckoSession build(Tab t) {
    GeckoSessionSettings.Builder b = new GeckoSessionSettings.Builder()
        .usePrivateMode(t.priv)
        .useTrackingProtection(t.tracking)
        .allowJavascript(t.js)
        .suspendMediaWhenInactive(false)
        .fullAccessibilityTree(false)
        .userAgentMode(t.desktop ? GeckoSessionSettings.USER_AGENT_MODE_DESKTOP : GeckoSessionSettings.USER_AGENT_MODE_MOBILE)
        // (a page as wide as it is laid out, in a split too: a tablet's is a laptop's already, so a
        // desktop's page needs only the desktop's name, not a width of its own)
        .viewportMode(GeckoSessionSettings.VIEWPORT_MODE_MOBILE);
    if (t.profile.length() > 0) b.contextId(t.profile);
    if (t.ua.length() > 0) b.userAgentOverride(t.ua);
    GeckoSession s = new GeckoSession(b.build());
    t.session = s;
    delegates(t, s);
    return s;
  }

  /** A window the engine asks for -- a page's, an extension's popup --: a tab of the same profile,
   *  its session given back unopened (the engine opens it, `window.opener` kept). */
  static Tab window(Tab from, String url, String why) {
    Tab t = new Tab();
    t.key = (why.equals("popup") ? "x" : "w") + (nextWindow++);
    if (from != null) {
      t.profile = from.profile;
      t.priv = from.priv;
      t.desktop = from.desktop;
      t.ua = from.ua;
    }
    t.popup = why.equals("popup");
    build(t);
    tabs.put(t.key, t);
    show(t);
    post(why, j("k", from == null ? "" : from.key, "key", t.key, "url", url == null ? "" : url));
    return t;
  }

  private static android.view.accessibility.AccessibilityManager readers;

  /** Told as a screen reader, or another helper that reads the screen, is turned on. */
  static android.view.accessibility.AccessibilityManager readers() {
    if (readers == null) {
      readers = (android.view.accessibility.AccessibilityManager) app.getSystemService(Context.ACCESSIBILITY_SERVICE);
      readers.addAccessibilityStateChangeListener(on -> {
        if (on) for (QawsPad p : QawsPad.pads.values()) if (p.added) { p.read(); QawsPad.name(p.tab); }
        post("reads", j("on", on));
      });
    }
    return readers;
  }

  /** Its surface made and given to the app's layout. */
  static void show(Tab t) {
    if (t.page != null || act == null) return;
    t.page = new QawsPage(act, t);
    t.session.getTextInput().setView(t.page);     // (the on-screen keyboard types into this view)
    t.page.take(t.session.acquireDisplay());
    RetroGlue.view(act, "qaws:" + t.key, t.page);
  }

  static void open(String key, JSONObject o) {
    Tab t = tabs.get(key);
    if (t == null) {
      t = new Tab();
      t.key = key;
      tabs.put(key, t);
    }
    if (t.session != null) return;
    t.profile = o.optString("profile", t.profile);
    t.priv = o.optBoolean("private", t.priv);
    t.desktop = asComputer(o.optString("url", ""));
    t.js = o.optBoolean("js", t.js);
    t.tracking = o.optBoolean("shield", t.tracking);
    t.ua = seenAs(o.optString("url", ""));
    t.picture = o.optString("picture", "");
    t.pictured = t.url = o.optString("url", "");
    t.zoom = (float) o.optDouble("zoom", t.zoom);
    build(t);
    t.session.open(runtime);
    show(t);
    attach(t);
    for (WebExtension e : QawsAddons.all) QawsAddons.attach(t, e);
    String st = o.optString("state", "");
    boolean back = false;
    if (t.state != null) {
      t.session.restoreState(t.state);
      loaded = back = true;
    } else if (st.length() > 2) {
      try {
        GeckoSession.SessionState s = GeckoSession.SessionState.fromString(st);
        if (s != null && s.size() > 0) {
          t.state = s;
          t.session.restoreState(s);
          loaded = back = true;
        }
      } catch (Throwable x) { trouble("state", x); }
    }
    String url = o.optString("url", "");
    if (!back && url.length() > 0) load(t, url);
  }

  static boolean loaded;                           // (a page was asked for since the app began)

  static void load(final Tab t, final String url) {
    name(t, url);
    if (url.startsWith("content:")) {
      // (the engine reads a PDF of the device's itself; what else it can show it is handed)
      final String[] kind = {QawsFiles.shown(act, url)};
      if (kind[0].length() > 0) {
        new Thread(() -> {
          final byte[] b = QawsFiles.handed(act, url, kind);
          ui.post(() -> {
            if (t.session == null) return;
            if (b == null) { post("toobig", j("k", t.key, "url", url)); return; }
            t.local = url;
            t.session.load(new GeckoSession.Loader().data(b, kind[0]));
          });
        }).start();
        return;
      }
    }
    GeckoSession.Loader l = new GeckoSession.Loader().uri(url);
    // (a link from another app, or a new tab, as the app begins: the add-ons begin once it is there)
    if (!loaded) l.appLinkLaunchType(GeckoSession.APP_LINK_LAUNCH_TYPE_COLD);
    loaded = true;
    t.session.load(l);
  }

  /** The address a page goes by: a file's own, not its bytes. */
  static String named(Tab t, String url) {
    if (url == null) return "";
    if (!url.startsWith("data:")) {
      if (!url.startsWith("about:")) t.local = null;
      return url;
    }
    return t.local != null ? t.local : url.length() > 4096 ? url.substring(0, 4096) : url;
  }

  /** Let go of, its history and its place kept. */
  static void sleep(Tab t) {
    if (t.session == null) return;
    try {
      t.session.setActive(false);
      if (t.page != null) {
        t.session.releaseDisplay(t.page.let());
        RetroGlue.forget(act, "qaws:" + t.key);
      }
      t.session.close();
      quiet(t);
    } catch (Throwable x) { trouble("sleep", x); }
    t.session = null;
    t.page = null;
    t.painted = false;
    t.port = null;
    t.media = null;
    t.selection = null;
  }

  /** A closed page's ties to Qaws undone: the engine keeps a little of each page it closes until the app ends, and
   *  with these its view, its tab and all it was told would stay as well. */
  private static void quiet(Tab t) {
    GeckoSession s = t.session;
    s.getTextInput().setView(null);
    QawsPad p = QawsPad.pads.get(t.key);
    if (p != null && p.reads) { s.getAccessibility().setView(null); p.reads = false; }
    if (own != null) s.getWebExtensionController().setMessageDelegate(own, null, "qaws");
    s.setScrollDelegate(null);
    s.setCompositorScrollDelegate(null);
    s.setNavigationDelegate(null);
    s.setProgressDelegate(null);
    s.setContentDelegate(null);
    s.setSelectionActionDelegate(null);
    s.setPromptDelegate(null);
    s.setPermissionDelegate(null);
    s.setMediaSessionDelegate(null);
    s.setTranslationsSessionDelegate(null);
  }

  /** The page's own script (assets/qaws/content.js): its icon, its color, what it found. */
  static void attach(final Tab t) {
    if (own == null || t.session == null) return;
    t.session.getWebExtensionController().setMessageDelegate(own, new WebExtension.MessageDelegate() {
      @Override public void onConnect(WebExtension.Port p) {
        t.port = p;
        p.setDelegate(new WebExtension.PortDelegate() {
          @Override public void onPortMessage(Object m, WebExtension.Port q) {
            if (!(m instanceof JSONObject)) return;
            JSONObject o = (JSONObject) m;
            try { o.put("k", t.key); } catch (Throwable x) { }
            post("page", o);
          }
          @Override public void onDisconnect(WebExtension.Port q) { if (t.port == q) t.port = null; }
        });
        if (t.zoom != 1f) tell(t, j("t", "zoom", "z", (double) t.zoom));
        ArrayList<JSONObject> w = new ArrayList<JSONObject>(t.waiting);
        t.waiting.clear();
        for (JSONObject o : w) tell(t, o);
      }
    }, "qaws");
  }

  static void tell(Tab t, JSONObject o) {
    if (t.port == null) { if (t.waiting.size() < 20) t.waiting.add(o); return; }
    try { t.port.postMessage(o); } catch (Throwable x) { trouble("page script", x); }
  }

  /** An address of the device's or of the engine's own, not of the web's: none that a page gives is gone to. */
  static boolean inner(String url) {
    if (url == null) return false;
    String l = url.trim().toLowerCase(java.util.Locale.ROOT);
    for (String s : new String[] {"file:", "content:", "resource:", "chrome:", "javascript:", "view-source:", "jar:", "moz-extension:", "moz-icon:", "android.resource:"})
      if (l.startsWith(s)) return true;
    return l.startsWith("about:") && !l.startsWith("about:blank") && !l.startsWith("about:srcdoc");
  }

  private static boolean ofWeb(String url) { return url != null && (url.startsWith("http:") || url.startsWith("https:")); }

  /** ... an address a page of the web's has given: "" for one of those. */
  static String given(String url, String by) { return url == null || (inner(url) && ofWeb(by)) ? "" : url; }

  static String esc(String s) {
    return s.replace("&", "&amp;").replace("<", "&lt;").replace("\"", "&quot;").replace("'", "&#39;");
  }

  /** The page shown for one that could not be: the app's words for why, Try again, and -- a
   *  certificate that cannot be trusted, a site with no https -- going on all the same. */
  static String errorPage(String url, WebRequestError e) {
    JSONObject words = config.optJSONObject("errors");
    if (words == null) words = new JSONObject();
    String code = "other";
    switch (e.code) {
      case WebRequestError.ERROR_OFFLINE: code = "offline"; break;
      case WebRequestError.ERROR_UNKNOWN_HOST: code = "host"; break;
      case WebRequestError.ERROR_CONNECTION_REFUSED: code = "refused"; break;
      case WebRequestError.ERROR_NET_TIMEOUT: code = "timeout"; break;
      case WebRequestError.ERROR_NET_RESET: case WebRequestError.ERROR_NET_INTERRUPT: code = "reset"; break;
      case WebRequestError.ERROR_REDIRECT_LOOP: code = "loop"; break;
      case WebRequestError.ERROR_SECURITY_BAD_CERT: case WebRequestError.ERROR_SECURITY_SSL: code = "cert"; break;
      case WebRequestError.ERROR_BAD_HSTS_CERT: code = "hsts"; break;
      case WebRequestError.ERROR_HTTPS_ONLY: code = "https"; break;
      case WebRequestError.ERROR_SAFEBROWSING_MALWARE_URI: case WebRequestError.ERROR_SAFEBROWSING_PHISHING_URI:
      case WebRequestError.ERROR_SAFEBROWSING_UNWANTED_URI: case WebRequestError.ERROR_SAFEBROWSING_HARMFUL_URI: code = "unsafe"; break;
      default: break;
    }
    JSONArray w = words.optJSONArray(code);
    String title = w == null ? "This page did not open" : w.optString(0), text = w == null ? "" : w.optString(1);
    String again = words.optString("again", "Try again"), on = words.optString("anyway", "Continue anyway");
    String go = "location.replace(" + JSONObject.quote(url == null ? "" : url).replace("<", "\\u003c") + ")";
    String more = "";
    if (code.equals("cert"))
      more = "<button class=q onclick='document.addCertException(true).then(()=>{" + esc(go) + "})'>" + esc(on) + "</button>";
    else if (code.equals("https"))
      more = "<button class=q onclick='document.reloadWithHttpsOnlyException()'>" + esc(on) + "</button>";
    String html = "<!doctype html><html dir=" + words.optString("dir", "ltr") + "><meta charset=utf-8>" +
        "<meta name=viewport content='width=device-width,initial-scale=1'><title>" + esc(title) + "</title><style>" +
        ":root{color-scheme:light dark}body{font:17px/1.5 system-ui,sans-serif;margin:0;min-height:100vh;display:grid;" +
        "place-items:center;background:Canvas;color:CanvasText}main{max-width:460px;padding:32px}h1{font-size:26px;" +
        "line-height:1.25;margin:0 0 10px}p{margin:0 0 8px;opacity:.75}small{opacity:.5;word-break:break-all}" +
        "div{margin-top:26px;display:flex;gap:10px;flex-wrap:wrap}button{font:600 16px system-ui,sans-serif;border:0;" +
        "border-radius:99px;padding:12px 22px;background:#0a59f7;color:#fff}.q{background:#8883;color:inherit}</style>" +
        "<main><h1>" + esc(title) + "</h1><p>" + esc(text) + "</p><small><bdi dir=ltr>" + esc(url == null ? "" : url) + "</bdi></small><div>" +
        "<button onclick='" + esc(go) + "'>" + esc(again) + "</button>" + more + "</div></main></html>";
    try {
      return "data:text/html;charset=utf-8;base64," + Base64.encodeToString(html.getBytes("UTF-8"), Base64.NO_WRAP);
    } catch (Throwable x) { return "about:blank"; }
  }

  static void delegates(final Tab t, final GeckoSession s) {
    s.setScrollDelegate(new GeckoSession.ScrollDelegate() {
      @Override public void onScrollChanged(GeckoSession g, int x, int y) { if (t.page != null) t.page.scrolled(y); }
    });
    s.setCompositorScrollDelegate(new GeckoSession.CompositorScrollDelegate() {
      @Override public void onScrollChanged(GeckoSession g, GeckoSession.ScrollPositionUpdate u) {
        QawsScreen.slides(u.scrollY * u.zoom, u.source == GeckoSession.ScrollPositionUpdate.SOURCE_USER_INTERACTION);
      }
    });
    s.setNavigationDelegate(new GeckoSession.NavigationDelegate() {
      @Override public void onLocationChange(GeckoSession g, String url,
          List<GeckoSession.PermissionDelegate.ContentPermission> perms, Boolean gesture) {
        String was = t.url;
        t.url = named(t, url);
        if (t.page != null) { if (!was.equals(t.url)) t.page.other(); t.page.moved(true); }
        post("url", j("k", t.key, "url", t.url));
      }
      @Override public void onCanGoBack(GeckoSession g, boolean can) { post("back?", j("k", t.key, "can", can)); }
      @Override public void onCanGoForward(GeckoSession g, boolean can) { post("fwd?", j("k", t.key, "can", can)); }
      @Override public GeckoResult<AllowOrDeny> onLoadRequest(GeckoSession g, LoadRequest r) {
        String l = r.uri == null ? "" : r.uri.toLowerCase();
        // (a file the engine opens itself, a PDF sent as one to keep, is asked for without a name)
        if (l.length() == 0) return GeckoResult.fromValue(AllowOrDeny.ALLOW);
        if (l.startsWith("http:") || l.startsWith("https:") || l.startsWith("about:") || l.startsWith("data:") ||
            l.startsWith("blob:") || l.startsWith("moz-extension:") || l.startsWith("resource:") ||
            l.startsWith("file:") || l.startsWith("content:") || l.startsWith("javascript:") || l.startsWith("view-source:")) {
          // (the engine keeps the web from the device's files and its own pages; so does this. An add-on's page may
          // stand in for one it blocks)
          if (!r.isDirectNavigation && ofWeb(r.triggerUri) && inner(r.uri) && !l.startsWith("javascript:") && !l.startsWith("moz-extension:")) return GeckoResult.fromValue(AllowOrDeny.DENY);
          // (a link out of a pinned tab's site: the app may show it in a peek instead)
          if (r.target != TARGET_WINDOW_NEW && r.hasUserGesture && !r.isRedirect && !r.isDirectNavigation &&
              t.page != null && t.page.holdOut.length() > 0 && !sameSite(r.uri, t.page.holdOut)) {
            post("leaves", j("k", t.key, "url", r.uri));
            return GeckoResult.fromValue(AllowOrDeny.DENY);
          }
          if (r.target != TARGET_WINDOW_NEW) name(t, r.uri);
          return GeckoResult.fromValue(AllowOrDeny.ALLOW);
        }
        post("other", j("k", t.key, "url", r.uri, "tapped", r.hasUserGesture));   // (mail, phone, maps, a store)
        return GeckoResult.fromValue(AllowOrDeny.DENY);
      }
      @Override public GeckoResult<GeckoSession> onNewSession(GeckoSession g, String url) {
        try { return GeckoResult.fromValue(window(t, url, "window").session); } catch (Throwable x) { trouble("window", x); }
        return null;                                   // (no window: the page is told so)
      }
      @Override public GeckoResult<String> onLoadError(GeckoSession g, String url, WebRequestError e) {
        t.failed = true;
        try {
          post("error", j("k", t.key, "url", named(t, url), "code", e.code));
          return GeckoResult.fromValue(errorPage(named(t, url), e));
        } catch (Throwable x) { trouble("error page", x); }
        return null;
      }
    });
    s.setProgressDelegate(new GeckoSession.ProgressDelegate() {
      @Override public void onPageStart(GeckoSession g, String url) {
        t.port = null;
        t.selection = null;
        t.failed = false;
        post("start", j("k", t.key, "url", named(t, url)));
      }
      @Override public void onPageStop(GeckoSession g, boolean ok) { if (t.page != null) { t.page.here(); t.page.moved(true); } post("stop", j("k", t.key, "ok", ok)); }
      @Override public void onProgressChange(GeckoSession g, int p) { post("progress", j("k", t.key, "p", p)); }
      @Override public void onSecurityChange(GeckoSession g, SecurityInformation i) {
        String by = "";
        try { if (i.certificate != null) by = i.certificate.getIssuerX500Principal().getName(); } catch (Throwable x) { }
        post("secure", j("k", t.key, "ok", i.isSecure, "none", t.failed, "excused", i.isException, "host", i.host == null ? "" : i.host, "by", by));
      }
      @Override public void onSessionStateChange(GeckoSession g, GeckoSession.SessionState st) {
        // (a file's bytes would be in it: that one is read again)
        t.state = t.local != null ? null : st;
      }
    });
    s.setContentDelegate(new GeckoSession.ContentDelegate() {
      @Override public void onTitleChange(GeckoSession g, String title) {
        // (the words of a page that could not come are not its name: the tab keeps the one it has)
        if (!t.failed) {
          post("title", j("k", t.key, "title", title == null ? "" : title));
          t.title = title == null ? "" : title;
          QawsPad.name(t);
        }
      }
      @Override public GeckoResult<SlowScriptResponse> onSlowScript(GeckoSession g, String file) {
        final GeckoResult<SlowScriptResponse> r = new GeckoResult<SlowScriptResponse>();
        int id = ask(a -> r.complete(a.optBoolean("ok") ? SlowScriptResponse.STOP : SlowScriptResponse.CONTINUE));
        post("slow", j("id", id, "k", t.key));
        return r;
      }
      @Override public void onFullScreen(GeckoSession g, boolean full) { t.full = full; post("full", j("k", t.key, "on", full)); }
      // (the first says that the engine draws into the surface -- an empty page, too: black, until there is one;
      // the second that something of the page is there)
      @Override public void onFirstComposite(GeckoSession g) { post("composite", j("k", t.key)); }
      @Override public void onFirstContentfulPaint(GeckoSession g) { painted(t); }
      @Override public void onPaintStatusReset(GeckoSession g) { post("unpaint", j("k", t.key)); }
      @Override public void onCloseRequest(GeckoSession g) { post("close", j("k", t.key)); }
      @Override public void onPreviewImage(GeckoSession g, String url) { post("preview", j("k", t.key, "url", url)); }
      @Override public void onPointerIconChange(GeckoSession g, android.view.PointerIcon icon) { QawsPad.icon(t, icon); }
      @Override public void onContextMenu(GeckoSession g, int x, int y, ContextElement e) {
        // (Gecko says where in the page's own points: the press itself is known in the screen's)
        if (android.os.SystemClock.uptimeMillis() - t.atTime < 5000) { x = (int) t.atX; y = (int) t.atY; }
        else { x = Math.round(x / QawsPage.less); y = Math.round(y / QawsPage.less); }
        post("menu", j("k", t.key, "x", x, "y", y, "link", given(e.linkUri, e.baseUri),
            "text", e.linkText == null ? "" : e.linkText, "alt", e.altText == null ? "" : e.altText,
            "src", given(e.srcUri, e.baseUri), "type", e.type));
      }
      @Override public void onExternalResponse(GeckoSession g, WebResponse r) {
        try { QawsFiles.download(act, r, t.priv); } catch (Throwable x) { trouble("download", x); }
        post("filed", j("k", t.key));
      }
      @Override public void onCrash(GeckoSession g) { if (t.session == g) gone(t, "crash"); }
      @Override public void onKill(GeckoSession g) { if (t.session == g) gone(t, "kill"); }
    });
    s.setSelectionActionDelegate(new GeckoSession.SelectionActionDelegate() {
      @Override public void onShowActionRequest(GeckoSession g, Selection sel) {
        t.selection = sel;
        RectF r = sel.screenRect == null ? new RectF() : sel.screenRect;
        int[] at = new int[2];
        if (t.page != null) t.page.getLocationOnScreen(at);
        if (QawsPage.less != 1f) { r = new RectF(r); r.left /= QawsPage.less; r.top /= QawsPage.less; r.right /= QawsPage.less; r.bottom /= QawsPage.less; }
        JSONArray can = new JSONArray();
        for (String x : sel.availableActions) can.put(x.substring(x.lastIndexOf('.') + 1));
        post("select", j("k", t.key, "x", (int) (r.left - at[0]), "y", (int) (r.top - at[1]), "w", (int) r.width(),
            "h", (int) r.height(), "text", sel.text == null ? "" : sel.text, "can", can, "flags", sel.flags));
      }
      @Override public void onHideAction(GeckoSession g, int why) {
        if (why == HIDE_REASON_NO_SELECTION) t.selection = null;
        post("unselect", j("k", t.key));
      }
      @Override public GeckoResult<AllowOrDeny> onShowClipboardPermissionRequest(GeckoSession g, ClipboardPermission p) {
        final GeckoResult<AllowOrDeny> r = new GeckoResult<AllowOrDeny>();
        int id = ask(a -> r.complete(a.optBoolean("ok") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
        post("ask", j("id", id, "k", t.key, "kind", "clipboard", "from", p.uri == null ? "" : p.uri));
        return r;
      }
    });
    s.setPromptDelegate(QawsPrompts.of(t));
    s.setPermissionDelegate(QawsPrompts.permissions(t));
    s.setMediaSessionDelegate(QawsMedia.of(t));
    s.setTranslationsSessionDelegate(new TranslationsController.SessionTranslation.Delegate() {
      @Override public void onOfferTranslate(GeckoSession g) { post("offer", j("k", t.key)); }
      @Override public void onTranslationStateChange(GeckoSession g, TranslationsController.SessionTranslation.TranslationState st) {
        String from = "", want = "", now = "";
        if (st != null && st.detectedLanguages != null) {
          from = String.valueOf(st.detectedLanguages.docLangTag);
          want = String.valueOf(st.detectedLanguages.userLangTag);
        }
        if (st != null && st.requestedTranslationPair != null) now = String.valueOf(st.requestedTranslationPair.toLanguage);
        post("lang", j("k", t.key, "from", from, "to", want, "now", now, "error", st == null || st.error == null ? "" : st.error));
      }
    });
  }

  static void painted(Tab t) {
    t.painted = true;
    if (t.page != null) { t.page.here(); t.page.watch(); t.page.moved(true); }
    post("paint", j("k", t.key));
  }

  static boolean sameSite(String a, String b) {
    try {
      String x = Uri.parse(a).getHost(), y = b;
      if (x == null) return true;
      return x.equals(y) || x.endsWith("." + y) || y.endsWith("." + x);
    } catch (Throwable e) { return true; }
  }

  /** The pages a tab has been at, ten each way of the one it shows: {"at": which, "l": [[number, title, address]...]}. */
  static String past(Tab t) {
    if (t == null || t.state == null) return "";
    try {
      int at = t.state.getCurrentIndex(), i = 0;
      JSONArray l = new JSONArray();
      for (GeckoSession.HistoryDelegate.HistoryItem x : t.state) {
        if (Math.abs(i - at) <= 10) l.put(new JSONArray().put(i).put(x.getTitle()).put(x.getUri()));
        i++;
      }
      return j("at", at, "l", l).toString();
    } catch (Throwable x) { trouble("past", x); }
    return "";
  }

  static void gone(Tab t, String how) {
    sleep(t);
    post("gone", j("k", t.key, "how", how));
  }

  // ---- settings while it runs -----------------------------------------------------------------------

  static void apply() {
    if (runtime == null) return;
    GeckoRuntimeSettings s = runtime.getSettings();
    points();
    s.setPreferredColorScheme(scheme());
    s.setAllowInsecureConnections(httpsMode());
    s.setJavaScriptEnabled(cfg("js", true));
    s.setWebFontsEnabled(cfg("webfonts", true));
    s.setEnterpriseRootsEnabled(cfg("roots", false));
    s.setGlobalPrivacyControl(cfg("gpc", true));
    s.setLoginAutofillEnabled(cfg("logins", true));
    s.setForceUserScalableEnabled(cfg("alwayszoom", true));
    s.setFontSizeFactor((float) config.optDouble("fontsize", 1.0));
    int doh = config.optInt("doh", 0);
    s.setTrustedRecursiveResolverMode(doh == 0 ? GeckoRuntimeSettings.TRR_MODE_OFF
        : doh == 1 ? GeckoRuntimeSettings.TRR_MODE_FIRST : GeckoRuntimeSettings.TRR_MODE_ONLY);
    if (doh > 0) s.setTrustedRecursiveResolverUri(config.optString("dohurl", "https://mozilla.cloudflare-dns.com/dns-query"));
    ContentBlocking.Settings c = s.getContentBlocking();
    c.setEnhancedTrackingProtectionLevel(etp());
    c.setStrictSocialTrackingProtection(etp() == ContentBlocking.EtpLevel.STRICT);
    c.setQueryParameterStrippingEnabled(cfg("stripparams", true));
    c.setSafeBrowsing(cfg("safebrowsing", true) ? ContentBlocking.SafeBrowsing.DEFAULT : ContentBlocking.SafeBrowsing.NONE);
    JSONObject p = config.optJSONObject("prefs");
    if (p == null) return;
    ArrayList<GeckoPreferenceController.SetGeckoPreference<?>> l = new ArrayList<GeckoPreferenceController.SetGeckoPreference<?>>();
    Iterator<String> it = p.keys();
    int at = GeckoPreferenceController.PREF_BRANCH_USER;
    while (it.hasNext()) {
      String k = it.next();
      Object v = p.opt(k);
      if (v instanceof Boolean) l.add(GeckoPreferenceController.SetGeckoPreference.setBoolPref(k, (Boolean) v, at));
      else if (v instanceof Integer) l.add(GeckoPreferenceController.SetGeckoPreference.setIntPref(k, (Integer) v, at));
      else if (v instanceof String) l.add(GeckoPreferenceController.SetGeckoPreference.setStringPref(k, (String) v, at));
    }
    // (kept in the engine's own profile: told again only when one of them, or the engine, has changed)
    final String mark = p.toString() + org.mozilla.geckoview.BuildConfig.MOZ_APP_BUILDID;
    final android.content.SharedPreferences kept = app.getSharedPreferences("qaws", 0);
    if (mark.equals(kept.getString("prefs", ""))) return;
    if (l.size() > 0) GeckoPreferenceController.setGeckoPrefs(l).accept(r -> kept.edit().putString("prefs", mark).apply(), x -> trouble("speed settings", x));
  }

  // ---- the app's commands ---------------------------------------------------------------------------

  static String num(String[] a, int i) { return a.length > i ? a[i] : ""; }

  /** What the app asks (src/qaws/engine.nim). An answer at once is what is already known; the rest
   *  comes as events. Everything of the engine's runs on the main thread. */
  public static String call(final Activity a, final String what, final String[] args) {
    final String key = num(args, 0), arg = num(args, 1), arg2 = num(args, 2);
    if (what.equals("state")) {
      Tab t = tabs.get(key);
      GeckoSession.SessionState st = t == null ? null : t.state;
      return st == null ? "" : st.toString();
    }
    if (what.equals("past")) return past(tabs.get(key));
    if (what.equals("copied")) return QawsFiles.copied(a);
    if (what.equals("ends")) return QawsEnds.list(a);
    if (what.equals("falls")) return QawsEnds.count(a);
    if (what.equals("logins")) return QawsLogins.list(a);
    if (what.equals("bring.text")) return QawsBring.take();
    if (what.equals("places")) return QawsPlaces.list(a);
    if (what.equals("countries")) return QawsPlaces.countries(key);
    if (what.equals("reads")) return readers().isEnabled() ? "1" : "";
    if (what.equals("homes")) {
      android.content.pm.ShortcutManager m = a.getSystemService(android.content.pm.ShortcutManager.class);
      return m != null && m.isRequestPinShortcutSupported() ? "1" : "";
    }
    // (opened again from the list of recent apps: Android gives it the link it was once opened with)
    if (what.equals("again")) return a.getIntent() != null && (a.getIntent().getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0 ? "1" : "";
    if (what.equals("rest")) {
      ui.removeCallbacks(rest);
      if (key.length() > 0) ui.postDelayed(rest, Long.parseLong(key));
      return "1";
    }
    if (what.equals("away")) {
      final String words = arg;
      final int far = arg2.length() > 0 ? Integer.parseInt(arg2) : -1;
      ui.post(new Runnable() { public void run() { QawsService.set(a.getApplicationContext(), key, words, far); } });
      return "1";
    }
    if (what.equals("battery")) {
      // (asked off the app's thread: Android takes some milliseconds over it)
      new Thread(() -> {
        try {
          android.os.BatteryManager m = (android.os.BatteryManager) a.getApplicationContext().getSystemService(Context.BATTERY_SERVICE);
          post("battery", j("level", m.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY), "charging", m.isCharging()));
        } catch (Throwable x) { }
      }).start();
      return "1";
    }
    if (what.equals("zone")) return java.util.TimeZone.getDefault().getID();
    if (what.equals("hears")) return QawsVoice.here(a) ? "1" : "";
    if (what.equals("wallpaper")) return QawsScreen.wallpaper(a);
    if (what.equals("small")) {
      // (asked as the window's size changes -- a phone unfolded has another screen, with rates of its own)
      ui.post(new Runnable() { public void run() { if (met) QawsScreen.smooth(a, cfg("smooth", true)); }});
      return QawsScreen.small(a) ? "1" : "";
    }
    if (what.equals("device")) return QawsScreen.facts(a);
    if (what.equals("clock")) return String.valueOf(android.os.SystemClock.uptimeMillis() - android.os.Process.getStartUptimeMillis());
    if (what.equals("isdefault")) return QawsFiles.isDefault(a) ? "1" : "0";
    if (what.equals("config") || what.equals("start")) {
      try { config = new JSONObject(key); QawsHelp.set(a.getApplicationContext()); } catch (Throwable x) { trouble("config", x); }
    }
    ui.post(new Runnable() { public void run() {
      try { command(a, what, key, arg, arg2, args); } catch (Throwable x) { trouble(what, x); }
    }});
    return "1";
  }

  /** Away for a while with nothing playing: the engine told, as the system tells an app it may end, to let go
   *  of what it only keeps to be quick -- pictures unpacked, pages gone back from. Back before that: nothing. */
  static final Runnable rest = new Runnable() { public void run() {
    QawsPage.lessThan(0);
    try { if (act != null) act.getApplication().onTrimMemory(android.content.ComponentCallbacks2.TRIM_MEMORY_COMPLETE); } catch (Throwable x) { }
  }};

  /** What is no tab's: a picture made of a part of a page or of words, the voice, the command's other end. */
  static void extra(Activity a, String what, String key, String arg) throws Exception {
    switch (what) {
      case "part": {
        Tab t = tabs.get(key);
        if (t != null) QawsCards.part(t, new JSONObject(arg));
        return;
      }
      case "quote": QawsCards.quote(new JSONObject(key)); return;
      case "savepic": QawsCards.save(a, key); return;
      case "hear": if (key.equals("1")) QawsVoice.listen(a, arg); else QawsVoice.stop(); return;
      case "serve": QawsServe.set(key); return;
      case "secret": QawsScreen.secret(a, key.equals("1"), arg.equals("1")); return;
      case "cover": QawsScreen.cover(a, key.equals("1")); return;
      case "copysecret": QawsScreen.copySecret(a.getApplicationContext(), key); return;
      case "netwatch": QawsScreen.network(a); return;
      default: return;
    }
  }

  static org.mozilla.geckoview.GeckoWebExecutor warmer;
  static String warmed = "";

  static void command(final Activity a, String what, final String key, String arg, String arg2, String[] args) throws Exception {
    if (act != a) act = a;
    switch (what) {
      case "start": start(a); return;
      case "config": apply(); keep(a.getApplicationContext(), config.toString()); QawsScreen.smooth(a, cfg("smooth", true)); return;
      case "turn": QawsScreen.turn(a, key); return;
      case "bars": QawsScreen.bars(a, key.equals("0")); return;
      case "source": {
        // (the page's own text, as it came)
        final Tab q = tabs.get(key);
        if (q != null) load(q, "view-source:" + q.url);
        return;
      }
      case "warm": {
        // (the way to a site opened -- its name looked up, its handshake done -- before it is gone to)
        if (runtime == null || !key.startsWith("http") || key.equals(warmed)) return;
        warmed = key;
        if (warmer == null) warmer = new org.mozilla.geckoview.GeckoWebExecutor(runtime);
        warmer.speculativeConnect(key);
        return;
      }
      case "answer": {
        Asked q;
        synchronized (asked) { q = asked.remove(Integer.parseInt(key)); }
        if (q != null) q.answer(new JSONObject(arg.length() == 0 ? "{}" : arg));
        return;
      }
      case "part": case "quote": case "savepic": case "hear": case "serve": case "secret": case "netwatch": extra(a, what, key, arg); return;
      case "block": case "inject": case "inject.set": case "inject.names": case "visit":
        synchronized (kept) { kept.put(what, key); }
        if (!what.equals("block") || !asRuled(key)) tellBack(key);
        return;
      case "hosts": tellBack(key); return;                 // (the whole list: asked for, handed on, not kept)
      case "foot": {
        // (the phone's bar over the page's foot: how high it is, how much of it is down now)
        Tab f = tabs.get(key);
        if (f != null && f.page != null) f.page.foot(Integer.parseInt(arg), Integer.parseInt(arg2));
        return;
      }
      case "clear": runtime.getStorageController().clearData(Long.parseLong(key)).accept(v -> post("cleared", j()), x -> trouble("clear", x)); return;
      case "clearsite": runtime.getStorageController().clearDataFromBaseDomain(key, StorageController.ClearFlags.ALL).accept(v -> post("cleared", j("site", key)), x -> trouble("clear", x)); return;
      case "clearprofile": runtime.getStorageController().clearDataForSessionContext(key); return;
      case "langs": languages(); return;
      case "memory": memory(a); return;
      case "fetch": QawsFiles.fetch(a, runtime, key, arg.equals("1")); return;
      case "dl.cancel": QawsGet.cancel(Integer.parseInt(key), a.getApplicationContext(), arg); return;
      case "dl.pause": QawsGet.pause(Integer.parseInt(key)); return;
      case "dl.resume":
        // (nothing kept of it: from its beginning)
        if (!QawsGet.resume(a.getApplicationContext(), Integer.parseInt(key), arg)) { post("downlost", j("id", Integer.parseInt(key))); QawsFiles.fetch(a, runtime, arg2, false); }
        return;
      case "dl.open": QawsFiles.open(a, key, arg, arg2); return;
      case "dl.share": QawsFiles.share(a, key, arg, arg2); return;
      case "dl.folder": QawsFiles.folder(a); return;
      case "dl.thumb": QawsFiles.thumb(a.getApplicationContext(), key, arg, arg2); return;
      case "icon.make": QawsFiles.icon(key, arg, arg2); return;
      case "renew.get": QawsRenew.get(a, key, arg, Long.parseLong(arg2)); return;
      case "renew.stop": QawsRenew.stop(); return;
      case "renew.again": if (QawsFiles.installs(a)) QawsRenew.install(a, key); return;
      case "renew.install": QawsRenew.install(a, key); return;
      case "dl.delete": QawsFiles.delete(a, key); return;
      case "default": QawsFiles.askDefault(a); return;
      case "app": QawsFiles.openApp(a, key); return;
      case "elsewhere": QawsFiles.openElsewhere(a, key); return;
      case "logins.remove": QawsLogins.remove(a, key); post("logins", j()); return;
      case "logins.add": QawsLogins.add(a, new JSONObject(key)); post("logins", j()); return;
      case "bring.pick": QawsBring.pick(a); return;
      case "bring.drop": QawsBring.drop(); return;
      case "logins.bring": QawsBring.keep(a.getApplicationContext(), new JSONObject(key)); return;
      case "places.remove": QawsPlaces.remove(a, key); post("places", j()); return;
      case "places.add": QawsPlaces.add(a, new JSONObject(key)); post("places", j()); return;
      case "home": QawsHome.put(a, new JSONObject(key)); return;
      case "film.look": QawsFilm.look(); return;
      case "film.try": tellBack("{\"t\":\"try\"}"); QawsFilm.tryKey(); return;
      case "pad": QawsPad.place(a, tabs.get(key), args); return;
      default: break;
    }
    if (what.startsWith("ext.")) { QawsAddons.command(what, key, arg, arg2); return; }
    if (what.equals("open")) { start(a); open(key, new JSONObject(arg)); return; }
    final Tab t = tabs.get(key);
    if (t == null) return;
    if (what.equals("close")) {
      t.picture = "";
      sleep(t);
      tabs.remove(key);
      QawsPad.off(t);
      return;
    }
    if (what.equals("picture")) { t.picture = arg; return; }
    if (what.equals("holdout")) { if (t.page != null) t.page.holdOut = arg; return; }
    final GeckoSession s = t.session;
    if (s == null) return;
    switch (what) {
      case "load": load(t, arg); return;
      case "back": s.goBack(); return;
      case "forward": s.goForward(); return;
      case "goto": s.gotoHistoryIndex(Integer.parseInt(arg)); return;
      case "perms": QawsPrompts.perms(t); return;
      case "perm": QawsPrompts.perm(t, Integer.parseInt(arg), arg2.equals("1")); return;
      case "reload": s.reload(arg.equals("1") ? GeckoSession.LOAD_FLAGS_BYPASS_CACHE : GeckoSession.LOAD_FLAGS_NONE); return;
      case "halt": s.stop(); return;
      case "sleep": sleep(t); post("slept", j("k", key)); return;
      case "hold":
        t.held = arg.equals("1");
        if (!t.held && t.lost) {
          t.lost = false;
          if (t.page != null && !t.page.isFocused()) s.setFocused(false);
        }
        return;
      case "active": {
        boolean on = arg.equals("1");
        t.active = on;
        if (t.page != null && on) { t.page.moved(true); t.page.watch(); }
        s.setActive(on);
        final QawsPage page = t.page;
        if (page != null && on) page.inSight(true);
        // (left: its picture taken first, while its surface is there)
        else if (page != null) page.leave(() -> { if (!t.active) page.inSight(false); });
        s.setFocused(arg2.equals("1"));
        s.setPriorityHint(on ? GeckoSession.PRIORITY_HIGH : GeckoSession.PRIORITY_DEFAULT);
        runtime.getWebExtensionController().setTabActive(s, arg2.equals("1"));
        return;
      }
      case "set": {
        GeckoSessionSettings g = s.getSettings();
        if (arg.equals("desktop") || arg.equals("name")) {                          // (the site's own setting has changed)
          name(t, t.url);
          s.reload(GeckoSession.LOAD_FLAGS_BYPASS_CACHE);
        } else if (arg.equals("js")) { t.js = arg2.equals("1"); g.setAllowJavascript(t.js); s.reload(); }
        else if (arg.equals("shield")) { t.tracking = arg2.equals("1"); g.setUseTrackingProtection(t.tracking); s.reload(); }
        else if (arg.equals("zoom")) { t.zoom = Float.parseFloat(arg2); tell(t, j("t", "zoom", "z", (double) t.zoom)); }
        return;
      }
      case "tell": tell(t, new JSONObject(arg)); return;
      case "find": {
        if (arg.length() == 0) { s.getFinder().clear(); t.find = ""; return; }
        s.getFinder().setDisplayFlags(GeckoSession.FINDER_DISPLAY_HIGHLIGHT_ALL);
        int f = arg2.equals("0") ? GeckoSession.FINDER_FIND_BACKWARDS : GeckoSession.FINDER_FIND_FORWARD;
        s.getFinder().find(arg.equals(t.find) ? null : arg, f).accept(r -> {
          if (r != null) post("found", j("k", key, "at", r.found ? r.current : 0, "of", r.total));
        }, x -> { });
        t.find = arg;
        return;
      }
      case "selection": {
        GeckoSession.SelectionActionDelegate.Selection sel = t.selection;
        if (sel != null) sel.execute("org.mozilla.geckoview." + arg);
        return;
      }
      case "snap": {
        if (t.page == null || t.page.display == null || !t.page.drawn) return;
        final String path = arg;
        t.page.display.screenshot().aspectPreservingSize(Integer.parseInt(arg2)).capture().accept(b -> QawsFiles.keep(b, path, key), x -> { });
        return;
      }
      case "shot": t.page.display.captureFullPage().accept(b -> QawsFiles.keepShot(a, b, key), x -> trouble("screenshot", x)); return;
      case "pdf": s.saveAsPdf().accept(in -> QawsFiles.keepPdf(a, in, arg), x -> trouble("pdf", x)); return;
      case "print": s.saveAsPdf().accept(in -> QawsFiles.print(a, in, arg), x -> trouble("print", x)); return;
      case "exitfull": s.exitFullScreen(); return;
      case "translate": s.getSessionTranslation().translate(arg, arg2,
            new TranslationsController.SessionTranslation.TranslationOptions.Builder().downloadModel(true).build())
          .accept(v -> post("translated", j("k", key, "ok", true)), x -> post("translated", j("k", key, "ok", false, "why", String.valueOf(x)))); return;
      case "untranslate": s.getSessionTranslation().restoreOriginalPage().accept(v -> post("translated", j("k", key, "ok", true, "off", true)), x -> { }); return;
      case "text": s.getSessionPageExtractor().getPageContent().accept(v -> post("text", j("k", key, "text", v == null ? "" : v)), x -> post("text", j("k", key, "text", ""))); return;
      case "media": QawsMedia.command(t, arg, arg2); return;
      case "over": if (t.page != null) t.page.over(arg.equals("1")); return;
      case "pop":
        // (a video alone in its page, for the small window -- or back: the page script's)
        tell(t, j("t", "pop", "on", arg.equals("1"), "auto", arg2.equals("1")));
        return;
      default: trouble("command", new Exception("unknown: " + what));
    }
  }

  /** What each of the app's processes holds, in MB (its own, and its share of what they all use). */
  static void memory(final Activity a) {
    new Thread(new Runnable() { public void run() {
      try {
        android.app.ActivityManager m = (android.app.ActivityManager) a.getSystemService(Context.ACTIVITY_SERVICE);
        List<android.app.ActivityManager.RunningAppProcessInfo> l = m.getRunningAppProcesses();
        JSONArray out = new JSONArray();
        if (l == null) return;
        int[] ids = new int[l.size()];
        for (int i = 0; i < ids.length; i++) ids[i] = l.get(i).pid;
        android.os.Debug.MemoryInfo[] mem = m.getProcessMemoryInfo(ids);
        for (int i = 0; i < ids.length; i++) {
          int kb = mem[i].getTotalPss();
          if (ids[i] == android.os.Process.myPid()) {
            android.os.Debug.MemoryInfo own = new android.os.Debug.MemoryInfo();
            android.os.Debug.getMemoryInfo(own);
            kb = own.getTotalPss();
          }
          String n = l.get(i).processName;
          int c = n.indexOf(':');
          n = c < 0 ? "Qaws" : n.substring(c + 1);
          if (n.startsWith("tab") || n.startsWith("isolatedTab")) n = "Page";
          else if (n.startsWith("extension")) n = "Add-ons";
          else if (n.startsWith("gpu")) n = "Drawing";
          else if (n.startsWith("media") || n.startsWith("rdd") || n.startsWith("utility")) n = "Sound and Video";
          else if (n.startsWith("socket")) n = "Network";
          // (a page's process is shut off from the app's own: Android does not say how large it is)
          out.put(j("name", n, "mb", kb / 1024));
        }
        android.app.ActivityManager.MemoryInfo all = new android.app.ActivityManager.MemoryInfo();
        m.getMemoryInfo(all);
        post("memory", j("list", out, "free", (int) (all.availMem >> 20), "all", (int) (all.totalMem >> 20)));
      } catch (Throwable x) { trouble("memory", x); }
    }}).start();
  }

  static void languages() {
    TranslationsController.RuntimeTranslation.listSupportedLanguages().accept(l -> {
      JSONArray to = new JSONArray();
      if (l != null && l.toLanguages != null)
        for (TranslationsController.Language x : l.toLanguages) to.put(new JSONArray().put(x.code).put(x.localizedDisplayName));
      post("langs", j("to", to));
    }, x -> post("langs", j("to", new JSONArray())));
  }
}
