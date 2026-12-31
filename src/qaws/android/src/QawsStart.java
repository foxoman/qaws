package net.foxoman.qaws;

import android.app.ActivityManager;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;

/** Starts the engine with the app process. Content providers are created before everything else, so the engine
 *  libraries load on their own thread while the window is created. It does not provide any content.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
public final class QawsStart extends ContentProvider {
  @Override public boolean onCreate() {
    try {
      // only if the user opens the app, not when another app reads a shared file
      ActivityManager.RunningAppProcessInfo now = new ActivityManager.RunningAppProcessInfo();
      ActivityManager.getMyMemoryState(now);
      if (now.importance <= ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND) Qaws.early(getContext().getApplicationContext() == null ? getContext() : getContext().getApplicationContext());
    } catch (Throwable x) { }
    return true;
  }

  @Override public Cursor query(Uri u, String[] p, String s, String[] a, String o) { return null; }
  @Override public String getType(Uri u) { return null; }
  @Override public Uri insert(Uri u, ContentValues v) { return null; }
  @Override public int delete(Uri u, String s, String[] a) { return 0; }
  @Override public int update(Uri u, ContentValues v, String s, String[] a) { return 0; }
}
