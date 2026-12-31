package net.foxoman.qaws;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import java.util.ArrayList;

/** Voice input for the command bar with the device's speech recognizer. It only listens after a tap on the button.
 *
 *  Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net */
final class QawsVoice {
  private QawsVoice() { }

  static SpeechRecognizer now;

  static boolean here(Context c) {
    try { return SpeechRecognizer.isRecognitionAvailable(c); } catch (Throwable x) { return false; }
  }

  static void stop() {
    SpeechRecognizer r = now;
    now = null;
    if (r != null) try { r.cancel(); r.destroy(); } catch (Throwable x) { }
  }

  static String best(Bundle b) {
    ArrayList<String> l = b == null ? null : b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
    return l == null || l.isEmpty() || l.get(0) == null ? "" : l.get(0);
  }

  static void listen(Activity a, String lang) {
    stop();
    final SpeechRecognizer r = SpeechRecognizer.createSpeechRecognizer(a);
    now = r;
    r.setRecognitionListener(new RecognitionListener() {
      public void onReadyForSpeech(Bundle b) { }
      public void onBeginningOfSpeech() { }
      public void onRmsChanged(float v) { }
      public void onBufferReceived(byte[] b) { }
      public void onEndOfSpeech() { }
      public void onEvent(int t, Bundle b) { }
      public void onPartialResults(Bundle b) { if (now == r && best(b).length() > 0) Qaws.post("heard", Qaws.j("text", best(b))); }
      public void onResults(Bundle b) { if (now == r) { Qaws.post("heard", Qaws.j("text", best(b), "end", true)); stop(); } }
      public void onError(int why) { if (now == r) { Qaws.post("heard", Qaws.j("text", "", "end", true, "why", String.valueOf(why))); stop(); } }
    });
    Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_WEB_SEARCH)
        .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, a.getPackageName());
    if (lang.length() > 0) i.putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang);
    r.startListening(i);
  }
}
