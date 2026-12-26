package net.foxoman.qaws;

import java.io.File;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.GeckoSessionSettings;
import org.mozilla.geckoview.MediaSession;
import org.mozilla.geckoview.PictureInPictureController;

/** What a page plays: told to the app (its title, its picture, where it is), which shows it in the
 *  sidebar and in the system's own media controls; and its video in a small window of its own.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsMedia {
  private QawsMedia() { }

  static String s(String x) { return x == null ? "" : x; }

  static MediaSession.Delegate of(final Qaws.Tab t) {
    return new MediaSession.Delegate() {
      @Override public void onActivated(GeckoSession g, MediaSession m) { t.media = m; }
      @Override public void onDeactivated(GeckoSession g, MediaSession m) { t.media = null; Qaws.post("media", Qaws.j("k", t.key, "off", true)); }
      @Override public void onMetadata(GeckoSession g, MediaSession m, MediaSession.Metadata d) {
        Qaws.post("media", Qaws.j("k", t.key, "title", s(d.title), "artist", s(d.artist), "album", s(d.album)));
        if (d.artwork != null) {
          final String path = new File(Qaws.app.getCacheDir(), "art-" + t.key + "-" + System.currentTimeMillis() + ".png").getAbsolutePath();
          d.artwork.getBitmap(320).accept(b -> { QawsFiles.png(b, path); Qaws.post("media", Qaws.j("k", t.key, "art", path)); }, x -> { });
        }
      }
      @Override public void onFeatures(GeckoSession g, MediaSession m, long f) {
        Qaws.post("media", Qaws.j("k", t.key, "next", (f & MediaSession.Feature.NEXT_TRACK) != 0,
            "prev", (f & MediaSession.Feature.PREVIOUS_TRACK) != 0, "seek", (f & MediaSession.Feature.SEEK_TO) != 0));
      }
      @Override public void onPlay(GeckoSession g, MediaSession m) { t.media = m; Qaws.post("media", Qaws.j("k", t.key, "on", true)); }
      @Override public void onPause(GeckoSession g, MediaSession m) { Qaws.post("media", Qaws.j("k", t.key, "on", false)); }
      @Override public void onStop(GeckoSession g, MediaSession m) { Qaws.post("media", Qaws.j("k", t.key, "on", false)); }
      @Override public void onPositionState(GeckoSession g, MediaSession m, MediaSession.PositionState p) {
        Qaws.post("media", Qaws.j("k", t.key, "at", p.position, "of", p.duration));
      }
      @Override public void onFullscreen(GeckoSession g, MediaSession m, boolean on, MediaSession.ElementMetadata e) {
        Qaws.post("video", Qaws.j("k", t.key, "full", on, "w", e == null ? 0 : e.width, "h", e == null ? 0 : e.height));
      }
    };
  }

  static void command(Qaws.Tab t, String what, String arg) {
    MediaSession m = t.media;
    if (m == null) { Qaws.tell(t, Qaws.j("t", "film", "do", what, "to", arg)); return; }
    if (what.equals("play")) m.play();
    else if (what.equals("pause")) m.pause();
    else if (what.equals("stop")) m.stop();
    else if (what.equals("next")) m.nextTrack();
    else if (what.equals("prev")) m.previousTrack();
    else if (what.equals("seek")) m.seekTo(Double.parseDouble(arg), false);
    else if (what.equals("mute")) m.muteAudio(arg.equals("1"));
  }
}
