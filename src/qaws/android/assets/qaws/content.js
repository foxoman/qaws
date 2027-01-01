// Content script: favicon, color, article detection and other requests from the app. It runs in an isolated world, so
// pages cannot access it. It is loaded into every page, so everything that is only needed sometimes is in tools.js.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  if (window.top !== window) return;
  const port = browser.runtime.connectNative("qaws");
  const send = o => { try { port.postMessage(o); } catch (e) { } };

  // ---- favicon and color ---------------------------------------------------------------------------- The engine
  // loads the icon with the page's own access, so SVG, .ico, data: URLs and icons behind a login work. It is sent as a
  // small PNG. If one fails, try the next: other link tags, the web manifest, then /favicon.ico.
  let lastTone = "", lastArticle = null, iconList = "", iconTurn = 0;
  const big = z => { let n = 0; for (const m of (z || "").matchAll(/(\d+)x\d+/gi)) n = Math.max(n, +m[1]); return /any/i.test(z || "") ? 256 : n; };
  function icons() {
    const l = [];
    for (const e of document.querySelectorAll("link[rel~='icon' i], link[rel~='apple-touch-icon' i], link[rel~='apple-touch-icon-precomposed' i]")) {
      if (!e.href) continue;
      const n = big(e.sizes ? e.sizes.value : ""), apple = /apple/i.test(e.rel);
      const svg = /svg/i.test(e.type) || /^data:image\/svg|\.svg([?#]|$)/i.test(e.href);
      // Prefer the size closest to 96 px. SVG fits every size, maskable icons are for the home screen.
      let w = svg ? 95 : n >= 48 ? 100 - Math.min(30, Math.abs(n - 96) / 12) : apple ? 80 : n >= 32 ? 60 : n ? 30 : 50;
      if (apple && n) w = Math.min(w, 85);
      if (e.media && !matchMedia(e.media).matches) w -= 40;
      l.push([w, e.href]);
    }
    return l.sort((a, b) => b[0] - a[0]);
  }
  const get = async u => {
    const r = await fetch(u, { credentials: "include", cache: "force-cache" });
    if (!r.ok) throw 0;
    const b = await r.blob();
    if (!b.size || b.size > 3e6 || /^text\/html/i.test(b.type)) throw 0;
    return b;
  };
  async function drawn(u, side) {
    // converted in the background script, where the page's CSP does not apply
    let blob = null;
    try { blob = await get(u); } catch (e) { if (/^data:/.test(u)) return ""; }
    try { return await browser.runtime.sendMessage({ t: "draw", u, side, blob, type: /\.svg([?#]|$)/i.test(u) ? "image/svg+xml" : "" }) || ""; } catch (e) { return ""; }
  }
  async function icon() {
    if (!/^https?:/.test(location.protocol)) return;
    const l = icons(), key = l.map(x => x[1]).join(" ") || "none";
    if (key === iconList) return;
    iconList = key;
    const turn = ++iconTurn, tried = new Set();
    const go = async u => {
      if (tried.has(u) || turn !== iconTurn) return turn !== iconTurn;
      tried.add(u);
      const data = await drawn(u);
      if (turn !== iconTurn) return true;
      if (!data) return false;
      let h = 0;
      if (!/^http/.test(u)) for (let i = 0; i < u.length; i++) h = (h * 31 + u.charCodeAt(i)) | 0;
      send({ t: "icon", href: /^http/.test(u) ? u : location.origin + "/#icon" + (h >>> 0), data });
      return true;
    };
    for (const [w, u] of l) if (w >= 60 && await go(u)) return;
    const m = document.querySelector("link[rel~='manifest' i]");
    if (m && m.href) try {
      const j = JSON.parse(await (await fetch(m.href, { credentials: m.crossOrigin === "use-credentials" ? "include" : "same-origin" })).text());
      const all = (j.icons || []).filter(i => i.src && !/^(maskable|monochrome)$/.test(i.purpose || "any"))
        .map(i => [Math.abs((big(i.sizes) || 48) - 128), new URL(i.src, m.href).href]).sort((a, b) => a[0] - b[0]);
      for (const [, u] of all.slice(0, 3)) if (await go(u)) return;
    } catch (e) { }
    for (const [, u] of l) if (await go(u)) return;
    if (await go(location.origin + "/favicon.ico")) return;
    await go(location.origin + "/apple-touch-icon.png");
  }
  function solid(c) {
    const m = /rgba?\(([\d.]+)[, ]+([\d.]+)[, ]+([\d.]+)(?:[,/ ]+([\d.]+))?/.exec(c || "");
    if (!m || (m[4] !== undefined && +m[4] < 0.6)) return null;
    return [Math.round(m[1]), Math.round(m[2]), Math.round(m[3])];
  }
  function tone() {
    // color at the top of the page, else the theme-color tag
    let c = null;
    for (let e = document.elementFromPoint(innerWidth - 6, 4); e && !c; e = e.parentElement)
      c = solid(getComputedStyle(e).backgroundColor);
    if (!c && document.body) c = solid(getComputedStyle(document.body).backgroundColor) ||
                                 solid(getComputedStyle(document.documentElement).backgroundColor);
    if (!c) c = matchMedia("(prefers-color-scheme: dark)").matches &&
                /dark/.test(getComputedStyle(document.documentElement).colorScheme) ? [28, 27, 34] : [255, 255, 255];
    const s = c.join();
    if (s !== lastTone) { lastTone = s; send({ t: "tone", r: c[0], g: c[1], b: c[2] }); }
  }
  function article() {
    let n = 0;
    for (const p of document.querySelectorAll("p")) { n += p.textContent.length; if (n > 1600) break; }
    const is = n > 1600;
    if (is !== lastArticle) { lastArticle = is; send({ t: "article", is }); }
  }
  let later = 0;
  function look() { later = 0; icon(); tone(); article(); }
  const soon = ms => { if (!later) later = setTimeout(look, ms); };
  window.qawsSoon = soon;                      // dark.js calls this after it changed the colors
  document.addEventListener("DOMContentLoaded", () => {
    look();
    soon(900);
    // icon added or changed later, for example an unread counter or a single page app
    if (document.head) new MutationObserver(l => {
      for (const r of l) for (const n of r.type === "attributes" ? [r.target] : r.addedNodes)
        if (n.nodeName === "LINK" && /icon/i.test(n.rel)) { soon(700); return; }
    }).observe(document.head, { childList: true, attributes: true, attributeFilter: ["href"], subtree: true });
  });
  addEventListener("load", () => soon(60));
  // after a scroll only the top color can change
  let toned = 0;
  const toneSoon = () => { if (!toned) toned = setTimeout(() => { toned = 0; tone(); }, 300); };
  addEventListener("scroll", toneSoon, { passive: true, capture: true });
  // sites switch between light and dark with a class or attribute on <html> or <body>
  document.addEventListener("DOMContentLoaded", () => {
    const sees = new MutationObserver(toneSoon);
    for (const e of [document.documentElement, document.body]) if (e) sees.observe(e, { attributes: true });
  });
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => soon(250));
  if (document.readyState !== "loading") look();

  // ---- load times -----------------------------------------------------------------------------------
  addEventListener("load", () => setTimeout(() => {
    const n = performance.getEntriesByType("navigation")[0];
    const p = performance.getEntriesByType("paint").find(x => x.name === "first-contentful-paint");
    if (n) send({ t: "took", seen: Math.round(p ? p.startTime : n.domContentLoadedEventEnd), done: Math.round(n.loadEventEnd),
                  answer: Math.round(n.responseStart), parts: performance.getEntriesByType("resource").length + 1 });
  }, 50));

  // ---- reading progress ---- sent when scrolling stops, only for long pages
  let farSaid = -1, farSoon = 0, heads = [], goTo = -1;
  const deep = () => { const e = document.scrollingElement || document.documentElement; return e ? e.scrollHeight - innerHeight : 0; };
  function far(all) {
    farSoon = 0;
    const d = deep(), long = d > innerHeight * 1.2, f = long ? Math.min(1, Math.max(0, scrollY / d)) : 0;
    let at = -1;
    for (let i = 0; i < heads.length; i++) if (heads[i].isConnected && heads[i].getBoundingClientRect().top < innerHeight * 0.3) at = i;
    const key = Math.round(f * 100) + at * 1000;
    if (!all && key === farSaid) return;
    farSaid = key;
    send({ t: "far", f, long, at });
  }
  addEventListener("scroll", () => { clearTimeout(farSoon); farSoon = setTimeout(far, 220); }, { passive: true });
  addEventListener("load", () => setTimeout(() => {
    if (goTo > 0) { scrollTo(0, goTo * deep()); goTo = -1; }
    far();
  }, 300));

  // ---- page outline ---------------------------------------------------------------------------------
  function outline() {
    heads = [...document.querySelectorAll("h1, h2, h3, h4, [role=heading]")].filter(e => {
      const r = e.getBoundingClientRect();
      return e.innerText && e.innerText.trim() && r.width > 1 && r.height > 1 && !e.closest("nav, footer, [aria-hidden=true]");
    }).slice(0, 400);
    send({ t: "outline", l: heads.map((e, i) => ({ t: e.innerText.trim().replace(/\s+/g, " ").slice(0, 160), h: +(e.getAttribute("aria-level") || (/^H(\d)$/.exec(e.nodeName) || [0, 3])[1]), i })) });
    far(true);
  }

  // ---- site search detection, and leaving AMP pages ---- the settings from background.js can arrive before or after
  // this script
  let set = null;
  const cfg = () => set || window.qawsSet || {};
  function finds() {
    if (!cfg().meets || !/^https?:/.test(location.protocol) || sessionStorage.getItem("qaws-finds")) return;
    const e = document.querySelector("link[rel~='search' i][type='application/opensearchdescription+xml' i]");
    if (e && e.href) { try { sessionStorage.setItem("qaws-finds", "1"); } catch (x) { } browser.runtime.sendMessage({ t: "opensearch", u: e.href }).then(o => { if (o && o.url) send({ t: "finds", name: o.name, url: o.url }); }, () => 0); return; }
    for (const x of [...document.querySelectorAll("script[type='application/ld+json']")].slice(0, 8)) {
      if (!/SearchAction/.test(x.textContent)) continue;
      try {
        const all = JSON.stringify(JSON.parse(x.textContent)), m = /"(?:urlTemplate|target)":"(https?:[^"]*?)\{([\w ]+)\}([^"]*)"/.exec(all);
        if (m && new URL(m[1]).hostname.replace(/^www\./, "") === location.hostname.replace(/^www\./, "")) { send({ t: "finds", name: "", url: m[1] + "%s" + m[3] }); return; }
      } catch (y) { }
    }
  }
  function whole() {
    if (!cfg().amp || !/(^|\.)cdn\.ampproject\.org$|(^|\.)google\.[a-z.]+$/.test(location.hostname)) return;
    const c = document.querySelector("link[rel=canonical]");
    if (/^\/amp\//.test(location.pathname) && /google/.test(location.hostname)) { const m = /^\/amp\/(s\/)?(.+)/.exec(location.pathname); if (m) location.replace((m[1] ? "https://" : "http://") + m[2] + location.search); }
    else if (/ampproject/.test(location.hostname) && c && /^https?:/.test(c.href)) location.replace(c.href);
  }
  document.addEventListener("DOMContentLoaded", () => {
    whole();
    setTimeout(finds, 1200);
    // plain text page with Markdown or JSON: show it formatted
    if (/^(text\/(plain|markdown|x-markdown)|application\/(json|ld\+json|manifest\+json))$/.test(document.contentType) &&
        (/json|markdown/.test(document.contentType) || /\.(md|markdown|mdown|json|geojson|webmanifest)$/i.test(location.pathname))) {
      window.qawsSend = send;
      // retry, because the background script can be late after an update
      let left = 4;
      const show = () => { if (left-- > 0) browser.runtime.sendMessage({ t: "docs" }).then(ok => ok || setTimeout(show, 1500), () => setTimeout(show, 1500)); };
      show();
    }
  });

  // ---- prefetch on touch ---- A tap takes about 0.1 s, enough for DNS and TLS, and for prefetching a page of the same
  // site. Only for safe links, no logout links and no forms.
  let ahead = true;
  const readied = new Set();
  function ready(e) {
    if (!ahead || !e.isTrusted || readied.size > 60) return;
    const a = e.composedPath().find(n => n.tagName === "A" && n.href);
    if (!a || a.download || !/^https?:/.test(a.href)) return;
    const u = new URL(a.href);
    if (u.href.split("#")[0] === location.href.split("#")[0] || readied.has(u.href)) return;
    readied.add(u.href);
    const same = u.origin === location.origin;
    const fetchIt = same && !u.search && !/log-?out|sign-?out|delete|remove|unsubscribe|add-to/i.test(u.pathname) &&
                    !(navigator.connection && navigator.connection.saveData);
    if (same && !fetchIt) return;
    const l = document.createElement("link");
    l.rel = fetchIt ? "prefetch" : "preconnect";
    l.href = fetchIt ? u.href : u.origin;
    (document.head || document.documentElement).appendChild(l);
    setTimeout(() => l.remove(), 4000);
  }
  addEventListener("touchstart", ready, { passive: true, capture: true });
  addEventListener("mousedown", ready, { passive: true, capture: true });

  // ---- streaming service not supported ---- Netflix shows its own error text, then the app suggests other options.
  if (/(^|\.)netflix\.com$/.test(location.hostname)) {
    let said = "";
    const see = () => {
      const m = document.body && !document.querySelector("video") && /\b([A-Z]\d{4}-\d{4}(?:-\d{3,})?|E100|NSES-\w+)\b/.exec(document.body.innerText.slice(0, 3000));
      if (m && m[1] !== said) { said = m[1]; send({ t: "refused", code: m[1], site: "netflix.com" }); }
    };
    setInterval(see, 1500);
  }

  // ---- frames that may play DRM video ---- A player in a frame of another site reports itself, so films.js is added
  // there too.
  document.addEventListener("load", e => {
    if (e.target.nodeName === "IFRAME" && /encrypted-media/.test(e.target.allow)) browser.runtime.sendMessage({ t: "films" }).catch(() => 0);
  }, true);

  // ---- browser not supported ---- Detects a page that only says this browser is not supported, so the app can suggest
  // another user agent. Checked twice because the message can come from a script. Pages with a lot of content are
  // skipped.
  const Unliked = [/(browser|version)[^.\n]{0,60}(not|no longer|n['\u2019]t|un)[ -]?(currently |yet |being |be |officially )?(supported|compatible)/i,
    /(unsupported|incompatible|outdated|not a supported) (web ?)?browser/i,
    /(use|switch to|download|install|upgrade to|open[^.\n]{0,30} in|works (best )?(in|with|on))[^.\n]{0,40}(chrome|microsoft edge|safari)[^]{0,400}browser|browser[^]{0,400}(use|switch to|download|install|upgrade to)[^.\n]{0,40}(chrome|microsoft edge|safari)/i,
    /\u0645\u062a\u0635\u0641\u062d[^.\n]{0,40}(\u063a\u064a\u0631 (\u0645\u062f\u0639\u0648\u0645|\u0645\u062a\u0648\u0627\u0641\u0642)|\u0644\u0627 \u064a\u062f\u0639\u0645)/];
  let unliked = false;
  const asks = () => {
    const b = document.body;
    if (unliked || !b || !/^https?:/.test(location.protocol) || b.getElementsByTagName("*").length > 350) return;
    const t = b.innerText.slice(0, 3000);
    if (t.length > 12 && Unliked.some(r => r.test(t))) { unliked = true; send({ t: "unliked" }); }
  };
  addEventListener("load", () => { setTimeout(asks, 700); setTimeout(asks, 4000); });

  // ---- live preview of a style ----------------------------------------------------------------------
  let trial = null;
  function tryStyle(css) {
    if (!trial) { trial = document.createElement("style"); document.documentElement.appendChild(trial); }
    trial.textContent = css;
    soon(200);
  }

  // ---- video only mode for picture in picture ---- background.js looks for the video in all frames
  const pop = m => browser.runtime.sendMessage({ t: "pop", on: m.on, auto: !!m.auto }).catch(() => null).then(
    r => { if (m.on) send(Object.assign({ t: "popped", ok: false, auto: !!m.auto }, r || {})); });
  browser.runtime.onMessage.addListener(m => {
    if (m.t === "unpopped") send({ t: "unpopped" });
    else if (m.t === "set") set = m;
    else if (m.t === "nofilm") send(m);
  });

  // ---- active field and the keyboard ---- The engine scrolls to the field when the keyboard opens, but it waits only half
  // a second for the smaller window. On a slow device the keyboard then covers the field.
  let tall = 0;
  addEventListener("resize", () => {
    const was = tall || screen.height;
    tall = innerHeight;
    if (tall > was - 80) return;
    setTimeout(() => {
      let e = document.activeElement;
      while (e && e.shadowRoot && e.shadowRoot.activeElement) e = e.shadowRoot.activeElement;
      if (!e || !(e.isContentEditable || e.nodeName === "INPUT" || e.nodeName === "TEXTAREA")) return;
      const r = e.getBoundingClientRect(), v = visualViewport, top = v ? v.offsetTop : 0, h = v ? v.height : innerHeight;
      if (r.height < h * 0.8 && (r.bottom > top + h || r.top < top)) e.scrollIntoView({ block: "center" });
    }, 250);
  });

  // ---- half-written text ---- The app does not put such a tab to sleep, because many editors lose the text on a reload.
  // One or more long texts or two filled fields count, a search box does not.
  const written = new Set();
  let typedSaid = false;
  const sizeOf = e => e.isConnected ? (e.isContentEditable ? e.textContent : e.value || "").trim().length : 0;
  function typed() {
    let long = false, fields = 0;
    for (const e of written) {
      const n = sizeOf(e);
      if (!n) written.delete(e);
      else if (e.nodeName === "INPUT") fields++;
      else if (n >= 10) long = true;
    }
    const on = long || fields > 1;
    if (on !== typedSaid) { typedSaid = on; send({ t: "typed", on }); }
  }
  let typedSoon = 0;
  addEventListener("input", e => {
    const f = e.isTrusted && e.composedPath()[0];
    if (!f || written.size > 50) return;
    const h = f.isContentEditable ? f.closest("[contenteditable]:not([contenteditable=false])") || f : f;
    if (h.nodeName === "TEXTAREA" || h.isContentEditable || h.nodeName === "INPUT" && /^(text|email|tel|number|url)$/.test(h.type) && !/search|^q$/i.test(h.name + h.id + (h.getAttribute("role") || "")))
      written.add(h);
    clearTimeout(typedSoon);
    typedSoon = setTimeout(typed, 600);
  }, { passive: true, capture: true });
  // sent or emptied in the meantime: look again when the tab is hidden
  addEventListener("submit", () => { written.clear(); typed(); }, { passive: true, capture: true });
  document.addEventListener("visibilitychange", () => { if (document.hidden && written.size) typed(); });

  // ---- parts that are loaded on first use: tools.js, letters.js, drop.js ----------------------------
  const Tools = ["reader", "markdown", "part", "zap", "home", "do"];
  window.qawsMore = {};
  window.qawsKit = { send, big, icons, drawn };
  const queue = {};
  function more(name, m) {
    if (qawsMore[name]) { qawsMore[name](m); return; }
    if (queue[name]) { queue[name].push(m); return; }
    queue[name] = [m];
    window.qawsSend = send;
    // the background script can be late after an update, so try again for two seconds
    const load = left => browser.runtime.sendMessage({ t: "more", name }).catch(() => 0).then(() => {
      if (!qawsMore[name] && left > 0) { setTimeout(load, 400, left - 1); return; }
      const l = queue[name];
      delete queue[name];
      if (qawsMore[name]) for (const x of l) qawsMore[name](x);
      else if (name === "letters") send({ t: "letters", off: true });
    });
    load(5);
  }

  port.onMessage.addListener(m => {
    if (m.t === "zoom") { document.documentElement.style.zoom = m.z === 1 ? "" : m.z; soon(200); }
    else if (m.t === "pop") pop(m);
    else if (m.t === "try") tryStyle(m.css || "");
    else if (m.t === "top") scrollTo({ top: 0, behavior: "smooth" });
    else if (m.t === "film") browser.runtime.sendMessage(m).then(o => { if (o) send(Object.assign({ t: "film" }, o)); }, () => 0);
    else if (m.t === "outline") outline();
    else if (m.t === "goto") { const e = heads[m.i]; if (e) { const y = e.getBoundingClientRect().top + scrollY - 72; scrollTo({ top: y, behavior: "smooth" }); } }
    else if (m.t === "farto") { if (document.readyState === "complete") scrollTo(0, m.f * deep()); else goTo = m.f; }
    else if (m.t === "same") { for (const e of document.querySelectorAll("style[data-qaws-off]")) e.remove(); }
    else if (m.t === "ahead") ahead = m.on;
    else if (Tools.includes(m.t)) { if (m.t !== "zap" || m.on || qawsMore.tools) more("tools", m); }
    else if (m.t === "letters") more("letters", m);
    else if (m.t === "drag" || m.t === "drop") more("drop", m);
    else if (m.t === "look") { iconList = lastTone = ""; lastArticle = null; look(); }
  });
})();
