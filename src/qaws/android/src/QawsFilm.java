package net.foxoman.qaws;

import android.hardware.display.DisplayManager;
import android.media.MediaCodecInfo;
import android.media.MediaCodecList;
import android.media.MediaDrm;
import android.os.Build;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoSession;

/** Video support of the device: decoders, Widevine and HDCP. Pages can ask for the HDCP level, and the engine has
 *  no answer for that on Android.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsFilm {
  private QawsFilm() { }
  static final UUID WIDEVINE = new UUID(0xEDEF8BA979D64ACEL, 0xA3C827DCD51D21EDL);
  // the call goes to another process and can take a second, so never on the UI thread
  private static final ExecutorService asks = Executors.newSingleThreadExecutor();

  static void let(MediaDrm m) {
    if (m == null) return;
    if (Build.VERSION.SDK_INT >= 28) m.close(); else m.release();
  }

  /** HDCP state. "own" = internal screen only, "none" = an external screen without protection, else the lowest
   *  version in the chain. Empty = unknown. Some devices with software DRM report "not protected" with nothing
   *  connected, that also counts as unknown. */
  static String hdcp(MediaDrm m) {
    if (Build.VERSION.SDK_INT < 28) return "";
    switch (m.getConnectedHdcpLevel()) {
      case MediaDrm.HDCP_NO_DIGITAL_OUTPUT: return "own";
      case MediaDrm.HDCP_NONE: {
        DisplayManager d = (DisplayManager) Qaws.app.getSystemService(android.content.Context.DISPLAY_SERVICE);
        return d.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION).length > 0 ? "none" : "";
      }
      case MediaDrm.HDCP_V1: return "1.4";                    // version 1.x, the exact one is not reported
      case MediaDrm.HDCP_V2: return "2.0";
      case MediaDrm.HDCP_V2_1: return "2.1";
      case MediaDrm.HDCP_V2_2: return "2.2";
      case MediaDrm.HDCP_V2_3: return "2.3";
      default: return "";
    }
  }

  /** Answers a page request that was forwarded by the background script, by its id. */
  static void answer(final int n) {
    asks.execute(() -> {
      String has = "";
      MediaDrm m = null;
      try { m = new MediaDrm(WIDEVINE); has = hdcp(m); } catch (Throwable x) { } finally { try { let(m); } catch (Throwable x) { } }
      final String h = has;
      Qaws.ui.post(() -> Qaws.tellBack(Qaws.j("t", "hdcp", "n", n, "has", h).toString()));
    });
  }

  // ---- DRM key test ----
  private static GeckoSession tries;

  /** The engine asks for permission per page, so load a hidden page of the app to request a key. */
  static void tryKey() {
    if (tries != null || Qaws.runtime == null || Qaws.own == null || Qaws.own.metaData == null) return;
    final GeckoSession s = tries = new GeckoSession();
    s.setPermissionDelegate(new GeckoSession.PermissionDelegate() {
      @Override public GeckoResult<Integer> onContentPermissionRequest(GeckoSession g, ContentPermission p) {
        return GeckoResult.fromValue(p.permission == PERMISSION_MEDIA_KEY_SYSTEM_ACCESS ? ContentPermission.VALUE_ALLOW : ContentPermission.VALUE_DENY);
      }
    });
    s.open(Qaws.runtime);
    s.loadUri(Qaws.own.metaData.baseUrl + "try.html");
    Qaws.ui.postDelayed(() -> { if (tries == s) tried(); }, 70000);
  }

  static void tried() {
    if (tries == null) return;
    tries.setPermissionDelegate(null);
    tries.close();
    tries = null;
  }

  private static boolean onChip(MediaCodecInfo i) {
    if (Build.VERSION.SDK_INT >= 29) return i.isHardwareAccelerated();
    String n = i.getName().toLowerCase(java.util.Locale.ROOT);
    return !n.startsWith("omx.google.") && !n.startsWith("c2.android.") && !n.contains(".sw.");
  }

  /** Data for "Video on This Device", the app draws it. */
  static void look() {
    asks.execute(() -> {
      JSONArray l = new JSONArray();
      try {
        MediaCodecInfo[] all = new MediaCodecList(MediaCodecList.REGULAR_CODECS).getCodecInfos();
        for (String[] k : new String[][] {{"H.264", "video/avc"}, {"H.265", "video/hevc"}, {"VP9", "video/x-vnd.on2.vp9"}, {"AV1", "video/av01"}}) {
          int has = 0;
          for (MediaCodecInfo i : all) if (!i.isEncoder())
            for (String t : i.getSupportedTypes()) if (t.equalsIgnoreCase(k[1])) has = Math.max(has, onChip(i) ? 2 : 1);
          l.put(Qaws.j("name", k[0], "has", has));
        }
      } catch (Throwable x) { Qaws.trouble("decoders", x); }
      String version = "", level = "", way = "";
      MediaDrm m = null;
      try {
        m = new MediaDrm(WIDEVINE);
        version = m.getPropertyString(MediaDrm.PROPERTY_VERSION);
        level = m.getPropertyString("securityLevel");
        way = hdcp(m);
      } catch (Throwable x) { } finally { try { let(m); } catch (Throwable x) { } }
      Qaws.post("filmdevice", Qaws.j("codecs", l, "version", version, "level", level, "hdcp", way));
    });
  }
}
