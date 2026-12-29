// Qaws' background page: keeps the ads' and trackers' sites out before they are fetched, and puts
// each site's own style and script in as its page begins (registered with the engine: nothing asked
// as a page loads).
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
let on = true, put = [];
const counts = new Map();                       // (tab id -> [the page's site, how many since told])
const port = browser.runtime.connectNative("qawsBack");
const secs = n => new Promise(ok => setTimeout(ok, n * 1000));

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

// What the person set, for each page from its first moment: whether a light one is made dark (dark.js), whether
// its own search is looked for. The pages open now are told, too.
let set = null, early = [];
async function settle(m) {
  const was = set;
  set = m;
  for (const e of early) try { e.unregister(); } catch (x) { }
  early = [];
  const reg = o => browser.contentScripts.register(Object.assign({ matches: ["<all_urls>"], runAt: "document_start" }, o)).then(e => early.push(e), () => 0);
  await reg({ js: [{ code: "window.qawsSet = " + JSON.stringify(m) + ";" }] });
  if (m.dark) await reg({ allFrames: true, matchAboutBlank: false, js: [{ code: "window.qawsLight = " + JSON.stringify(m.light || []) + ";" }, { file: "dark.js" }] });
  const tabs = await browser.tabs.query({}).catch(() => []);
  const same = was && was.dark === m.dark && String(was.light) === String(m.light);
  for (const t of tabs) {
    browser.tabs.sendMessage(t.id, m, { frameId: 0 }).catch(() => 0);
    if (same) continue;
    const go = code => browser.tabs.executeScript(t.id, Object.assign({ allFrames: true, runAt: "document_start" }, code)).catch(() => 0);
    await go({ code: "window.qawsLight = " + JSON.stringify(m.light || []) + "; window.qawsDark && qawsDark.off(); " + (m.dark ? "delete window.qawsDark;" : "") + " 0" });
    if (m.dark) go({ file: "dark.js" });
  }
}

// What is kept out is told to the engine as rules of its own: it answers each request itself, and none
// waits for this page (a request a script must judge costs a trip to another process and back). They
// are kept in the profile: in force from the first page of the next start -- so the app says only which
// list it has (`stamp`), and is asked for the twenty thousand sites themselves when that is another one.
//   1: no request to a listed site;  3: a site let be has all it asks;  4, till the engine ends: so has a listed
//   one that is itself gone to (the app says which);  9: matches nothing: there as long as the engine has the rules
const Form = "/2", Nine = { id: 9, priority: 1, action: { type: "block" }, condition: { requestDomains: ["qaws.invalid"] } };
let turn = Promise.resolve();
async function rules(m) {
  const dnr = browser.declarativeNetRequest, free = m.spared || [], list = (m.on ? m.stamp : "off") + Form, let3 = free.join();
  const kept = await browser.storage.local.get(["list", "spared"]);
  const has = kept.list === list && (await dnr.getDynamicRules({ ruleIds: [9] })).length === (m.on ? 1 : 0);
  if (has && kept.spared === let3) { port.postMessage({ t: "ruled" }); return; }
  if (!has && m.on && !m.hosts) { port.postMessage({ t: "hosts" }); return; }
  const add = [], gone = [3];
  if (!has) {
    gone.push(1, 2, 9);
    if (m.on) {
      add.push({ id: 1, priority: 1, action: { type: "block" }, condition: { requestDomains: m.hosts } });
      add.push(Nine);
    }
  }
  if (m.on && free.length) add.push({ id: 3, priority: 2, action: { type: "allowAllRequests" },
                                      condition: { requestDomains: free, resourceTypes: ["main_frame"] } });
  await dnr.updateDynamicRules({ removeRuleIds: gone, addRules: add });
  await browser.storage.local.set({ list, spared: let3 });
  port.postMessage({ t: "ruled" });
}

// The engine keeps its rules made ready for the next start, marked in its settings. The mark goes with each new
// version of Qaws, and does not come back by itself: the twenty thousand sites are then read and judged anew at
// every start, before the first page. A rule set again, once the start is over, brings the mark back.
async function mark() {
  const dnr = browser.declarativeNetRequest;
  if ((await dnr.getDynamicRules({ ruleIds: [9] })).length) await dnr.updateDynamicRules({ removeRuleIds: [9], addRules: [Nine] });
}
const goneTo = hosts => browser.declarativeNetRequest.updateSessionRules({ removeRuleIds: [4], addRules: hosts.length ?
  [{ id: 4, priority: 2, action: { type: "allowAllRequests" }, condition: { requestDomains: hosts, resourceTypes: ["main_frame"] } }] : [] });

