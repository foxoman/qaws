// A light page made dark: each color it is painted with turned to one that goes with a dark page -- its
// pictures, its films and a brand's own colors as they were. A page that is dark by itself is let be.
// Put in only while the app is dark and the person asked for it (background.js).
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  if (window.qawsDark) { window.qawsDark.on(); return; }
  const root = document.documentElement;
  if (!root || !/html/i.test(root.nodeName)) return;
  const light = (window.qawsLight || []).some(s => location.hostname === s || location.hostname.endsWith("." + s));
  const Ground = "#17191e", Ink = "#e4e6eb";
  const base = document.createElement("style"), rules = document.createElement("style");
  const ids = new Map(), roots = new Set();
  let n = 0, state = "", queue = [], busy = false, watch = null, late = "";

  // ---- colors ----
  const read = c => {
    const m = /^rgba?\(([\d.]+)[, ]+([\d.]+)[, ]+([\d.]+)(?:[,/ ]+([\d.]+))?\)/.exec(c || "");
    return m ? [+m[1], +m[2], +m[3], m[4] === undefined ? 1 : +m[4]] : null;
  };
  const luma = c => (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255;
  function hsl(r, g, b) {
    r /= 255; g /= 255; b /= 255;
    const a = Math.max(r, g, b), i = Math.min(r, g, b), l = (a + i) / 2, d = a - i;
    if (!d) return [0, 0, l];
    const s = l > 0.5 ? d / (2 - a - i) : d / (a + i);
    const h = a === r ? (g - b) / d + (g < b ? 6 : 0) : a === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [h * 60, s, l];
  }
  const say = (h, s, l, a) => `hsla(${h.toFixed(0)},${(s * 100).toFixed(0)}%,${(l * 100).toFixed(1)}%,${a})`;
  function ground(c) {                         // (what is under words)
    const [h, s, l] = hsl(c[0], c[1], c[2]), y = luma(c);
    if (y < 0.32) return "";
    if (s > 0.45 && l < 0.72) return say(h, s * 0.85, Math.min(l, 0.36), c[3]);     // (a button's, a brand's)
    return say(h, Math.min(s, 0.35) * 0.6, 0.10 + (1 - l) * 0.42, c[3]);
  }
  function ink(c) {                            // (words, and small drawings)
    const [h, s, l] = hsl(c[0], c[1], c[2]);
    if (luma(c) > 0.58) return "";
    return s > 0.3 ? say(h, Math.min(s, 0.85), 0.72, c[3]) : say(h, s * 0.5, 0.92 - l * 0.4, c[3]);
  }
  function edge(c) {
    const [h, s, l] = hsl(c[0], c[1], c[2]);
    return say(h, Math.min(s, 0.4), l > 0.5 ? 0.24 : 0.38, c[3]);
  }
  function id(kind, c, make, prop) {
    const key = kind + c.join();
    let i = ids.get(key);
    if (i !== undefined) return i;
    const v = make(c);
    i = v ? ++n : 0;
    ids.set(key, i);
    if (i) late += prop.map(p => `[data-q${kind}="${i}"]{${p}:${v}!important}`).join("");
    return i;
  }
  const put = (e, kind, i) => { if (i) e.setAttribute("data-q" + kind, i); };

  // ---- an element ----
  const Skip = /^(img|video|picture|canvas|iframe|embed|object|script|style|link|meta|head|br|source|track|audio|noscript|template)$/i;
  function one(e) {
    if (Skip.test(e.nodeName) || e === base || e === rules) return;
    const s = getComputedStyle(e);
    const b = read(s.backgroundColor);
    const pic = s.backgroundImage;
    if (b && b[3] > 0.04) put(e, "b", id("b", b, ground, ["background-color"]));
    if (pic !== "none" && /gradient/.test(pic) && !/url\(/.test(pic)) {
      const cs = (pic.match(/rgba?\([^)]+\)/g) || []).map(read).filter(c => c && c[3] > 0.3);
      if (cs.length && cs.reduce((a, c) => a + luma(c), 0) / cs.length > 0.62) put(e, "g", id("g", cs[0], c => ground(c) || Ground, ["background"]));
    }
    const c = read(s.color);
    if (c && c[3] > 0.04) put(e, "c", id("c", c, ink, ["color"]));
    if (e.namespaceURI === "http://www.w3.org/2000/svg") {
      const f = read(s.fill), k = read(s.stroke);
      if (f && f[3] > 0.04 && e.nodeName !== "svg") put(e, "f", id("f", f, ink, ["fill"]));
      if (k && k[3] > 0.04) put(e, "k", id("k", k, ink, ["stroke"]));
    } else if (parseFloat(s.borderTopWidth) + parseFloat(s.borderBottomWidth) + parseFloat(s.borderLeftWidth) + parseFloat(s.borderRightWidth) > 0) {
      const d = read(parseFloat(s.borderBottomWidth) > 0 ? s.borderBottomColor : s.borderTopColor);
      if (d && d[3] > 0.04) put(e, "e", id("e", d, edge, ["border-color"]));
    }
    const sh = s.boxShadow;
    if (sh !== "none" && !/inset/.test(sh)) { const d = read((sh.match(/rgba?\([^)]+\)/) || [""])[0]); if (d && luma(d) > 0.6) e.setAttribute("data-qs", "1"); }
    const r = e.openOrClosedShadowRoot;
    if (r && !roots.has(r)) {
      roots.add(r);
      const st = document.createElement("style");
      st.dataset.qaws = "1";
      st.textContent = rules.textContent + late;
      r.appendChild(st);
      watch && watch.observe(r, Look);
      add(r);
    }
  }
  function bare(e) { for (const k of ["b", "c", "e", "g", "f", "k", "s"]) if (e.hasAttribute("data-q" + k)) e.removeAttribute("data-q" + k); }

  // ---- all of them, a few at a time: the page answers meanwhile ----
  function add(from) {
    if (from.nodeType === 1) queue.push(from);
    const w = document.createTreeWalker(from, NodeFilter.SHOW_ELEMENT);
    queue.push(w);
    if (!busy) { busy = true; requestAnimationFrame(some); }
  }
  let done = 0;
  function some() {
    const t = performance.now();
    while (queue.length && performance.now() - t < 7) {
      const q = queue[0];
      if (q.nextNode) {
        const e = q.nextNode();
        if (!e) { queue.shift(); continue; }
        if (!e.isConnected) continue;
        one(e);
      } else { queue.shift(); if (q.isConnected) one(q); }
      if (++done > 60000) queue = [];
    }
    if (late) {
      rules.append(late);
      for (const r of roots) for (const s of r.querySelectorAll("style[data-qaws]")) s.append(late);
      late = "";
    }
    if (queue.length) requestAnimationFrame(some);
    else { busy = false; if (window.qawsSoon) window.qawsSoon(80); }
  }
  const Look = { childList: true, subtree: true, attributes: true, attributeFilter: ["class", "style"] };
  let changed = new Set(), soon = 0;
  function see(l) {
    for (const m of l) {
      if (m.type === "attributes") changed.add(m.target);
      else for (const e of m.addedNodes) if (e.nodeType === 1 && e !== base && e !== rules && !(e.dataset && e.dataset.qaws)) add(e);
    }
    if (changed.size && !soon) soon = setTimeout(() => {
      soon = 0;
      let k = 0;
      for (const e of changed) {
        if (!e.isConnected || ++k > 400) continue;
        bare(e);
        one(e);
      }
      changed = new Set();
      if (late && !busy) { busy = true; requestAnimationFrame(some); }
    }, 60);
  }

  // ---- on, off ----
  base.textContent = `html{background-color:${Ground}!important;color:${Ink};color-scheme:dark!important}` +
    `body:not([data-qb]){background-color:transparent}::placeholder{color:#8d93a1!important}[data-qs]{box-shadow:none!important}` +
    `input:not([data-qb]):not([type=checkbox]):not([type=radio]):not([type=range]),textarea:not([data-qb]),select:not([data-qb]){background-color:#22252c;color:${Ink}}`;
  function already() {
    // (dark by itself, as it is without this: nothing to do)
    base.remove();
    let c = null;
    for (const e of [document.body, root]) if (e && !c) { const b = read(getComputedStyle(e).backgroundColor); if (b && b[3] > 0.5) c = b; }
    const e = document.body && document.elementFromPoint(innerWidth / 2, Math.min(innerHeight - 2, 160));
    for (let x = e; x && !c; x = x.parentElement) { const b = read(getComputedStyle(x).backgroundColor); if (b && b[3] > 0.5) c = b; }
    const w = document.body && read(getComputedStyle(document.body).color);
    if (c ? luma(c) < 0.36 : w && luma(w) > 0.62) return true;
    root.prepend(base);
    return false;
  }
  function begin() {
    if (state !== "wait") return;
    if (already()) { state = "own"; return; }
    state = "on";
    root.append(rules);
    watch = new MutationObserver(see);
    watch.observe(root, Look);
    add(root);
    // (a page that builds its own dark look late)
    setTimeout(() => { if (state === "on" && /dark/i.test(root.className + " " + (root.dataset.theme || "") + (root.dataset.colorMode || ""))) { off(); state = "own"; } }, 2500);
  }
  function on() {
    if (state === "on" || state === "wait" || light) return;
    state = "wait";
    root.prepend(base);
    if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", begin, { once: true }); else begin();
  }
  function off() {
    state = "";
    if (watch) watch.disconnect();
    watch = null;
    queue = [];
    base.remove();
    rules.remove();
    rules.textContent = "";
    ids.clear();
    n = 0;
    const all = [document, ...roots];
    for (const r of roots) for (const s of r.querySelectorAll("style[data-qaws]")) s.remove();
    roots.clear();
    for (const r of all) for (const e of r.querySelectorAll("[data-qb],[data-qc],[data-qe],[data-qg],[data-qf],[data-qk],[data-qs]")) bare(e);
    bare(root);
  }
  window.qawsDark = { on, off, get state() { return state; } };
  on();
})();
