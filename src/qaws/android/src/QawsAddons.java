package net.foxoman.qaws;

import android.graphics.Bitmap;
import java.io.File;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.AllowOrDeny;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.Image;
import org.mozilla.geckoview.WebExtension;
import org.mozilla.geckoview.WebExtensionController;
import org.mozilla.geckoview.WebRequest;
import org.mozilla.geckoview.GeckoWebExecutor;

/** The add-ons: put in -- from addons.mozilla.org's own button, or a file's address --, asked for
 *  what they want first, listed, turned on and off, taken out; their buttons with their icons and
 *  counts, their popups and options pages, the tabs they open, close and send elsewhere.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsAddons {
  private QawsAddons() { }

  static List<WebExtension> all = new ArrayList<WebExtension>();
  static final HashMap<String, WebExtension.Action> buttons = new HashMap<String, WebExtension.Action>();
  static final HashMap<String, WebExtension.Action> here = new HashMap<String, WebExtension.Action>();  // (id + tab)

  static WebExtensionController ctl() { return Qaws.runtime.getWebExtensionController(); }

  static JSONArray arr(String[]... ls) {
    JSONArray a = new JSONArray();
    for (String[] l : ls) if (l != null) for (String x : l) a.put(x);
    return a;
  }

  static void start(GeckoRuntime r) {
    final WebExtensionController c = r.getWebExtensionController();
    c.setPromptDelegate(new WebExtensionController.PromptDelegate() {
      @Override public GeckoResult<WebExtension.PermissionPromptResponse> onInstallPromptRequest(WebExtension e, String[] perms, String[] origins, String[] data) {
        final GeckoResult<WebExtension.PermissionPromptResponse> g = new GeckoResult<WebExtension.PermissionPromptResponse>();
        int id = Qaws.ask(a -> g.complete(new WebExtension.PermissionPromptResponse(a.optBoolean("ok"), a.optBoolean("private"), false)));
        Qaws.post("ask", Qaws.j("id", id, "k", "", "kind", "addon", "name", name(e), "perms", arr(perms), "sites", arr(origins), "data", arr(data)));
        return g;
      }
      @Override public GeckoResult<AllowOrDeny> onUpdatePrompt(WebExtension e, String[] perms, String[] origins, String[] data) {
        return more(e, "addonupdate", perms, origins, data);
      }
      @Override public GeckoResult<AllowOrDeny> onOptionalPrompt(WebExtension e, String[] perms, String[] origins, String[] data) {
        return more(e, "addonmore", perms, origins, data);
      }
    });
    c.setAddonManagerDelegate(new WebExtensionController.AddonManagerDelegate() {
      @Override public void onReady(WebExtension e) { list(); }
      @Override public void onEnabled(WebExtension e) { list(); }
      @Override public void onDisabled(WebExtension e) { list(); }
      @Override public void onInstalled(WebExtension e) { Qaws.post("addon", Qaws.j("did", "in", "id", e.id, "name", name(e))); list(); }
      @Override public void onUninstalled(WebExtension e) { buttons.remove(e.id); Qaws.post("addon", Qaws.j("did", "out", "id", e.id, "name", name(e))); list(); }
      @Override public void onInstallationFailed(WebExtension e, WebExtension.InstallException x) {
        Qaws.post("addon", Qaws.j("did", "failed", "id", e == null ? "" : e.id, "code", x.code));
      }
    });
    c.setExtensionProcessDelegate(new WebExtensionController.ExtensionProcessDelegate() {
      @Override public void onDisabledProcessSpawning() { Qaws.post("addon", Qaws.j("did", "stopped")); }
    });
    list();
  }

  static GeckoResult<AllowOrDeny> more(WebExtension e, String kind, String[] perms, String[] origins, String[] data) {
    final GeckoResult<AllowOrDeny> g = new GeckoResult<AllowOrDeny>();
    int id = Qaws.ask(a -> g.complete(a.optBoolean("ok") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
    Qaws.post("ask", Qaws.j("id", id, "k", "", "kind", kind, "name", name(e), "perms", arr(perms), "sites", arr(origins), "data", arr(data)));
    return g;
  }

  static String name(WebExtension e) { return e.metaData == null || e.metaData.name == null ? e.id : e.metaData.name; }
  static String s(String x) { return x == null ? "" : x; }

  static void list() {
    ctl().list().accept(l -> {
      ArrayList<WebExtension> out = new ArrayList<WebExtension>();
      JSONArray a = new JSONArray();
      if (l != null) for (WebExtension e : l) {
        if (Qaws.EXT.equals(e.id) || e.isBuiltIn) continue;
        out.add(e);
        WebExtension.MetaData m = e.metaData;
        String icon = iconFile(e.id);
        a.put(Qaws.j("id", e.id, "name", name(e), "version", s(m.version), "on", m.enabled, "about", s(m.description),
            "by", s(m.creatorName), "options", s(m.optionsPageUrl), "intab", m.openOptionsPageInTab, "private", m.allowedInPrivateBrowsing,
            "perms", arr(m.requiredPermissions), "sites", arr(m.requiredOrigins), "page", s(m.amoListingUrl), "icon", icon));
        if (m.icon != null && !new File(icon).exists()) picture(m.icon, icon, e.id);
        attach(e);
      }
      all = out;
      synchronized (Qaws.tabs) { for (Qaws.Tab t : Qaws.tabs.values()) for (WebExtension e : out) attach(t, e); }
      Qaws.post("addons", Qaws.j("list", a));
    }, x -> Qaws.trouble("add-ons", x));
  }

  static String iconFile(String id) {
    return new File(Qaws.app.getCacheDir(), "addon-" + Integer.toHexString(id.hashCode()) + ".png").getAbsolutePath();
  }

  static void picture(Image i, final String path, final String id) {
    i.getBitmap(96).accept(b -> {
      QawsFiles.png(b, path);
      Qaws.post("addonicon", Qaws.j("id", id, "path", path));
    }, x -> { });
  }

  static WebExtension find(String id) {
    for (WebExtension e : all) if (e.id.equals(id)) return e;
    return null;
  }

  static final WebExtension.ActionDelegate actions = new WebExtension.ActionDelegate() {
    @Override public void onBrowserAction(WebExtension e, GeckoSession s, WebExtension.Action a) { button(e, s, a); }
    @Override public void onPageAction(WebExtension e, GeckoSession s, WebExtension.Action a) { }
    @Override public GeckoResult<GeckoSession> onTogglePopup(WebExtension e, WebExtension.Action a) { return popup(e); }
    @Override public GeckoResult<GeckoSession> onOpenPopup(WebExtension e, WebExtension.Action a) { return popup(e); }
  };

  static GeckoResult<GeckoSession> popup(WebExtension e) {
    Qaws.Tab t = Qaws.window(null, e.id, "popup");
    return GeckoResult.fromValue(t.session);
  }

  static String tabOf(GeckoSession s) {
    if (s == null) return "";
    for (Qaws.Tab t : Qaws.tabs.values()) if (t.session == s) return t.key;
    return "";
  }

  static void button(WebExtension e, GeckoSession s, WebExtension.Action a) {
    String tab = tabOf(s);
    if (s == null) buttons.put(e.id, a); else here.put(e.id + "\n" + tab, a);
    WebExtension.Action d = buttons.get(e.id);
    WebExtension.Action x = s == null || d == null ? a : a.withDefault(d);
    Qaws.post("button", Qaws.j("id", e.id, "k", tab, "title", s(x.title), "badge", s(x.badgeText),
        "back", x.badgeBackgroundColor == null ? 0 : x.badgeBackgroundColor, "ink", x.badgeTextColor == null ? 0 : x.badgeTextColor,
        "on", x.enabled == null || x.enabled));
    if (x.icon != null) {
      String path = new File(Qaws.app.getCacheDir(), "button-" + Integer.toHexString(e.id.hashCode()) + ".png").getAbsolutePath();
      final String id = e.id;
      x.icon.getBitmap(96).accept(b -> { QawsFiles.png(b, path); Qaws.post("buttonicon", Qaws.j("id", id, "path", path)); }, z -> { });
    }
  }

  static void attach(final WebExtension e) {
    e.setActionDelegate(actions);
    e.setTabDelegate(new WebExtension.TabDelegate() {
      @Override public GeckoResult<GeckoSession> onNewTab(WebExtension x, WebExtension.CreateTabDetails d) {
        Qaws.Tab t = Qaws.window(null, d.url, "window");
        Qaws.post("addontab", Qaws.j("key", t.key, "front", d.active == null || d.active));
        return GeckoResult.fromValue(t.session);
      }
      @Override public void onOpenOptionsPage(WebExtension x) {
        if (x.metaData.optionsPageUrl != null) Qaws.post("openurl", Qaws.j("url", x.metaData.optionsPageUrl));
      }
    });
    e.setDownloadDelegate(new WebExtension.DownloadDelegate() {
      @Override public GeckoResult<WebExtension.DownloadInitData> onDownload(WebExtension x, WebExtension.DownloadRequest r) {
        QawsFiles.fetch(Qaws.act, Qaws.runtime, r.request.uri, false);
        return null;
      }
    });
  }

  static void attach(final Qaws.Tab t, WebExtension e) {
    if (t.session == null) return;
    WebExtension.SessionController c = t.session.getWebExtensionController();
    c.setActionDelegate(e, actions);
    c.setTabDelegate(e, new WebExtension.SessionTabDelegate() {
      @Override public GeckoResult<AllowOrDeny> onCloseTab(WebExtension x, GeckoSession s) {
        Qaws.post("close", Qaws.j("k", t.key));
        return GeckoResult.fromValue(AllowOrDeny.ALLOW);
      }
      @Override public GeckoResult<AllowOrDeny> onUpdateTab(WebExtension x, GeckoSession s, WebExtension.UpdateTabDetails d) {
        if (d.active != null && d.active) Qaws.post("front", Qaws.j("k", t.key));
        return GeckoResult.fromValue(AllowOrDeny.ALLOW);
      }
    });
  }

  static void command(String what, String id, String arg, String arg2) {
    if (what.equals("ext.list")) { list(); return; }
    if (what.equals("ext.install")) {
      ctl().install(id, arg.length() > 0 ? arg : WebExtensionController.INSTALLATION_METHOD_MANAGER).accept(e -> list(), x -> {
        int code = x instanceof WebExtension.InstallException ? ((WebExtension.InstallException) x).code : 0;
        Qaws.post("addon", Qaws.j("did", "failed", "id", id, "code", code));
      });
      return;
    }
    if (what.equals("ext.restart")) { ctl().enableExtensionProcessSpawning(); return; }
    final WebExtension e = find(id);
    if (e == null) return;
    if (what.equals("ext.click")) {
      WebExtension.Action a = here.get(id + "\n" + arg);
      if (a == null) a = buttons.get(id);
      if (a != null) a.click();
    } else if (what.equals("ext.on")) {
      int by = WebExtensionController.EnableSource.USER;
      (arg.equals("1") ? ctl().enable(e, by) : ctl().disable(e, by)).accept(x -> list(), x -> Qaws.trouble("add-on", x));
    } else if (what.equals("ext.private")) ctl().setAllowedInPrivateBrowsing(e, arg.equals("1")).accept(x -> list(), x -> Qaws.trouble("add-on", x));
    else if (what.equals("ext.remove")) ctl().uninstall(e).accept(x -> list(), x -> Qaws.trouble("add-on", x));
    else if (what.equals("ext.update")) ctl().update(e).accept(x -> { Qaws.post("addon", Qaws.j("did", x == null ? "newest" : "updated", "id", id, "name", name(e))); list(); }, x -> Qaws.post("addon", Qaws.j("did", "failed", "id", id, "code", 0)));
  }
}
