package net.foxoman.qaws;

import android.app.Activity;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.Arrays;

/** Downloads an update and opens the Android installer. The download can resume. The file must match the checksum
 *  of the release and must have the same signing key as the installed app. Android checks the key too, but its
 *  error message is not clear. Event `renew` with a state: going, ready, failed, stopped.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsRenew {
  static volatile boolean off;
  static volatile boolean busy;

  static void tell(String state, long got, long size, String why, String path) {
    Qaws.post("renew", Qaws.j("state", state, "got", got, "size", size, "why", why, "path", path));
  }

  static File place(Context c) {
    File d = new File(c.getFilesDir(), "renew");
    d.mkdirs();
    return new File(d, "qaws.apk");
  }

  static void stop() { off = true; }

  static String sum(File f) throws Exception {
    MessageDigest m = MessageDigest.getInstance("SHA-256");
    try (FileInputStream in = new FileInputStream(f)) {
      byte[] b = new byte[1 << 17];
      int k;
      while ((k = in.read(b)) > 0) m.update(b, 0, k);
    }
    StringBuilder s = new StringBuilder();
    for (byte x : m.digest()) s.append(String.format("%02x", x & 255));
    return s.toString();
  }

  static void get(final Context a, final String url, final String sum, final long size) {
    if (busy) return;
    busy = true;
    off = false;
    final Context c = a.getApplicationContext();
    new Thread(new Runnable() { public void run() {
      long got = 0;
      try {
        File f = place(c), part = new File(f.getPath() + "." + sum.substring(0, 12));
        // delete files of other versions
        File[] old = f.getParentFile().listFiles();
        if (old != null) for (File o : old) if (!o.equals(part) && !o.equals(f)) o.delete();
        if (f.exists() && sum(f).equals(sum)) { tell("ready", size, size, "", f.getPath()); return; }
        f.delete();
        got = part.exists() ? part.length() : 0;
        if (size > 0 && got > size) { part.delete(); got = 0; }
        if (size <= 0 || got < size) {
          HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
          h.setConnectTimeout(20000);
          h.setReadTimeout(60000);
          h.setInstanceFollowRedirects(true);
          if (got > 0) h.setRequestProperty("Range", "bytes=" + got + "-");
          int code = h.getResponseCode();
          if (code != 200 && code != 206) throw new Exception("server error " + code);
          if (code == 200) got = 0;
          long said = 0;
          try (InputStream in = h.getInputStream(); FileOutputStream o = new FileOutputStream(part, code == 206)) {
            byte[] b = new byte[1 << 17];
            int k;
            while ((k = in.read(b)) > 0) {
              o.write(b, 0, k);
              got += k;
              if (size > 0 && got > size) { part.delete(); throw new Exception("damaged"); }
              long now = System.currentTimeMillis();
              if (now - said > 200) { said = now; tell("going", got, size, "", ""); }
              if (off) { tell("stopped", got, size, "", ""); return; }
            }
          }
        }
        if (!sum(part).equals(sum)) { part.delete(); throw new Exception("damaged"); }
        if (!part.renameTo(f)) throw new Exception("could not save the file");
        String why = other(c, f);
        if (why.length() > 0) { f.delete(); throw new Exception(why); }
        tell("ready", got, size, "", f.getPath());
      } catch (Throwable x) {
        tell("failed", got, size, x.getMessage() == null ? String.valueOf(x) : x.getMessage(), "");
      } finally { busy = false; }
    }}).start();
  }

  static Signature[] signers(PackageInfo p) {
    if (p == null) return null;
    if (Build.VERSION.SDK_INT >= 28) return p.signingInfo == null ? null : p.signingInfo.getApkContentsSigners();
    return p.signatures;
  }

  /** Reason why APK `f` is not a valid update (empty = valid). */
  static String other(Context c, File f) throws Exception {
    PackageManager m = c.getPackageManager();
    int what = Build.VERSION.SDK_INT >= 28 ? PackageManager.GET_SIGNING_CERTIFICATES : PackageManager.GET_SIGNATURES;
    PackageInfo n = m.getPackageArchiveInfo(f.getPath(), what);
    if (n == null || !c.getPackageName().equals(n.packageName)) return "damaged";
    // no downgrade, it could bring back fixed security problems
    PackageInfo mine = m.getPackageInfo(c.getPackageName(), 0);
    if ((Build.VERSION.SDK_INT >= 28 ? n.getLongVersionCode() : n.versionCode) <= (Build.VERSION.SDK_INT >= 28 ? mine.getLongVersionCode() : mine.versionCode)) return "older";
    Signature[] x = signers(n), y = signers(m.getPackageInfo(c.getPackageName(), what));
    // some Android versions cannot read the signature of an APK file, there the installer checks it
    if (x == null || x.length == 0 || y == null) return "";
    return Arrays.equals(x, y) ? "" : "otherkey";
  }

  static void install(Activity a, String path) {
    if (!QawsFiles.mayInstall(a)) return;
    try {
      Uri u = new Uri.Builder().scheme("content").authority(a.getPackageName() + ".files").path(path).build();
      Intent i = new Intent(Intent.ACTION_VIEW);
      i.setDataAndType(u, QawsFiles.APK);
      i.setClipData(ClipData.newRawUri("", u));
      i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
      a.startActivity(i);
      tell("asked", 0, 0, "", path);
    } catch (Throwable x) { tell("failed", 0, 0, String.valueOf(x), ""); }
  }
}
