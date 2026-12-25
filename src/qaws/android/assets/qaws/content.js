// Qaws' script in each page: its icon and its color for the bar over it, whether it reads as an
// article, and what the app asks of it -- the article alone, a part hidden by a tap, the zoom.
// It runs beside the page's own scripts, not among them: a page cannot call it or see it.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  if (window.top !== window) return;
  const port = browser.runtime.connectNative("qaws");
  const send = o => { try { port.postMessage(o); } catch (e) { } };

  // ---- its icon, its color --------------------------------------------------------------------------
  let lastIcon = "", lastTone = "", lastArticle = null;
  function icon() {
    let best = "", size = -1;
    for (const l of document.querySelectorAll("link[rel~='icon'], link[rel='apple-touch-icon']")) {
      const t = (l.type || "") + l.href;
      if (/svg/.test(t)) continue;                          // (the app draws pictures, not drawings)
      const m = /(\d+)x\d+/.exec(l.sizes ? l.sizes.value : "");
      let s = m ? +m[1] : l.rel.includes("apple") ? 90 : 16;
      if (s > 200) s = 40;
      if (s > size) { size = s; best = l.href; }
    }
    if (!best && /^https?:/.test(location.protocol)) best = location.origin + "/favicon.ico";
    if (best && best !== lastIcon) { lastIcon = best; send({ t: "icon", href: best }); }
  }
  function solid(c) {
    const m = /rgba?\(([\d.]+)[, ]+([\d.]+)[, ]+([\d.]+)(?:[,/ ]+([\d.]+))?/.exec(c || "");
    if (!m || (m[4] !== undefined && +m[4] < 0.6)) return null;
    return [Math.round(m[1]), Math.round(m[2]), Math.round(m[3])];
  }
  function tone() {
    // (the color at its top corner, as the page is drawn there; else its own word for it)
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
  document.addEventListener("DOMContentLoaded", () => { look(); soon(900); });
  addEventListener("load", () => soon(60));
  addEventListener("scroll", () => soon(350), { passive: true, capture: true });
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => soon(250));
  if (document.readyState !== "loading") look();

  // ---- the reader -----------------------------------------------------------------------------------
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
    if (g === "h1") return "";                   // (the page's name stands over the article already)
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

  // ---- a part of the page hidden by a tap (a site's own style) --------------------------------------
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

  // ---- a style tried before it is kept --------------------------------------------------------------
  let trial = null;
  function tryStyle(css) {
    if (!trial) { trial = document.createElement("style"); document.documentElement.appendChild(trial); }
    trial.textContent = css;
    soon(200);
  }

  // ---- a video shown alone, for the app's small window ----------------------------------------------
  // (full screen in its own surface, which the app lays out small: one picture, drawn once)
  function pop(m) {
    let best = null, most = 0;
    for (const v of document.querySelectorAll("video")) {
      const r = v.getBoundingClientRect(), on = !v.paused && !v.ended;
      if (v.readyState < 2 || r.width < 120 || (m.auto && (!on || v.muted || v.volume === 0))) continue;
      const n = r.width * r.height * (on ? 10 : 1);
      if (n > most) { most = n; best = v; }
    }
    // (the leave to do it without a press reaches this process a moment after the asking)
    const full = n => best.requestFullscreen().catch(e => {
      if (n > 11) throw e;
      return new Promise(r => setTimeout(r, 150)).then(() => full(n + 1));
    });
    if (best) full(0).then(() => send({ t: "popped", ok: true, w: best.videoWidth, h: best.videoHeight }),
                           e => send({ t: "popped", ok: false, auto: !!m.auto, why: String(e) }));
    else browser.runtime.sendMessage({ t: "pop", auto: !!m.auto }).then(
      r => send(Object.assign({ t: "popped", ok: false, auto: !!m.auto }, r || {})), () => send({ t: "popped", ok: false, auto: !!m.auto }));
  }

  port.onMessage.addListener(m => {
    if (m.t === "zoom") { document.documentElement.style.zoom = m.z === 1 ? "" : m.z; soon(200); }
    else if (m.t === "reader") reader();
    else if (m.t === "pop") pop(m);
    else if (m.t === "zap") { if (m.on) zapStart(); else if (zap) zap(); }
    else if (m.t === "try") tryStyle(m.css || "");
    else if (m.t === "top") scrollTo({ top: 0, behavior: "smooth" });
    else if (m.t === "look") { lastIcon = lastTone = ""; lastArticle = null; look(); }
  });
})();
