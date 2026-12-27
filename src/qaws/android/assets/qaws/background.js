// Qaws' background page: keeps the ads' and trackers' sites out before they are fetched, and puts
// each site's own style and script in as its page begins (registered with the engine: nothing asked
// as a page loads).
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
let on = true, put = [];
const counts = new Map();                       // (tab id -> [the page's site, how many since told])
const port = browser.runtime.connectNative("qawsBack");

const hostOf = u => { try { return new URL(u).hostname; } catch (e) { return ""; } };
async function inject(list) {
  for (const p of put) try { p.unregister(); } catch (e) { }
  put = [];
  for (const it of list) {
    // (a canvas's shadows are slow in this engine: a drawing app with many -- a map of nodes -- goes
    // from ten pictures a second to sixty without them. Told by github.com/AnnieTheEagle/gecko-performance-fix)
    if (it.flat) try {
      put.push(await browser.contentScripts.register({ matches: [`*://${it.site}/*`, `*://*.${it.site}/*`], runAt: "document_start", allFrames: true,
        js: [{ code: `for (const k of ["CanvasRenderingContext2D", "OffscreenCanvasRenderingContext2D"]) {
          const c = window.wrappedJSObject[k];
          if (c) Object.defineProperty(c.prototype, "shadowBlur", { configurable: true, enumerable: true,
            get: exportFunction(() => 0, window), set: exportFunction(() => {}, window) });
        }` }] }));
    } catch (e) { }
    const o = { matches: it.site === "*" ? ["<all_urls>"] : [`*://${it.site}/*`, `*://*.${it.site}/*`],
                runAt: "document_start", allFrames: !!it.frames || it.site === "*" };
    if (it.css) o.css = [{ code: it.css }];
    if (!it.css && !it.js) continue;
    if (it.js) { o.js = [{ code: it.js }]; o.runAt = "document_idle"; }
    try { put.push(await browser.contentScripts.register(o)); }
    catch (e) { port.postMessage({ t: "badstyle", site: it.site, why: String(e) }); }
  }
}

// What is kept out is told to the engine as rules of its own: it answers each request itself, and none
// waits for this page (a request a script must judge costs a trip to another process and back). They
// are kept in the profile: in force from the first page of the next start -- so the app says only which
// list it has (`stamp`), and is asked for the twenty thousand sites themselves when that is another one.
//   1: no request to a listed site;  2, 3: a site let be, or itself listed and gone to, has all it asks;
//   9: matches nothing: there as long as the engine still has the rules
let turn = Promise.resolve();
async function rules(m) {
  const dnr = browser.declarativeNetRequest, free = m.spared || [], list = m.on ? m.stamp : "off", let3 = free.join();
  const kept = await browser.storage.local.get(["list", "spared"]);
  const has = kept.list === list && (await dnr.getDynamicRules({ ruleIds: [9] })).length === (m.on ? 1 : 0);
  if (has && kept.spared === let3) return;
  if (!has && m.on && !m.hosts) { port.postMessage({ t: "hosts" }); return; }
  const add = [], gone = [3];
  if (!has) {
    gone.push(1, 2, 9);
    if (m.on) {
      add.push({ id: 1, priority: 1, action: { type: "block" }, condition: { requestDomains: m.hosts } });
      add.push({ id: 2, priority: 2, action: { type: "allowAllRequests" }, condition: { requestDomains: m.hosts, resourceTypes: ["main_frame"] } });
      add.push({ id: 9, priority: 1, action: { type: "block" }, condition: { requestDomains: ["qaws.invalid"] } });
    }
  }
  if (m.on && free.length) add.push({ id: 3, priority: 2, action: { type: "allowAllRequests" },
                                      condition: { requestDomains: free, resourceTypes: ["main_frame"] } });
  await dnr.updateDynamicRules({ removeRuleIds: gone, addRules: add });
  await browser.storage.local.set({ list, spared: let3 });
}

port.onMessage.addListener(m => {
  if (m.t === "block") {
    on = m.on;
    turn = turn.then(() => rules(m)).catch(e => { port.postMessage({ t: "badrules", why: String(e) }); });
  } else if (m.t === "inject") inject(m.items || []);
});

