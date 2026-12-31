// apps/page2.js: what the scripts of a page call, part two: the elements of HTML, forms, and elements of the page's own kinds.
// ---------------------------------------------------------------- any element
class Attr {
  constructor(e, n, v) { hide(this, 'e_', e); hide(this, 'v_', v); this.name = this.localName = this.nodeName = n; this.specified = true; this.namespaceURI = null; this.prefix = null; this.nodeType = 2; }
  get value() { return this.e_ ? $.ga(this.e_, this.name) ?? this.v_ : this.v_; }
  set value(v) { this.v_ = String(v); if (this.e_) this.e_.setAttribute(this.name, v); }
  get nodeValue() { return this.value; } get textContent() { return this.value; } get ownerElement() { return this.e_; }
}
class NamedNodeMap extends Array { getNamedItem(k) { return this.find(a => a.name === k) || null; } item(i) { return this[i] || null; } setNamedItem(a) { return this.e_.setAttributeNode(a); } removeNamedItem(k) { this.e_.removeAttribute(k); } }
const setInner = (e, v) => {
  const at = e.localName === 'template' ? e.content : e, old = watchers.length ? [...at.childNodes] : null;
  empty(at); $.parse(at, str(v)); if (old) note({ type: 'childList', removedNodes: old, addedNodes: [...at.childNodes] }, at);
  // scripts that come this way do not run
  for (const s of $.find(at, 0, 'script')) ran.add(s);
  if (connected(at)) { mediaIn(at); for (const l of $.find(at, 0, 'link')) sheetIn(l); if (customs.size) for (const c of at.children) begun(c); }
};
// HTML as nodes, read as if it stood in ctx
const parseIn = (ctx, html) => { const t = $.node(ELEMENT, ctx && ctx.localName ? ctx.localName : 'body'), f = $.node(FRAG); $.parse(t, str(html)); while (t.firstChild) $.ins(f, t.firstChild); return f; };
class DOMRectReadOnly {
  constructor(x = 0, y = 0, w = 0, h = 0) { this.x = x; this.y = y; this.width = w; this.height = h; }
  get left() { return this.x; } get top() { return this.y; } get right() { return this.x + this.width; } get bottom() { return this.y + this.height; }
  toJSON() { const { x, y, width, height, top, right, bottom, left } = this; return { x, y, width, height, top, right, bottom, left }; }
}
class DOMRect extends DOMRectReadOnly { }
// where e is on the page: x, y, width, height, then how much of these are borders; null when it is not shown
const boxOf = e => $.box(e);
// properties that stand for an attribute: name: 'kind attribute default', the kind s text, b there or not, n a number, u an address
const reflect = (C, o) => {
  for (const k in o) {
    const [kind, at = k.toLowerCase(), d] = o[k].split(' ');
    const get = { s() { return $.ga(this, at) || ''; }, b() { return $.ga(this, at) !== null; }, n() { const v = parseInt($.ga(this, at), 10); return isNaN(v) ? +(d || 0) : v; }, u() { const v = $.ga(this, at); return v === null ? '' : absURL(v); } }[kind];
    const set = kind === 'b' ? function (v) { this.toggleAttribute(at, !!v); } : function (v) { this.setAttribute(at, v); };
    Object.defineProperty(C.prototype, k, { get, set, configurable: true, enumerable: true });
  }
};
const isRoot = e => e === document.documentElement || e === document.body;
class Element extends Node {
  get tagName() { const n = $.get(this, NAME); return $.get(this, NS) === 1 ? n : n.toUpperCase(); }
  get localName() { return $.get(this, NAME); }
  get namespaceURI() { return $.get(this, NS) === 1 ? SVGNS : HTMLNS; }
  get prefix() { return null; }
  get className() { return $.ga(this, 'class') || ''; } set className(v) { this.setAttribute('class', v); }
  get classList() { return new DOMTokenList(this, 'class'); } set classList(v) { this.setAttribute('class', v); }
  get attributes() { const a = Object.setPrototypeOf($.names(this).map(k => new Attr(this, k, '')), NamedNodeMap.prototype); hide(a, 'e_', this); for (const x of a) if (!(x.name in a)) hide(a, x.name, x); return a; }
  getAttribute(k) { k = String(k); const v = $.ga(this, k); return v === null && !$.get(this, NS) ? $.ga(this, k.toLowerCase()) : v; }
  setAttribute(k, v) {
    k = String(k); v = String(v); if (!k || /[\s"'<>/=]/.test(k)) throw err('InvalidCharacterError', "'" + k + "' is not a valid attribute name."); if (!$.get(this, NS)) k = k.toLowerCase();
    const o = watchers.length || made.has(this) ? $.ga(this, k) : null; $.sa(this, k, v); wrote(this, k, o, v);
  }
  removeAttribute(k) { k = String(k); if (!$.get(this, NS)) k = k.toLowerCase(); const o = $.ga(this, k); if (o === null) return; $.ra(this, k); wrote(this, k, o, null); }
  hasAttribute(k) { return this.getAttribute(k) !== null; } hasAttributes() { return $.names(this).length > 0; } getAttributeNames() { return $.names(this); }
  toggleAttribute(k, f) { const h = this.hasAttribute(k); if (h && f !== true) { this.removeAttribute(k); return false; } if (!h && f !== false) { this.setAttribute(k, ''); return true; } return h; }
  getAttributeNS(_, k) { return this.getAttribute(k); } setAttributeNS(_, k, v) { this.setAttribute(k, v); } removeAttributeNS(_, k) { this.removeAttribute(k); } hasAttributeNS(_, k) { return this.hasAttribute(k); }
  getAttributeNode(k) { return this.hasAttribute(k) ? new Attr(this, k, '') : null; } setAttributeNode(a) { this.setAttribute(a.name, a.value); a.e_ = this; return null; } removeAttributeNode(a) { this.removeAttribute(a.name); return a; }
  get innerHTML() { return $.html(this, 0); } set innerHTML(v) { setInner(this, v); }
  get outerHTML() { return $.html(this, 1); } set outerHTML(v) { const p = this.parentNode; if (p) p.replaceChild(parseIn(p, v), this); }
  getHTML() { return $.html(this, 0); } setHTMLUnsafe(v) { setInner(this, v); }
  insertAdjacentHTML(w, h) { const f = parseIn(/^(afterbegin|beforeend)$/i.test(w) ? this : this.parentNode, h); for (const s of $.find(f, 0, 'script')) ran.add(s); this.insertAdjacentElement(w, f); }
  insertAdjacentText(w, t) { this.insertAdjacentElement(w, new Text(t)); }
  insertAdjacentElement(w, n) {
    const p = this.parentNode; w = String(w).toLowerCase();
    if (w === 'afterbegin') this.insertBefore(n, this.firstChild); else if (w === 'beforeend') this.appendChild(n); else if (w === 'beforebegin') { if (p) p.insertBefore(n, this); } else if (w === 'afterend') { if (p) p.insertBefore(n, this.nextSibling); } else throw err('SyntaxError', "The value provided ('" + w + "') is not one of 'beforebegin', 'afterbegin', 'beforeend', or 'afterend'.");
    return n;
  }
  matches(s) { return hits(this, plan(String(s)), null); } webkitMatchesSelector(s) { return this.matches(s); }
  closest(s) { const p = plan(String(s)); for (let e = this; e; e = e.parentElement) if (hits(e, p, this)) return e; return null; }
  getBoundingClientRect() { const b = boxOf(this); return b ? new DOMRect(b[0], b[1] - $.view()[3], b[2], b[3]) : new DOMRect(); }
  getClientRects() { const b = boxOf(this); return b ? [this.getBoundingClientRect()] : []; }
  get clientWidth() { if (this === document.documentElement) return $.view()[0]; const b = boxOf(this); return b ? Math.max(0, Math.round(b[2] - b[4])) : 0; }
  get clientHeight() { if (this === document.documentElement) return $.view()[1]; const b = boxOf(this); return b ? Math.max(0, Math.round(b[3] - b[5])) : 0; }
  get clientLeft() { const b = boxOf(this); return b ? b[4] >> 1 : 0; } get clientTop() { const b = boxOf(this); return b ? b[5] >> 1 : 0; }
  get scrollWidth() { return isRoot(this) ? $.view()[4] : this.clientWidth; } get scrollHeight() { return isRoot(this) ? $.view()[5] : this.clientHeight; }
  get scrollTop() { return isRoot(this) ? $.view()[3] : 0; } set scrollTop(v) { this.scrollTo(0, v); } get scrollLeft() { return 0; } set scrollLeft(v) { }
  scrollTo(a, b) { if (isRoot(this)) W.scrollTo(a, b); } scroll(a, b) { this.scrollTo(a, b); } scrollBy(a, b) { if (isRoot(this)) W.scrollBy(a, b); }
  scrollIntoView(o) { const b = boxOf(this), v = $.view(); if (!b) return; const w = o && o.block; if (w === 'nearest' && b[1] >= v[3] && b[1] + b[3] <= v[3] + v[1]) return; W.scrollTo(0, w === 'center' ? b[1] - (v[1] - b[3]) / 2 : w === 'end' || o === false ? b[1] + b[3] - v[1] : b[1]); }
  // what is in a shadow root is shown in place of the element's own nodes, which go where a <slot> stands
  attachShadow(o) { if (this.shadow_) throw err('NotSupportedError', "Failed to execute 'attachShadow' on 'Element': Shadow root cannot be created on a host which already hosts a shadow tree."); const r = Object.setPrototypeOf($.node(FRAG), ShadowRoot.prototype); hide(r, 'host', this); hide(r, 'mode', o && o.mode || 'open'); hide(this, 'shadow_', r); $.set(this, MORE, r); return r; }
  get shadowRoot() { return this.shadow_ && this.shadow_.mode === 'open' ? this.shadow_ : null; }
  setPointerCapture() { } releasePointerCapture() { } hasPointerCapture() { return false; } requestFullscreen() { return Promise.reject(new TypeError('Fullscreen is not available')); }
  // no picture between the first and the last: the end is there at once
  animate(f, o) {
    const a = new EventTarget(), ms = typeof o === 'number' ? o : +(o && o.duration) || 0, l = Array.isArray(f) ? f[f.length - 1] : null; let done;
    a.finished = new Promise(r => { done = r; }); a.playState = 'running'; a.currentTime = 0; a.effect = null; a.onfinish = null;
    const end = () => { if (a.playState === 'finished') return; a.playState = 'finished'; a.currentTime = ms; if (l && o && o.fill === 'forwards' && this.style) for (const k in l) if (k !== 'offset' && k !== 'easing') this.style[k] = l[k]; done(a); if (typeof a.onfinish === 'function') a.onfinish(new Event('finish')); fire(a, 'finish'); };
    a.play = a.pause = a.reverse = a.updatePlaybackRate = () => { }; a.cancel = () => { a.playState = 'finished'; }; a.finish = end; setTimeout(end, ms); return a;
  }
  getAnimations() { return []; }
  checkVisibility() { return !!boxOf(this); }
}
mix(Element, ChildNode); mix(Element, ParentNode); own(Element.prototype, ['nextElementSibling', 'previousElementSibling']);
reflect(Element, { id: 's', slot: 's', role: 's', ariaLabel: 's aria-label', ariaExpanded: 's aria-expanded', ariaHidden: 's aria-hidden', part: 's' });
// attribute k of e was o and is v
function wrote(e, k, o, v) {
  if (watchers.length) note({ type: 'attributes', attributeName: k, oldValue: o }, e);
  if (k.startsWith('on')) { const m = ons.get(e); if (m) delete m[k.slice(2)]; }
  if (e.set_) e.set_(k, v);
  if (made.has(e)) { const l = e.constructor.observedAttributes; if (l && l.includes(k)) calling(e, 'attributeChangedCallback', k, o, v, null); }
}

// ---------------------------------------------------------------- elements of the page's own kinds
const customs = new Map(), waiting = new Map(), made = new WeakSet(), byClass = new Map(); let being = null;
function upgrade(e) {
  if (e.nodeType !== ELEMENT || made.has(e)) return;
  const is = $.ga(e, 'is'), C = customs.get(is || $.get(e, NAME)); if (!C) return;
  made.add(e); Object.setPrototypeOf(e, C.prototype); being = e;
  try { new C(); } catch (x) { report(x); } finally { being = null; }
  const l = C.observedAttributes; if (l) for (const k of $.names(e)) if (l.includes(k)) calling(e, 'attributeChangedCallback', k, null, $.ga(e, k), null);
}
const customElements = {
  define(n, C, o) {
    n = String(n); if (typeof C !== 'function') throw new TypeError('The constructor is not a function'); if (customs.has(n)) throw err('NotSupportedError', 'the name "' + n + '" has already been used with this registry'); if (!/^[a-z][^A-Z\s]*-/.test(n)) throw err('SyntaxError', '"' + n + '" is not a valid custom element name');
    const base = o && o.extends; customs.set(n, C); byClass.set(C, base || n);
    for (const e of base ? select(document, base + '[is="' + n + '"]') : $.find(document, 0, n)) { upgrade(e); calling(e, 'connectedCallback'); }
    const w = waiting.get(n); if (w) { waiting.delete(n); w.f(C); }
  },
  get: n => customs.get(n), getName: C => byClass.get(C) || null, upgrade(r) { upgrade(r); for (const e of $.find(r, 0, '*')) upgrade(e); },
  whenDefined(n) { if (customs.has(n)) return Promise.resolve(customs.get(n)); let w = waiting.get(n); if (!w) { w = {}; w.p = new Promise(f => { w.f = f; }); waiting.set(n, w); } return w.p; },
};

// ---------------------------------------------------------------- HTML elements
let focused = null, over = null;
const styles = new WeakMap();
class HTMLElement extends Element {
  constructor() {
    const C = new.target, n = byClass.get(C); if (!n) throw new TypeError('Illegal constructor');
    let e = being; if (e) being = null; else { e = Object.setPrototypeOf($.node(ELEMENT, n), C.prototype); made.add(e); }
    return e;
  }
  get style() { let s = styles.get(this); if (!s) styles.set(this, s = styleOf(this)); return s; } set style(v) { this.setAttribute('style', v); }
  get dataset() {
    const e = this, at = k => 'data-' + String(k).replace(/[A-Z]/g, c => '-' + c.toLowerCase());
    return new Proxy({}, {
      get: (t, k) => typeof k === 'symbol' ? undefined : $.ga(e, at(k)) ?? Object.prototype[k], set: (t, k, v) => { e.setAttribute(at(k), v); return true; }, has: (t, k) => $.ga(e, at(k)) !== null, deleteProperty: (t, k) => { e.removeAttribute(at(k)); return true; },
      ownKeys: () => $.names(e).filter(k => k.startsWith('data-')).map(k => k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase())), getOwnPropertyDescriptor: (t, k) => { const v = $.ga(e, at(k)); return v === null ? undefined : { value: v, writable: true, enumerable: true, configurable: true }; },
    });
  }
  get innerText() { return words(this); } set innerText(v) { empty(this); str(v).split('\n').forEach((l, i) => { if (i) this.appendChild($.node(ELEMENT, 'br')); if (l) this.appendChild(new Text(l)); }); }
  get outerText() { return words(this); }
  get hidden() { return $.ga(this, 'hidden') !== null; } set hidden(v) { this.toggleAttribute('hidden', !!v); }
  get offsetWidth() { const b = boxOf(this); return b ? Math.round(b[2]) : 0; } get offsetHeight() { const b = boxOf(this); return b ? Math.round(b[3]) : 0; }
  get offsetParent() { if (!boxOf(this) || isRoot(this)) return null; for (let p = this.parentElement; p; p = p.parentElement) if (p === document.body || computed(p, 'position') !== 'static' || /^(td|th|table)$/.test(p.localName)) return p; return null; }
  get offsetTop() { return offset(this, 1); } get offsetLeft() { return offset(this, 0); }
  get tabIndex() { const v = parseInt($.ga(this, 'tabindex'), 10); return isNaN(v) ? (/^(button|input|select|textarea|summary)$/.test(this.localName) || (this.localName === 'a' && $.ga(this, 'href') !== null) ? 0 : -1) : v; } set tabIndex(v) { this.setAttribute('tabindex', v); }
  get isContentEditable() { const e = this.closest('[contenteditable]'); return !!e && $.ga(e, 'contenteditable') !== 'false'; } get contentEditable() { return ($.ga(this, 'contenteditable') ?? 'inherit') || 'true'; } set contentEditable(v) { this.setAttribute('contenteditable', v); }
  focus() { if (focused !== this && canFocus(this)) { setFocus(this); $.focus(this); } }
  blur() { if (focused === this) { setFocus(null); $.focus(null); } }
  click() { if (!('disabled' in this && isOff(this))) press(this, { bubbles: true, cancelable: true, composed: true, view: W, detail: 0 }, 1); }
  showPopover() { this.setAttribute('data-popover-open', ''); } hidePopover() { this.removeAttribute('data-popover-open'); } togglePopover() { this.toggleAttribute('data-popover-open'); }
  attachInternals() { return { setFormValue() { }, setValidity() { }, states: new Set(), shadowRoot: this.shadow_ || null }; }
}
reflect(HTMLElement, { title: 's', lang: 's', dir: 's', accessKey: 's', draggable: 'b', autofocus: 'b', nonce: 's', inputMode: 's', enterKeyHint: 's', popover: 's' }); addOn(HTMLElement.prototype, HANDLERS);
const offset = (e, i) => { const b = boxOf(e), p = b && e.offsetParent, q = p && p !== document.body ? boxOf(p) : null; return b ? Math.round(b[i] - (q ? q[i] : 0)) : 0; };
const canFocus = e => !!e.focus && (e.tabIndex >= 0 || $.ga(e, 'tabindex') !== null || e.isContentEditable) && !('disabled' in e && isOff(e));
// the keys go to e from now on; what had them before says so, and that it changed
function setFocus(e) {
  const o = focused; if (o === e) return; focused = e;
  if (o) { typed(o); fire(o, 'blur', FocusEvent, { relatedTarget: e }); fire(o, 'focusout', FocusEvent, { relatedTarget: e, bubbles: true }); }
  if (e) { if ('value' in e) hide(e, 'was_', e.value); fire(e, 'focus', FocusEvent, { relatedTarget: o }); fire(e, 'focusin', FocusEvent, { relatedTarget: o, bubbles: true }); }
}
const hand = f => { byHand = true; try { return f(); } finally { byHand = false; } };
// a field that someone changed says so once; what a script wrote into it is no change
let byHand = false; const same = e => { if (e === focused && !byHand) e.was_ = e.value; };
const typed = e => { if (e.was_ !== undefined && e.value !== e.was_) { e.was_ = e.value; fire(e, 'change', Event, { bubbles: true }); } };
// the text of e as it is seen
const words = n => {
  let r = ''; const line = k => { r = r.replace(/ +$/, ''); if (r) while (!r.endsWith('\n'.repeat(k))) r += '\n'; };
  const go = e => {
    for (let c = e.firstChild; c; c = c.nextSibling) {
      if (c.nodeType === TEXT) { const t = c.data.replace(/\s+/g, ' '); r += !r || /\s$/.test(r) ? t.replace(/^ /, '') : t; continue; } if (c.nodeType !== ELEMENT) continue; const t = c.localName;
      if (/^(script|style|noscript|template|head|textarea|select)$/.test(t) || $.st(c, 0) === 0) continue; if (t === 'br') { r = r.replace(/ +$/, '') + '\n'; continue; } if (t === 'td' || t === 'th') { go(c); let x = c.nextElementSibling; if (x) r += '\t'; continue; }
      const d = $.st(c, 0), b = d === null ? /^(p|div|section|article|ul|ol|li|h[1-6]|table|tr|header|footer|main|nav|pre|blockquote|form|dl|dt|dd)$/.test(t) : d === 1 || d === 4 || d === 5 || d === 6 || d === 9 || d === 10, k = t === 'p' ? 2 : 1; if (b) line(k); if (t === 'pre') r += $.text(c); else go(c); if (b) line(k);
    }
  };
  if ($.st(n, 0) === null || $.st(n, 0) === 0) return $.text(n); go(n); return r.replace(/^\n+|\s+$/g, '');
};

const H = {}, tags = {};
// a class of elements: the names in HTML, the class's own name, the properties that stand for attributes, the class when it has more
const el = (names, name, props, body) => { const C = body || { [name]: class extends HTMLElement { } }[name]; if (props) reflect(C, props); H[name] = C; for (const t of names.split(' ')) if (t) tags[t] = C.prototype; hide(W, name, C); return C; };
for (const [t, n] of Object.entries({ html: 'Html', head: 'Head', body: 'Body', div: 'Div', span: 'Span', p: 'Paragraph', br: 'BR', hr: 'HR', pre: 'Pre', ul: 'UList', ol: 'OList', li: 'LI', dl: 'DList', title: 'Title', picture: 'Picture', map: 'Map', data: 'Data', time: 'Time', menu: 'Menu', legend: 'Legend', embed: 'Embed', object: 'Object', param: 'Param', 'h1 h2 h3 h4 h5 h6': 'Heading', 'blockquote q': 'Quote', 'ins del': 'Mod', '': 'Unknown', caption: 'TableCaption' })) el(t, 'HTML' + n + 'Element');
el('meta', 'HTMLMetaElement', { name: 's', content: 's', httpEquiv: 's http-equiv' }); el('base', 'HTMLBaseElement', { href: 'u', target: 's' }); el('col colgroup', 'HTMLTableColElement', { span: 'n span 1' });
el('source', 'HTMLSourceElement', { src: 'u', type: 's', srcset: 's', media: 's', sizes: 's' }); el('track', 'HTMLTrackElement', { src: 'u', kind: 's', label: 's', srclang: 's' });
el('slot', 'HTMLSlotElement', { name: 's' }, class HTMLSlotElement extends HTMLElement { assignedNodes() { const h = this.getRootNode().host; return h ? [...h.childNodes].filter(c => (c.nodeType === ELEMENT && $.ga(c, 'slot') || '') === this.name) : []; } assignedElements() { return this.assignedNodes().filter(c => c.nodeType === ELEMENT); } });
const only = (e, ...t) => [...e.children].filter(c => t.includes(c.localName)), make = t => document.createElement(t);
el('table', 'HTMLTableElement', { border: 's', cellPadding: 's', cellSpacing: 's', width: 's' }, class HTMLTableElement extends HTMLElement {
  get rows() { const g = k => only(this, k).flatMap(x => only(x, 'tr')); return nodes([...g('thead'), ...only(this, 'tr', 'tbody').flatMap(x => x.localName === 'tr' ? [x] : only(x, 'tr')), ...g('tfoot')], HTMLCollection); }
  get tBodies() { return nodes(only(this, 'tbody'), HTMLCollection); } get tHead() { return only(this, 'thead')[0] || null; } get tFoot() { return only(this, 'tfoot')[0] || null; } get caption() { return only(this, 'caption')[0] || null; }
  insertRow(i = -1) { const r = this.rows, t = make('tr'); if (i >= 0 && i < r.length) r[i].before(t); else (this.tBodies.at(-1) || this.appendChild(make('tbody'))).appendChild(t); return t; } deleteRow(i) { this.rows.at(i).remove(); }
  createTHead() { if (!this.tHead) this.prepend(make('thead')); return this.tHead; } createTBody() { return this.appendChild(make('tbody')); } createTFoot() { return this.tFoot || this.appendChild(make('tfoot')); } createCaption() { if (!this.caption) this.prepend(make('caption')); return this.caption; } deleteTHead() { if (this.tHead) this.tHead.remove(); }
});
el('tbody thead tfoot', 'HTMLTableSectionElement', null, class HTMLTableSectionElement extends HTMLElement { get rows() { return nodes(only(this, 'tr'), HTMLCollection); } insertRow(i = -1) { const t = make('tr'); this.insertBefore(t, i < 0 ? null : this.rows[i] || null); return t; } deleteRow(i) { this.rows.at(i).remove(); } });
el('tr', 'HTMLTableRowElement', null, class HTMLTableRowElement extends HTMLElement { get cells() { return nodes(only(this, 'td', 'th'), HTMLCollection); } get rowIndex() { const t = this.closest('table'); return t ? t.rows.indexOf(this) : -1; } get sectionRowIndex() { return only(this.parentNode, 'tr').indexOf(this); } insertCell(i = -1) { const c = make('td'); this.insertBefore(c, i < 0 ? null : this.cells[i] || null); return c; } deleteCell(i) { this.cells.at(i).remove(); } });
el('td th', 'HTMLTableCellElement', { colSpan: 'n colspan 1', rowSpan: 'n rowspan 1', headers: 's', scope: 's' }, class HTMLTableCellElement extends HTMLElement { get cellIndex() { return this.parentNode && this.parentNode.cells ? this.parentNode.cells.indexOf(this) : -1; } });
class HyperLink extends HTMLElement { get origin() { try { return new URL(this.href).origin; } catch (_) { return ''; } } toString() { return this.href; } get relList() { return new DOMTokenList(this, 'rel'); } }
for (const k of ['protocol', 'host', 'hostname', 'port', 'pathname', 'search', 'hash', 'username', 'password']) Object.defineProperty(HyperLink.prototype, k, { get() { try { return new URL(this.href)[k]; } catch (_) { return k === 'protocol' ? ':' : ''; } }, set(v) { try { const u = new URL(this.href); u[k] = v; this.href = u.href; } catch (_) { } }, configurable: true });
const linkProps = { href: 'u', target: 's', rel: 's', download: 's', hreflang: 's', type: 's', ping: 's', referrerPolicy: 's' };
el('a', 'HTMLAnchorElement', linkProps, class HTMLAnchorElement extends HyperLink { get text() { return this.textContent; } set text(v) { this.textContent = v; } }); el('area', 'HTMLAreaElement', { ...linkProps, alt: 's', coords: 's', shape: 's' }, class HTMLAreaElement extends HyperLink { });
const HTMLImageElement = el('img', 'HTMLImageElement', { src: 'u', alt: 's', srcset: 's', sizes: 's', loading: 's', decoding: 's', crossOrigin: 's', useMap: 's', fetchPriority: 's', referrerPolicy: 's' }, class HTMLImageElement extends HTMLElement {
  get width() { const b = boxOf(this); return b ? Math.round(b[2]) : parseInt($.ga(this, 'width'), 10) || this.naturalWidth; } set width(v) { this.setAttribute('width', v); } get height() { const b = boxOf(this); return b ? Math.round(b[3]) : parseInt($.ga(this, 'height'), 10) || this.naturalHeight; } set height(v) { this.setAttribute('height', v); }
  get naturalWidth() { return this.size_ ? this.size_[0] : 0; } get naturalHeight() { return this.size_ ? this.size_[1] : 0; } get complete() { return !$.ga(this, 'src') || !!this.size_; } get currentSrc() { return this.src; }
  decode() { return this.complete ? Promise.resolve() : new Promise((f, r) => { this.addEventListener('load', () => f(), { once: true }); this.addEventListener('error', () => r(err('EncodingError')), { once: true }); }); }
  // one that is not in the document is only said to have come: it is fetched when it is shown
  set_(k, v) { if (k !== 'src') return; hide(this, 'size_', null); if (v) queue(() => { if (this.size_ || connected(this) || $.ga(this, 'src') !== v) return; this.size_ = [1, 1]; fire(this, 'load'); }); }
});
const HTMLScriptElement = el('script', 'HTMLScriptElement', { src: 'u', type: 's', charset: 's', defer: 'b', async: 'b', noModule: 'b', crossOrigin: 's', integrity: 's', referrerPolicy: 's' }, class HTMLScriptElement extends HTMLElement { get text() { return $.text(this); } set text(v) { this.textContent = v; } static supports(t) { return /^(classic|module|importmap)$/.test(t); } set_(k) { if (k === 'src' && connected(this)) runLater(this); } });
const splitRules = t => { const r = []; let d = 0, a = 0; for (let i = 0; i < t.length; i++) { const c = t[i]; if (c === '{') d++; else if (c === '}' && !--d) { r.push(t.slice(a, i + 1).trim()); a = i + 1; } } return r; };
const adopted = new Set();
class CSSStyleSheet {
  #r = null; constructor() { hide(this, 'node_', null); this.disabled = false; this.href = null; this.type = 'text/css'; this.title = null; this.media = []; }
  #l() { if (!this.#r) this.#r = (this.node_ && this.node_.localName === 'style' ? splitRules($.text(this.node_)) : []).map(r => this.#rule(r)); return this.#r; }
  #rule(t) { const b = t.indexOf('{'), s = t.slice(0, b).trim(); return { cssText: t, type: s.startsWith('@') ? 4 : 1, selectorText: s, parentStyleSheet: this, get style() { const e = $.node(ELEMENT, 'i'); $.sa(e, 'style', t.slice(b + 1, -1).trim()); return e.style; }, cssRules: [] }; }
  #put() { const t = this.#r.map(r => r.cssText).join('\n'); if (this.node_ && this.node_.localName === 'style') { empty(this.node_); $.ins(this.node_, $.node(TEXT, undefined, t)); } for (const f of adopted) f(); }
  get cssRules() { return this.#l(); } get rules() { return this.#l(); } get ownerNode() { return this.node_; }
  insertRule(r, i = 0) { this.#l().splice(i, 0, this.#rule(String(r).trim())); this.#put(); return i; } deleteRule(i) { this.#l().splice(i, 1); this.#put(); } addRule(s, b) { this.insertRule(s + '{' + b + '}', this.#l().length); return -1; } removeRule(i) { this.deleteRule(i); }
  replaceSync(t) { this.#r = splitRules(String(t)).map(r => this.#rule(r)); this.#put(); } replace(t) { this.replaceSync(t); return Promise.resolve(this); }
}
const sheetOf = e => { if (!connected(e)) return null; if (!e.sheet_) { const s = new CSSStyleSheet(); s.node_ = e; s.href = e.href || null; hide(e, 'sheet_', s); } return e.sheet_; };
el('style', 'HTMLStyleElement', { media: 's', type: 's' }, class HTMLStyleElement extends HTMLElement { get sheet() { return sheetOf(this); } get disabled() { return this.media === 'not all'; } set disabled(v) { this.media = v ? 'not all' : ''; } });
const HTMLLinkElement = el('link', 'HTMLLinkElement', { href: 'u', rel: 's', type: 's', media: 's', as: 's', crossOrigin: 's', integrity: 's', hreflang: 's', sizes: 's', disabled: 'b', referrerPolicy: 's' }, class HTMLLinkElement extends HTMLElement { get relList() { return new DOMTokenList(this, 'rel'); } get sheet() { return /stylesheet/i.test(this.rel) ? sheetOf(this) : null; } set_(k) { if ((k === 'href' || k === 'rel') && connected(this)) sheetIn(this); } });
const seenLinks = new WeakMap(), sheetIn = e => { const u = e.href, r = e.rel.toLowerCase(), k = r + ' ' + u; if (!u || seenLinks.get(e) === k) return; seenLinks.set(e, k); if (/\bstylesheet\b/.test(r)) $.sheet(e, u); else if (/preload|prefetch/.test(r)) queue(() => fire(e, 'load')); };
el('template', 'HTMLTemplateElement', null, class HTMLTemplateElement extends HTMLElement { get content() { let c = $.get(this, MORE); if (!c) { c = $.node(FRAG); $.set(this, MORE, c); } return c; } });
el('iframe', 'HTMLIFrameElement', { src: 'u', name: 's', width: 's', height: 's', allow: 's', sandbox: 's', loading: 's', srcdoc: 's' }, class HTMLIFrameElement extends HTMLElement { get contentWindow() { return null; } get contentDocument() { return null; } });
// sound and films: one element at a time has the readers (apps/webav.p), `live`; what the others were doing is kept here
const media = new WeakMap(); let live = null, acted = false;
const KINDS = /^(?:audio\/(?:mpeg|mp3|mp4|m4a|x-m4a|ogg|wav|wave|x-wav|flac|x-flac)|video\/(?:mp4|x-m4v|quicktime))$/i, CODES = /^\s*(?:avc[13]\b|mp4a\.(?:40|6[9b])|mp3|vorbis|flac|1$)/i;
const canPlay = t => { t = String(t); if (!KINDS.test(t.split(';')[0].trim())) return ''; const c = /codecs\s*=\s*"?([^"]*)/i.exec(t); return !c ? 'maybe' : c[1].split(',').every(x => CODES.test(x)) ? 'probably' : ''; };
const med = e => { let m = media.get(e); if (!m) { m = { url: '', t: 0, dur: NaN, paused: true, ended: false, seeking: false, vol: 1, muted: $.ga(e, 'muted') !== null, ready: 0, w: 0, h: 0, error: null, wait: [], rate: 1 }; media.set(e, m); } return m; };
const pickSource = e => { const s = e.src; if (s) return s; for (const c of e.children) if (c.localName === 'source' && c.src && (!c.type || canPlay(c.type))) return c.src; return ''; };
const now9 = () => $.av(live, 9), where = e => { const m = med(e); if (e === live) { const v = now9(); if (v[0] > 1) m.t = v[1] / 1000; } return m.t; };
const settle = (m, x) => { const l = m.wait; m.wait = []; for (const [ok, no] of l) x ? no(x) : ok(); };
const later = (e, ...l) => queue(() => { for (const k of l) fire(e, k); });
const halt = e => { const m = med(e); if (m.paused) return; where(e); m.paused = true; if (e === live) $.av(e, 2); later(e, 'timeupdate', 'pause'); settle(m, err('AbortError', 'The play() request was interrupted by a call to pause().')); };
// e gets the readers: the one that had them stops
const take = e => {
  const m = med(e); if (live === e && m.on === m.url) return; if (live && live !== e) { halt(live); med(live).on = ''; } live = e; m.on = m.url; m.error = null; $.av(e, 0, m.url); $.av(e, 4, Math.round(m.vol * 100)); $.av(e, 5, m.muted ? 1 : 0); $.av(e, 6, e.loop ? 1 : 0); if (m.t) $.av(e, 3, Math.round(m.t * 1000));
};
const noSource = e => { const m = med(e); m.error = { code: 4, message: 'MEDIA_ELEMENT_ERROR: Format error', MEDIA_ERR_SRC_NOT_SUPPORTED: 4 }; settle(m, err('NotSupportedError', 'Failed to load because no supported source was found.')); later(e, 'error'); };
// what e plays has changed, or it came into the page
const loadMedia = (e, again) => {
  const m = med(e), u = pickSource(e); if (u === m.url && !again) return; const had = m.url; if (live === e) { $.av(e, 7); live = null; } if (had) { settle(m, err('AbortError', 'The play() request was interrupted by a new load request.')); later(e, 'emptied'); }
  Object.assign(m, { url: u, on: '', t: 0, dur: NaN, ended: false, ready: 0, w: 0, h: 0, error: null, seeking: false }); if (!u) { if (e.src || e.children.length) noSource(e); return; }
  later(e, 'loadstart'); if (/^(?:blob|data):/i.test(u)) return noSource(e);
  if (e.autoplay && m.paused && (m.muted || acted)) { m.paused = false; later(e, 'play'); } else if (m.paused && e.preload === 'none' || live && !med(live).paused) return; take(e); if (!m.paused) $.av(e, 1);
};
const mediaIn = n => { for (const e of n.firstChild ? [n, ...$.find(n, 0, 'video'), ...$.find(n, 0, 'audio')] : [n]) if (e instanceof HTMLMediaElement) loadMedia(e); else if (e.localName === 'source' && e.parentNode instanceof HTMLMediaElement) loadMedia(e.parentNode); };
class HTMLMediaElement extends HTMLElement {
  get paused() { return med(this).paused; } get ended() { return med(this).ended; } get duration() { return med(this).dur; } get currentTime() { return where(this); } get seeking() { return med(this).seeking; }
  set currentTime(v) { v = Math.max(0, +v); if (!isFinite(v)) throw new TypeError('The provided double value is non-finite.'); const m = med(this); m.t = v; m.ended = false; m.seeking = true; if (this === live) $.av(this, 3, Math.round(v * 1000)); else m.seeking = false; later(this, 'seeking'); }
  get readyState() { return med(this).ready; } get networkState() { const m = med(this); return m.error ? 3 : !m.url ? 0 : m.ready > 3 ? 1 : 2; } get currentSrc() { return med(this).url; } get error() { return med(this).error; } get defaultMuted() { return $.ga(this, 'muted') !== null; } set defaultMuted(v) { this.toggleAttribute('muted', !!v); }
  get buffered() { const d = med(this).dur; return { length: d > 0 ? 1 : 0, start: () => 0, end: () => d }; } get seekable() { return this.buffered; } get played() { return this.buffered; } get textTracks() { return []; } get srcObject() { return null; } set srcObject(v) { }
  get volume() { return med(this).vol; } set volume(v) { v = +v; if (!(v >= 0 && v <= 1)) throw err('IndexSizeError', `The volume provided (${v}) is outside the range [0, 1].`); med(this).vol = v; if (this === live) $.av(this, 4, Math.round(v * 100)); later(this, 'volumechange'); }
  get muted() { return med(this).muted; } set muted(v) { v = !!v; const m = med(this); if (m.muted === v) return; m.muted = v; if (this === live) $.av(this, 5, v ? 1 : 0); later(this, 'volumechange'); }
  get playbackRate() { return med(this).rate; } set playbackRate(v) { med(this).rate = +v; } get defaultPlaybackRate() { return 1; } set defaultPlaybackRate(v) { }
  play() {
    const m = med(this); if (!m.url) loadMedia(this); if (!m.url || m.error) return Promise.reject(err('NotSupportedError', 'The element has no supported sources.'));
    if (!acted && !m.muted) return Promise.reject(err('NotAllowedError', "play() failed because the user didn't interact with the document first."));
    const p = new Promise((ok, no) => m.wait.push([ok, no])); p.catch(() => { }); if (!m.paused) { if (m.ready > 2 && !m.seeking) settle(m); return p; } if (m.ended) { m.t = 0; m.ended = false; } m.paused = false; later(this, 'play'); take(this); $.av(this, 1); return p;
  }
  pause() { halt(this); } load() { med(this).paused = true; loadMedia(this, true); } fastSeek(v) { this.currentTime = v; } canPlayType(t) { return canPlay(t); } addTextTrack() { return { mode: 'disabled', addCue() { } }; } captureStream() { throw err('NotSupportedError', 'Not supported'); }
  set_(k) { if (k === 'src') loadMedia(this, true); else if (k === 'loop' && this === live) $.av(this, 6, this.loop ? 1 : 0); }
}
const mediaTold = k => {
  const e = live; if (!e) return; const m = med(e), v = now9(); if (k === 8) { live = null; m.paused = true; m.on = ''; return noSource(e); } if (v[0] > 1) { m.dur = v[2] ? v[2] / 1000 : m.dur > 0 ? m.dur : Infinity; m.w = v[3]; m.h = v[4]; m.t = v[1] / 1000; }
  const say = (...l) => { for (const x of l) fire(e, x); };
  if (k === 1) { m.ready = 1; say('durationchange', ...(m.w ? ['resize'] : []), 'loadedmetadata'); } else if (k === 2) { if (m.ready < 4) { m.ready = 4; say('loadeddata', 'canplay', 'canplaythrough'); } } else if (k === 3) { m.ready = 4; settle(m); say('playing'); } else if (k === 4) { m.ready = 2; say('waiting'); } else if (k === 5) say('timeupdate');
  else if (k === 6) { if (m.seeking) { m.seeking = false; say('timeupdate', 'seeked'); } } else if (k === 7) { m.ended = true; m.paused = true; say('timeupdate', 'pause', 'ended'); }
};
// a press on the controls the browser draws itself
const mediaPress = (e, x, y) => { if (!(e instanceof HTMLMediaElement) || !e.controls) return; const v = $.av(e, 8, Math.round(x), Math.round(y + $.view()[3])); if ((v & 15) === 1) e.paused ? e.play() : e.pause(); else if ((v & 15) === 2) e.muted = !e.muted; else if ((v & 15) === 3) e.currentTime = Math.floor(v / 16) / 1000; };
el('', 'HTMLMediaElement', { src: 'u', autoplay: 'b', loop: 'b', controls: 'b', preload: 's', crossOrigin: 's' }, HTMLMediaElement); el('video', 'HTMLVideoElement', { poster: 'u', width: 'n', height: 'n', playsInline: 'b' }, class HTMLVideoElement extends HTMLMediaElement { get videoWidth() { return med(this).w; } get videoHeight() { return med(this).h; } }); el('audio', 'HTMLAudioElement', null, class HTMLAudioElement extends HTMLMediaElement { });
el('canvas', 'HTMLCanvasElement', { width: 'n width 300', height: 'n height 150' }, class HTMLCanvasElement extends HTMLElement { getContext() { return null; } toDataURL() { return 'data:,'; } toBlob(f) { queue(() => f(null)); } });
const numOf = (C, k, d) => Object.defineProperty(C.prototype, k, { get() { const v = parseFloat($.ga(this, k)); return isNaN(v) ? d : v; }, set(v) { this.setAttribute(k, v); }, configurable: true });
const HTMLProgressElement = el('progress', 'HTMLProgressElement'), HTMLMeterElement = el('meter', 'HTMLMeterElement'); for (const C of [HTMLProgressElement, HTMLMeterElement]) { numOf(C, 'value', 0); numOf(C, 'max', 1); numOf(C, 'min', 0); }
el('details', 'HTMLDetailsElement', { name: 's', open: 'b' }, class HTMLDetailsElement extends HTMLElement { set_(k) { if (k === 'open') queue(() => fire(this, 'toggle')); } });
el('dialog', 'HTMLDialogElement', { open: 'b' }, class HTMLDialogElement extends HTMLElement { show() { this.open = true; } showModal() { if (this.open) throw err('InvalidStateError', "Failed to execute 'showModal' on 'HTMLDialogElement': The element already has an 'open' attribute, and therefore cannot be opened modally."); this.open = true; hide(this, 'old_', focused); const e = $.find(this, 0, '*').find(canFocus) || this; setFocus(e); $.focus(e); } close(v) { if (!this.open) return; this.open = false; if (this.contains(focused)) { const o = this.old_; setFocus(o && connected(o) ? o : null); $.focus(focused); } if (v !== undefined) this.returnValue = String(v); queue(() => fire(this, 'close')); } });

// ---------------------------------------------------------------- forms
const formOf = e => { const id = $.ga(e, 'form'); return id ? document.getElementById(id) : e.closest('form'); };
// what is wrong with what a field holds, by the name validity has for it and in words; null when nothing is
const wrong = e => {
  if (e.odd_) return ['customError', e.odd_]; if (isOff(e) || e.readOnly) return null;
  const v = e.value, t = e.type, a = k => $.ga(e, k);
  if (e.required && (t === 'checkbox' ? !e.checked : t === 'radio' ? !group(e).some(r => r.checked) : !v)) return ['valueMissing', t === 'checkbox' ? 'Please check this box if you want to proceed.' : t === 'radio' ? 'Please select one of these options.' : t.startsWith('select') ? 'Please select an item in the list.' : 'Please fill out this field.'];
  if (!v || t === 'checkbox' || t === 'radio') return null;
  if (t === 'email' && !/^[^\s@]+@[^\s@]+$/.test(v)) return ['typeMismatch', 'Please enter an email address.']; if (t === 'url' && !/^[a-z][a-z0-9+.-]*:./i.test(v)) return ['typeMismatch', 'Please enter a URL.'];
  if (a('pattern')) try { if (!new RegExp('^(?:' + a('pattern') + ')$', 'u').test(v)) return ['patternMismatch', 'Please match the requested format.']; } catch (_) { }
  if (+a('minlength') > v.length) return ['tooShort', 'Please lengthen this text to ' + a('minlength') + ' characters or more.'];
  if (t === 'number' || t === 'range') { if (a('min') && +v < +a('min')) return ['rangeUnderflow', 'Value must be greater than or equal to ' + a('min') + '.']; if (a('max') && +v > +a('max')) return ['rangeOverflow', 'Value must be less than or equal to ' + a('max') + '.']; }
  return null;
};
const Control = {
  get form() { return formOf(this); }, get labels() { return nodes($.find(document, 0, 'label').filter(l => l.control === this)); }, get willValidate() { return !isOff(this); }, get validationMessage() { const w = wrong(this); return w ? w[1] : ''; },
  get validity() { const w = wrong(this), r = { valid: !w }; for (const k of ['valueMissing', 'typeMismatch', 'patternMismatch', 'tooLong', 'tooShort', 'rangeUnderflow', 'rangeOverflow', 'stepMismatch', 'badInput', 'customError']) r[k] = !!w && w[0] === k; return r; },
  checkValidity() { if (!wrong(this)) return true; fire(this, 'invalid', Event, { cancelable: true }); return false; }, reportValidity() { const r = this.checkValidity(); if (!r) this.focus(); return r; }, setCustomValidity(m) { hide(this, 'odd_', String(m)); },
};
const Typed = {
  select() { this.setSelectionRange(0, this.value.length); fire(this, 'select', Event, { bubbles: true }); }, setSelectionRange(a, b) { hide(this, 'sel_', [a, Math.max(a, b)]); }, get selectionDirection() { return 'none'; },
  setRangeText(t, a = this.selectionStart, b = this.selectionEnd) { const v = this.value; this.value = v.slice(0, a) + t + v.slice(b); },
  get selectionStart() { const n = this.value.length; return this.sel_ ? Math.min(this.sel_[0], n) : n; }, set selectionStart(v) { this.setSelectionRange(v, this.selectionEnd); }, get selectionEnd() { const n = this.value.length; return this.sel_ ? Math.min(this.sel_[1], n) : n; }, set selectionEnd(v) { this.setSelectionRange(Math.min(v, this.selectionStart), v); },
};
// the round boxes of which one can be ticked
const group = e => { const n = $.ga(e, 'name'), f = formOf(e); return n ? $.find(f || document, 0, 'input').filter(r => r.type === 'radio' && $.ga(r, 'name') === n && formOf(r) === f) : [e]; };
const TYPES = new Set('text button checkbox color date datetime-local email file hidden image month number password radio range reset search submit tel time url week'.split(' '));
const boxed = /^(checkbox|radio)$/, asAttr = /^(checkbox|radio|hidden|submit|button|reset|image)$/;
const HTMLInputElement = el('input', 'HTMLInputElement', { name: 's', placeholder: 's', defaultValue: 's value', defaultChecked: 'b checked', disabled: 'b', readOnly: 'b', required: 'b', multiple: 'b', min: 's', max: 's', step: 's', pattern: 's', autocomplete: 's', accept: 's', maxLength: 'n maxlength -1', minLength: 'n minlength -1', size: 'n size 20', alt: 's', src: 'u', formAction: 'u', formMethod: 's', formNoValidate: 'b' }, class HTMLInputElement extends HTMLElement {
  get type() { const t = ($.ga(this, 'type') || '').toLowerCase(); return TYPES.has(t) ? t : 'text'; } set type(v) { this.setAttribute('type', v); }
  get value() { const t = this.type, a = $.ga(this, 'value'); if (boxed.test(t)) return a ?? 'on'; if (t === 'file') return ''; const v = asAttr.test(t) ? a : $.get(this, VAL) ?? a; return v ?? (t === 'range' ? '50' : t === 'color' ? '#000000' : ''); }
  set value(v) { v = str(v); const t = this.type; if (asAttr.test(t)) this.setAttribute('value', v); else { if (t === 'number' && v && isNaN(+v)) v = ''; if ($.get(this, VAL) !== v) $.set(this, VAL, v); hide(this, 'sel_', null); } same(this); }
  get checked() { return $.get(this, ON) ?? $.ga(this, 'checked') !== null; } set checked(v) { v = !!v; if (v && this.type === 'radio') for (const r of group(this)) if (r !== this && r.checked) $.set(r, ON, false); if ($.get(this, ON) !== v) $.set(this, ON, v); }
  get valueAsNumber() { return this.value === '' ? NaN : +this.value; } set valueAsNumber(v) { this.value = String(v); } get valueAsDate() { const d = new Date(this.value); return isNaN(d) ? null : d; } get files() { return nodes([], HTMLCollection); } get list() { const i = $.ga(this, 'list'); return i ? document.getElementById(i) : null; }
  stepUp(n = 1) {
    const w = +this.step > 0 ? +this.step : 1, lo = $.ga(this, 'min') ? +this.min : -Infinity, hi = $.ga(this, 'max') ? +this.max : Infinity, b = isFinite(lo) ? lo : 0; let v = +this.value || 0; if (hi < lo) return;
    const k = +((v - b) / w).toFixed(9); v = b + (Number.isInteger(k) ? k + n : n > 0 ? Math.floor(k) + n : Math.ceil(k) + n) * w; if (v > hi) v = isFinite(lo) ? b + Math.floor((hi - b) / w) * w : hi; this.value = String(+Math.max(lo, v).toFixed(9));
  } stepDown(n = 1) { this.stepUp(-n); } showPicker() { }
});
mix(HTMLInputElement, Control); mix(HTMLInputElement, Typed);
const HTMLTextAreaElement = el('textarea', 'HTMLTextAreaElement', { name: 's', placeholder: 's', disabled: 'b', readOnly: 'b', required: 'b', rows: 'n rows 2', cols: 'n cols 20', maxLength: 'n maxlength -1', minLength: 'n minlength -1', wrap: 's', autocomplete: 's' }, class HTMLTextAreaElement extends HTMLElement {
  get type() { return 'textarea'; } get value() { return $.get(this, VAL) ?? $.text(this); } set value(v) { v = str(v).replace(/\r\n?/g, '\n'); if ($.get(this, VAL) !== v) $.set(this, VAL, v); hide(this, 'sel_', null); same(this); } get defaultValue() { return $.text(this); } set defaultValue(v) { this.textContent = v; } get textLength() { return this.value.length; }
});
mix(HTMLTextAreaElement, Control); mix(HTMLTextAreaElement, Typed);
const HTMLButtonElement = el('button', 'HTMLButtonElement', { name: 's', value: 's', disabled: 'b', formAction: 'u', formMethod: 's', formNoValidate: 'b' }, class HTMLButtonElement extends HTMLElement { get type() { const t = ($.ga(this, 'type') || '').toLowerCase(); return t === 'button' || t === 'reset' ? t : 'submit'; } set type(v) { this.setAttribute('type', v); } }); mix(HTMLButtonElement, Control);
const HTMLOptionElement = el('option', 'HTMLOptionElement', { disabled: 'b', defaultSelected: 'b selected' }, class HTMLOptionElement extends HTMLElement {
  get value() { return $.ga(this, 'value') ?? this.text; } set value(v) { this.setAttribute('value', v); } get text() { return $.text(this).replace(/\s+/g, ' ').trim(); } set text(v) { this.textContent = v; } get label() { return $.ga(this, 'label') || this.text; } set label(v) { this.setAttribute('label', v); } get index() { const s = this.closest('select'); return s ? optsOf(s).indexOf(this) : 0; } get form() { return this.closest('form'); }
  get selected() { const s = this.closest('select'); return s ? chosen(s).includes(this) : $.get(this, ON) ?? $.ga(this, 'selected') !== null; } set selected(v) { const s = this.closest('select'); if (s && !s.multiple && v) for (const o of optsOf(s)) $.set(o, ON, o === this); else $.set(this, ON, !!v); }
});
el('optgroup', 'HTMLOptGroupElement', { label: 's', disabled: 'b' });
const optsOf = s => $.find(s, 0, 'option');
const chosen = s => { const l = optsOf(s), r = l.filter(o => $.get(o, ON) ?? $.ga(o, 'selected') !== null); if (s.multiple) return r; if (r.length) return r.slice(-1); if (s.none_ || +$.ga(s, 'size') > 1) return []; const f = l.find(o => !isOff(o)); return f ? [f] : []; };
const HTMLSelectElement = el('select', 'HTMLSelectElement', { name: 's', disabled: 'b', required: 'b', multiple: 'b', size: 'n', autocomplete: 's' }, class HTMLSelectElement extends HTMLElement {
  get type() { return this.multiple ? 'select-multiple' : 'select-one'; } get selectedOptions() { return nodes(chosen(this), HTMLCollection); }
  get options() { const a = named(optsOf(this)), s = this; hide(a, 'add', (o, b) => s.add(o, b)); hide(a, 'remove', i => s.remove(i)); Object.defineProperty(a, 'selectedIndex', { get: () => s.selectedIndex, set: v => { s.selectedIndex = v; } }); return a; }
  get selectedIndex() { const c = chosen(this)[0]; return c ? optsOf(this).indexOf(c) : -1; } set selectedIndex(i) { hide(this, 'none_', i < 0); optsOf(this).forEach((o, k) => $.set(o, ON, k === +i)); }
  get value() { const c = chosen(this)[0]; return c ? c.value : ''; } set value(v) { v = str(v); this.selectedIndex = optsOf(this).findIndex(o => o.value === v); }
  get length() { return optsOf(this).length; } set length(n) { optsOf(this).slice(n).forEach(o => o.remove()); } item(i) { return optsOf(this)[i] || null; } namedItem(n) { return this.options.namedItem(n); }
  add(o, b) { this.insertBefore(o, typeof b === 'number' ? optsOf(this)[b] || null : b || null); } remove(i) { if (i === undefined) ChildNode.remove.call(this); else { const o = optsOf(this)[i]; if (o) o.remove(); } }
});
mix(HTMLSelectElement, Control);
const controls = f => $.find(f, 0, '*').filter(e => /^(input|select|textarea|button|output|fieldset|object)$/.test(e.localName) && e.type !== 'image');
el('fieldset', 'HTMLFieldSetElement', { name: 's', disabled: 'b' }, class HTMLFieldSetElement extends HTMLElement { get elements() { return named(controls(this)); } get form() { return formOf(this); } }); el('output', 'HTMLOutputElement', { name: 's' }, class HTMLOutputElement extends HTMLElement { get value() { return $.text(this); } set value(v) { this.textContent = v; } });
el('datalist', 'HTMLDataListElement', null, class HTMLDataListElement extends HTMLElement { get options() { return nodes(optsOf(this), HTMLCollection); } });
el('label', 'HTMLLabelElement', { htmlFor: 's for' }, class HTMLLabelElement extends HTMLElement { get control() { const f = $.ga(this, 'for'); return f !== null ? document.getElementById(f) : this.querySelector('input:not([type=hidden]),select,textarea,button,output,meter,progress'); } get form() { return this.control ? formOf(this.control) : null; } });
const HTMLFormElement = el('form', 'HTMLFormElement', { name: 's', target: 's', enctype: 's', acceptCharset: 's accept-charset', noValidate: 'b', autocomplete: 's' }, class HTMLFormElement extends HTMLElement {
  get action() { const v = $.ga(this, 'action'); return v ? absURL(v) : url; } set action(v) { this.setAttribute('action', v); } get method() { return /^post$/i.test($.ga(this, 'method')) ? 'post' : 'get'; } set method(v) { this.setAttribute('method', v); }
  get elements() { const l = controls(this), id = this.id; return named(id ? [...new Set([...l, ...select(document, '[form="' + id + '"]')])] : l, 1); } get length() { return this.elements.length; } [Symbol.iterator]() { return this.elements[Symbol.iterator](); }
  checkValidity() { return this.elements.filter(e => e.checkValidity && !e.checkValidity()).length === 0; } reportValidity() { const b = this.elements.filter(e => e.checkValidity && !e.checkValidity())[0]; if (b) b.focus(); return !b; }
  requestSubmit(b) { if (!this.noValidate && !(b && b.formNoValidate) && !this.reportValidity()) return; if (fire(this, 'submit', SubmitEvent, { bubbles: true, cancelable: true, submitter: b || null })) sendForm(this, b); } submit() { sendForm(this, null); }
  reset() { if (fire(this, 'reset', Event, { bubbles: true, cancelable: true })) for (const e of this.elements) for (const o of [e, ...optsOf(e)]) { $.set(o, VAL, undefined); $.set(o, ON, undefined); } }
});
// form.fieldname: only names that the form does not have already
const formHas = e => { const f = HTMLFormElement.prototype; for (const c of controls(e)) { const k = $.ga(c, 'name') || $.ga(c, 'id'); if (k && !(k in f) && !Object.hasOwn(e, k)) Object.defineProperty(e, k, { get: () => { const l = controls(e).filter(x => $.ga(x, 'name') === k || $.ga(x, 'id') === k); return l.length > 1 ? nodes(l, RadioNodeList) : l[0]; }, configurable: true }); } };
class FormData {
  #l = [];
  constructor(f, by) {
    if (f) for (const e of f.elements) {
      const n = $.ga(e, 'name'), t = e.type; if (!n || isOff(e) || /^(output|object|fieldset)$/.test(e.localName) || (boxed.test(t) && !e.checked) || (/^(submit|button|reset|image)$/.test(t) && e !== by)) continue;
      if (e.localName === 'select') { for (const o of chosen(e)) if (!isOff(o)) this.append(n, o.value); } else this.append(n, t === 'file' ? new File([], '') : e.value);
    }
  }
  append(k, v) { this.#l.push([String(k), v instanceof Blob ? v : String(v)]); }
  set(k, v) { k = String(k); const i = this.#l.findIndex(x => x[0] === k); if (i < 0) return this.append(k, v); this.#l = this.#l.filter((x, j) => x[0] !== k || j === i); this.#l[i] = [k, v instanceof Blob ? v : String(v)]; }
  delete(k) { this.#l = this.#l.filter(x => x[0] !== String(k)); } get(k) { const x = this.#l.find(x => x[0] === String(k)); return x ? x[1] : null; } getAll(k) { return this.#l.filter(x => x[0] === String(k)).map(x => x[1]); } has(k) { return this.#l.some(x => x[0] === String(k)); } forEach(f, t) { for (const [k, v] of this.#l) f.call(t, v, k, this); }
  keys() { return this.#l.map(x => x[0]).values(); } values() { return this.#l.map(x => x[1]).values(); } entries() { return this.#l.map(x => [...x]).values(); } [Symbol.iterator]() { return this.entries(); }
}
const asQuery = d => new URLSearchParams([...d].map(([k, v]) => [k, typeof v === 'string' ? v : v.name || ''])).toString();
function sendForm(f, b) {
  const post = (b && b.formMethod || f.method).toLowerCase() === 'post', q = asQuery(new FormData(f, b)), u = new URL(b && $.ga(b, 'formaction') ? b.formAction : f.action);
  if (!/^https?:$/.test(u.protocol)) return; if (post) $.go(u.href, 2, q); else { u.search = q; $.go(u.href, 0); }
}
class SVGElement extends Element {
  get className() { const v = $.ga(this, 'class') || ''; return { baseVal: v, animVal: v }; } set className(v) { this.setAttribute('class', v); } get ownerSVGElement() { return this.parentElement ? this.parentElement.closest('svg') : null; } get viewportElement() { return this.ownerSVGElement; }
  getBBox() { const b = boxOf(this); return b ? new DOMRect(0, 0, b[2], b[3]) : new DOMRect(); } getTotalLength() { return 0; } getComputedTextLength() { return $.text(this).length * 7; } focus() { } blur() { } get tabIndex() { return -1; } createSVGPoint() { return { x: 0, y: 0, matrixTransform() { return this; } }; } getScreenCTM() { return null; }
}
for (const k of ['style', 'dataset']) Object.defineProperty(SVGElement.prototype, k, Object.getOwnPropertyDescriptor(HTMLElement.prototype, k)); addOn(SVGElement.prototype, HANDLERS);
class SVGSVGElement extends SVGElement { }
for (const t of 'abbr address article aside b bdi bdo cite code dd dfn dt em figcaption figure footer header hgroup i kbd main mark nav noscript rp rt ruby s samp search section small strong sub summary sup u var wbr center font tt big strike nobr acronym noframes noembed xmp'.split(' ')) tags[t] = HTMLElement.prototype;
for (const t of 'g path rect circle ellipse line polyline polygon text tspan use defs symbol linearGradient radialGradient stop clipPath mask pattern image marker filter foreignObject desc'.split(' ')) tags[t] = SVGElement.prototype;
Object.assign(tags, { '#text': Text.prototype, '#comment': Comment.prototype, '#fragment': DocumentFragment.prototype, '#doctype': DocumentType.prototype, '*': H.HTMLUnknownElement.prototype, '-': HTMLElement.prototype, svg: SVGSVGElement.prototype });
$.protos(tags);

// ---------------------------------------------------------------- a press on an element: what it does unless a script stops it
function press(e, init, soft) {
  const box = e instanceof HTMLInputElement && boxed.test(e.type), was = box && e.checked, other = box && e.type === 'radio' ? group(e).find(r => r.checked) : null;
  if (box) e.checked = e.type === 'radio' || !was;
  if (!(soft ? e.dispatchEvent(new PointerEvent('click', init)) : fire(e, 'click', PointerEvent, init))) { if (box) { e.checked = was; if (other) other.checked = true; } return; }
  if (!soft) mediaPress(e, init.clientX, init.clientY);
  if (box && was !== e.checked) { fire(e, 'input', Event, { bubbles: true }); fire(e, 'change', Event, { bubbles: true }); }
  const on = e.closest('a[href],area[href],button,input,label,summary'), t = on && on.localName; if (!on) return;
  if (t === 'a' || t === 'area') follow(on);
  else if (t === 'label') { const c = on.control; if (c && !c.contains(e) && !isOff(c)) { c.focus(); if (/^(checkbox|radio|submit|button|reset)$/.test(c.type)) c.click(); } }
  else if (t === 'summary') { const d = on.parentElement; if (d && d.localName === 'details') d.open = !d.open; }
  else if (!isOff(on)) { const f = formOf(on), p = $.ga(on, 'popovertarget'), q = p && document.getElementById(p); if (f && (on.type === 'submit' || on.type === 'image')) f.requestSubmit(on); else if (f && on.type === 'reset') f.reset(); if (q) q.togglePopover(); }
}
const runURL = u => queue(() => { try { (0, eval)(decodeURIComponent(u.slice(11))); } catch (x) { report(x); } });
function follow(a) { const h = a.href; if (/^javascript:/i.test(h)) runURL(h); else if (h && !jump(h)) $.go(h, a.target === '_blank' ? 3 : 0); }
// to a place on the same page; false when the address is another page's
function jump(h, instead) {
  const u = new URL(h), o = url; if (!h.includes('#') || u.href.split('#')[0] !== o.split('#')[0]) return false;
  if (u.href !== o) { setURL(u.href, null, !instead); fire(W, 'popstate', PopStateEvent, { state: null }); queue(() => fire(W, 'hashchange', HashChangeEvent, { oldURL: o, newURL: u.href })); }
  toPlace(u); return true;
}
const toPlace = u => { const id = decodeURIComponent(u.hash.slice(1)), e = id && (document.getElementById(id) || $.find(document, 0, 'a').find(a => $.ga(a, 'name') === id)); if (e) { e.scrollIntoView(); if (canFocus(e)) e.focus(); else if (focused) focused.blur(); } else if (!id || id === 'top') W.scrollTo(0, 0); };
