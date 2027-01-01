// Page tools that are not needed on every page: reader, copy as Markdown, area screenshot, hide an element, home screen
// shortcut and the requests of the `qaws` command. Loaded by content.js on first use.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  const { send, big, icons, drawn } = qawsKit;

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

  qawsMore.tools = m => {
    if (m.t === "reader") reader();
    else if (m.t === "markdown") send({ t: "markdown", text: markdown() });
    else if (m.t === "part") part(m.words || "");
    else if (m.t === "zap") { if (m.on) zapStart(); else if (zap) zap(); }
    else if (m.t === "home") home();
    else if (m.t === "do") doIt(m);
  };
})();
