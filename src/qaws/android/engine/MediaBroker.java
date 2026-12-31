/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at http://mozilla.org/MPL/2.0/. */

package org.mozilla.gecko.media;

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.IBinder;
import android.os.Parcel;
import android.os.RemoteException;
import android.util.ArrayMap;
import android.util.Log;
import org.mozilla.gecko.GeckoAppShell;

/**
 * Gives pages in isolated processes access to the video decoders and to Widevine. An isolated process cannot bind
 * services, so it cannot reach MediaManager. The app process binds MediaManager for it and passes the binder over
 * the existing IProcessManager connection. The page process gets the same access as a normal content process and
 * nothing more.
 *
 * <p>Added for Qaws by Sultan Al Isaiee @foxoman -- www.foxoman.net
 */
public final class MediaBroker implements ServiceConnection {
  private static final String LOGTAG = "GeckoMediaBroker";
  private static final String TOKEN = "org.mozilla.gecko.media.MediaBroker";
  private static final int GET = IBinder.FIRST_CALL_TRANSACTION + 0x515701;
  private static final int LET = IBinder.FIRST_CALL_TRANSACTION + 0x515702;
  private static final long LONGEST = 8000; // ms
  private static final MediaBroker sBroker = new MediaBroker();

  // ---- page process -----------------------------------------------------------------------------

  /** Gets MediaManager from the app process. `client` is a binder that represents this process. */
  public static IBinder get(final IBinder parent, final IBinder client) throws RemoteException {
    return ask(parent, GET, client);
  }

  public static void let(final IBinder parent, final IBinder client) throws RemoteException {
    ask(parent, LET, client);
  }

  private static IBinder ask(final IBinder parent, final int what, final IBinder client)
      throws RemoteException {
    final Parcel data = Parcel.obtain();
    final Parcel reply = Parcel.obtain();
    try {
      data.writeInterfaceToken(TOKEN);
      data.writeStrongBinder(client);
      if (!parent.transact(what, data, reply, 0)) {
        return null;
      }
      reply.readException();
      return reply.readStrongBinder();
    } finally {
      reply.recycle();
      data.recycle();
    }
  }

  // ---- app process ------------------------------------------------------------------------------

  /** Returns true if the transaction was one of these two and was handled. */
  public static boolean onTransact(final int code, final Parcel data, final Parcel reply) {
    if (code != GET && code != LET) {
      return false;
    }
    data.enforceInterface(TOKEN);
    final IBinder client = data.readStrongBinder();
    IBinder service = null;
    if (client != null) {
      if (code == GET) {
        service = sBroker.bind(client);
      } else {
        sBroker.forget(client);
      }
    }
    if (reply != null) {
      reply.writeNoException();
      reply.writeStrongBinder(service);
    }
    return true;
  }

  private final ArrayMap<IBinder, IBinder.DeathRecipient> mClients = new ArrayMap<>();
  private IBinder mService;
  private boolean mBound;

  private synchronized IBinder bind(final IBinder client) {
    if (!mClients.containsKey(client)) {
      final IBinder.DeathRecipient gone = () -> forget(client);
      try {
        client.linkToDeath(gone, 0);
      } catch (final RemoteException e) {
        return null; // already gone
      }
      mClients.put(client, gone);
    }
    if (mService != null && !mService.isBinderAlive()) {
      mService = null; // crashed: Android restarts it and calls onServiceConnected again
    }
    if (!mBound) {
      final Context app = GeckoAppShell.getApplicationContext();
      mBound =
          app.bindService(
              new Intent(app, MediaManager.class),
              this,
              Context.BIND_AUTO_CREATE | Context.BIND_IMPORTANT);
      if (!mBound) {
        app.unbindService(this);
      }
    }
    // never called on the main thread, binder calls come in on their own threads
    final long till = android.os.SystemClock.uptimeMillis() + LONGEST;
    while (mBound && mService == null) {
      final long left = till - android.os.SystemClock.uptimeMillis();
      if (left <= 0) {
        Log.e(LOGTAG, "no media service");
        break;
      }
      try {
        wait(left);
      } catch (final InterruptedException e) {
        Thread.currentThread().interrupt();
        break;
      }
    }
    return mService;
  }

  /** Unbind when there are no clients left, so the service can stop. It also stops if a client dies during
   *  playback. */
  private synchronized void forget(final IBinder client) {
    final IBinder.DeathRecipient gone = mClients.remove(client);
    if (gone == null) {
      return;
    }
    try {
      client.unlinkToDeath(gone, 0);
    } catch (final java.util.NoSuchElementException e) {
      // the client process died
    }
    if (mClients.isEmpty()) {
      unbind();
    }
  }

  private void unbind() {
    if (mBound) {
      GeckoAppShell.getApplicationContext().unbindService(this);
    }
    mBound = false;
    mService = null;
  }

  @Override
  public synchronized void onServiceConnected(final ComponentName name, final IBinder service) {
    if (mBound) {
      mService = service;
    }
    notifyAll();
  }

  @Override
  public synchronized void onServiceDisconnected(final ComponentName name) {
    mService = null;
  }

  @Override
  public synchronized void onBindingDied(final ComponentName name) {
    unbind();
    notifyAll();
  }
}
