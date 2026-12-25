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
