package net.foxoman.qaws;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.net.Uri;
import java.util.ArrayList;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.AllowOrDeny;
import org.mozilla.geckoview.Autocomplete;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.GeckoSession.PromptDelegate;
import org.mozilla.geckoview.GeckoSession.PromptDelegate.PromptResponse;

/** What a page asks the person -- an alert, a choice of a list, a name and a password, a date, a
 *  color, files, may it use the camera -- told to the app ("ask": its kind and what it needs), which
 *  shows it in its own look and answers.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPrompts {
  private QawsPrompts() { }

  interface Reply { PromptResponse to(JSONObject a) throws Exception; }

  static String s(String x) { return x == null ? "" : x; }

  /** `p` asked of the app: what it answers through `r` ("ok" false, or anything wrong: dismissed). */
  static GeckoResult<PromptResponse> ask(Qaws.Tab t, final PromptDelegate.BasePrompt p, JSONObject o, final Reply r) {
    final GeckoResult<PromptResponse> res = new GeckoResult<PromptResponse>();
    final int id = Qaws.ask(a -> {
      if (p.isComplete()) return;
      PromptResponse x = null;
      try { if (a.optBoolean("ok")) x = r.to(a); } catch (Throwable e) { Qaws.trouble("answer", e); }
      res.complete(x == null ? p.dismiss() : x);
    });
    p.setDelegate(new PromptDelegate.PromptInstanceDelegate() {
      @Override public void onPromptDismiss(PromptDelegate.BasePrompt q) {
        synchronized (Qaws.asked) { Qaws.asked.remove(id); }
        Qaws.post("unask", Qaws.j("id", id));
      }
    });
    try {
      o.put("id", id);
      o.put("k", t.key);
      o.put("title", s(p.title));
    } catch (Throwable e) { }
    Qaws.post("ask", o);
    return res;
  }

  static JSONArray choices(PromptDelegate.ChoicePrompt.Choice[] cs) {
    JSONArray l = new JSONArray();
    if (cs == null) return l;
    for (PromptDelegate.ChoicePrompt.Choice c : cs) {
      JSONObject o = Qaws.j("id", c.id, "label", s(c.label), "on", c.selected, "off", c.disabled, "line", c.separator);
      if (c.items != null) try { o.put("items", choices(c.items)); } catch (Throwable x) { }
      l.put(o);
    }
    return l;
  }

  static PromptDelegate of(final Qaws.Tab t) {
    return new PromptDelegate() {
      @Override public GeckoResult<PromptResponse> onAlertPrompt(GeckoSession g, AlertPrompt p) {
        return ask(t, p, Qaws.j("kind", "alert", "text", s(p.message)), a -> null);
      }
      @Override public GeckoResult<PromptResponse> onButtonPrompt(GeckoSession g, ButtonPrompt p) {
        return ask(t, p, Qaws.j("kind", "confirm", "text", s(p.message)),
                   a -> p.confirm(a.optBoolean("yes") ? ButtonPrompt.Type.POSITIVE : ButtonPrompt.Type.NEGATIVE));
      }
      @Override public GeckoResult<PromptResponse> onTextPrompt(GeckoSession g, TextPrompt p) {
        return ask(t, p, Qaws.j("kind", "text", "text", s(p.message), "value", s(p.defaultValue)),
                   a -> p.confirm(a.optString("value")));
      }
      @Override public GeckoResult<PromptResponse> onAuthPrompt(GeckoSession g, AuthPrompt p) {
        boolean only = (p.authOptions.flags & AuthPrompt.AuthOptions.Flags.ONLY_PASSWORD) != 0;
        boolean wrong = (p.authOptions.flags & AuthPrompt.AuthOptions.Flags.PREVIOUS_FAILED) != 0;
        return ask(t, p, Qaws.j("kind", "auth", "text", s(p.message), "from", s(p.authOptions.uri),
                                "user", s(p.authOptions.username), "only", only, "wrong", wrong),
                   a -> only ? p.confirm(a.optString("pass")) : p.confirm(a.optString("user"), a.optString("pass")));
      }
      @Override public GeckoResult<PromptResponse> onChoicePrompt(GeckoSession g, ChoicePrompt p) {
        return ask(t, p, Qaws.j("kind", "choice", "text", s(p.message), "many", p.type == ChoicePrompt.Type.MULTIPLE,
                                "menu", p.type == ChoicePrompt.Type.MENU, "items", choices(p.choices)), a -> {
          JSONArray l = a.optJSONArray("ids");
          String[] ids = new String[l == null ? 0 : l.length()];
          for (int i = 0; i < ids.length; i++) ids[i] = l.optString(i);
          return p.type == ChoicePrompt.Type.MULTIPLE ? p.confirm(ids) : ids.length == 0 ? null : p.confirm(ids[0]);
        });
      }
      @Override public GeckoResult<PromptResponse> onColorPrompt(GeckoSession g, ColorPrompt p) {
        return ask(t, p, Qaws.j("kind", "color", "value", s(p.defaultValue)), a -> p.confirm(a.optString("value")));
      }
      @Override public GeckoResult<PromptResponse> onDateTimePrompt(GeckoSession g, DateTimePrompt p) {
        String kind = p.type == DateTimePrompt.Type.DATE ? "date" : p.type == DateTimePrompt.Type.MONTH ? "month"
                    : p.type == DateTimePrompt.Type.WEEK ? "week" : p.type == DateTimePrompt.Type.TIME ? "time" : "datetime";
        return ask(t, p, Qaws.j("kind", kind, "value", s(p.defaultValue), "min", s(p.minValue), "max", s(p.maxValue)),
                   a -> p.confirm(a.optString("value")));
      }
      @Override public GeckoResult<PromptResponse> onFilePrompt(GeckoSession g, FilePrompt p) {
        JSONArray kinds = new JSONArray();
        if (p.mimeTypes != null) for (String m : p.mimeTypes) kinds.put(m);
        return ask(t, p, Qaws.j("kind", "file", "many", p.type == FilePrompt.Type.MULTIPLE, "types", kinds), a -> {
          JSONArray l = a.optJSONArray("files");
          ArrayList<Uri> us = new ArrayList<Uri>();
          for (int i = 0; l != null && i < l.length(); i++) us.add(Uri.parse(l.optString(i)));
          Context c = Qaws.act.getApplicationContext();
          return us.isEmpty() ? null : us.size() == 1 ? p.confirm(c, us.get(0)) : p.confirm(c, us.toArray(new Uri[0]));
        });
      }
      @Override public GeckoResult<PromptResponse> onPopupPrompt(GeckoSession g, PopupPrompt p) {
        return ask(t, p, Qaws.j("kind", "popup", "from", s(p.targetUri)),
                   a -> p.confirm(a.optBoolean("yes") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
      }
      @Override public GeckoResult<PromptResponse> onRedirectPrompt(GeckoSession g, RedirectPrompt p) {
        return ask(t, p, Qaws.j("kind", "redirect", "from", s(p.targetUri)),
                   a -> p.confirm(a.optBoolean("yes") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
      }
      @Override public GeckoResult<PromptResponse> onBeforeUnloadPrompt(GeckoSession g, BeforeUnloadPrompt p) {
        return ask(t, p, Qaws.j("kind", "leave"), a -> p.confirm(a.optBoolean("yes") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
      }
      @Override public GeckoResult<PromptResponse> onRepostConfirmPrompt(GeckoSession g, RepostConfirmPrompt p) {
        return ask(t, p, Qaws.j("kind", "repost"), a -> p.confirm(a.optBoolean("yes") ? AllowOrDeny.ALLOW : AllowOrDeny.DENY));
      }
      @Override public GeckoResult<PromptResponse> onSharePrompt(GeckoSession g, SharePrompt p) {
        return ask(t, p, Qaws.j("kind", "share", "text", s(p.text), "from", s(p.uri)),
                   a -> p.confirm(a.optBoolean("yes") ? SharePrompt.Result.SUCCESS : SharePrompt.Result.ABORT));
      }
      @Override public GeckoResult<PromptResponse> onLoginSave(GeckoSession g, AutocompleteRequest<Autocomplete.LoginSaveOption> p) {
        if (t.priv || p.options.length == 0) return GeckoResult.fromValue(p.dismiss());
        Autocomplete.LoginEntry e = p.options[0].value;
        return ask(t, p, Qaws.j("kind", "savelogin", "from", s(e.origin), "user", s(e.username),
            "known", QawsLogins.has(Qaws.act, e.origin, e.username)), a -> p.confirm(p.options[0]));
      }
      @Override public GeckoResult<PromptResponse> onLoginSelect(GeckoSession g, AutocompleteRequest<Autocomplete.LoginSelectOption> p) {
        JSONArray l = new JSONArray();
        for (Autocomplete.LoginSelectOption o : p.options) l.put(s(o.value.username));
        return ask(t, p, Qaws.j("kind", "picklogin", "users", l), a -> p.confirm(p.options[a.optInt("at")]));
      }
      @Override public GeckoResult<PromptResponse> onAddressSave(GeckoSession g, AutocompleteRequest<Autocomplete.AddressSaveOption> p) {
        if (t.priv || p.options.length == 0) return GeckoResult.fromValue(p.dismiss());
        return ask(t, p, Qaws.j("kind", "saveplace", "place", QawsPlaces.of(p.options[0].value)),
                   a -> p.confirm(new Autocomplete.AddressSaveOption(QawsPlaces.entry(a.optJSONObject("place")))));
      }
      @Override public GeckoResult<PromptResponse> onAddressSelect(GeckoSession g, AutocompleteRequest<Autocomplete.AddressSelectOption> p) {
        JSONArray l = new JSONArray();
        for (Autocomplete.AddressSelectOption o : p.options) l.put(QawsPlaces.title(QawsPlaces.of(o.value)));
        return ask(t, p, Qaws.j("kind", "pickplace", "users", l), a -> p.confirm(p.options[a.optInt("at")]));
      }
      @Override public GeckoResult<PromptResponse> onCreditCardSave(GeckoSession g, AutocompleteRequest<Autocomplete.CreditCardSaveOption> p) {
        return GeckoResult.fromValue(p.dismiss());            // (Qaws keeps no cards)
      }
      @Override public GeckoResult<PromptResponse> onSelectIdentityCredentialProvider(GeckoSession g, IdentityCredential.ProviderSelectorPrompt p) {
        JSONArray l = new JSONArray();
        for (IdentityCredential.ProviderSelectorPrompt.Provider x : p.providers) l.put(s(x.name));
        return ask(t, p, Qaws.j("kind", "account", "users", l), a -> p.confirm(p.providers[a.optInt("at")].id));
      }
      @Override public GeckoResult<PromptResponse> onSelectIdentityCredentialAccount(GeckoSession g, IdentityCredential.AccountSelectorPrompt p) {
        JSONArray l = new JSONArray();
        for (IdentityCredential.AccountSelectorPrompt.Account x : p.accounts) l.put(s(x.name) + " -- " + s(x.email));
        return ask(t, p, Qaws.j("kind", "account", "from", s(p.provider.name), "users", l), a -> p.confirm(p.accounts[a.optInt("at")].id));
      }
      @Override public GeckoResult<PromptResponse> onShowPrivacyPolicyIdentityCredential(GeckoSession g, IdentityCredential.PrivacyPolicyPrompt p) {
        return ask(t, p, Qaws.j("kind", "policy", "from", s(p.providerDomain), "text", s(p.host)), a -> p.confirm(a.optBoolean("yes")));
      }
    };
  }

  // ---- may the page use... --------------------------------------------------------------------------

  /** What a site may ask for, in the app's word for it; "" for what is not asked of the person. */
  private static String word(int p) {
    switch (p) {
      case GeckoSession.PermissionDelegate.PERMISSION_GEOLOCATION: return "place";
      case GeckoSession.PermissionDelegate.PERMISSION_DESKTOP_NOTIFICATION: return "notify";
      case GeckoSession.PermissionDelegate.PERMISSION_XR: return "vr";
      case GeckoSession.PermissionDelegate.PERMISSION_STORAGE_ACCESS: return "storage";
      case GeckoSession.PermissionDelegate.PERMISSION_LOCAL_DEVICE_ACCESS: return "device";
      case GeckoSession.PermissionDelegate.PERMISSION_LOCAL_NETWORK_ACCESS: return "network";
      default: return "";
    }
  }

  /** What the site on `t` was allowed or refused before, told to the app: "perms". */
  static void perms(final Qaws.Tab t) {
    Qaws.runtime.getStorageController().getPermissions(t.url, t.profile.length() == 0 ? null : t.profile, t.priv).accept(l -> {
      JSONArray a = new JSONArray();
      t.perms.clear();
      if (l != null) for (GeckoSession.PermissionDelegate.ContentPermission p : l) {
        String w = word(p.permission);
        if (w.length() == 0 || p.value == GeckoSession.PermissionDelegate.ContentPermission.VALUE_PROMPT) continue;
        t.perms.add(p);
        a.put(Qaws.j("what", w, "on", p.value == GeckoSession.PermissionDelegate.ContentPermission.VALUE_ALLOW, "third", s(p.thirdPartyOrigin)));
      }
      Qaws.post("perms", Qaws.j("k", t.key, "l", a));
    }, x -> Qaws.trouble("site permissions", x));
  }

  /** One of them turned round. */
  static void perm(Qaws.Tab t, int i, boolean on) {
    if (i < 0 || i >= t.perms.size()) return;
    int v = on ? GeckoSession.PermissionDelegate.ContentPermission.VALUE_ALLOW : GeckoSession.PermissionDelegate.ContentPermission.VALUE_DENY;
    if (t.priv) Qaws.runtime.getStorageController().setPrivateBrowsingPermanentPermission(t.perms.get(i), v);
    else Qaws.runtime.getStorageController().setPermission(t.perms.get(i), v);
  }

  static GeckoSession.PermissionDelegate permissions(final Qaws.Tab t) {
    return new GeckoSession.PermissionDelegate() {
      @Override public GeckoResult<Integer> onContentPermissionRequest(GeckoSession g, ContentPermission p) {
        String what;
        switch (p.permission) {
          case PERMISSION_GEOLOCATION: what = "place"; break;
          case PERMISSION_DESKTOP_NOTIFICATION: what = "notify"; break;
          case PERMISSION_PERSISTENT_STORAGE: return GeckoResult.fromValue(ContentPermission.VALUE_ALLOW);
          case PERMISSION_XR: what = "vr"; break;
          case PERMISSION_AUTOPLAY_INAUDIBLE: return GeckoResult.fromValue(
              Qaws.config.optInt("autoplay", 1) == 2 ? ContentPermission.VALUE_DENY : ContentPermission.VALUE_ALLOW);
          case PERMISSION_AUTOPLAY_AUDIBLE: return GeckoResult.fromValue(
              Qaws.config.optInt("autoplay", 1) == 0 ? ContentPermission.VALUE_ALLOW : ContentPermission.VALUE_DENY);
          case PERMISSION_MEDIA_KEY_SYSTEM_ACCESS: return GeckoResult.fromValue(
              Qaws.cfg("drm", true) ? ContentPermission.VALUE_ALLOW : ContentPermission.VALUE_DENY);
          case PERMISSION_STORAGE_ACCESS: what = "storage"; break;
          case PERMISSION_LOCAL_DEVICE_ACCESS: what = "device"; break;
          case PERMISSION_LOCAL_NETWORK_ACCESS: what = "network"; break;
          default: return GeckoResult.fromValue(ContentPermission.VALUE_DENY);
        }
        final GeckoResult<Integer> r = new GeckoResult<Integer>();
        int id = Qaws.ask(a -> r.complete(a.optBoolean("ok") ? ContentPermission.VALUE_ALLOW : ContentPermission.VALUE_DENY));
        Qaws.post("ask", Qaws.j("id", id, "k", t.key, "kind", "may", "what", what, "from", s(p.uri), "third", s(p.thirdPartyOrigin)));
        return r;
      }
      @Override public void onMediaPermissionRequest(GeckoSession g, String uri, MediaSource[] video, MediaSource[] audio, final MediaCallback cb) {
        final MediaSource v = video != null && video.length > 0 ? front(video) : null;
        final MediaSource m = audio != null && audio.length > 0 ? audio[0] : null;
        if (v == null && m == null) { cb.reject(); return; }
        int id = Qaws.ask(a -> { if (a.optBoolean("ok")) cb.grant(v, m); else cb.reject(); });
        Qaws.post("ask", Qaws.j("id", id, "k", t.key, "kind", "may", "what", v != null && m != null ? "camera+mic" : v != null ? "camera" : "mic", "from", s(uri)));
      }
      @Override public void onAndroidPermissionsRequest(GeckoSession g, String[] want, final Callback cb) {
        final Activity a = Qaws.act;
        final ArrayList<String> need = new ArrayList<String>();
        if (want != null) for (String p : want)
          if (a.checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) need.add(p);
        if (need.isEmpty()) { cb.grant(); return; }
        a.requestPermissions(need.toArray(new String[0]), 4711);
        // (the activity is the kit's: its answer is read here, once the system's question has gone)
        final int[] turns = {0};
        final boolean[] left = {false};
        Qaws.ui.postDelayed(new Runnable() { public void run() {
          boolean all = true;
          for (String p : need) if (a.checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) all = false;
          if (all) { cb.grant(); return; }
          if (!a.hasWindowFocus()) left[0] = true;
          turns[0]++;
          if ((left[0] && a.hasWindowFocus() && turns[0] > 3) || turns[0] > 300) { cb.reject(); return; }
          Qaws.ui.postDelayed(this, 250);
        }}, 250);
      }
      MediaSource front(MediaSource[] l) {
        for (MediaSource x : l) if (x.name != null && x.name.toLowerCase().contains("front")) return x;
        return l[0];
      }
    };
  }
}
