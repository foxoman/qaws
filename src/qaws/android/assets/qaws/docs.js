// A page that is only text, shown as what it is: Markdown with its headings and a list of them, JSON as a
// tree that folds. Nothing of the text is run or loaded but its pictures; "As It Came" shows it bare.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  const pre = document.querySelector("body > pre") || document.body;
  if (!pre || window.qawsDocs) return;
  window.qawsDocs = true;
  const text = pre.textContent;
  if (!text.trim() || text.length > 6e6) return;
  const json = /json/.test(document.contentType) || /\.(json|geojson|webmanifest)$/i.test(location.pathname);
  const el = (tag, cls, ...kids) => { const e = document.createElement(tag); if (cls) e.className = cls; for (const k of kids) if (k !== null && k !== undefined) e.append(k); return e; };

  const css = `:root{color-scheme:light dark;--s:light-dark(#5d6472,#a3a9b7);--l:light-dark(#0002,#fff2);--c:light-dark(#f4f5f8,#23262d);--a:light-dark(#0a59f7,#7aa7ff)}
    html{background:light-dark(#fff,#17191e)}body{margin:0!important;font:17px/1.65 system-ui,sans-serif;color:light-dark(#1b1d23,#e4e6eb)}
    .q{display:flex;gap:36px;max-width:1120px;margin:0 auto;padding:28px 24px 90px}.q main{min-width:0;flex:1;max-width:780px;margin:0 auto}
    .q nav,.bar{user-select:none}.q nav{width:230px;flex:none;position:sticky;top:20px;max-height:calc(100vh - 40px);overflow:auto;font-size:14px;line-height:1.4}
    .q nav a{display:block;padding:5px 8px;border-radius:8px;color:var(--s);text-decoration:none}.q nav a:hover{background:var(--c)}
    @media(max-width:860px){.q nav{display:none}}h1,h2,h3,h4,h5,h6{line-height:1.25;margin:1.6em 0 .5em}h1{font-size:2em;margin-top:.2em}h2{font-size:1.5em;border-bottom:1px solid var(--l);padding-bottom:.25em}
    a{color:var(--a)}img{max-width:100%;border-radius:8px}code{font:.88em ui-monospace,monospace;background:var(--c);padding:.15em .4em;border-radius:5px}
    pre{background:var(--c);padding:14px 16px;border-radius:12px;overflow:auto;line-height:1.5}pre code{background:none;padding:0}
    blockquote{margin:1em 0;padding:.1em 0 .1em 16px;border-inline-start:3px solid var(--l);color:var(--s)}table{border-collapse:collapse;display:block;overflow:auto}th,td{border:1px solid var(--l);padding:7px 12px;text-align:start}th{background:var(--c)}
    hr{border:0;border-top:1px solid var(--l);margin:2em 0}li{margin:.25em 0}.bar{display:flex;gap:8px;margin-bottom:18px}.bar button{font:600 14px system-ui,sans-serif;border:0;border-radius:99px;padding:8px 15px;background:var(--c);color:inherit}
    .t{font:14.5px/1.7 ui-monospace,monospace}.t details{margin-inline-start:18px}.t>details{margin-inline-start:0}.t summary{cursor:pointer;list-style:none}.t summary::before{content:"\\25B8";display:inline-block;width:14px;color:var(--s)}
    .t details[open]>summary::before{content:"\\25BE"}.t .r{margin-inline-start:32px;overflow-wrap:anywhere}.k{color:light-dark(#8a2be2,#c792ea)}.s{color:light-dark(#0a7a3f,#9fd88b)}.n{color:light-dark(#b3541e,#f2a97b)}.z{color:var(--s)}`;

  // ---- Markdown ----
  const safe = u => { try { const x = new URL(u, location.href); return /^(https?|mailto):$/.test(x.protocol) ? x.href : ""; } catch (e) { return ""; } };
  function line(to, s) {
    // (code, picture, link, bold, italic, struck, a bare address: whichever comes first)
    const re = /(`+)([\s\S]*?[^`])\1(?!`)|!\[([^\]]*)\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)|\[((?:[^\[\]]|\[[^\]]*\]|!\[[^\]]*\]\([^)]*\))*)\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)|(\*\*|__)(?=\S)([\s\S]*?\S)\7|([*_])(?=\S)([\s\S]*?\S)\9(?!\w)|~~([\s\S]+?)~~|(https?:\/\/[^\s<>)]+)|\\([\\`*_{}\[\]()#+\-.!|<>~])|<br\s*\/?>/;
    while (s) {
      const m = re.exec(s);
      if (!m) { to.append(s); return; }
      if (m.index) to.append(s.slice(0, m.index));
      if (m[1]) to.append(el("code", "", m[2].trim()));
      else if (m[4] !== undefined) { const u = safe(m[4]); if (u) { const i = el("img"); i.src = u; i.alt = m[3]; i.loading = "lazy"; to.append(i); } else to.append(m[3]); }
      else if (m[6] !== undefined) { const u = m[6].startsWith("#") ? m[6] : safe(m[6]), a = el(u ? "a" : "span"); if (u) a.href = u; line(a, m[5]); to.append(a); }
      else if (m[7]) { const b = el("strong"); line(b, m[8]); to.append(b); }
      else if (m[9]) { const b = el("em"); line(b, m[10]); to.append(b); }
      else if (m[11] !== undefined) { const b = el("s"); line(b, m[11]); to.append(b); }
      else if (m[12]) { const u = m[12].replace(/[.,;:!?]+$/, ""), a = el("a", "", u); a.href = u; to.append(a, m[12].slice(u.length)); }
      else if (m[13]) to.append(m[13]);
      else to.append(el("br"));
      s = s.slice(m.index + m[0].length);
    }
  }
  const heads = [], names = new Map();
  function blocks(to, l) {
    for (let i = 0; i < l.length;) {
      const s = l[i];
      let m;
      if (!s.trim()) { i++; continue; }
      if ((m = /^\s{0,3}(```+|~~~+)\s*([\w+#.-]*)/.exec(s))) {
        const c = [];
        for (i++; i < l.length && !l[i].trim().startsWith(m[1]); i++) c.push(l[i]);
        i++;
        to.append(el("pre", "", el("code", "", c.join("\n"))));
      } else if ((m = /^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$/.exec(s)) || (l[i + 1] && /^\s{0,3}(=+|-{2,})\s*$/.test(l[i + 1]) && !/^\s*([-*+]|\d+\.)\s/.test(s) && !/^\s*\|/.test(s) && (m = [0, l[i + 1].trim()[0] === "=" ? "#" : "##", s.trim(), 1]))) {
        const h = el("h" + m[1].length);
        line(h, m[2]);
        let id = h.textContent.trim().toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, "").replace(/\s/g, "-") || "part";
        const k = names.get(id) || 0;
        names.set(id, k + 1);
        h.id = k ? id + "-" + k : id;
        heads.push([m[1].length, h]);
        to.append(h);
        i += m[3] === 1 ? 2 : 1;
      } else if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(s)) { to.append(el("hr")); i++; }
      else if (/^\s{0,3}>/.test(s)) {
        const c = [];
        for (; i < l.length && l[i].trim() && (/^\s{0,3}>/.test(l[i]) || c.length); i++) c.push(l[i].replace(/^\s{0,3}> ?/, ""));
        const b = el("blockquote");
        blocks(b, c);
        to.append(b);
      } else if (/\|/.test(s) && l[i + 1] && /^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$/.test(l[i + 1]) && /\|/.test(l[i + 1])) {
        const cells = r => r.trim().replace(/^\||\|$/g, "").split(/(?<!\\)\|/).map(x => x.trim().replace(/\\\|/g, "|"));
        const t = el("table"), row = (r, tag) => { const e = el("tr"); for (const c of cells(r)) { const d = el(tag); line(d, c); e.append(d); } t.append(e); };
        row(s, "th");
        for (i += 2; i < l.length && /\|/.test(l[i]); i++) row(l[i], "td");
        to.append(t);
      } else if ((m = /^(\s*)([-*+]|\d+[.)])\s+/.exec(s))) {
        const deep = m[1].length, num = /\d/.test(m[2]), u = el(num ? "ol" : "ul");
        if (num) u.start = parseInt(m[2]);
        while (i < l.length) {
          const q = /^(\s*)([-*+]|\d+[.)])\s+(.*)/.exec(l[i]);
          if (!q || q[1].length < deep || q[1].length > deep + 1 || /\d/.test(q[2]) !== num) break;
          const c = [q[3]], w = q[1].length + q[2].length + 1;
          for (i++; i < l.length; i++) {
            if (!l[i].trim()) { if (l[i + 1] && /^\s/.test(l[i + 1]) && l[i + 1].search(/\S/) > deep) { c.push(""); continue; } break; }
            if (l[i].search(/\S/) <= deep) break;
            c.push(l[i].slice(Math.min(w, l[i].search(/\S/))));
          }
          while (i < l.length && !l[i].trim() && /^(\s*)([-*+]|\d+[.)])\s+/.test(l[i + 1] || "")) i++;
          const li = el("li"), box = /^\[([ xX])\]\s+/.exec(c[0]);
          if (box) { const x = el("input"); x.type = "checkbox"; x.disabled = true; x.checked = box[1] !== " "; li.append(x, " "); c[0] = c[0].slice(box[0].length); }
          if (c.length === 1) line(li, c[0]);
          else { const first = []; while (c.length && c[0].trim() && !/^\s*([-*+]|\d+[.)])\s|^\s*(```|>|#)/.test(c[0])) first.push(c.shift()); if (first.length) line(li, first.join(" ")); blocks(li, c); }
          u.append(li);
        }
        to.append(u);
      } else if (/^ {4}|^\t/.test(s)) {
        const c = [];
        for (; i < l.length && (/^ {4}|^\t/.test(l[i]) || !l[i].trim()); i++) c.push(l[i].replace(/^ {4}|^\t/, ""));
        to.append(el("pre", "", el("code", "", c.join("\n").trimEnd())));
      } else {
        const c = [];
        for (; i < l.length && l[i].trim() && !(c.length && /^\s{0,3}(#{1,6}\s|>|```|~~~|([-*+]|\d+[.)])\s)/.test(l[i])); i++) c.push(/ {2,}$/.test(l[i]) ? l[i].trim() + "<br>" : l[i].trim());
        const p = el("p");
        line(p, c.join("\n").replace(/<(?!br\s*\/?>)\/?[a-z][^>]*>/gi, "").replace(/<!--[\s\S]*?-->/g, ""));
        if (p.childNodes.length && (p.textContent.trim() || p.querySelector("img"))) to.append(p);
      }
    }
  }

  // ---- JSON ----
  function tree(v, name, open, deep) {
    const key = name === null ? null : el("span", "k", (typeof name === "number" ? name : JSON.stringify(name)) + ": ");
    if (v && typeof v === "object") {
      const many = Array.isArray(v) ? v.length : Object.keys(v).length, d = el("details"), s = el("summary", "", key, el("span", "z", Array.isArray(v) ? `[ ${many} ]` : `{ ${many} }`));
      d.append(s);
      let made = false;
      const make = () => {
        if (made) return;
        made = true;
        const l = Array.isArray(v) ? v.map((x, i) => [i, x]) : Object.entries(v);
        const some = from => {
          for (const [k, x] of l.slice(from, from + 200)) d.append(tree(x, k, deep < 1 && l.length < 40, deep + 1));
          if (l.length > from + 200) { const b = el("button", "", "+ " + (l.length - from - 200)); b.onclick = () => { b.remove(); some(from + 200); }; d.append(b); }
        };
        some(0);
      };
      d.addEventListener("toggle", () => { if (d.open) make(); });
      if (open) { make(); d.open = true; }
      return d;
    }
    let val = el("span", typeof v === "string" ? "s" : typeof v === "number" ? "n" : "z");
    if (typeof v === "string" && /^https?:\/\/\S+$/.test(v)) { const a = el("a", "", JSON.stringify(v)); a.href = v; val.append(a); } else val.append(JSON.stringify(v));
    return el("div", "r", key, val);
  }

  // ---- put in the text's place ----
  const page = el("div", "q"), main = el("main"), bar = el("div", "bar");
  const ar = /^ar/.test(navigator.language), say = (en, a) => ar ? a : en;
  const btn = (t, f) => { const b = el("button", "", t); b.onclick = () => f(b); bar.append(b); return b; };
  if (json) {
    let v;
    try { v = JSON.parse(text); } catch (e) { return; }
    const t = el("div", "t", tree(v, null, true, 0));
    t.dir = "ltr";
    if (!document.title) try { document.title = decodeURIComponent(location.pathname.split("/").pop()) || location.hostname; } catch (e) { }
    main.append(bar, t);
    btn(say("Fold All", "طيّ الكل"), () => { for (const d of t.querySelectorAll("details details")) d.open = false; });
    btn(say("Copy", "نسخ"), b => { navigator.clipboard.writeText(JSON.stringify(v, null, 2)).then(() => { b.textContent = say("Copied", "نُسخ"); }); });
  } else {
    const body = text.replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n").replace(/^---\n[\s\S]*?\n---\n/, "");
    const art = el("article");
    art.dir = "auto";
    blocks(art, body.split("\n"));
    main.append(bar, art);
    if (heads.length > 2) {
      const nav = el("nav"), top = Math.min(...heads.map(h => h[0]));
      for (const [d, h] of heads.slice(0, 200)) { if (d > top + 2) continue; const a = el("a", "", h.textContent); a.href = "#" + h.id; a.style.paddingInlineStart = 8 + (d - top) * 14 + "px"; nav.append(a); }
      page.append(nav);
    }
    if (heads.length) document.title = heads[0][1].textContent;
    if (window.qawsSend) btn(say("Keep as a Note", "حفظ كملاحظة"), b => { window.qawsSend({ t: "tonote", title: document.title, text: body.slice(0, 200000) }); b.textContent = say("Kept", "حُفظت"); });
  }
  const style = el("style", "", css);
  btn(say("As It Came", "كما هو"), b => {
    const raw = page.contains(main) && !page.hidden;
    page.hidden = raw; pre.hidden = !raw;
    style.disabled = raw;
    if (raw) { b.remove(); document.body.prepend(bar); bar.replaceChildren(b); b.textContent = say("As a Page", "كصفحة"); } else location.reload();
  });
  page.append(main);
  document.head.append(style);
  pre.hidden = true;
  document.body.append(page);
  if (location.hash) { const e = document.getElementById(decodeURIComponent(location.hash.slice(1))); if (e) e.scrollIntoView(); }
})();
