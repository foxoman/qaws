package net.foxoman.qaws;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.security.KeyStore;
import java.util.ArrayList;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.Autocomplete;
import org.mozilla.geckoview.GeckoResult;

/** The passwords the person let Qaws keep: one file, encrypted (AES-GCM) with a key that never
 *  leaves the device's own key store. Nothing of them is written anywhere else.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsLogins {
  private QawsLogins() { }

  static final String KEY = "qaws-logins";
  static JSONArray kept;

  static SecretKey key() throws Exception {
    KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
    ks.load(null);
    if (ks.containsAlias(KEY)) return (SecretKey) ks.getKey(KEY, null);
    KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
    g.init(new KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
        .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
        .setKeySize(256).build());
    return g.generateKey();
  }

  static synchronized JSONArray read(Context c) {
    if (kept == null) kept = load(c, "logins");
    return kept;
  }

  static synchronized void write(Context c) { save(c, "logins", kept); }

  /** A list kept encrypted in the file `name`.bin (the addresses are, too: QawsPlaces). */
  static synchronized JSONArray load(Context c, String name) {
    File f = new File(c.getFilesDir(), name + ".bin");
    if (!f.exists()) return new JSONArray();
    try {
      byte[] b = new byte[(int) f.length()];
      FileInputStream in = new FileInputStream(f);
      int n = 0;
      while (n < b.length) { int k = in.read(b, n, b.length - n); if (k < 0) break; n += k; }
      in.close();
      Cipher x = Cipher.getInstance("AES/GCM/NoPadding");
      x.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, b, 1, b[0]));
      return new JSONArray(new String(x.doFinal(b, 1 + b[0], b.length - 1 - b[0]), "UTF-8"));
    } catch (Throwable x) {
      // (it cannot be read -- a key the system let go of: put aside, never written over)
      f.renameTo(new File(c.getFilesDir(), name + "-unread-" + System.currentTimeMillis() + ".bin"));
      Qaws.trouble(name, x);
    }
    return new JSONArray();
  }

  static synchronized void save(Context c, String name, JSONArray list) {
    try {
      Cipher x = Cipher.getInstance("AES/GCM/NoPadding");
      x.init(Cipher.ENCRYPT_MODE, key());
      byte[] iv = x.getIV(), d = x.doFinal(list.toString().getBytes("UTF-8"));
      File t = new File(c.getFilesDir(), name + ".new");
      FileOutputStream o = new FileOutputStream(t);
      o.write(iv.length);
      o.write(iv);
      o.write(d);
      o.getFD().sync();
      o.close();
      if (!t.renameTo(new File(c.getFilesDir(), name + ".bin"))) throw new Exception("not kept");
    } catch (Throwable x) { Qaws.trouble(name, x); }
  }

  static String list(Context c) { return read(c).toString(); }

  static synchronized void remove(Context c, String guid) {
    JSONArray l = read(c), n = new JSONArray();
    for (int i = 0; i < l.length(); i++) if (!l.optJSONObject(i).optString("guid").equals(guid)) n.put(l.optJSONObject(i));
    kept = n;
    write(c);
  }

  /** (that name is kept for that site) */
  static synchronized boolean has(Context c, String origin, String user) {
    JSONArray l = read(c);
    for (int i = 0; i < l.length(); i++) {
      JSONObject x = l.optJSONObject(i);
      if (x.optString("origin").equals(origin) && x.optString("user").equals(user == null ? "" : user)) return true;
    }
    return false;
  }

  /** One kept: the same site and name again is the same one, its password the new. */
  static synchronized void add(Context c, JSONObject o) {
    JSONArray l = read(c);
    JSONObject at = null;
    for (int i = 0; i < l.length(); i++) {
      JSONObject x = l.optJSONObject(i);
      if (x.optString("guid").equals(o.optString("guid", "-")) ||
          (x.optString("origin").equals(o.optString("origin")) && x.optString("user").equals(o.optString("user")))) at = x;
    }
    try {
      if (at == null) {
        at = new JSONObject();
        at.put("guid", UUID.randomUUID().toString());
        l.put(at);
      }
      for (String k : new String[] {"origin", "form", "realm", "user", "pass"}) if (o.has(k)) at.put(k, o.opt(k));
      at.put("at", System.currentTimeMillis() / 1000);
    } catch (Throwable x) { }
    write(c);
  }

  static Autocomplete.LoginEntry entry(JSONObject o) {
    return new Autocomplete.LoginEntry.Builder().guid(o.optString("guid")).origin(o.optString("origin"))
        .formActionOrigin(o.has("form") && !o.isNull("form") ? o.optString("form") : null)
        .httpRealm(o.has("realm") && !o.isNull("realm") ? o.optString("realm") : null)
        .username(o.optString("user")).password(o.optString("pass")).build();
  }

  static Autocomplete.StorageDelegate delegate(final Context c) {
    return new Autocomplete.StorageDelegate() {
      GeckoResult<Autocomplete.LoginEntry[]> of(String domain) {
        ArrayList<Autocomplete.LoginEntry> l = new ArrayList<Autocomplete.LoginEntry>();
        JSONArray a = read(c);
        for (int i = 0; i < a.length(); i++) {
          JSONObject o = a.optJSONObject(i);
          String h = android.net.Uri.parse(o.optString("origin")).getHost();
          if (domain == null || (h != null && (h.equals(domain) || h.endsWith("." + domain)))) l.add(entry(o));
        }
        return GeckoResult.fromValue(l.toArray(new Autocomplete.LoginEntry[0]));
      }
      @Override public GeckoResult<Autocomplete.LoginEntry[]> onLoginFetch(String domain) { return of(domain); }
      @Override public GeckoResult<Autocomplete.LoginEntry[]> onLoginFetch() { return of(null); }
      @Override public void onLoginSave(Autocomplete.LoginEntry e) {
        JSONObject o = Qaws.j("origin", e.origin, "user", e.username, "pass", e.password);
        try {
          if (e.guid != null) o.put("guid", e.guid);
          if (e.formActionOrigin != null) o.put("form", e.formActionOrigin);
          if (e.httpRealm != null) o.put("realm", e.httpRealm);
        } catch (Throwable x) { }
        add(c, o);
        Qaws.post("logins", Qaws.j("saved", e.origin));
      }
      @Override public GeckoResult<Autocomplete.Address[]> onAddressFetch() { return GeckoResult.fromValue(QawsPlaces.all(c)); }
      @Override public void onAddressSave(Autocomplete.Address e) {
        QawsPlaces.add(c, QawsPlaces.of(e));
        Qaws.post("places", Qaws.j("saved", true));
      }
    };
  }
}