// Sites told that this is another browser. The line that says so is the engine's, for each tab. Here: what their
// scripts find of it (names.js, among the page's own; kept in the profile, so that it is there for the first page
// too, and taken out when no site is told another name), and the headers in which Chrome says it once more.
const Kinds = ["main_frame", "sub_frame", "stylesheet", "script", "image", "font", "object", "xmlhttprequest", "ping", "media", "websocket", "other"];
async function names(m) {
  const want = m.list.some(n => !n.own), has = (await browser.scripting.getRegisteredContentScripts({ ids: ["names"] })).length > 0;
  if (want && !has) await browser.scripting.registerContentScripts([{ id: "names", js: ["names.js"], matches: ["<all_urls>"], allFrames: true,
    matchOriginAsFallback: false, runAt: "document_start", world: "MAIN", persistAcrossSessions: true }]);
  if (!want && has) await browser.scripting.unregisterContentScripts({ ids: ["names"] });
  const dnr = browser.declarativeNetRequest, add = [], sites = m.list.filter(n => n.site).map(n => n.site);
  const gone = (await dnr.getSessionRules()).map(r => r.id).filter(i => i >= 20);
  for (const n of m.list) if (n.hints) {
    const action = { type: "modifyHeaders", requestHeaders: Object.entries(n.hints).map(([header, value]) => ({ header, operation: "set", value })) };
    const rule = condition => add.push({ id: 20 + add.length, priority: 9, action, condition: Object.assign({ resourceTypes: Kinds }, condition) });
    // (a part of a site told another name than the whole of it: that part is left out of the whole's)
    const but = sites.filter(s => s !== n.site && (!n.site || s.endsWith("." + n.site)));
    if (n.site) for (const [is, not] of [["requestDomains", "excludedRequestDomains"], ["initiatorDomains", "excludedInitiatorDomains"]])
      rule(Object.assign({ [is]: [n.site] }, but.length ? { [not]: but } : {}));
    else rule(but.length ? { excludedRequestDomains: but, excludedInitiatorDomains: but } : {});
  }
  if (gone.length || add.length) await dnr.updateSessionRules({ removeRuleIds: gone, addRules: add });
}

port.onMessage.addListener(m => {
  if (m.t === "names") turn = turn.then(() => names(m)).catch(e => { port.postMessage({ t: "badrules", why: String(e) }); }).then(() => port.postMessage({ t: "named" }));
  else if (m.t === "block") {
    on = m.on;
    turn = turn.then(() => rules(m)).catch(e => { port.postMessage({ t: "badrules", why: String(e) }); });
  } else if (m.t === "mark") turn = turn.then(mark).catch(() => 0);
  else if (m.t === "visit") goneTo(m.hosts || []).catch(e => { port.postMessage({ t: "badrules", why: String(e) }); });
  else if (m.t === "inject") inject(m.items || []);
  else if (m.t === "set") settle(m);
});

// How the way to the screen is protected, for a page that asks (films.js): the device's answer, by the app.
let hdcpAsked = 0;
const hdcpWaits = new Map();
const hdcp = () => new Promise(ok => { hdcpWaits.set(++hdcpAsked, ok); port.postMessage({ t: "hdcp", n: hdcpAsked }); });

