// Content script: favicon, color, article detection, reader, element picker and other requests from the app. It runs in
// an isolated world, so pages cannot access it.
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

  // ---- copy as Markdown -----------------------------------------------------------------------------
  function md(n, deep0, list) {
    if (n.nodeType === 3) return n.data.replace(/\s+/g, " ").replace(/([*_`\[\]])/g, "\\$1");
    if (n.nodeType !== 1 || DROP.has(n.tagName) || n.tagName === "HEAD") return "";
    const s = getComputedStyle(n);
    if (s.display === "none" || s.visibility === "hidden") return "";
    const g = n.tagName, kids = () => { let t = ""; for (const c of n.childNodes) t += md(c, deep0, list); return t; };
    const m = /^H([1-6])$/.exec(g);
    if (m) { const t = kids().trim(); return t ? "\n\n" + "#".repeat(+m[1]) + " " + t + "\n\n" : ""; }
    switch (g) {
      case "BR": return "  \n";
      case "HR": return "\n\n---\n\n";
      case "B": case "STRONG": { const t = kids(); return t.trim() ? "**" + t.trim() + "**" + (/\s$/.test(t) ? " " : "") : ""; }
      case "I": case "EM": { const t = kids(); return t.trim() ? "*" + t.trim() + "*" + (/\s$/.test(t) ? " " : "") : ""; }
      case "CODE": return n.closest("pre") ? n.textContent : "`" + n.textContent.trim() + "`";
      case "PRE": return "\n\n```" + ((/lang(?:uage)?-(\w+)/.exec(n.innerHTML.slice(0, 400)) || [])[1] || "") + "\n" + n.innerText.replace(/\n$/, "") + "\n```\n\n";
      case "A": { const t = kids().trim(); return !t ? "" : /^https?:/.test(n.href) ? `[${t}](${n.href})` : t; }
      case "IMG": { const u = n.currentSrc || n.src; return /^https?:/.test(u) && n.naturalWidth > 90 ? `![${(n.alt || "").replace(/[\[\]]/g, "")}](${u})` : ""; }
      case "BLOCKQUOTE": return "\n\n" + kids().trim().split("\n").map(l => "> " + l).join("\n") + "\n\n";
      case "UL": case "OL": {
        let t = "\n", i = +n.getAttribute("start") || 1;
        for (const c of n.children) if (c.tagName === "LI") t += "  ".repeat(deep0) + (g === "OL" ? i++ + ". " : "- ") + [...c.childNodes].map(x => md(x, deep0 + 1, true)).join("").trim().replace(/\n{2,}/g, "\n") + "\n";
        return t + (deep0 ? "" : "\n");
      }
      case "TABLE": {
        const rows = [...n.rows].map(r => [...r.cells].map(c => c.innerText.trim().replace(/\s+/g, " ").replace(/\|/g, "\\|")));
        if (!rows.length || Math.max(...rows.map(r => r.length)) < 2) return kids();
        const w = Math.max(...rows.map(r => r.length)), line = r => "| " + Array.from({ length: w }, (_, i) => r[i] || "").join(" | ") + " |";
        return "\n\n" + line(rows[0]) + "\n|" + " --- |".repeat(w) + "\n" + rows.slice(1).map(line).join("\n") + "\n\n";
      }
      default: { const t = kids(); return /^(block|flex|grid|list-item|table)/.test(s.display) && t.trim() ? "\n\n" + t.trim() + "\n\n" : t; }
    }
  }
  function markdown() {
    let e = document.querySelector("article, main, [role=main]");
    if (!e || e.innerText.length < 200) e = document.body;
    const t = e ? md(e, 0, false).replace(/[ \t]+\n/g, m => m.startsWith("  ") ? "  \n" : "\n").replace(/\n{3,}/g, "\n\n").trim() : "";
    const h = /^# /m.test(t.slice(0, 600)) ? "" : "# " + document.title + "\n\n";
    return t ? h + t + "\n\n" + location.href + "\n" : "";
  }

  // ---- area screenshot ------------------------------------------------------------------------------
  let parting = null;
  function part(words) {
    if (parting) parting();
    const box = document.createElement("div"), r0 = box.attachShadow({ mode: "closed" });
    box.style.cssText = "all:initial;position:fixed;inset:0;z-index:2147483647;touch-action:none;cursor:crosshair";
    r0.innerHTML = `<style>i{position:fixed;box-shadow:0 0 0 200vmax #0007;border:2px solid #0a59f7;border-radius:6px;display:none}
      p{position:fixed;left:50%;top:14px;transform:translateX(-50%);margin:0;padding:10px 16px;border-radius:99px;background:#1b1d23;color:#fff;font:600 15px system-ui,sans-serif;box-shadow:0 4px 18px #0005;white-space:nowrap}
      b{position:fixed;inset:0;background:#0004}</style><b></b><i></i><p></p>`;
    const [veil, frame, say] = [r0.querySelector("b"), r0.querySelector("i"), r0.querySelector("p")];
    say.textContent = words;
    document.documentElement.appendChild(box);
    let a = null, r = null, big = false;
    const show = q => { r = q; veil.style.display = "none"; Object.assign(frame.style, { display: "block", left: q.x - 2 + "px", top: q.y - 2 + "px", width: q.w + "px", height: q.h + "px" }); };
    const under = (x, y) => {
      box.style.pointerEvents = "none";
      let e = document.elementFromPoint(x, y);
      box.style.pointerEvents = "";
      // inline element: use the block that contains it
      while (e && e.parentElement && (e.getBoundingClientRect().height < 34 || /^inline/.test(getComputedStyle(e).display) && e.nodeName !== "IMG")) e = e.parentElement;
      if (!e) return null;
      const q = e.getBoundingClientRect(), x0 = Math.max(0, q.left), y0 = Math.max(0, q.top);
      return { x: x0, y: y0, w: Math.min(innerWidth, q.right) - x0, h: Math.min(innerHeight, q.bottom) - y0 };
    };
    box.addEventListener("pointerdown", e => { a = [e.clientX, e.clientY]; big = false; try { box.setPointerCapture(e.pointerId); } catch (x) { } e.preventDefault(); });
    box.addEventListener("pointermove", e => {
      if (!a) return;
      if (Math.abs(e.clientX - a[0]) + Math.abs(e.clientY - a[1]) > 14) big = true;
      if (big) show({ x: Math.min(a[0], e.clientX), y: Math.min(a[1], e.clientY), w: Math.abs(e.clientX - a[0]), h: Math.abs(e.clientY - a[1]) });
    });
    const over = () => { box.remove(); removeEventListener("keydown", key, true); parting = null; };
    box.addEventListener("pointerup", e => {
      if (!a) return;
      if (!big) { const q = under(e.clientX, e.clientY); if (q) r = q; }
      a = null;
      const q = r;
      over();
      if (q && q.w > 8 && q.h > 8) requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(() =>
        send({ t: "part", x: q.x, y: q.y, w: q.w, h: q.h, vw: innerWidth, vh: innerHeight }), 60)));
    });
    box.addEventListener("pointercancel", () => { a = null; });
    const key = e => { if (e.key === "Escape") { over(); e.stopImmediatePropagation(); } };
    addEventListener("keydown", key, true);
    parting = over;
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

  // ---- requests of the `qaws` command, only while it is enabled ---------------------------------------
  function doIt(m) {
    const find = () => {
      if (m.sel) return document.querySelector(m.sel);
      const w = (m.text || "").trim().toLowerCase();
      const all = [...document.querySelectorAll("a, button, input, select, textarea, summary, label, [role=button], [role=link], [role=tab], [role=menuitem], [onclick]")].filter(e => e.getClientRects().length);
      const name = e => (e.getAttribute("aria-label") || e.innerText || e.value || e.placeholder || e.title || "").trim().toLowerCase();
      return all.find(e => name(e) === w) || all.find(e => name(e).startsWith(w)) || all.find(e => name(e).includes(w));
    };
    let out = { ok: true };
    try {
      if (m.do === "text") out.text = markdown();
      else if (m.do === "links") out.links = [...document.links].filter(a => /^http/.test(a.href) && a.innerText.trim()).slice(0, 300).map(a => ({ text: a.innerText.trim().replace(/\s+/g, " ").slice(0, 120), url: a.href }));
      else if (m.do === "scroll") scrollBy({ top: innerHeight * (+m.by || 0.85), behavior: "instant" });
      else {
        const e = find();
        if (!e) out = { ok: false, error: "no element with this name on the page" };
        else if (e.type === "password") out = { ok: false, error: "password fields are not allowed" };
        else if (m.do === "click") { e.scrollIntoView({ block: "center" }); e.click(); out.did = (e.innerText || e.value || e.nodeName).trim().slice(0, 80); }
        else if (m.do === "type") {
          e.scrollIntoView({ block: "center" }); e.focus();
          const p = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(e), "value");
          if (e.isContentEditable) e.textContent = m.value; else if (p && p.set) p.set.call(e, m.value); else e.value = m.value;
          e.dispatchEvent(new InputEvent("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true }));
          if (m.enter) { for (const k of ["keydown", "keypress", "keyup"]) e.dispatchEvent(new KeyboardEvent(k, { key: "Enter", keyCode: 13, which: 13, bubbles: true, cancelable: true })); if (e.form) e.form.requestSubmit(); }
        }
      }
    } catch (x) { out = { ok: false, error: String(x) }; }
    send({ t: "did", n: m.n, out });
  }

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

  // ---- home screen shortcut ---- Name, start URL and the largest icon from the web manifest.
  async function home() {
    let name = "", url = location.href, l = [];
    const m = document.querySelector("link[rel~='manifest' i]");
    if (m && m.href) try {
      const j = JSON.parse(await (await fetch(m.href, { credentials: m.crossOrigin === "use-credentials" ? "include" : "same-origin" })).text());
      name = j.short_name || j.name || "";
      const at = new URL(j.start_url || location.href, m.href);
      if (at.origin === location.origin) url = at.href;
      for (const i of j.icons || []) if (i.src && !/^monochrome$/.test(i.purpose || "")) {
        const cut = /maskable/.test(i.purpose || ""), n = big(i.sizes) || (/svg/i.test(i.type || i.src) ? 256 : 48);
        l.push([Math.min(n, 512) + (cut ? 300 : 0), new URL(i.src, m.href).href, cut]);
      }
    } catch (e) { }
    if (!name) { const e = document.querySelector("meta[name='apple-mobile-web-app-title'], meta[name='application-name'], meta[property='og:site_name']"); name = e ? e.content : ""; }
    for (const e of document.querySelectorAll("link[rel~='apple-touch-icon' i], link[rel~='apple-touch-icon-precomposed' i]")) l.push([(big(e.sizes ? e.sizes.value : "") || 180) + 100, e.href, false]);
    for (const [w, u] of icons()) l.push([w >= 95 ? 200 : w, u, false]);
    l.push([20, location.origin + "/favicon.ico", false]);
    let icon = "", maskable = false;
    for (const [, u, cut] of l.sort((a, b) => b[0] - a[0]).slice(0, 8)) if ((icon = await drawn(u, 288))) { maskable = cut; break; }
    send({ t: "home", url, name: (name || document.title || location.hostname).trim().slice(0, 40), icon, maskable });
  }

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

  // ---- reader ---------------------------------------------------------------------------------------
  const KEEP = new Set(["P", "H1", "H2", "H3", "H4", "UL", "OL", "LI", "BLOCKQUOTE", "PRE", "CODE", "FIGURE", "FIGCAPTION",
                        "IMG", "A", "EM", "I", "STRONG", "B", "BR", "TABLE", "THEAD", "TBODY", "TR", "TD", "TH", "HR", "SUP", "SUB"]);
  const DROP = new Set(["SCRIPT", "STYLE", "NOSCRIPT", "NAV", "ASIDE", "FOOTER", "FORM", "BUTTON", "IFRAME", "SVG", "INPUT",
                        "SELECT", "TEXTAREA", "VIDEO", "AUDIO", "CANVAS", "TEMPLATE", "DIALOG"]);
  const BAD = /comment|share|social|related|promo|newsletter|sidebar|breadcrumb|cookie|advert|sponsor|recommend/i;
  const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  function clean(n) {
    if (n.nodeType === 3) return esc(n.data);
    if (n.nodeType !== 1 || DROP.has(n.tagName)) return "";
    if (BAD.test(n.id + " " + (n.getAttribute("class") || "")) && n.textContent.length < 3000) return "";
    const s = getComputedStyle(n);
    if (s.display === "none" || s.visibility === "hidden") return "";
    if (n.tagName === "IMG") {
      const u = n.currentSrc || n.src;
      return /^https?:/.test(u) && (n.naturalWidth || n.width) > 90 ? `<img src="${esc(u)}" alt="${esc(n.alt || "")}">` : "";
    }
    let t = "";
    for (const c of n.childNodes) t += clean(c);
    if (!KEEP.has(n.tagName)) return t;
    const g = n.tagName.toLowerCase();
    if (g === "br" || g === "hr") return `<${g}>`;
    if (!t.trim()) return "";
    if (g === "h1") return "";                   // the title is already shown above the article
    return g === "a" && /^https?:/.test(n.href) ? `<a href="${esc(n.href)}">${t}</a>` : `<${g}>${t}</${g}>`;
  }
  function reader() {
    let best = document.querySelector("article, main article, [role=article], main, [role=main]"), most = 0;
    if (!best || best.innerText.length < 800) {
      const score = new Map();
      for (const p of document.querySelectorAll("p, pre, blockquote")) {
        const n = p.innerText.length;
        if (n < 40) continue;
        for (let e = p.parentElement, k = 1; e && k > 0.2; e = e.parentElement, k /= 2) score.set(e, (score.get(e) || 0) + n * k);
      }
      for (const [e, s] of score) if (s > most) { most = s; best = e; }
    }
    const meta = q => { const e = document.querySelector(q); return e ? (e.content || e.textContent || "").trim() : ""; };
    const title = meta("meta[property='og:title']") || meta("h1") || document.title;
    const text = best ? best.innerText : "";
    send({ t: "reader", title, by: meta("meta[name=author]") || meta("[rel=author]"), site: meta("meta[property='og:site_name']") || location.hostname,
           html: best ? clean(best) : "", words: text.split(/\s+/).length,
           rtl: getComputedStyle(best || document.documentElement).direction === "rtl" });
  }

  // ---- hide an element by tapping it (site style) ---------------------------------------------------
  let zap = null;
  function pathOf(e) {
    if (e.id && !/\d{3,}/.test(e.id)) return "#" + CSS.escape(e.id);
    const parts = [];
    for (let n = e, k = 0; n && n !== document.body && k < 4; n = n.parentElement, k++) {
      const cls = [...n.classList].filter(c => !/\d{3,}|^css-|^sc-|active|hover|open/.test(c)).slice(0, 2);
      if (n.id && !/\d{3,}/.test(n.id)) { parts.unshift("#" + CSS.escape(n.id)); break; }
      parts.unshift(n.tagName.toLowerCase() + cls.map(c => "." + CSS.escape(c)).join("") +
                    (cls.length ? "" : `:nth-of-type(${[...n.parentElement.children].filter(x => x.tagName === n.tagName).indexOf(n) + 1})`));
      if (cls.length && document.querySelectorAll(parts.join(" > ")).length === 1) break;
    }
    return parts.join(" > ");
  }
  function zapStart() {
    if (zap) return;
    const box = document.createElement("div");
    box.style.cssText = "all:initial;position:fixed;z-index:2147483647;pointer-events:none;border-radius:8px;" +
                        "background:#0a59f733;box-shadow:0 0 0 2px #0a59f7;transition:all .08s";
    document.documentElement.appendChild(box);
    let at = null;
    const show = e => {
      const t = e.touches ? e.touches[0] : e;
      const n = document.elementFromPoint(t.clientX, t.clientY);
      if (!n || n === document.documentElement || n === document.body) return;
      at = n;
      const r = n.getBoundingClientRect();
      Object.assign(box.style, { left: r.left + "px", top: r.top + "px", width: r.width + "px", height: r.height + "px" });
    };
    const take = e => {
      e.preventDefault();
      e.stopImmediatePropagation();
      if (e.type !== "click") return;
      show(e);
      if (at) { const sel = pathOf(at); at.style.setProperty("display", "none", "important"); send({ t: "zapped", sel }); at = null; box.style.width = "0"; }
    };
    const evs = [["pointermove", show], ["touchmove", show], ["click", take], ["mousedown", take], ["pointerdown", show]];
    for (const [n, f] of evs) addEventListener(n, f, { capture: true, passive: n === "touchmove" });
    zap = () => { for (const [n, f] of evs) removeEventListener(n, f, { capture: true }); box.remove(); zap = null; };
  }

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

  // ---- parts that are loaded on first use: letters.js, drop.js --------------------------------------
  window.qawsMore = {};
  const queue = {};
  function more(name, m) {
    if (qawsMore[name]) { qawsMore[name](m); return; }
    if (queue[name]) { queue[name].push(m); return; }
    queue[name] = [m];
    window.qawsSend = send;
    browser.runtime.sendMessage({ t: "more", name }).catch(() => 0).then(() => {
      const l = queue[name];
      delete queue[name];
      if (qawsMore[name]) for (const x of l) qawsMore[name](x);
      else if (name === "letters") send({ t: "letters", off: true });
    });
  }

  port.onMessage.addListener(m => {
    if (m.t === "zoom") { document.documentElement.style.zoom = m.z === 1 ? "" : m.z; soon(200); }
    else if (m.t === "reader") reader();
    else if (m.t === "pop") pop(m);
    else if (m.t === "zap") { if (m.on) zapStart(); else if (zap) zap(); }
    else if (m.t === "try") tryStyle(m.css || "");
    else if (m.t === "top") scrollTo({ top: 0, behavior: "smooth" });
    else if (m.t === "film") browser.runtime.sendMessage(m).then(o => { if (o) send(Object.assign({ t: "film" }, o)); }, () => 0);
    else if (m.t === "home") home();
    else if (m.t === "outline") outline();
    else if (m.t === "goto") { const e = heads[m.i]; if (e) { const y = e.getBoundingClientRect().top + scrollY - 72; scrollTo({ top: y, behavior: "smooth" }); } }
    else if (m.t === "farto") { if (document.readyState === "complete") scrollTo(0, m.f * deep()); else goTo = m.f; }
    else if (m.t === "markdown") send({ t: "markdown", text: markdown() });
    else if (m.t === "part") part(m.words || "");
    else if (m.t === "do") doIt(m);
    else if (m.t === "same") { for (const e of document.querySelectorAll("style[data-qaws-off]")) e.remove(); }
    else if (m.t === "ahead") ahead = m.on;
    else if (m.t === "letters") more("letters", m);
    else if (m.t === "drag" || m.t === "drop") more("drop", m);
    else if (m.t === "look") { iconList = lastTone = ""; lastArticle = null; look(); }
  });
})();
