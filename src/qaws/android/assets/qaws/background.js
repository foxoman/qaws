// Qaws' background page: keeps the ads' and trackers' sites out before they are fetched, and puts
// each site's own style and script in as its page begins (registered with the engine: nothing asked
// as a page loads).
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
let hosts = new Set(), spared = new Set(), on = true, put = [];
const counts = new Map();                       // (tab id -> [page's site, how many])
const port = browser.runtime.connectNative("qawsBack");

const hostOf = u => { try { return new URL(u).hostname; } catch (e) { return ""; } };
function under(h, set) {
  while (h) {
    if (set.has(h)) return true;
    const i = h.indexOf(".");
    h = i < 0 ? "" : h.slice(i + 1);
  }
  return false;
}

async function inject(list) {
  for (const p of put) try { p.unregister(); } catch (e) { }
  put = [];
  for (const it of list) {
    const o = { matches: it.site === "*" ? ["<all_urls>"] : [`*://${it.site}/*`, `*://*.${it.site}/*`],
                runAt: "document_start", allFrames: !!it.frames };
    if (it.css) o.css = [{ code: it.css }];
    if (it.js) { o.js = [{ code: it.js }]; o.runAt = "document_idle"; }
    try { put.push(await browser.contentScripts.register(o)); }
    catch (e) { port.postMessage({ t: "badstyle", site: it.site, why: String(e) }); }
  }
}

port.onMessage.addListener(m => {
  if (m.t === "block") {
    on = m.on;
    if (m.hosts) hosts = new Set(m.hosts);
    spared = new Set(m.spared || []);
  } else if (m.t === "inject") inject(m.items || []);
});

let told = 0;
function tell() {
  told = 0;
  const l = [];
  for (const [id, c] of counts) if (c[2]) { l.push([c[0], c[2]]); c[2] = 0; }
  if (l.length) port.postMessage({ t: "kept", list: l });
}

browser.webRequest.onBeforeRequest.addListener(d => {
  if (d.type === "main_frame") { counts.set(d.tabId, [hostOf(d.url), 0, 0]); return {}; }
  if (!on) return {};
  const h = hostOf(d.url);
  if (!under(h, hosts)) return {};
  const page = hostOf(d.documentUrl || d.originUrl || "");
  if (page && (under(page, spared) || page === h)) return {};
  const c = counts.get(d.tabId);
  if (c) { c[1]++; c[2]++; if (!told) told = setTimeout(tell, 400); }
  return { cancel: true };
}, { urls: ["<all_urls>"] }, ["blocking"]);
browser.tabs && browser.tabs.onRemoved && browser.tabs.onRemoved.addListener(id => counts.delete(id));

// A video inside a frame of the page (a player put in it), asked full screen for the small window.
const POP = auto => `(() => {
  if (window === top) return null;
  let best = null, most = 0;
  for (const v of document.querySelectorAll("video")) {
    const r = v.getBoundingClientRect(), on = !v.paused && !v.ended;
    if (v.readyState < 2 || r.width < 120 || (${auto} && (!on || v.muted || v.volume === 0))) continue;
    const n = r.width * r.height * (on ? 10 : 1);
    if (n > most) { most = n; best = v; }
  }
  const full = n => best.requestFullscreen().catch(e => {
    if (n > 9) throw e;
    return new Promise(r => setTimeout(r, 150)).then(() => full(n + 1));
  });
  return best ? full(0).then(() => [best.videoWidth, best.videoHeight], () => null) : null;
})()`;
browser.runtime.onMessage.addListener((m, from) => {
  if (m.t !== "pop" || !from.tab) return;
  return browser.tabs.executeScript(from.tab.id, { allFrames: true, code: POP(!!m.auto) }).then(l => {
    const r = l.find(x => Array.isArray(x));
    return r ? { ok: true, w: r[0], h: r[1] } : { ok: false };
  });
});