// "Video on This Device": a film of a blink is really decoded here -- twice where it fails: the first after a start
// waits for the engine's own process for them. (A key for a protected one is asked for in try.html, a page of its
// own: the engine asks the app whether a page may, and it cannot for this one.)
const Clip = "data:video/mp4;base64,AAAAIGZ0eXBpc29tAAACAGlzb21pc28yYXZjMW1wNDEAAAMNbW9vdgAAAGxtdmhkAAAAAAAAAAAAAAAAAAAD6AAAAZAAAQAAAQAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAjd0cmFrAAAAXHRraGQAAAADAAAAAAAAAAAAAAABAAAAAAAAAZAAAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAABAAAAAAEAAAABAAAAAAAAkZWR0cwAAABxlbHN0AAAAAAAAAAEAAAGQAAAAAAABAAAAAAGvbWRpYQAAACBtZGhkAAAAAAAAAAAAAAAAAAAoAAAAEABVxAAAAAAALWhkbHIAAAAAAAAAAHZpZGUAAAAAAAAAAAAAAABWaWRlb0hhbmRsZXIAAAABWm1pbmYAAAAUdm1oZAAAAAEAAAAAAAAAAAAAACRkaW5mAAAAHGRyZWYAAAAAAAAAAQAAAAx1cmwgAAAAAQAAARpzdGJsAAAAtnN0c2QAAAAAAAAAAQAAAKZhdmMxAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAEAAQABIAAAASAAAAAAAAAABFUxhdmM2MC4zMS4xMDIgbGlieDI2NAAAAAAAAAAAAAAAGP//AAAALGF2Y0MBQsAe/+EAFWdCwB7cQmwEQAAAAwBAAAAFA8WL4AEABGjOPIAAAAAQcGFzcAAAAAEAAAABAAAAFGJ0cnQAAAAAAAAMMAAADDAAAAAYc3R0cwAAAAAAAAABAAAABAAABAAAAAAcc3RzYwAAAAAAAAABAAAAAQAAAAQAAAABAAAAFHN0c3oAAAAAAAAAJwAAAAQAAAAUc3RjbwAAAAAAAAABAAADPQAAAGJ1ZHRhAAAAWm1ldGEAAAAAAAAAIWhkbHIAAAAAAAAAAG1kaXJhcHBsAAAAAAAAAAAAAAAALWlsc3QAAAAlqXRvbwAAAB1kYXRhAAAAAQAAAABMYXZmNjAuMTYuMTAxAAAACGZyZWUAAACkbWRhdAAAACNliIQFf///BFFAAEPvxwABRYjgACTPJycnXXXXXXXXXXXXgAAAACNliIIBr///wRRQABHf8cAAX7I4AAo2ycnJ1111111111114AAAACNliIQGv///BFFAAEd/xwABfsjgACjbJycnXXXXXXXXXXXXgAAAACNliIIBr///wRRQABHf8cAAX7I4AAo2ycnJ1111111111114A==";
async function clip() {
  const v = document.createElement("video");
  v.muted = true;
  v.preload = "auto";
  const r = await Promise.race([secs(15).then(() => "late"), new Promise(ok => {
    v.onloadeddata = () => ok("");
    v.onerror = () => ok(v.error ? v.error.message || "error " + v.error.code : "error");
    v.src = Clip;
  })]);
  v.removeAttribute("src");
  v.load();
  return r;
}
async function tryFilms() {
  let film = await clip();
  if (film) film = await clip();
  port.postMessage({ t: "tried", what: "film", ok: !film, why: film });
}
port.onMessage.addListener(m => {
  if (m.t === "hdcp") { const f = hdcpWaits.get(m.n); hdcpWaits.delete(m.n); if (f) f(m.has); }
  else if (m.t === "try") tryFilms();
});
browser.runtime.onMessage.addListener((m, from) => {
  if (m.t === "hdcp") return Promise.race([hdcp(), secs(8).then(() => "")]);
  if (m.t === "tried") { port.postMessage(m); return; }
  if (!from.tab) return;
  // (a frame that may play protected films is there: what the page has, for it too)
  if (m.t === "films") browser.tabs.executeScript(from.tab.id, { file: "films.js", allFrames: true, matchAboutBlank: true, runAt: "document_start" }).catch(() => 0);
  else if (m.t === "nofilm") browser.tabs.sendMessage(from.tab.id, m, { frameId: 0 }).catch(() => 0);
});

// A site's icon, whatever kind it is, as a small picture the app can show: 96 a side, "" when it is none (`m.side`:
// a larger one, for the device's home screen).
const drawnOnes = new Map();
async function draw(m) {
  const Side = m.side || 96, name = Side + " " + m.u;
  if (drawnOnes.has(name)) return drawnOnes.get(name);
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
      drawnOnes.set(name, out);
    }
    return out;
  } catch (e) { return ""; }
  finally { URL.revokeObjectURL(at); }
}
browser.runtime.onMessage.addListener(m => m.t === "draw" ? draw(m).catch(() => "") : undefined);

