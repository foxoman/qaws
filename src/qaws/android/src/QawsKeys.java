package net.foxoman.qaws;

import android.view.View;
import android.view.inputmethod.CursorAnchorInfo;
import android.view.inputmethod.ExtractedText;
import android.view.inputmethod.ExtractedTextRequest;

import org.mozilla.geckoview.GeckoSession;

/** Keyboard requests of the engine. When a page loses the focus, the engine hides the keyboard of the whole window. This
 *  often comes after the address bar has opened it, and the keyboard was gone again. So it is ignored while the app's
 *  own text view has the focus. Everything else goes to the default delegate.
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsKeys implements GeckoSession.TextInputDelegate {
  private final GeckoSession.TextInputDelegate own;

  private QawsKeys(GeckoSession.TextInputDelegate own) { this.own = own; }

  static void watch(GeckoSession s) {
    GeckoSession.TextInputDelegate d = s.getTextInput().getDelegate();
    if (!(d instanceof QawsKeys)) s.getTextInput().setDelegate(new QawsKeys(d));
  }

  @Override public void hideSoftInput(GeckoSession s) {
    View v = s.getTextInput().getView();
    View f = v == null ? null : v.getRootView().findFocus();
    if (f instanceof org.retro.RetroInput) return;
    own.hideSoftInput(s);
  }

  @Override public void showSoftInput(GeckoSession s) { own.showSoftInput(s); }
  @Override public void restartInput(GeckoSession s, int why) { own.restartInput(s, why); }
  @Override public void updateSelection(GeckoSession s, int a, int b, int c, int d) { own.updateSelection(s, a, b, c, d); }
  @Override public void updateExtractedText(GeckoSession s, ExtractedTextRequest r, ExtractedText t) { own.updateExtractedText(s, r, t); }
  @Override public void updateCursorAnchorInfo(GeckoSession s, CursorAnchorInfo i) { own.updateCursorAnchorInfo(s, i); }
}
