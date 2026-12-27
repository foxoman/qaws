package net.foxoman.qaws;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.IBinder;

/** What holds Qaws awake while it is not on the screen: a page's sound that plays on, a download on its way --
 *  and nothing else. Android shows its line in the notifications for as long.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
public final class QawsService extends Service {
  static final int ID = 7301;
  static String kind = "", text = "";
  static int far = -1;
  static boolean on;

  /** away (kind, words, how far in a hundred): "media", "download", or "" for no more. */
  static void set(Context c, String k, String words, int percent) {
    boolean other = !k.equals(kind);
    kind = k;
    text = words;
    far = percent;
    Intent i = new Intent(c, QawsService.class);
    try {
      if (k.length() == 0) { on = false; c.stopService(i); }
      else if (!on || other) {
        on = true;
        if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i); else c.startService(i);
      } else ((NotificationManager) c.getSystemService(NOTIFICATION_SERVICE)).notify(ID, note(c));
    } catch (Throwable x) { on = false; }              // (asked for with the app away already: not allowed, and no harm)
  }

  static Notification note(Context c) {
    NotificationManager m = (NotificationManager) c.getSystemService(NOTIFICATION_SERVICE);
    if (Build.VERSION.SDK_INT >= 26 && m.getNotificationChannel("away") == null) {
      NotificationChannel h = new NotificationChannel("away", "Qaws", NotificationManager.IMPORTANCE_LOW);
      h.setShowBadge(false);
      m.createNotificationChannel(h);
    }
    Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, "away") : new Notification.Builder(c);
    int icon = 0;
    try { icon = (Integer) Class.forName("org.retro.RetroSystem").getDeclaredMethod("smallIcon", Context.class).invoke(null, c); } catch (Throwable x) { }
    if (icon == 0) icon = kind.equals("download") ? android.R.drawable.stat_sys_download : android.R.drawable.ic_media_play;
    b.setSmallIcon(icon).setContentTitle("Qaws").setContentText(text).setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false);
    if (kind.equals("download") && far >= 0) b.setProgress(100, Math.min(100, far), false);
    Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
    if (open != null) b.setContentIntent(PendingIntent.getActivity(c, ID, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
    return b.build();
  }

  @Override public int onStartCommand(Intent i, int flags, int id) {
    try {
      Notification n = note(this);
      // (2: media playback, 1: files on their way)
      if (Build.VERSION.SDK_INT >= 29) startForeground(ID, n, kind.equals("download") ? 1 : 2); else startForeground(ID, n);
      if (!on) stopSelf();
    } catch (Throwable x) { stopSelf(); }
    return START_NOT_STICKY;
  }

  /** (Android 15 on: a download may hold it six hours a day) */
  public void onTimeout(int id, int type) { on = false; stopSelf(); }

  @Override public IBinder onBind(Intent i) { return null; }
}
