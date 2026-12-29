// "Video on This Device": a key for a protected film asked for, as far as its service would be (QawsFilm.java opens
// this page out of sight, and closes it).
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
const secs = n => new Promise(ok => setTimeout(ok, n * 1000));
async function key() {
  // (as far as a film's service is asked for it: a request for one made on the device)
  const o = [{ initDataTypes: ["cenc"], videoCapabilities: [{ contentType: 'video/mp4; codecs="avc1.42E01E"', robustness: "SW_SECURE_CRYPTO" }] }];
  let at = "access";
  try {
    const a = await navigator.requestMediaKeySystemAccess("com.widevine.alpha", o);
    at = "keys";
    const k = await a.createMediaKeys(), s = k.createSession();
    at = "request";
    const pssh = Uint8Array.from(atob("AAAAMnBzc2gAAAAA7e+LqXnWSs6jyCfc1R0h7QAAABISEAAAAAAAAAAAAAAAAAAAAAA="), c => c.charCodeAt(0));
    const asked = new Promise(ok => { s.onmessage = ok; });
    await s.generateRequest("cenc", pssh);
    await asked;
    at = "";
    s.close().catch(() => 0);
    return "";
  } catch (e) { return at + ": " + (e && e.message || e); }
}
(async () => {
  const go = () => Promise.race([key(), secs(25).then(() => "late")]);
  let k = await go();
  if (k) k = await go();
  browser.runtime.sendMessage({ t: "tried", what: "key", ok: !k, why: k });
})();
