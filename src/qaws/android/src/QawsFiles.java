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
import java.util.ArrayList;
import java.util.Map;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoWebExecutor;
import org.mozilla.geckoview.WebRequest;
import org.mozilla.geckoview.WebResponse;

/** Files: downloads to the Downloads folder with progress, screenshots, save as PDF, printing, opening files, and
 *  the default browser request.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsFiles {
  private QawsFiles() { }

  static int next = 1;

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

  /** Link on the clipboard with its copy time, separated by a tab. Android 12 and newer show a message when the
   *  clipboard is read, so there it only reports that a link exists and reads it when the user taps it. Empty for
   *  other content. */
  static String copied(Activity a) {
    try {
      android.content.ClipboardManager m = a.getSystemService(android.content.ClipboardManager.class);
      android.content.ClipDescription d = m == null || !m.hasPrimaryClip() ? null : m.getPrimaryClipDescription();
      if (d == null) return "";
      if (d.getExtras() != null && d.getExtras().getBoolean("android.content.extra.IS_SENSITIVE")) return "";
      if (android.os.Build.VERSION.SDK_INT >= 31) {
        if (d.getClassificationStatus() != android.content.ClipDescription.CLASSIFICATION_COMPLETE) return "";
        return d.getConfidenceScore(android.view.textclassifier.TextClassifier.TYPE_URL) >= 0.9f ? d.getTimestamp() + "\t" : "";
      }
      CharSequence c = m.getPrimaryClip().getItemAt(0).getText();
      String s = c == null ? "" : c.toString().trim();
      boolean link = s.length() < 2000 && (s.startsWith("https://") || s.startsWith("http://")) && s.indexOf(' ') < 0 && s.indexOf('\n') < 0;
      return link ? d.getTimestamp() + "\t" + s : "";
    } catch (Throwable x) { return ""; }
  }

  private static final java.util.concurrent.ExecutorService looks = java.util.concurrent.Executors.newSingleThreadExecutor();

  /** Writes the snapshot of a page atomically and recycles the bitmap. */
  static void keepLook(final Bitmap b, final String path, final String key) {
    looks.execute(() -> {
      try {
        if (b == null) { new java.io.File(path).delete(); return; }
        java.io.File t = new java.io.File(path + ".new");
        FileOutputStream o = new FileOutputStream(t);
        boolean ok = b.compress(Bitmap.CompressFormat.JPEG, 74, o);
        o.close();
        if (ok && t.renameTo(new java.io.File(path))) Qaws.post("look", Qaws.j("k", key));
        else t.delete();
      } catch (Throwable x) { }
      finally { if (b != null) b.recycle(); }
    });
  }

  static String header(WebResponse r, String name) {
    for (Map.Entry<String, String> e : r.headers.entrySet()) if (name.equalsIgnoreCase(e.getKey())) return e.getValue();
    return null;
  }

  /** Creates a file in Downloads (or Pictures for screenshots). MediaStore on Android 10 and newer, the app's own
   *  Downloads folder before that. */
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

  static void download(final Activity a, final WebResponse r, boolean priv) {
    String type = header(r, "Content-Type");
    String mime = type == null ? "" : type.split(";")[0].trim();
    QawsGet.begin(a, r, safe(neat(android.webkit.URLUtil.guessFileName(r.uri, header(r, "Content-Disposition"), mime.length() == 0 ? null : mime)), mime), mime, priv);
  }

  /** Makes a safe file name: removes invisible and text direction characters ("photo gpj.apk" can look like "photo
   *  apk.jpg"), path separators and leading dots. An app always keeps the .apk ending. */
  static String safe(String name, String mime) {
    String n = name.replaceAll("[\\p{Cf}\\p{Cntrl}\u2028\u2029]", "").replaceAll("[/\\\\]", " ").replaceAll("^[.\\s]+", "").replaceAll("[.\\s]+$", "");
    if (n.length() == 0) n = "download";
    if (n.length() > 160) {
      int dot = n.lastIndexOf('.');
      String end = dot > 0 && n.length() - dot <= 12 ? n.substring(dot) : "";
      n = n.substring(0, n.offsetByCodePoints(0, n.codePointCount(0, 150 - end.length()))) + end;
    }
    return APK.equalsIgnoreCase(mime) && !n.toLowerCase(java.util.Locale.ROOT).endsWith(".apk") ? n + ".apk" : n;
  }

  /** Readable file name: "annual_report%202026.pdf" -> "annual report 2026.pdf". Names that already contain spaces,
   *  and files used by programs (APK, source code), do not change. */
  static String neat(String n) {
    if (!Qaws.cfg("neatnames", true)) return n;
    int dot = n.lastIndexOf('.');
    String base = dot > 0 ? n.substring(0, dot) : n, end = dot > 0 ? n.substring(dot) : "";
    if (end.toLowerCase().matches("\\.(apk|apks|xapk|zip|gz|xz|7z|rar|tar|jar|aar|exe|dmg|iso|img|deb|rpm|xpi|crx|json|js|css|py|nim|java|c|h|bundle|ttf|otf|woff2?)")) return n;
    try { if (base.matches(".*%[0-9A-Fa-f]{2}.*")) base = java.net.URLDecoder.decode(base.replace("+", "%2B"), "UTF-8"); } catch (Throwable x) { }
    if (base.indexOf(' ') < 0 && base.matches(".*\\w[_+]\\w.*")) base = base.replace('_', ' ').replace('+', ' ');
    base = base.replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", " ").replaceAll("\\s+", " ").trim();
    return base.length() == 0 ? n : base + end;
  }

  static void tell(int id, String url, String name, String mime, long size, long got, String state, String uri) {
    Qaws.post("download", Qaws.j("id", id, "url", url, "name", name, "mime", mime, "size", size, "got", got, "state", state, "uri", uri));
  }

  /** Downloads `url` with the engine's cookies and settings, for saved images and add-on downloads. */
  static void fetch(final Activity a, GeckoRuntime rt, final String url, boolean priv) {
    int f = priv ? GeckoWebExecutor.FETCH_FLAGS_PRIVATE : GeckoWebExecutor.FETCH_FLAGS_NONE;
    new GeckoWebExecutor(rt).fetch(new WebRequest(url), f).accept(r -> { if (r != null) download(a, r, priv); },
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
      String name = title.replaceAll("[\\\\/:*?\"<>|\\n]", " ").trim().replaceFirst("(?i)\\.pdf$", "");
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

  static final String APK = "application/vnd.android.package-archive";

  /** MIME type from the server, or from the file name if the server sends a generic type like GitHub's
   *  "octet-stream". */
  static String kind(String name, String mime) {
    String m = mime == null ? "" : mime.toLowerCase(java.util.Locale.US);
    int dot = name == null ? -1 : name.lastIndexOf('.');
    String e = dot < 0 ? "" : name.substring(dot + 1).toLowerCase(java.util.Locale.US);
    if (e.equals("apk")) return APK;
    if (m.length() > 0 && !m.equals("application/octet-stream") && !m.equals("binary/octet-stream") &&
        !m.equals("application/force-download") && !m.equals("application/x-download") && !m.equals("application/unknown")) return m;
    String g = android.webkit.MimeTypeMap.getSingleton().getMimeTypeFromExtension(e);
    return g != null ? g : m.length() > 0 ? m : "*/*";
  }

  /** Type used to show a local file in a tab. Empty if the engine opens it directly or cannot show it. */
  static String shown(Context c, String uri) {
    String m = null;
    try { m = c.getContentResolver().getType(Uri.parse(uri)); } catch (Throwable x) { }
    if (m == null) return "";
    if (m.startsWith("image/")) return m;
    if (m.equals("text/html")) return "text/html;charset=utf-8";
    return m.startsWith("text/") || m.equals("application/json") || m.equals("application/xml") ? "text/plain;charset=utf-8" : "";
  }

  // data: URLs are limited to 2 MB, and base64 adds a third
  private static final int HANDED = 1_400_000;

  /** Content for the tab, with its type in `kind[0]`. Large photos are scaled down to screen size. Null if not
   *  possible. */
  static byte[] handed(Context c, String uri, String[] kind) {
    boolean phone = kind[0].startsWith("image/hei");              // HEIC and similar phone camera formats that the
                                                                  // engine cannot decode
    byte[] b = phone ? null : bytes(c, uri, HANDED);
    if (b != null || !kind[0].startsWith("image/") || kind[0].startsWith("image/svg")) return b;
    try {
      Bitmap p = photo(c, Uri.parse(uri), 2880);
      if (p == null) return null;
      kind[0] = p.hasAlpha() ? "image/webp" : "image/jpeg";
      for (int q : new int[] {90, 80, 70, 55}) {
        java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream(1 << 20);
        p.compress(p.hasAlpha() ? Bitmap.CompressFormat.WEBP : Bitmap.CompressFormat.JPEG, q, o);
        if (o.size() <= HANDED) return o.toByteArray();
      }
    } catch (Throwable x) { Qaws.trouble("photo", x); }
    return null;
  }

  private static Bitmap photo(Context c, Uri u, int most) throws Exception {
    if (Build.VERSION.SDK_INT >= 28)
      return android.graphics.ImageDecoder.decodeBitmap(android.graphics.ImageDecoder.createSource(c.getContentResolver(), u), (d, info, s) -> {
        d.setAllocator(android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE);
        int w = info.getSize().getWidth(), h = info.getSize().getHeight(), m = Math.max(w, h);
        if (m > most) d.setTargetSize(Math.max(1, w * most / m), Math.max(1, h * most / m));
      });
    android.graphics.BitmapFactory.Options o = new android.graphics.BitmapFactory.Options();
    o.inJustDecodeBounds = true;
    try (java.io.InputStream in = c.getContentResolver().openInputStream(u)) { android.graphics.BitmapFactory.decodeStream(in, null, o); }
    o.inSampleSize = Integer.highestOneBit(Math.max(1, Math.max(o.outWidth, o.outHeight) / 1440));
    o.inJustDecodeBounds = false;
    try (java.io.InputStream in = c.getContentResolver().openInputStream(u)) { return android.graphics.BitmapFactory.decodeStream(in, null, o); }
  }

  /** Reads a file. Null if it is larger than `most` or cannot be read. */
  static byte[] bytes(Context c, String uri, int most) {
    try (java.io.InputStream in = c.getContentResolver().openInputStream(Uri.parse(uri))) {
      java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream(1 << 16);
      byte[] b = new byte[1 << 16];
      int k;
      while ((k = in.read(b)) > 0) {
        if (o.size() + k > most) return null;
        o.write(b, 0, k);
      }
      return o.toByteArray();
    } catch (Throwable x) { return null; }
  }

  /** URI for another app, uses the FileProvider for files of this app. */
  static Uri given(Context c, String uri) {
    Uri u = Uri.parse(uri);
    if (!"file".equals(u.getScheme())) return u;
    return new Uri.Builder().scheme("content").authority(c.getPackageName() + ".files").path(u.getPath()).build();
  }

  static boolean isThere(Context c, String uri) {
    try {
      Uri u = Uri.parse(uri);
      if ("file".equals(u.getScheme())) return new File(u.getPath()).exists();
      ParcelFileDescriptor d = c.getContentResolver().openFileDescriptor(u, "r");
      if (d == null) return false;
      d.close();
      return true;
    } catch (Throwable x) { return false; }
  }

  /** store builds do not have the install permission in the manifest */
  private static boolean asksToInstall(Activity a) {
    try {
      String[] l = a.getPackageManager().getPackageInfo(a.getPackageName(), android.content.pm.PackageManager.GET_PERMISSIONS).requestedPermissions;
      return l != null && java.util.Arrays.asList(l).contains("android.permission.REQUEST_INSTALL_PACKAGES");
    } catch (Throwable x) { return false; }
  }

  /** True if installing apps is allowed. */
  static boolean installs(Activity a) {
    return asksToInstall(a) && (Build.VERSION.SDK_INT < 26 || a.getPackageManager().canRequestPackageInstalls());
  }

  /** Checks the permission to install apps, and opens its settings page if it is missing. */
  static boolean mayInstall(Activity a) {
    if (!asksToInstall(a)) {
      // fallback: open the folder in the file manager
      Qaws.post("installthere", Qaws.j());
      folder(a);
      return false;
    }
    if (installs(a)) return true;
    Qaws.post("allowinstall", Qaws.j());
    try {
      a.startActivity(new Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", Uri.parse("package:" + a.getPackageName()))
          .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
    } catch (Throwable x) { Qaws.trouble("allow installing", x); }
    return false;
  }

  static void open(Activity a, String uri, String mime, String name) {
    if (!isThere(a, uri)) { Qaws.post("filegone", Qaws.j("uri", uri)); return; }
    String kind = kind(name, mime);
    if (kind.equals(APK) && !mayInstall(a)) return;
    Uri u = given(a, uri);
    Intent i = new Intent(Intent.ACTION_VIEW);
    i.setDataAndType(u, kind);
    i.setClipData(android.content.ClipData.newRawUri("", u));
    i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
    try { a.startActivity(i); return; } catch (Throwable x) { }
    // no app for this type: show all apps
    try {
      i.setDataAndType(u, "*/*");
      a.startActivity(Intent.createChooser(i, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION));
    } catch (Throwable x) { Qaws.post("noapp", Qaws.j("mime", kind)); }
  }

  /** Opens the Downloads folder: system files app first, then Android's downloads list, then the vendor's file
   *  manager. */
  static void folder(Activity a) {
    ArrayList<Intent> ways = new ArrayList<Intent>();
    String maker = (Build.MANUFACTURER + " " + Build.BRAND).toLowerCase(java.util.Locale.US);
    if (maker.contains("samsung"))
      ways.add(new Intent("samsung.myfiles.intent.action.LAUNCH_MY_FILES").putExtra("samsung.myfiles.intent.extra.START_PATH",
          Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS).getPath()));
    if (Build.VERSION.SDK_INT >= 29) {
      Uri d = android.provider.DocumentsContract.buildDocumentUri("com.android.externalstorage.documents", "primary:Download");
      ways.add(new Intent(Intent.ACTION_VIEW).setDataAndType(d, android.provider.DocumentsContract.Document.MIME_TYPE_DIR));
    }
    ways.add(new Intent(android.app.DownloadManager.ACTION_VIEW_DOWNLOADS));
    for (String p : new String[] {"com.huawei.filemanager", "com.huawei.hidisk", "com.hihonor.filemanager", "com.sec.android.app.myfiles",
        "com.mi.android.globalFileexplorer", "com.android.fileexplorer", "com.coloros.filemanager", "com.google.android.apps.nbu.files",
        "com.google.android.documentsui", "com.android.documentsui"})
      ways.add(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setPackage(p));
    for (Intent i : ways) {
      try { a.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return; } catch (Throwable x) { }
    }
    Qaws.post("nofolder", Qaws.j());
  }

  /** Thumbnail for a photo, video or APK, sent as event `thumb`. */
  static void thumb(final Context c, final String uri, final String mime, final String name) {
    looks.execute(() -> {
      try {
        String kind = kind(name, mime);
        File d = new File(c.getCacheDir(), "thumbs");
        d.mkdirs();
        File f = new File(d, Integer.toHexString(uri.hashCode()) + ".png");
        if (!f.exists()) {
          Uri u = Uri.parse(uri);
          Bitmap b = null;
          if (kind.equals(APK)) b = appIcon(c, u);
          else if (Build.VERSION.SDK_INT >= 29 && !"file".equals(u.getScheme()) && (kind.startsWith("image/") || kind.startsWith("video/")))
            b = c.getContentResolver().loadThumbnail(u, new android.util.Size(192, 192), null);
          else if (kind.startsWith("image/")) {
            android.graphics.BitmapFactory.Options o = new android.graphics.BitmapFactory.Options();
            o.inJustDecodeBounds = true;
            try (InputStream in = c.getContentResolver().openInputStream(u)) { android.graphics.BitmapFactory.decodeStream(in, null, o); }
            o.inSampleSize = Math.max(1, Math.max(o.outWidth, o.outHeight) / 192);
            o.inJustDecodeBounds = false;
            try (InputStream in = c.getContentResolver().openInputStream(u)) { b = android.graphics.BitmapFactory.decodeStream(in, null, o); }
          }
          if (b == null) { Qaws.post("thumb", Qaws.j("uri", uri, "path", "")); return; }
          FileOutputStream o = new FileOutputStream(f);
          (b.getConfig() == Bitmap.Config.HARDWARE ? b.copy(Bitmap.Config.ARGB_8888, false) : b).compress(Bitmap.CompressFormat.PNG, 100, o);
          o.close();
        }
        Qaws.post("thumb", Qaws.j("uri", uri, "path", f.getPath()));
      } catch (Throwable x) { Qaws.post("thumb", Qaws.j("uri", uri, "path", "")); }
    });
  }

  /** Photo as an icon: center crop, correct rotation, 192 px, saved to `out`. Then sends `iconmade`. */
  static void icon(final String id, final String src, final String out) {
    looks.execute(() -> {
      boolean ok = false;
      try {
        android.graphics.BitmapFactory.Options o = new android.graphics.BitmapFactory.Options();
        o.inJustDecodeBounds = true;
        android.graphics.BitmapFactory.decodeFile(src, o);
        int side = Math.min(o.outWidth, o.outHeight);
        if (side > 0) {
          o.inSampleSize = Integer.highestOneBit(Math.max(1, side / 192));
          o.inJustDecodeBounds = false;
          Bitmap b = android.graphics.BitmapFactory.decodeFile(src, o);
          int turn = 0;
          try {
            int t = new android.media.ExifInterface(src).getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION, 1);
            turn = t == 3 || t == 4 ? 180 : t == 5 || t == 6 ? 90 : t == 7 || t == 8 ? 270 : 0;
          } catch (Throwable x) { }                        // no EXIF rotation
          side = Math.min(b.getWidth(), b.getHeight());
          Bitmap n = Bitmap.createBitmap(192, 192, Bitmap.Config.ARGB_8888);
          android.graphics.Canvas c = new android.graphics.Canvas(n);
          c.translate(96, 96);
          c.rotate(turn);
          c.scale(192f / side, 192f / side);
          c.drawBitmap(b, -b.getWidth() / 2f, -b.getHeight() / 2f,
              new android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG | android.graphics.Paint.ANTI_ALIAS_FLAG));
          FileOutputStream f = new FileOutputStream(out);
          ok = n.compress(Bitmap.CompressFormat.PNG, 100, f);
          f.close();
        }
      } catch (Throwable x) { Qaws.trouble("photo", x); }
      Qaws.post("iconmade", Qaws.j("id", id, "out", out, "ok", ok));
    });
  }

  /** Icon of an APK, read through the open file descriptor because the path may not be accessible. */
  private static Bitmap appIcon(Context c, Uri u) throws Exception {
    try (ParcelFileDescriptor d = c.getContentResolver().openFileDescriptor(u, "r")) {
      String path = "file".equals(u.getScheme()) ? u.getPath() : "/proc/self/fd/" + d.getFd();
      String real = android.system.Os.readlink("/proc/self/fd/" + d.getFd());
      if (real != null && new File(real).canRead()) path = real;
      android.content.pm.PackageManager m = c.getPackageManager();
      android.content.pm.PackageInfo p = m.getPackageArchiveInfo(path, 0);
      if (p == null || p.applicationInfo == null) return null;
      p.applicationInfo.sourceDir = p.applicationInfo.publicSourceDir = path;
      android.graphics.drawable.Drawable i = p.applicationInfo.loadIcon(m);
      Bitmap b = Bitmap.createBitmap(144, 144, Bitmap.Config.ARGB_8888);
      android.graphics.Canvas k = new android.graphics.Canvas(b);
      i.setBounds(0, 0, 144, 144);
      i.draw(k);
      return b;
    }
  }

  static void share(Activity a, String uri, String mime, String name) {
    try {
      Uri u = given(a, uri);
      Intent i = new Intent(Intent.ACTION_SEND);
      i.setType(kind(name, mime));
      i.putExtra(Intent.EXTRA_STREAM, u);
      i.setClipData(android.content.ClipData.newRawUri("", u));
      i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
      a.startActivity(Intent.createChooser(i, null));
    } catch (Throwable x) { Qaws.trouble("share", x); }
  }

  /** Opens a link for another app (mailto:, tel:, market:, intent:), or its fallback URL if the app is not
   *  installed. Intents with an explicit component are never accepted. */
  static void openApp(Activity a, String url) {
    try {
      Intent i = url.startsWith("intent:") ? Intent.parseUri(url, Intent.URI_INTENT_SCHEME) : new Intent(Intent.ACTION_VIEW, Uri.parse(url));
      // The intent comes from a web page, so take only action, data and package from it. No component and no flags,
      // because a flag could give another app access to files of Qaws. Also no local URIs and not Qaws itself.
      String to = i.getPackage();
      if (Qaws.inner(i.getDataString()) || a.getPackageName().equals(to)) { Qaws.post("noapp", Qaws.j("url", url)); return; }
      i.addCategory(Intent.CATEGORY_BROWSABLE);
      i.setComponent(null);
      i.setSelector(null);
      i.setClipData(null);
      i.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
      // http link: only open an app made for it, not a browser, because that could be Qaws itself
      if (url.startsWith("http")) {
        if (Build.VERSION.SDK_INT >= 30) i.addFlags(Intent.FLAG_ACTIVITY_REQUIRE_NON_BROWSER);
        else {
          ComponentName by = i.resolveActivity(a.getPackageManager());
          if (by == null || by.getPackageName().equals(a.getPackageName())) { Qaws.post("noapp", Qaws.j("url", url)); return; }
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

  /** Opens a page in another app or browser with the system chooser, without Qaws in the list. */
  static void openElsewhere(Activity a, String url) {
    try {
      Intent c = Intent.createChooser(new Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE), null);
      c.putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, new ComponentName[] {a.getComponentName()});
      a.startActivity(c);
    } catch (Throwable x) { Qaws.post("noapp", Qaws.j("url", url)); }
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
