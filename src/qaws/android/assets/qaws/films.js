// Protected films. A page may ask how the way to the screen is protected (HDCP) before it sends its best picture:
// the engine has no answer on Android, so the device's own is given here. And one that wants to play and cannot --
// its key refused, or never come -- is told to the app, which says what can be done.
// In the page itself, and in a frame that may play such films. Nothing of it runs until a page asks.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  if (window.qawsFilms) return;
  window.qawsFilms = true;
  if (!isSecureContext) return;
  const page = window.wrappedJSObject, ask = m => browser.runtime.sendMessage(m);
  const videos = () => {
    const l = [];
    const look = r => { l.push(...r.querySelectorAll("video")); for (const e of r.querySelectorAll("*")) { const s = e.openOrClosedShadowRoot; if (s) look(s); } };
    look(document);
    return l;
  };

  // ---- what the device says ----
  const num = v => { const m = /^(\d)\.(\d)$/.exec(v); return m ? +m[1] * 10 + +m[2] : 0; };
  const M = page.MediaKeys && page.MediaKeys.prototype;
  if (M) {
    const own = M.getStatusForPolicy;
    const status = function (policy) {
      const want = policy && policy.minHdcpVersion !== undefined ? num(String(policy.minHdcpVersion)) : 0, keys = this;
      return new page.Promise(exportFunction((ok, no) => {
        const engine = () => {
          if (own) own.call(keys, policy).then(ok, no);
          else no(new page.DOMException("The device does not say", "NotSupportedError"));
        };
        if (!want) { engine(); return; }
        ask({ t: "hdcp" }).then(has => {
          if (!has) engine(); else ok(has === "own" || (has !== "none" && num(has) >= want) ? "usable" : "output-restricted");
        }, engine);
      }, window));
    };
    Object.defineProperty(M, "getStatusForPolicy", { value: exportFunction(status, window), configurable: true, enumerable: true, writable: true });
  }

  // ---- one that does not start ----
  let given = false, refused = 0, said = false, waits = 0;
  const plays = v => !v.paused && !v.ended && v.readyState > 2 && v.currentTime > 0;
  const tell = why => { if (!said) { said = true; ask({ t: "nofilm", why }).catch(() => 0); } };
  const P = page.Navigator.prototype, real = P.requestMediaKeySystemAccess;
  if (real) Object.defineProperty(P, "requestMediaKeySystemAccess", { configurable: true, enumerable: true, writable: true,
    value: exportFunction(function (system, wants) {
      const r = arguments.length > 1 ? real.call(this, system, wants) : real.call(this, system);
      if (/^com\.widevine\.alpha/.test(String(system))) r.then(exportFunction(() => { given = true; }, window), exportFunction(() => {
        // (some ask for the best first, then for less: only once none of it was given for a while, with a film there)
        clearTimeout(refused);
        refused = setTimeout(() => { const l = videos(); if (!given && l.length && !l.some(plays)) tell("refused"); }, 5000);
      }, window));
      return r;
    }, window) });
  addEventListener("encrypted", () => {
    if (waits || said) return;
    let n = 0;
    waits = setInterval(() => {
      const l = videos();
      if (l.some(plays) || ++n > 60) { clearInterval(waits); waits = 0; return; }
      // (one the person has not started is not one that does not start)
      if (l.some(v => v.error) || (n > 9 && l.some(v => !v.paused && v.readyState < 3))) { clearInterval(waits); tell("still"); }
    }, 2000);
  }, true);
})();
