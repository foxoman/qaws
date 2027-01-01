// Files dragged from another app onto the page. Android gives them to QawsDrop.java, which sends the position while the
// finger moves and the content after the drop, in parts. The engine itself only accepts text. Loaded by content.js on
// first use.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  let over = null, frame = null, coming = null;

  function spot(m) {
    const v = visualViewport, w = v ? v.width : innerWidth;
    const x = m.x * w + (v ? v.offsetLeft : 0), y = m.y * w + (v ? v.offsetTop : 0);
    let e = document.elementFromPoint(x, y);
    while (e && e.shadowRoot) {
      const i = e.shadowRoot.elementFromPoint(x, y);
      if (!i || i === e) break;
      e = i;
    }
    return { x, y, e };
  }
  // The file field at this place: the field itself, or the one its label belongs to.
  function field(e) {
    if (!e || !e.closest) return null;
    if (e.matches("input[type=file]")) return e.disabled ? null : e;
    const l = e.closest("label");
    const f = l && (l.control || l.querySelector("input[type=file]"));
    return f && f.type === "file" && !f.disabled ? f : null;
  }
  function bag(files) {
    const d = new DataTransfer();
    for (const f of files) d.items.add(f);
    return d;
  }
  // For events: a page cannot read files that were added by a script of an add-on, so the page's own object adds them.
  function bagOfPage(files) {
    try {
      const d = new window.wrappedJSObject.DataTransfer();
      for (const f of files) d.items.add(f);
      return d;
    } catch (e) { return bag(files); }
  }
  const fire = (e, type, s, d) => {
    const v = new DragEvent(type, { bubbles: true, cancelable: type !== "dragleave", composed: true, clientX: s.x, clientY: s.y, screenX: s.x, screenY: s.y, dataTransfer: d });
    return !e.dispatchEvent(v);                  // true: the page takes it
  };
  // While dragging the page may only know that files are coming, not which.
  const blank = () => bagOfPage([new File([], "file")]);

  function mark(f) {
    if (!f) { if (frame) { frame.remove(); frame = null; } return; }
    if (!frame) {
      frame = document.createElement("div");
      document.documentElement.appendChild(frame);
    }
    const r = f.getBoundingClientRect(), z = document.documentElement.currentCSSZoom || 1;
    const q = r.width > 4 && r.height > 4 ? r : (f.labels && f.labels[0] || f.parentElement || f).getBoundingClientRect();
    frame.style.cssText = `all:initial;position:fixed;z-index:2147483647;pointer-events:none;zoom:${1 / z};border:2px solid #0a59f7;border-radius:8px;background:#0a59f71a;` +
      `left:${q.left - 4}px;top:${q.top - 4}px;width:${q.width + 4}px;height:${q.height + 4}px`;
  }
  function leave(s) {
    if (over) fire(over, "dragleave", s || { x: 0, y: 0 }, blank());
    over = null;
    mark(null);
  }
  function drag(m) {
    if (m.off) { leave(); return; }
    const s = spot(m);
    if (!s.e) return;
    if (s.e !== over) {
      const was = over;
      over = s.e;
      fire(over, "dragenter", s, blank());
      if (was) fire(was, "dragleave", s, blank());
      mark(field(over));
    }
    fire(over, "dragover", s, blank());
  }

  // Text at the place where it was dropped: into the field there, or as a drop event if the page takes it.
  function words(m) {
    const s = spot(m), e = s.e && s.e.closest("input:not([type=file]), textarea, [contenteditable]:not([contenteditable=false])");
    if (e) {
      e.focus();
      if (e.isContentEditable) {
        const c = document.caretPositionFromPoint(s.x, s.y);
        if (c) getSelection().collapse(c.offsetNode, c.offset);
      }
      document.execCommand("insertText", false, m.words);
      return;
    }
    const d = bagOfPage([]);
    d.setData("text/plain", m.words);
    if (s.e && fire(s.e, "dragover", s, d)) fire(s.e, "drop", s, d);
  }

  // `m.files`: name, type and size. Asks for the content only if the place takes files.
  function drop(m) {
    drag(m);
    const s = spot(m), f = field(s.e), takes = !!f || (!!s.e && fire(s.e, "dragover", s, blank()));
    if (!takes) { leave(s); qawsSend({ t: "drop", n: m.n, no: true }); return; }
    mark(f);
    coming = { n: m.n, e: s.e, f, s, files: m.files, at: 0, parts: [], done: [] };
    qawsSend({ t: "drop", n: m.n, file: 0 });
  }
  function part(m) {
    const c = coming;
    if (!c || m.n !== c.n) return;
    if (m.bad) { coming = null; leave(c.s); return; }
    if (m.data) {
      const t = atob(m.data), b = new Uint8Array(t.length);
      for (let i = 0; i < t.length; i++) b[i] = t.charCodeAt(i);
      c.parts.push(new Blob([b]));
    }
    if (!m.end) { qawsSend({ t: "drop", n: c.n, file: c.at }); return; }
    const i = c.files[c.at];
    c.done.push(new File(c.parts, i.name, { type: i.type, lastModified: i.date || Date.now() }));
    c.parts = [];
    if (++c.at < c.files.length) { qawsSend({ t: "drop", n: c.n, file: c.at }); return; }
    coming = null;
    mark(null);
    over = null;
    if (!c.e.isConnected) { qawsSend({ t: "drop", n: c.n, no: true }); return; }
    if (c.f) {
      // a plain file field
      const d = bag(c.f.multiple ? c.done : c.done.slice(0, 1));
      c.f.files = d.files;
      c.f.dispatchEvent(new Event("input", { bubbles: true, composed: true }));
      c.f.dispatchEvent(new Event("change", { bubbles: true }));
    } else {
      const d = bagOfPage(c.done);
      fire(c.e, "dragover", c.s, d);
      fire(c.e, "drop", c.s, d);
    }
    qawsSend({ t: "drop", n: c.n, ok: c.done.length });
  }

  qawsMore.drop = m => { if (m.t === "drag") drag(m); else if (m.words) words(m); else if (m.files) drop(m); else part(m); };
})();