// A site's icon, whatever kind it is, as a small picture the app can show: 96 a side, "" when it is none.
const Side = 96, drawnOnes = new Map();
async function draw(m) {
  if (drawnOnes.has(m.u)) return drawnOnes.get(m.u);
  let b = m.blob;
  if (!b) {
    const r = await fetch(m.u, { credentials: "include" });
    if (!r.ok) return "";
    b = await r.blob();
  }
  if (!b.size || b.size > 3e6 || /^text\/html/i.test(b.type)) return "";
  // (some servers give a drawing another name)
  if (m.type && !/^image\//.test(b.type)) b = new Blob([b], { type: m.type });
  // (a drawing that does not say how large it is comes out any shape: told its size, from its own box)
  if (/svg/.test(b.type)) try {
    const d = new DOMParser().parseFromString(await b.text(), "image/svg+xml"), r = d.documentElement;
    if (r.nodeName !== "svg" && !r.nodeName.endsWith(":svg")) return "";
    const v = (r.getAttribute("viewBox") || "").trim().split(/[\s,]+/).map(Number);
    let w = v[2], h = v[3];
    if (!(w > 0 && h > 0)) {
      w = parseFloat(r.getAttribute("width")) || Side; h = parseFloat(r.getAttribute("height")) || Side;
      r.setAttribute("viewBox", `0 0 ${w} ${h}`);
    }
    const k = Side / Math.max(w, h);
    r.setAttribute("width", w * k); r.setAttribute("height", h * k);
    b = new Blob([new XMLSerializer().serializeToString(d)], { type: "image/svg+xml" });
  } catch (e) { }
  const at = URL.createObjectURL(b);
  try {
    const i = new Image();
    i.src = at;
    await i.decode().catch(() => new Promise((ok, no) => { if (i.complete && i.naturalWidth) ok(); else { i.onload = ok; i.onerror = no; } }));
    const w = i.naturalWidth || Side, h = i.naturalHeight || Side;
    if (w < 3 || h < 3) return "";
    const c = document.createElement("canvas");
    c.width = c.height = Side;
    const x = c.getContext("2d", { willReadFrequently: true }), k = Side / Math.max(w, h);
    x.imageSmoothingQuality = "high";
    x.drawImage(i, (Side - w * k) / 2, (Side - h * k) / 2, w * k, h * k);
    // (nothing on it: not a picture to show)
    if (!x.getImageData(0, 0, Side, Side).data.some((v, n) => n % 4 === 3 && v > 24)) return "";
    const out = c.toDataURL("image/png");
    if (m.u.length < 2000) {
      if (drawnOnes.size > 60) drawnOnes.delete(drawnOnes.keys().next().value);
      drawnOnes.set(m.u, out);
    }
    return out;
  } catch (e) { return ""; }
  finally { URL.revokeObjectURL(at); }
}
browser.runtime.onMessage.addListener(m => m.t === "draw" ? draw(m).catch(() => "") : undefined);

// (how many were kept out: counted from what failed, when it already has -- nothing waits for it)
let told = false;
function tell() {
  told = false;
  const l = [];
  // (objects, not pairs: a list of a word and a number is refused on its way to Java)
  for (const [, c] of counts) if (c[1]) { l.push({ host: c[0], n: c[1] }); c[1] = 0; }
  if (l.length) port.postMessage({ t: "kept", list: l });
}
const KeptOut = /^NS_ERROR_(ABORT|TRACKING_URI|EMAILTRACKING_URI|SOCIALTRACKING_URI|FINGERPRINTING_URI|CRYPTOMINING_URI|HARMFULADDON_URI)$/;
browser.webRequest.onErrorOccurred.addListener(d => {
  //DEBUG port.postMessage({ t: "dbg", url: d.url, error: d.error });
  // (stopped by a rule, or by the engine's own protection -- not by the page, the network or the person)
  if (!on || d.type === "main_frame" || !KeptOut.test(d.error)) return;
  const page = hostOf(d.documentUrl || d.originUrl || "");
  let c = counts.get(d.tabId);
  if (!c || c[0] !== page) counts.set(d.tabId, c = [page, 0]);
  c[1]++;
  // (together with what fails meanwhile: a question to the browser and back is the wait -- a page out of
  // sight has no timers here)
  if (!told) { told = true; browser.runtime.getPlatformInfo().then(tell, tell); }
}, { urls: ["<all_urls>"] });
browser.tabs && browser.tabs.onRemoved && browser.tabs.onRemoved.addListener(id => counts.delete(id));

// A video alone in its page, for the app's small window: the best one of all the page's frames is put
// over everything (the page's top layer, where a popover is: no parent cuts it, no leave is needed) and
// fills the page, which the app then lays out small. The frames it is in fill theirs.
const ALONE = `[data-qaws-pop] { display: block !important; visibility: visible !important; opacity: 1 !important;
  position: fixed !important; inset: 0 !important; width: 100% !important; height: 100% !important;
  min-width: 0 !important; min-height: 0 !important; max-width: none !important; max-height: none !important;
  margin: 0 !important; padding: 0 !important; border: 0 !important; border-radius: 0 !important;
  transform: none !important; translate: none !important; scale: none !important; rotate: none !important;
  clip-path: none !important; filter: none !important; transition: none !important; animation: none !important;
  object-fit: contain !important; background: #000 !important; }`;
const POPS = `(() => {
  if (window.qawsPop) return;
  const up = [];                                       // (what fills this frame)
  let best = null, id = "", key = "";
  const lone = e => {
    if (e.hasAttribute("data-qaws-pop")) return;
    const had = e.getAttribute("popover");
    e.setAttribute("popover", "manual");
    e.setAttribute("data-qaws-pop", "");
    try { e.showPopover(); }
    catch (x) { back1([e, had]); throw x; }
    up.push([e, had]);
  };
  const back1 = ([e, had]) => {
    try { e.hidePopover(); } catch (x) { }
    e.removeAttribute("data-qaws-pop");
    if (had === null) e.removeAttribute("popover"); else e.setAttribute("popover", had);
  };
  const all = root => {                                // (players of their own keep theirs in a shadow)
    const l = [...root.querySelectorAll("video")];
    for (const e of root.querySelectorAll("*")) {
      const s = e.openOrClosedShadowRoot;
      if (s) l.push(...all(s));
    }
    return l;
  };
  const told = () => { if (window !== top) parent.postMessage("qaws-pop " + key, "*"); };
  addEventListener("message", e => {                   // (a frame in this one shows it: that frame, large)
    if (!key || e.data !== "qaws-pop " + key) return;
    e.stopImmediatePropagation();
    for (const f of document.querySelectorAll("iframe, frame, embed, object"))
      if (f.contentWindow === e.source) { try { lone(f); told(); } catch (x) { } }
    key = "";
  }, true);
  window.qawsPop = {
    look(auto, k) {
      key = k;
      best = null;
      let most = 0;
      for (const v of all(document)) {
        const r = v.getBoundingClientRect(), on = !v.paused && !v.ended;
        if (v.readyState < 2 || r.width < 120 || (auto && (!on || v.muted || v.volume === 0))) continue;
        const n = r.width * r.height * (on ? 10 : 1);
        if (n > most) { most = n; best = v; }
      }
      id = best ? k + Math.random() : "";
      return [most, id];
    },
    async take(which) {
      if (!which || which !== id || !best) return null;
      if (document.fullscreenElement) await document.exitFullscreen().catch(() => 0);
      lone(best);
      const v = best;                                  // (the page took it away: the app is told)
      v.addEventListener("toggle", e => {
        if (e.newState === "closed" && v.hasAttribute("data-qaws-pop")) browser.runtime.sendMessage({ t: "unpopped" });
      });
      told();
      return [best.videoWidth, best.videoHeight];
    },
    back() { key = ""; while (up.length) back1(up.pop()); }
  };
})();`;
const everywhere = (tab, code) =>
  browser.tabs.executeScript(tab, { allFrames: true, matchAboutBlank: true, runAt: "document_start", code });
async function popIn(tab, auto) {
  await browser.tabs.insertCSS(tab, { allFrames: true, matchAboutBlank: true, cssOrigin: "user", runAt: "document_start", code: ALONE });
  const key = Math.random().toString(36).slice(2) + Date.now().toString(36);
  const l = await everywhere(tab, POPS + ` qawsPop.look(${!!auto}, "${key}")`);
  const best = l.filter(x => x && x[1]).sort((a, b) => b[0] - a[0])[0];
  if (!best) return { ok: false };
  const r = (await everywhere(tab, `qawsPop.take("${best[1]}")`)).find(x => Array.isArray(x));
  return r ? { ok: true, w: r[0], h: r[1] } : { ok: false };
}
browser.runtime.onMessage.addListener((m, from) => {
  if (m.t === "unpopped" && from.tab) { browser.tabs.sendMessage(from.tab.id, m, { frameId: 0 }); return; }
  if (m.t !== "pop" || !from.tab) return;
  if (m.on) return popIn(from.tab.id, m.auto).catch(e => ({ ok: false, why: String(e) }));
  return everywhere(from.tab.id, "window.qawsPop && qawsPop.back(); 0").then(() => ({ ok: true }), () => ({ ok: false }));
});
