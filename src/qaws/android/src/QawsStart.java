package net.foxoman.qaws;

import android.app.ActivityManager;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;

/** Begins the engine as the app's process begins -- Android makes a process's providers before anything
 *  else of it --: Firefox's libraries load on their own thread while the window is made, and the first page
 *  asks the network sooner. It provides nothing.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
public final class QawsStart extends ContentProvider {
  @Override public boolean onCreate() {
    try {
      // (only for someone who opens Qaws: not when another app reads a file it was given)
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