// A site's own search, from the file it describes it in (OpenSearch).
async function searches(u) {
  const r = await fetch(u, { credentials: "omit" });
  if (!r.ok) return null;
  const d = new DOMParser().parseFromString(await r.text(), "text/xml");
  for (const e of d.getElementsByTagName("*")) {
    if (e.localName !== "Url" || !/^text\/html$/i.test(e.getAttribute("type") || "") || /post/i.test(e.getAttribute("method") || "")) continue;
    let t = e.getAttribute("template") || "";
    const p = [...e.children].filter(x => x.localName === "Param").map(x => x.getAttribute("name") + "=" + x.getAttribute("value"));
    if (p.length) t += (t.includes("?") ? "&" : "?") + p.join("&");
    t = t.replace(/\{searchTerms\??\}/g, "%s").replace(/\{(?:inputEncoding|outputEncoding)\??\}/g, "UTF-8").replace(/\{[^}]*\?\}/g, "").replace(/\{(?:startPage|startIndex)\}/g, "1").replace(/\{[^}]*\}/g, "");
    if (!t.includes("%s")) continue;
    const n = [...d.getElementsByTagName("*")].find(x => x.localName === "ShortName");
    return { name: n ? n.textContent.trim() : "", url: new URL(t.replace("%s", "QAWSWORDS"), u).href.replace("QAWSWORDS", "%s") };
  }
  return null;
}

// The film in a page, whichever of its frames has it: how it stands, how fast it goes, its subtitles.
const FILM = (what, to) => `(() => {
  const all = [];
  const look = r => { all.push(...r.querySelectorAll("video, audio")); for (const e of r.querySelectorAll("*")) { const s = e.openOrClosedShadowRoot; if (s) look(s); } };
  look(document);
  const on = v => !v.paused && !v.ended, size = v => { const r = v.getBoundingClientRect(); return r.width * r.height + 1; };
  const v = all.filter(v => v.readyState > 0).sort((a, b) => (on(b) - on(a)) || (size(b) - size(a)))[0];
  if (!v) return null;
  const what = ${JSON.stringify(what)}, to = ${JSON.stringify(to)};
  const live = !isFinite(v.duration), words = [...v.textTracks].filter(t => /^(subtitles|captions)$/.test(t.kind));
  if (what === "toggle") { if (v.paused) v.play(); else v.pause(); }
  else if (what === "seek") v.currentTime = +to;
  else if (what === "by") v.currentTime = Math.max(0, live ? v.currentTime + +to : Math.min(v.duration, v.currentTime + +to));
  else if (what === "rate") { v.playbackRate = v.defaultPlaybackRate = +to; }
  else if (what === "live") { const s = v.seekable; if (s.length) v.currentTime = s.end(s.length - 1) - 1; }
  else if (what === "words") {
    const up = words.some(t => t.mode === "showing"), l = navigator.language.slice(0, 2);
    const b = document.querySelector(".ytp-subtitles-button, [data-testid=captions-button], button[aria-label*='aption' i], button[aria-label*='ubtitle' i]");
    if (words.length) { for (const t of words) t.mode = "disabled"; if (!up) (words.find(t => t.language.startsWith(l)) || words[0]).mode = "showing"; }
    else if (b) b.click();
  }
  const cc = document.querySelector(".ytp-subtitles-button");
  return { size: size(v) * (on(v) ? 10 : 1), rate: v.playbackRate, live, playing: on(v), at: v.currentTime, of: live ? 0 : v.duration,
           has: words.length > 0 || !!cc, words: words.some(t => t.mode === "showing") || (!!cc && cc.getAttribute("aria-pressed") === "true") };
})()`;
async function film(tab, m) {
  // (looked at first, then told to the one frame that has it)
  const run = (code, frameId) => browser.tabs.executeScript(tab, Object.assign({ matchAboutBlank: true, runAt: "document_start", code }, frameId === undefined ? { allFrames: true } : { frameId }));
  const best = l => l.filter(x => x && x.size).sort((a, b) => b.size - a.size)[0] || null;
  if (!m.do || m.do === "look") return best(await run(FILM("look", "")));
  let l = await run(FILM("look", "")), b = best(l);
  if (!b) return null;
  await run(`(() => { const s = ${FILM("look", "")}; if (s && s.size === ${b.size}) ${FILM(m.do, m.to)}; return 0; })()`);
  return best(await run(FILM("look", "")));
}
browser.runtime.onMessage.addListener((m, from) => {
  if (m.t === "opensearch") return searches(m.u).catch(() => null);
  if (!from.tab) return;
  if (m.t === "film") return film(from.tab.id, m).catch(() => null);
  if (m.t === "docs") return browser.tabs.executeScript(from.tab.id, { file: "docs.js", runAt: "document_end" }).then(() => true, () => false);
});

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
