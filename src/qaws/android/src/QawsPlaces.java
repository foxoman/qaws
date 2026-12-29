package net.foxoman.qaws;

import android.content.Context;
import java.util.ArrayList;
import java.util.Locale;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.Autocomplete;

/** The addresses the person let Qaws keep, to fill in forms: encrypted as the passwords are (QawsLogins), in a file
 *  of their own. The engine finds the boxes that ask for one; no payment card is ever kept.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsPlaces {
  private QawsPlaces() { }
  static final String FILE = "places";
  static final String[] PARTS = {"name", "org", "street", "city", "region", "post", "country", "tel", "mail"};
  static JSONArray kept;

  static synchronized JSONArray read(Context c) {
    if (kept == null) kept = QawsLogins.load(c, FILE);
    return kept;
  }

  static String list(Context c) { return read(c).toString(); }

  static synchronized void remove(Context c, String guid) {
    JSONArray l = read(c), n = new JSONArray();
    for (int i = 0; i < l.length(); i++) if (!l.optJSONObject(i).optString("guid").equals(guid)) n.put(l.optJSONObject(i));
    kept = n;
    QawsLogins.save(c, FILE, kept);
  }

  /** One kept, or one already there (by its guid) changed. */
  static synchronized void add(Context c, JSONObject o) {
    JSONArray l = read(c);
    JSONObject at = null;
    String g = o.optString("guid");
    for (int i = 0; i < l.length(); i++) if (g.length() > 0 && l.optJSONObject(i).optString("guid").equals(g)) at = l.optJSONObject(i);
    try {
      if (at == null) {
        at = new JSONObject();
        at.put("guid", UUID.randomUUID().toString().replace("-", "").substring(0, 12));
        l.put(at);
      }
      for (String k : PARTS) at.put(k, o.optString(k).trim());
    } catch (Throwable x) { }
    QawsLogins.save(c, FILE, l);
  }

  static Autocomplete.Address entry(JSONObject o) {
    return new Autocomplete.Address.Builder().guid(o.optString("guid")).name(o.optString("name"))
        .organization(o.optString("org")).streetAddress(o.optString("street")).addressLevel2(o.optString("city"))
        .addressLevel1(o.optString("region")).postalCode(o.optString("post")).country(o.optString("country"))
        .tel(o.optString("tel")).email(o.optString("mail")).build();
  }

  static JSONObject of(Autocomplete.Address a) {
    String n = a.name;
    if (n.length() == 0) n = (a.givenName + " " + a.additionalName + " " + a.familyName).replaceAll("\\s+", " ").trim();
    return Qaws.j("guid", a.guid == null ? "" : a.guid, "name", n, "org", a.organization, "street", a.streetAddress,
        "city", a.addressLevel2, "region", a.addressLevel1, "post", a.postalCode, "country", a.country, "tel", a.tel, "mail", a.email);
  }

  /** What one is known by, in a word or two. */
  static String title(JSONObject o) {
    String n = o.optString("name"), w = o.optString("street");
    if (w.length() == 0) w = o.optString("city");
    if (w.length() == 0) w = o.optString("mail");
    if (w.indexOf('\n') > 0) w = w.substring(0, w.indexOf('\n'));
    return n.length() == 0 ? w : w.length() == 0 ? n : n + ", " + w;
  }

  static Autocomplete.Address[] all(Context c) {
    ArrayList<Autocomplete.Address> l = new ArrayList<Autocomplete.Address>();
    JSONArray a = read(c);
    for (int i = 0; i < a.length(); i++) l.add(entry(a.optJSONObject(i)));
    return l.toArray(new Autocomplete.Address[0]);
  }

  /** Every country, by its name in `lang`, the device's own first: [[code, name]...]. */
  static String countries(String lang) {
    Locale in = Locale.forLanguageTag(lang.length() == 0 ? "en" : lang);
    ArrayList<String[]> l = new ArrayList<String[]>();
    for (String k : Locale.getISOCountries()) l.add(new String[] {k, new Locale("", k).getDisplayCountry(in)});
    final java.text.Collator by = java.text.Collator.getInstance(in);
    java.util.Collections.sort(l, (x, y) -> by.compare(x[1], y[1]));
    JSONArray out = new JSONArray();
    String home = android.content.res.Resources.getSystem().getConfiguration().locale.getCountry();
    for (String[] x : l) if (x[0].equals(home)) out.put(new JSONArray().put(x[0]).put(x[1]));
    for (String[] x : l) if (!x[0].equals(home)) out.put(new JSONArray().put(x[0]).put(x[1]));
    return out.toString();
  }
}
