// Link Letters: shows one to three letters on everything that can be opened, and reports the chosen one to the app. Loaded
// by content.js on first use. The keys do not come from the page: Java takes them before the engine (QawsPage.letterKey),
// so the page's own shortcuts do not see them and any keyboard layout works.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  const Keys = "sadfjklewcmpgh";
  const Opens = "a[href], area[href], button, input:not([type=hidden]), select, textarea, summary, video[controls], audio[controls], " +
    "[role=button], [role=link], [role=tab], [role=menuitem], [role=menuitemcheckbox], [role=menuitemradio], [role=option], " +
    "[role=checkbox], [role=radio], [role=switch], [onclick], [contenteditable=''], [contenteditable=true], [tabindex]:not([tabindex='-1'])";
  let now = null;                                // the labels on the screen

  // All matching elements, also in open shadow roots.
  function all(root, l) {
    for (const e of root.querySelectorAll(Opens)) if (!e.disabled && l.length < 4000) l.push(e);
    for (const e of root.querySelectorAll("*")) if (e.shadowRoot && l.length < 4000) all(e.shadowRoot, l);
    return l;
  }
  // The topmost element at a point, through open shadow roots.
  function at(x, y) {
    let e = document.elementFromPoint(x, y);
    while (e && e.shadowRoot) {
      const i = e.shadowRoot.elementFromPoint(x, y);
      if (!i || i === e) break;
      e = i;
    }
    return e;
  }
  function within(e, parent) {
    for (; e; e = e.parentNode || e.host) if (e === parent) return true;
    return false;
  }
  // A point of `e` that is on the screen and not covered, with the box it is in. Null if there is none.
  function point(e) {
    for (const r of [...e.getClientRects()].slice(0, 3)) {
      const x0 = Math.max(0, r.left), y0 = Math.max(0, r.top), x1 = Math.min(innerWidth, r.right), y1 = Math.min(innerHeight, r.bottom);
      if (x1 - x0 < 4 || y1 - y0 < 4) continue;
      for (const [fx, fy] of [[0.5, 0.5], [0.1, 0.5], [0.9, 0.5]]) {
        const x = x0 + (x1 - x0) * fx, y = y0 + (y1 - y0) * fy, h = at(x, y);
        if (h && (within(h, e) || (e.labels && [...e.labels].some(b => within(h, b))))) return { x, y, left: x0, top: y0, hit: h };
      }
    }
    return null;
  }
  // Labels where none is the start of another, as short as possible.
  function names(n) {
    let l = [""], from = 0;
    while (l.length - from < n || l.length === 1) { const h = l[from++]; for (const c of Keys) l.push(c + h); }
    return l.slice(from, from + n).sort().map(s => [...s].reverse().join(""));
  }

  function off(tell) {
    if (!now) return;
    now.box.remove();
    removeEventListener("scroll", scrolled, true);
    removeEventListener("resize", stop, true);
    removeEventListener("pointerdown", stop, true);
    now = null;
    if (tell) qawsSend({ t: "letters", off: true });
  }
  const stop = () => off(true);
  // Only a scroll that moves a labelled element. Many pages have a banner that scrolls by itself all the time.
  const scrolled = e => { if (now && (e.target === document || now.l.some(o => within(o.e, e.target)))) stop(); };

  function on() {
    off(false);
    const l = [];
    for (const e of all(document, [])) {
      const p = point(e);
      if (!p) continue;
      // a button in a link, or a link in a card: the same spot needs one label only
      const twin = l.find(o => Math.abs(o.p.x - p.x) < 5 && Math.abs(o.p.y - p.y) < 5 && (within(e, o.e) || within(o.e, e)));
      if (twin) { if (within(e, twin.e) && !twin.e.href) { twin.e = e; twin.p = p; } continue; }
      l.push({ e, p });
      if (l.length >= 1500) break;
    }
    if (!l.length) { qawsSend({ t: "letters", off: true, none: true }); return; }
    const box = document.createElement("div"), r = box.attachShadow({ mode: "closed" });
    // the site zoom is a CSS zoom on <html>, which must not move the labels
    const z = document.documentElement.currentCSSZoom || 1;
    box.style.cssText = "all:initial;position:fixed;inset:0;z-index:2147483647;pointer-events:none;zoom:" + 1 / z;
    r.innerHTML = `<style>b{position:fixed;padding:1px 4px;border-radius:5px;background:#ffd84d;color:#1b1d23;font:700 12px/16px system-ui,sans-serif;
      letter-spacing:.6px;text-transform:uppercase;box-shadow:0 0 0 1px #0003,0 2px 6px #0004;white-space:nowrap}i{font-style:normal;opacity:.35}</style>`;
    names(l.length).forEach((name, i) => {
      const b = document.createElement("b"), o = l[i];
      o.name = name;
      o.b = b;
      b.textContent = name;
      b.style.left = Math.max(0, Math.min(innerWidth - 30, o.p.left - 6)) + "px";
      b.style.top = Math.max(0, Math.min(innerHeight - 18, o.p.top - 6)) + "px";
      r.appendChild(b);
    });
    (document.body || document.documentElement).appendChild(box);
    now = { box, l, typed: "" };
    addEventListener("scroll", scrolled, true);
    addEventListener("resize", stop, true);
    addEventListener("pointerdown", stop, true);
    qawsSend({ t: "letters", n: l.length });
  }

  function typed(c, shift) {
    if (!now) return;
    if (c === "back") now.typed = now.typed.slice(0, -1);
    else {
      const next = now.typed + c;
      if (!now.l.some(o => o.name.startsWith(next))) return;             // not a label: ignore the key
      now.typed = next;
    }
    const t = now.typed, one = now.l.find(o => o.name === t);
    if (!one) {
      for (const o of now.l) {
        const may = o.name.startsWith(t);
        o.b.style.display = may ? "" : "none";
        if (may) { const i = document.createElement("i"); i.textContent = t; o.b.replaceChildren(i, o.name.slice(t.length)); }
      }
      return;
    }
    const link = one.e.closest ? one.e.closest("a[href]") : null, href = link && /^https?:/.test(link.href) ? link.href : "";
    const v = visualViewport, w = v ? v.width : innerWidth;
    off(false);
    const p = point(one.e) || one.p;
    // as a part of the page's width, the app knows its size in pixels
    qawsSend({ t: "letters", off: true, tap: true, x: (p.x - (v ? v.offsetLeft : 0)) / w, y: (p.y - (v ? v.offsetTop : 0)) / w, href: shift ? href : "" });
  }

  qawsMore.letters = m => { if (m.on) on(); else if (m.c) typed(m.c, m.shift); else off(false); };
})();
