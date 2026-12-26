package net.foxoman.qaws;

import android.app.Activity;
import android.app.role.RoleManager;
import android.content.ComponentName;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.CancellationSignal;
import android.os.Environment;
import android.os.ParcelFileDescriptor;
import android.print.PageRange;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintDocumentInfo;
import android.print.PrintManager;
import android.provider.MediaStore;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.HashSet;
import java.util.Map;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoWebExecutor;
import org.mozilla.geckoview.WebRequest;
import org.mozilla.geckoview.WebResponse;

/** Files: downloads straight into the device's Downloads, told as they go; screenshots, a page as a
 *  PDF, printing; what opens a file; the default browser asked for.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsFiles {
  private QawsFiles() { }

  static int next = 1;
  static final HashSet<Integer> stopped = new HashSet<Integer>();

  static void png(Bitmap b, String path) {
    if (b == null) return;
    try {
      File t = new File(path + ".new");
      FileOutputStream o = new FileOutputStream(t);
      b.compress(Bitmap.CompressFormat.PNG, 100, o);
      o.close();
      t.renameTo(new File(path));
    } catch (Throwable x) { }
  }

  static void keep(final Bitmap b, final String path, final String key) {
    if (b == null) return;
    new Thread(() -> {
      try {
        FileOutputStream o = new FileOutputStream(path);
        (b.getConfig() == Bitmap.Config.HARDWARE ? b.copy(Bitmap.Config.ARGB_8888, false) : b).compress(Bitmap.CompressFormat.JPEG, 82, o);
        o.close();
        Qaws.post("snap", Qaws.j("k", key, "path", path));
      } catch (Throwable x) { }
    }).start();
  }

  static String header(WebResponse r, String name) {
    for (Map.Entry<String, String> e : r.headers.entrySet()) if (name.equalsIgnoreCase(e.getKey())) return e.getValue();
    return null;
  }

  /** A new file in the device's Downloads (Pictures for a screenshot): Android 10 and later through
   *  its media store, before that the app's own Downloads. */
  static Uri place(Context c, String name, String mime, boolean picture) throws Exception {
    if (Build.VERSION.SDK_INT >= 29) {
      ContentValues v = new ContentValues();
      v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
      if (mime.length() > 0) v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
      v.put(MediaStore.MediaColumns.RELATIVE_PATH, picture ? Environment.DIRECTORY_PICTURES + "/Qaws" : Environment.DIRECTORY_DOWNLOADS);
      v.put(MediaStore.MediaColumns.IS_PENDING, 1);
      Uri u = c.getContentResolver().insert(picture ? MediaStore.Images.Media.EXTERNAL_CONTENT_URI : MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
      if (u == null) throw new Exception("no place for the file");
      return u;
    }
    File d = c.getExternalFilesDir(picture ? Environment.DIRECTORY_PICTURES : Environment.DIRECTORY_DOWNLOADS);
    d.mkdirs();
    int dot = name.lastIndexOf('.');
    String a = dot > 0 ? name.substring(0, dot) : name, e = dot > 0 ? name.substring(dot) : "";
    File f = new File(d, name);
    for (int i = 1; f.exists(); i++) f = new File(d, a + " (" + i + ")" + e);
    return Uri.fromFile(f);
  }

  static OutputStream out(Context c, Uri u) throws Exception {
    return "file".equals(u.getScheme()) ? new FileOutputStream(u.getPath()) : c.getContentResolver().openOutputStream(u);
  }

  static void done(Context c, Uri u) {
    if ("file".equals(u.getScheme())) return;
    ContentValues v = new ContentValues();
    v.put(MediaStore.MediaColumns.IS_PENDING, 0);
    c.getContentResolver().update(u, v, null, null);
  }

  static void delete(Context c, String uri) {
    try {
      Uri u = Uri.parse(uri);
      if ("file".equals(u.getScheme())) new File(u.getPath()).delete();
      else c.getContentResolver().delete(u, null, null);
    } catch (Throwable x) { Qaws.trouble("delete", x); }
  }

  static void cancel(int id) { synchronized (stopped) { stopped.add(id); } }

  static void download(final Activity a, final WebResponse r, final String key) {
    String type = header(r, "Content-Type"), len = header(r, "Content-Length");
    final String mime = type == null ? "" : type.split(";")[0].trim();
    long n = -1;
    try { if (len != null) n = Long.parseLong(len.trim()); } catch (Throwable x) { }
    final long size = n;
    final String name = android.webkit.URLUtil.guessFileName(r.uri, header(r, "Content-Disposition"), mime.length() == 0 ? null : mime);
    final int id = next++;
    final InputStream in = r.body;
    if (in == null) { tell(id, r.uri, name, mime, size, 0, "failed", ""); return; }
    r.setReadTimeoutMillis(120000);
    tell(id, r.uri, name, mime, size, 0, "going", "");
    new Thread(() -> {
      Uri u = null;
      long got = 0, said = 0;
      try {
        u = place(a, name, mime, false);
        OutputStream o = out(a, u);
        byte[] b = new byte[1 << 17];
        int k;
        boolean off = false;
        while ((k = in.read(b)) > 0) {
          o.write(b, 0, k);
          got += k;
          long now = System.currentTimeMillis();
          if (now - said > 200) {
            said = now;
            tell(id, r.uri, name, mime, size, got, "going", "");
            synchronized (stopped) { off = stopped.remove(id); }
            if (off) break;
          }
        }
        o.close();
        if (off) {
          delete(a, u.toString());
          tell(id, r.uri, name, mime, size, got, "stopped", "");
        } else {
          done(a, u);
          tell(id, r.uri, name, mime, got, got, "done", u.toString());
        }
      } catch (Throwable x) {
        if (u != null) delete(a, u.toString());
        tell(id, r.uri, name, mime, size, got, "failed", "");
      } finally { try { in.close(); } catch (Throwable x) { } }
    }).start();
  }

  static void tell(int id, String url, String name, String mime, long size, long got, String state, String uri) {
    Qaws.post("download", Qaws.j("id", id, "url", url, "name", name, "mime", mime, "size", size, "got", got, "state", state, "uri", uri));
  }

  /** `url` downloaded with the engine's own cookies and settings (a picture saved, an add-on's). */
  static void fetch(final Activity a, GeckoRuntime rt, final String url, boolean priv) {
    int f = priv ? GeckoWebExecutor.FETCH_FLAGS_PRIVATE : GeckoWebExecutor.FETCH_FLAGS_NONE;
    new GeckoWebExecutor(rt).fetch(new WebRequest(url), f).accept(r -> { if (r != null) download(a, r, ""); },
        x -> tell(next++, url, url, "", -1, 0, "failed", ""));
  }

  static void keepShot(final Activity a, final Bitmap b, final String key) {
    if (b == null) return;
    new Thread(() -> {
      try {
        String name = "Qaws " + new java.text.SimpleDateFormat("yyyy-MM-dd HH.mm.ss", java.util.Locale.US).format(new java.util.Date()) + ".png";
        Uri u = place(a, name, "image/png", true);
        OutputStream o = out(a, u);
        b.compress(Bitmap.CompressFormat.PNG, 100, o);
        o.close();
        done(a, u);
        Qaws.post("shot", Qaws.j("uri", u.toString(), "name", name));
      } catch (Throwable x) { Qaws.trouble("screenshot", x); }
    }).start();
  }

  static void keepPdf(final Activity a, final InputStream in, final String title) {
    if (in == null) return;
    final int id = next++;
    new Thread(() -> {
      String name = title.replaceAll("[\\\\/:*?\"<>|\\n]", " ").trim();
      name = (name.length() == 0 ? "Page" : name.length() > 80 ? name.substring(0, 80) : name) + ".pdf";
      try {
        Uri u = place(a, name, "application/pdf", false);
        OutputStream o = out(a, u);
        byte[] b = new byte[65536];
        long got = 0;
        int k;
        while ((k = in.read(b)) > 0) { o.write(b, 0, k); got += k; }
        o.close();
        done(a, u);
        tell(id, "", name, "application/pdf", got, got, "done", u.toString());
      } catch (Throwable x) { tell(id, "", name, "application/pdf", -1, 0, "failed", ""); }
    }).start();
  }

  static void print(final Activity a, final InputStream in, final String title) {
    if (in == null) return;
    new Thread(() -> {
      try {
        final File f = new File(a.getCacheDir(), "print.pdf");
        FileOutputStream o = new FileOutputStream(f);
        byte[] b = new byte[65536];
        int k;
        while ((k = in.read(b)) > 0) o.write(b, 0, k);
        o.close();
        a.runOnUiThread(() -> ((PrintManager) a.getSystemService(Context.PRINT_SERVICE)).print(title, new PrintDocumentAdapter() {
          @Override public void onLayout(PrintAttributes x, PrintAttributes y, CancellationSignal s, LayoutResultCallback cb, Bundle e) {
            cb.onLayoutFinished(new PrintDocumentInfo.Builder(title + ".pdf").setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(), true);
          }
          @Override public void onWrite(PageRange[] p, ParcelFileDescriptor to, CancellationSignal s, WriteResultCallback cb) {
            try {
              FileInputStream i = new FileInputStream(f);
              FileOutputStream w = new FileOutputStream(to.getFileDescriptor());
              byte[] c = new byte[65536];
              int n;
              while ((n = i.read(c)) > 0) w.write(c, 0, n);
              i.close();
              w.close();
              cb.onWriteFinished(new PageRange[] {PageRange.ALL_PAGES});
            } catch (Throwable x) { cb.onWriteFailed(String.valueOf(x)); }
          }
        }, null));
      } catch (Throwable x) { Qaws.trouble("print", x); }
    }).start();
  }

  static void open(Activity a, String uri, String mime) {
    try {
      Intent i = new Intent(Intent.ACTION_VIEW);
      i.setDataAndType(Uri.parse(uri), mime.length() == 0 ? "*/*" : mime);
      i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
      a.startActivity(i);
    } catch (Throwable x) { Qaws.post("noapp", Qaws.j("mime", mime)); }
  }

  static void share(Activity a, String uri, String mime) {
    try {
      Intent i = new Intent(Intent.ACTION_SEND);
      i.setType(mime.length() == 0 ? "*/*" : mime);
      i.putExtra(Intent.EXTRA_STREAM, Uri.parse(uri));
      i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
      a.startActivity(Intent.createChooser(i, null));
    } catch (Throwable x) { Qaws.trouble("share", x); }
  }

  /** A link that is another app's (mail:, tel:, market:, intent:): that app, or the page its link
   *  names for when it is not here. Never one that names a component of an app by itself. */
  static void openApp(Activity a, String url) {
    try {
      Intent i = url.startsWith("intent:") ? Intent.parseUri(url, Intent.URI_INTENT_SCHEME) : new Intent(Intent.ACTION_VIEW, Uri.parse(url));
      i.addCategory(Intent.CATEGORY_BROWSABLE);
      i.setComponent(null);
      i.setSelector(null);
      i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
      // (a page's own address: an app made for it, never a browser -- this one may be the device's)
      if (url.startsWith("http")) {
        if (Build.VERSION.SDK_INT >= 30) i.addFlags(Intent.FLAG_ACTIVITY_REQUIRE_NON_BROWSER);
        else {
          ComponentName to = i.resolveActivity(a.getPackageManager());
          if (to == null || to.getPackageName().equals(a.getPackageName())) { Qaws.post("noapp", Qaws.j("url", url)); return; }
        }
      }
      try { a.startActivity(i); }
      catch (Throwable x) {
        String other = i.getStringExtra("browser_fallback_url");
        if (other != null && (other.startsWith("https:") || other.startsWith("http:"))) Qaws.post("openurl", Qaws.j("url", other));
        else Qaws.post("noapp", Qaws.j("url", url));
      }
    } catch (Throwable x) { Qaws.trouble("app link", x); }
  }

  static boolean isDefault(Context c) {
    try {
      if (Build.VERSION.SDK_INT >= 29) {
        RoleManager r = (RoleManager) c.getSystemService(Context.ROLE_SERVICE);
        if (r != null && r.isRoleAvailable(RoleManager.ROLE_BROWSER)) return r.isRoleHeld(RoleManager.ROLE_BROWSER);
      }
      ResolveInfo i = c.getPackageManager().resolveActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com")), 0x10000);
      return i != null && c.getPackageName().equals(i.activityInfo.packageName);
    } catch (Throwable x) { return false; }
  }

  static void askDefault(Activity a) {
    try {
      if (Build.VERSION.SDK_INT >= 29) {
        RoleManager r = (RoleManager) a.getSystemService(Context.ROLE_SERVICE);
        if (r != null && r.isRoleAvailable(RoleManager.ROLE_BROWSER) && !r.isRoleHeld(RoleManager.ROLE_BROWSER)) {
          a.startActivityForResult(r.createRequestRoleIntent(RoleManager.ROLE_BROWSER), 4712);
          return;
        }
      }
    } catch (Throwable x) { }
    try { a.startActivity(new Intent("android.settings.MANAGE_DEFAULT_APPS_SETTINGS")); }
    catch (Throwable x) { Qaws.trouble("default browser", x); }
  }
}
