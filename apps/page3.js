// apps/page3.js: what the scripts of a page call, part three: the document, addresses, timers and the network.
// ---------------------------------------------------------------- the document
const kid = (d, n) => { const h = d.documentElement; if (h) for (let c = h.firstElementChild; c; c = c.nextElementSibling) if (c.localName === n) return c; return null; };
class Document extends Node {
  constructor() { return Object.setPrototypeOf($.node(DOC), new.target.prototype); }
  get documentElement() { return this.firstElementChild; } get head() { return kid(this, 'head'); } get body() { const s = this === document && state === 'loading' && this.currentScript; return s && s.parentNode && s.parentNode.localName === 'head' ? null : kid(this, 'body'); } set body(v) { const b = this.body; if (b) b.replaceWith(v); else this.documentElement.appendChild(v); }
  get doctype() { const f = this.firstChild; return f && f.nodeType === 10 ? f : null; }
  get title() { const t = $.find(this, 0, 'title', 1)[0]; return t ? $.text(t).replace(/\s+/g, ' ').trim() : ''; }
  set title(v) { let t = $.find(this, 0, 'title', 1)[0]; if (!t) { t = $.node(ELEMENT, 'title'); (this.head || this.documentElement).appendChild(t); } t.textContent = v; }
  get URL() { return url; } get documentURI() { return url; } get location() { return location; } set location(v) { location.href = v; } get domain() { return location.hostname; } set domain(v) { } get referrer() { return $.from(); }
  get baseURI() { const b = $.find(this, 0, 'base', 1)[0], h = b && $.ga(b, 'href'); if (h) try { return new URL(h, url).href; } catch (_) { } return url; }
  get cookie() { return $.cookie(); } set cookie(v) { $.cookie(String(v)); } get readyState() { return state; } get hidden() { return false; } get visibilityState() { return 'visible'; } hasFocus() { return true; } get compatMode() { return this.doctype ? 'CSS1Compat' : 'BackCompat'; }
  get characterSet() { return 'UTF-8'; } get charset() { return 'UTF-8'; } get inputEncoding() { return 'UTF-8'; } get contentType() { return 'text/html'; } get lastModified() { return new Date().toLocaleString(); } get dir() { return this.documentElement.dir; } get designMode() { return 'off'; } get scrollingElement() { return this.documentElement; } get fullscreenElement() { return null; } get pointerLockElement() { return null; } get defaultView() { return this === document ? W : null; }
  get implementation() { return { createHTMLDocument: t => { const d = new Document(); $.parse(d, '<html><head><title></title></head><body></body></html>'); if (t !== undefined) d.title = t; return d; }, hasFeature: () => true, createDocument: () => new Document(), createDocumentType: () => $.node(10, 'html') }; }
  get forms() { return named($.find(this, 0, 'form')); } get images() { return named($.find(this, 0, 'img')); } get scripts() { return named($.find(this, 0, 'script')); } get links() { return nodes(select(this, 'a[href],area[href]'), HTMLCollection); } get embeds() { return named($.find(this, 0, 'embed')); } get all() { return named($.find(this, 0, '*')); }
  get styleSheets() { return $.find(this, 0, '*').filter(e => /^(style|link)$/.test(e.localName) && e.sheet).map(e => e.sheet); }
  get adoptedStyleSheets() { return this.adopted_ || []; }
  set adoptedStyleSheets(l) { hide(this, 'adopted_', [...l]); if (!this.adoptel_) { const e = $.node(ELEMENT, 'style'); hide(this, 'adoptel_', e); (this.head || this.documentElement).appendChild(e); adopted.add(() => this.putAdopted_()); } this.putAdopted_(); }
  putAdopted_() { const e = this.adoptel_; empty(e); $.ins(e, $.node(TEXT, undefined, this.adopted_.map(s => s.cssRules.map(r => r.cssText).join('\n')).join('\n'))); }
  get fonts() { return { ready: Promise.resolve(), load: () => Promise.resolve([]), check: () => true, add() { }, addEventListener() { }, removeEventListener() { }, forEach() { }, status: 'loaded', size: 0 }; }
  getElementById(i) { return $.find(this, 2, String(i), 1)[0] || null; } getElementsByName(n) { return nodes($.find(this, 0, '*').filter(e => $.ga(e, 'name') === String(n))); }
  createElement(n, o) {
    n = String(n); if (!/^[a-zA-Z_][^\s/>]*$/.test(n)) throw err('InvalidCharacterError', "The tag name provided ('" + n + "') is not a valid name."); n = n.toLowerCase(); const is = o && o.is, C = customs.size && customs.get(is || n);
    if (C) try { const e = new C(); if (is) $.sa(e, 'is', is); return e; } catch (x) { report(x); }
    const e = $.node(ELEMENT, n); if (e instanceof SVGElement) Object.setPrototypeOf(e, H.HTMLUnknownElement.prototype); return e;
  }
  createElementNS(ns, n) { if (!ns || ns === HTMLNS) return this.createElement(n); const e = $.node(ELEMENT, String(n)); $.set(e, NS, 1); if (!(e instanceof SVGElement)) Object.setPrototypeOf(e, SVGElement.prototype); return e; }
  createTextNode(t) { return $.node(TEXT, undefined, String(t)); } createComment(t) { return $.node(COMMENT, undefined, String(t)); } createDocumentFragment() { return $.node(FRAG); } createAttribute(n) { return new Attr(null, String(n).toLowerCase(), ''); } createRange() { return new Range(); }
  createEvent(t) { return new ({ customevent: CustomEvent, mouseevent: MouseEvent, mouseevents: MouseEvent, uievent: UIEvent, keyboardevent: KeyboardEvent }[String(t).toLowerCase()] || Event)(''); }
  createTreeWalker(r, w = -1, f = null) { return new TreeWalker(r, w, f); } createNodeIterator(r, w = -1, f = null) { return new TreeWalker(r, w, f, true); } importNode(n, d) { return n.cloneNode(d); } adoptNode(n) { if (n.parentNode) n.parentNode.removeChild(n); return n; }
  get activeElement() { return focused && connected(focused) ? focused : this.body; } elementFromPoint(x, y) { return $.at(x, y) || this.documentElement; } elementsFromPoint(x, y) { const l = []; for (let e = this.elementFromPoint(x, y); e; e = e.parentElement) l.push(e); return l; }
  getSelection() { return selection; } execCommand() { return false; } queryCommandSupported() { return false; } exitFullscreen() { return Promise.resolve(); } getAnimations() { return []; }
  open() { if (state !== 'loading') empty(this.body || this); return this; } close() { } writeln(...a) { this.write(...a, '\n'); }
  // while the page's own scripts run, what they write comes right after them; later it goes to the end
  write(...a) {
    const h = a.map(String).join(''), s = this.currentScript; if (!s || !s.parentNode || state !== 'loading') { if (this.body) this.body.insertAdjacentHTML('beforeend', h); return; }
    const p = s.parentNode, l = [...parseIn(p, h).childNodes], x = after && after.parentNode === p ? after.nextSibling : s.nextSibling, more = []; for (const n of l) { $.ins(p, n, x); after = n; if (n.nodeType === ELEMENT) for (const k of [n, ...$.find(n, 0, '*')]) if (k.localName === 'script') more.push(k); else if (k.localName === 'link') sheetIn(k); }
    scripts.unshift(...more);
  }
}
let after = null;
mix(Document, ParentNode); addOn(Document.prototype, [...HANDLERS, 'readystatechange', 'visibilitychange', 'selectionchange']);
class HTMLDocument extends Document { }
class TreeWalker {
  #first;
  constructor(r, w, f, it) { this.root = r; this.whatToShow = w; this.filter = f; this.currentNode = r; this.#first = !!it; }
  #ok(n) { if (!((this.whatToShow >>> (n.nodeType - 1)) & 1)) return 3; const f = this.filter; return f ? (typeof f === 'function' ? f(n) : f.acceptNode(n)) : 1; }
  #step(n, skip) { if (!skip && n.firstChild) return n.firstChild; for (; n && n !== this.root; n = n.parentNode) if (n.nextSibling) return n.nextSibling; return null; }
  nextNode() { if (this.#first) { this.#first = false; if (this.#ok(this.root) === 1) return this.root; } let n = this.currentNode, r = 1; for (;;) { n = this.#step(n, r === 2); if (!n) return null; r = this.#ok(n); if (r === 1) return this.currentNode = n; } }
  previousNode() { let n = this.currentNode; while (n && n !== this.root) { let p = n.previousSibling; if (p) { while (p.lastChild) p = p.lastChild; n = p; } else n = n.parentNode; if (n && this.#ok(n) === 1) return this.currentNode = n; } return null; }
  #kid(a, b) { for (let c = this.currentNode[a]; c; c = c[b]) if (this.#ok(c) === 1) return this.currentNode = c; return null; }
  firstChild() { return this.#kid('firstChild', 'nextSibling'); } lastChild() { return this.#kid('lastChild', 'previousSibling'); } nextSibling() { return this.#kid('nextSibling', 'nextSibling'); } previousSibling() { return this.#kid('previousSibling', 'previousSibling'); }
  parentNode() { for (let p = this.currentNode; p && p !== this.root;) { p = p.parentNode; if (p && this.#ok(p) === 1) return this.currentNode = p; } return null; } detach() { }
}
const placeOf = n => { let i = 0; while ((n = n.previousSibling)) i++; return i; };
// which of two places in the tree comes first: -1, 0 or 1
const order = (a, i, b, j) => { if (a === b) return Math.sign(i - j); if (a.contains(b)) { while (b.parentNode !== a) b = b.parentNode; return placeOf(b) < i ? 1 : -1; } if (b.contains(a)) return -order(b, j, a, i); return a.compareDocumentPosition(b) & 4 ? -1 : 1; };
// what is in range r: how 0 a copy, 1 taken out, 2 thrown away, 3 its text
const carve = (r, how) => {
  const s = r.startContainer, so = r.startOffset, e = r.endContainer, eo = r.endOffset, f = how > 1 ? null : $.node(FRAG); let t = ''; if (r.collapsed) return how === 3 ? '' : f;
  const go = (n, a, b, out) => {
    if (n instanceof CharacterData) { const x = a ? so : 0, y = b ? eo : n.length, d = n.data; if (how === 3) { if (n.nodeType === TEXT) t += d.slice(x, y); return; } if (out) { const c = n.cloneNode(false); c.data = d.slice(x, y); out.appendChild(c); } if (how) n.data = d.slice(0, x) + d.slice(y); return; }
    const l = [...n.childNodes], x = a ? n === s ? so : l.findIndex(c => c.contains(s)) : 0, y = b ? n === e ? eo : l.findIndex(c => c.contains(e)) + 1 : l.length;
    for (let i = x; i < y; i++) {
      const c = l[i], p = a && n !== s && i === x, q = b && n !== e && i === y - 1;
      if (p || q) { let o = null; if (out && !(c instanceof CharacterData)) out.appendChild(o = c.cloneNode(false)); go(c, p, q, o || out); } else if (how === 3) t += c.nodeType === TEXT || c.nodeType === ELEMENT ? $.text(c) : ''; else if (how === 0) out.appendChild(c.cloneNode(true)); else if (how === 1) out.appendChild(c); else c.remove();
    }
  };
  const top = r.commonAncestorContainer; go(top, true, true, f); if (how === 3) return t;
  if (how) { if (s === e || s.contains(e)) r.setEnd(s, so); else { let p = s; while (!p.parentNode.contains(e)) p = p.parentNode; r.setStart(p.parentNode, placeOf(p) + 1); r.setEnd(p.parentNode, placeOf(p) + 1); } } return f;
};
class Range {
  constructor() { this.startContainer = this.endContainer = document; this.startOffset = this.endOffset = 0; }
  get collapsed() { return this.startContainer === this.endContainer && this.startOffset === this.endOffset; } get commonAncestorContainer() { let n = this.startContainer; while (n && !n.contains(this.endContainer)) n = n.parentNode; return n; }
  setStart(n, o) { this.startContainer = n; this.startOffset = o; if (this.endContainer === document) this.setEnd(n, o); } setEnd(n, o) { this.endContainer = n; this.endOffset = o; }
  setStartBefore(n) { this.setStart(n.parentNode, placeOf(n)); } setStartAfter(n) { this.setStart(n.parentNode, placeOf(n) + 1); } setEndBefore(n) { this.setEnd(n.parentNode, placeOf(n)); } setEndAfter(n) { this.setEnd(n.parentNode, placeOf(n) + 1); }
  selectNode(n) { this.setStart(n.parentNode, placeOf(n)); this.setEnd(n.parentNode, placeOf(n) + 1); } selectNodeContents(n) { this.setStart(n, 0); this.setEnd(n, n instanceof CharacterData ? n.length : n.childNodes.length); } collapse(s) { if (s) this.setEnd(this.startContainer, this.startOffset); else this.setStart(this.endContainer, this.endOffset); }
  cloneRange() { const r = new Range(); r.setStart(this.startContainer, this.startOffset); r.setEnd(this.endContainer, this.endOffset); return r; } detach() { }
  createContextualFragment(h) { const n = this.startContainer; return parseIn(n.nodeType === ELEMENT ? n : n.parentElement, h); }
  getBoundingClientRect() { const n = this.startContainer, e = n.nodeType === ELEMENT ? n : n.parentElement; return e ? e.getBoundingClientRect() : new DOMRect(); } getClientRects() { return [this.getBoundingClientRect()]; }
  toString() { return carve(this, 3); } cloneContents() { return carve(this, 0); } extractContents() { return carve(this, 1); } deleteContents() { carve(this, 2); }
  insertNode(n) { const c = this.startContainer, end = this.collapsed; let b; if (c.nodeType === TEXT) { b = c.splitText(this.startOffset); if (this.endContainer === c) this.setEnd(b, Math.max(0, this.endOffset - this.startOffset)); } else b = c.childNodes[this.startOffset] || null; const k = n.nodeType === FRAG ? n.childNodes.length : 1, p = c.nodeType === TEXT ? c.parentNode : c; p.insertBefore(n, b); if (end) { this.endContainer = p; this.endOffset = b ? placeOf(b) : p.childNodes.length; } else if (this.endContainer === p) this.endOffset += k; }
  surroundContents(n) { const f = this.extractContents(); empty(n); this.insertNode(n); n.appendChild(f); this.selectNode(n); }
  compareBoundaryPoints(h, r) { const a = h === 0 || h === 3 ? [r.startContainer, r.startOffset] : [r.endContainer, r.endOffset], b = h === 0 || h === 1 ? [this.startContainer, this.startOffset] : [this.endContainer, this.endOffset]; return order(...b, ...a); }
  comparePoint(n, o) { return order(n, o, this.startContainer, this.startOffset) < 0 ? -1 : order(n, o, this.endContainer, this.endOffset) > 0 ? 1 : 0; } isPointInRange(n, o) { return this.comparePoint(n, o) === 0; }
  intersectsNode(n) { const p = n.parentNode; if (!p) return true; const i = placeOf(n); return order(p, i, this.endContainer, this.endOffset) < 0 && order(p, i + 1, this.startContainer, this.startOffset) > 0; }
}

// ---------------------------------------------------------------- addresses
const SPECIAL = { 'http:': '80', 'https:': '443', 'ws:': '80', 'wss:': '443', 'ftp:': '21', 'file:': '' };
const pct = (s, re) => s.replace(re, c => encodeURIComponent(c.replace(/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/g, '\ufffd')).replace(/[!'()*]/g, x => '%' + x.charCodeAt(0).toString(16).toUpperCase()));
const P_PATH = /[\0-\x20"#<>?`{}\x7f]|[^\0-\x7f]+/g, P_QUERY = /[\0-\x20"#<>'\x7f]|[^\0-\x7f]+/g, P_HASH = /[\0-\x20"<>`\x7f]|[^\0-\x7f]+/g, P_USER = /[\0-\x20"#<>?`{}/:;=@[\]^|\x7f]|[^\0-\x7f]+/g;
// a host's name in other letters as the names of the network have it
const puny = s => {
  if (!/[^\0-\x7f]/.test(s)) return s; const c = [...s].map(x => x.codePointAt(0)); let out = c.filter(x => x < 128).map(x => String.fromCharCode(x)).join(''), n = 128, d = 0, bias = 72, h = out.length; const b = h, dig = r => String.fromCharCode(r < 26 ? r + 97 : r + 22); if (b) out += '-';
  while (h < c.length) {
    const m = Math.min(...c.filter(x => x >= n)); d += (m - n) * (h + 1); n = m;
    for (const x of c) { if (x < n) d++; if (x !== n) continue; let q = d; for (let k = 36; ; k += 36) { const t = k <= bias ? 1 : k >= bias + 26 ? 26 : k - bias; if (q < t) break; out += dig(t + (q - t) % (36 - t)); q = Math.floor((q - t) / (36 - t)); } out += dig(q); let e = h === b ? Math.floor(d / 700) : d >> 1, k = 0; e += Math.floor(e / (h + 1)); while (e > 455) { e = Math.floor(e / 35); k += 36; } bias = k + Math.floor(36 * e / (e + 38)); d = 0; h++; }
    d++; n++;
  }
  return 'xn--' + out;
};
function hostOf(a, sp) {
  try { a = decodeURIComponent(a); } catch (_) { return null; } if (sp) a = a.toLowerCase(); if (/^\[[0-9a-f:.]+\]$/i.test(a)) return a; if (/[\s#%/:<>?@[\\\]^|]/.test(a)) return null; if (!sp) return a; a = a.split('.').map(puny).join('.');
  if (!/^\d+(\.\d+){0,3}$/.test(a)) return a; const n = a.split('.').map(Number), l = n.pop(), k = 4 - n.length; if (l >= 256 ** k) return null; for (let i = k - 1; i >= 0; i--) n.push(Math.floor(l / 256 ** i) % 256); return n.some(x => x > 255) ? null : n.join('.');
}
function readURL(s, b) {
  s = s.replace(/^[\0-\x20]+|[\0-\x20]+$/g, '').replace(/[\t\n\r]/g, ''); let h = null, q = null, i = s.indexOf('#'); if (i >= 0) { h = pct(s.slice(i + 1), P_HASH); s = s.slice(0, i); }
  let m = /^([a-zA-Z][a-zA-Z0-9+.-]*):/.exec(s); const sch = m ? m[1].toLowerCase() + ':' : b ? b.sch : '', sp = sch in SPECIAL; if (m) s = s.slice(m[0].length); else if (!b) return null; if (m && b && sp && sch === b.sch && !/^[\\/]{2}/.test(s)) m = null;
  i = s.indexOf('?'); if (i >= 0) { q = pct(s.slice(i + 1), sp ? P_QUERY : P_HASH); s = s.slice(0, i); } if (sp) s = s.replace(/\\/g, '/');
  const p = { sch, user: '', pass: '', host: '', port: '', path: '', q, h, opaque: false, has: sp }; if (m && !sp && !s.startsWith('/')) { p.path = s; p.opaque = true; return p; }
  if (s.startsWith('//') || (m && sp && sch !== 'file:')) {
    s = sp && sch !== 'file:' ? s.replace(/^\/+/, '') : s.slice(2); i = s.indexOf('/'); let a = i < 0 ? s : s.slice(0, i); s = i < 0 ? '' : s.slice(i); p.has = true;
    i = a.lastIndexOf('@'); if (i >= 0) { const c = a.slice(0, i), k = c.indexOf(':'); p.user = pct(k < 0 ? c : c.slice(0, k), P_USER); p.pass = k < 0 ? '' : pct(c.slice(k + 1), P_USER); a = a.slice(i + 1); }
    const pm = /:(\d*)$/.exec(a); if (pm) { a = a.slice(0, pm.index); if (+pm[1] > 65535) return null; if (pm[1] && String(+pm[1]) !== SPECIAL[sch]) p.port = String(+pm[1]); } p.host = hostOf(a, sp); if (p.host === null || (sp && !p.host && sch !== 'file:')) return null;
  } else if (!m && b) {
    if (b.opaque) return s || q !== null ? null : { ...b, h }; Object.assign(p, { user: b.user, pass: b.pass, host: b.host, port: b.port, has: b.has }); if (!s) { p.path = b.path; if (q === null) p.q = b.q; return p; } if (!s.startsWith('/')) s = b.path.slice(0, b.path.lastIndexOf('/') + 1) + s;
  }
  p.path = pathOf(s, sp); return p;
}
const pathOf = (s, sp) => { const out = [], l = s.split('/'); l.forEach((x, k) => { const d = x.toLowerCase().replace(/%2e/g, '.'), end = k === l.length - 1; if (k === 0 && x === '') return; if (d === '..') { out.pop(); if (end) out.push(''); } else if (d === '.') { if (end) out.push(''); } else out.push(pct(x, P_PATH)); }); return sp || s ? '/' + out.join('/') : ''; };
class URL {
  #p; #q = null;
  constructor(u, base) { const p = readURL(String(u), base === undefined || base === null ? null : new URL(base).#p); if (!p) throw new TypeError('Invalid URL'); this.#p = p; }
  static canParse(u, b) { return URL.parse(u, b) !== null; } static parse(u, b) { try { return new URL(u, b); } catch (_) { return null; } } static createObjectURL() { return 'blob:' + location.origin + '/' + crypto.randomUUID(); } static revokeObjectURL() { }
  get href() { const p = this.#p; return p.sch + (p.has ? '//' + (p.user || p.pass ? p.user + (p.pass ? ':' + p.pass : '') + '@' : '') + this.host : '') + p.path + (p.q === null ? '' : '?' + p.q) + (p.h === null ? '' : '#' + p.h); } set href(v) { this.#p = new URL(v).#p; this.#sync(); }
  get origin() { const p = this.#p; return p.sch in SPECIAL && p.sch !== 'file:' ? p.sch + '//' + this.host : 'null'; } get protocol() { return this.#p.sch; } set protocol(v) { v = String(v).replace(/:.*$/, '').toLowerCase() + ':'; if (v in SPECIAL === this.#p.sch in SPECIAL) this.#p.sch = v; }
  get username() { return this.#p.user; } set username(v) { this.#p.user = pct(String(v), P_USER); } get password() { return this.#p.pass; } set password(v) { this.#p.pass = pct(String(v), P_USER); }
  get host() { return this.#p.host + (this.#p.port ? ':' + this.#p.port : ''); } set host(v) { const m = /^([^:/?#]+)(?::(\d+))?/.exec(v); if (m) { this.hostname = m[1]; if (m[2]) this.port = m[2]; } } get hostname() { return this.#p.host; } set hostname(v) { const h = hostOf(String(v), this.#p.sch in SPECIAL); if (h) this.#p.host = h; }
  get port() { return this.#p.port; } set port(v) { v = String(v).replace(/\D.*$/, ''); this.#p.port = v === SPECIAL[this.#p.sch] ? '' : v; } get pathname() { return this.#p.path; } set pathname(v) { if (this.#p.opaque) return; v = String(v); this.#p.path = pathOf(v.startsWith('/') ? v : '/' + v, true); }
  get search() { return this.#p.q ? '?' + this.#p.q : ''; } set search(v) { v = String(v).replace(/^\?/, ''); this.#p.q = v ? pct(v, P_QUERY) : null; this.#sync(); } get hash() { return this.#p.h ? '#' + this.#p.h : ''; } set hash(v) { v = String(v).replace(/^#/, ''); this.#p.h = v ? pct(v, P_HASH) : null; }
  #sync() { if (this.#q) this.#q.load_(this.#p.q || ''); } get searchParams() { if (!this.#q) { this.#q = new URLSearchParams(this.#p.q || ''); hide(this.#q, 'up_', s => { this.#p.q = s || null; }); } return this.#q; } toString() { return this.href; } toJSON() { return this.href; }
}
const formEnc = s => encodeURIComponent(s.replace(/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/g, '\ufffd')).replace(/%20/g, '+').replace(/[!'()~]/g, c => '%' + c.charCodeAt(0).toString(16).toUpperCase()), formDec = s => { s = s.replace(/\+/g, ' '); try { return decodeURIComponent(s); } catch (_) { return s; } };
class URLSearchParams {
  #l = [];
  constructor(i) { if (i === undefined || i === null) return; if (typeof i === 'object' && typeof i[Symbol.iterator] === 'function') for (const [k, v] of i) this.#l.push([String(k), String(v)]); else if (typeof i === 'object') for (const k of Object.keys(i)) this.#l.push([k, String(i[k])]); else this.load_(String(i).replace(/^\?/, '')); }
  load_(s) { this.#l = s.split('&').filter(Boolean).map(p => { const k = p.indexOf('='); return k < 0 ? [formDec(p), ''] : [formDec(p.slice(0, k)), formDec(p.slice(k + 1))]; }); } #ch() { if (this.up_) this.up_(this.toString()); }
  append(k, v) { this.#l.push([String(k), String(v)]); this.#ch(); } set(k, v) { k = String(k); const i = this.#l.findIndex(x => x[0] === k); if (i < 0) this.#l.push([k, String(v)]); else { this.#l[i] = [k, String(v)]; this.#l = this.#l.filter((x, j) => x[0] !== k || j <= i); } this.#ch(); } delete(k, v) { this.#l = this.#l.filter(x => x[0] !== String(k) || (v !== undefined && x[1] !== String(v))); this.#ch(); }
  get(k) { const x = this.#l.find(x => x[0] === String(k)); return x ? x[1] : null; } getAll(k) { return this.#l.filter(x => x[0] === String(k)).map(x => x[1]); } has(k, v) { return this.#l.some(x => x[0] === String(k) && (v === undefined || x[1] === String(v))); } sort() { this.#l.sort((a, b) => a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0); this.#ch(); } get size() { return this.#l.length; } forEach(f, t) { for (const [k, v] of this.#l) f.call(t, v, k, this); }
  keys() { return this.#l.map(x => x[0]).values(); } values() { return this.#l.map(x => x[1]).values(); } entries() { return this.#l.map(x => [...x]).values(); } [Symbol.iterator]() { return this.entries(); } toString() { return this.#l.map(([k, v]) => formEnc(k) + '=' + formEnc(v)).join('&'); }
}
const absURL = v => { try { return new URL(v, document.baseURI).href; } catch (_) { return String(v); } };
// the page's address; where it stands among those it gave itself
let url = $.url() || 'about:blank', state = 'loading', histState = null, stack = [[url, null]], at = 0;
function setURL(u, st, push) { url = u; histState = st; if (push) { stack = stack.slice(0, at + 1); at++; } stack[at] = [u, st]; $.shown(u, push ? 1 : 0); }
class Location {
  get href() { return url; } set href(v) { this.assign(v); } assign(v) { const u = new URL(v, document.baseURI).href; if (/^javascript:/i.test(u)) runURL(u); else if (!jump(u)) $.go(u, 0); } replace(v) { const u = new URL(v, document.baseURI).href; if (!jump(u, true)) $.go(u, 1); }
  reload() { $.go(url, 1); } toString() { return url; } get ancestorOrigins() { return []; } get origin() { return new URL(url).origin; }
}
for (const k of ['protocol', 'host', 'hostname', 'port', 'pathname', 'search', 'hash']) Object.defineProperty(Location.prototype, k, { get: () => new URL(url)[k], set: v => { const u = new URL(url); u[k] = v; location.assign(u.href); }, enumerable: true });
const location = new Location();
class History {
  get length() { return stack.length; } get state() { return histState; } get scrollRestoration() { return 'auto'; } set scrollRestoration(v) { }
  #put(s, u, push) { u = u === undefined || u === null ? url : new URL(u, document.baseURI).href; if (new URL(u).origin !== location.origin) throw err('SecurityError', "A history state object with URL '" + u + "' cannot be created in a document with origin '" + location.origin + "'."); setURL(u, structuredClone(s), push); } pushState(s, _, u) { this.#put(s, u, true); } replaceState(s, _, u) { this.#put(s, u, false); }
  go(n = 0) { if (!n) $.go(url, 1); else queue(() => { if (!walk(n)) $.back(n); }); } back() { this.go(-1); } forward() { this.go(1); }
}
const history = new History();
// a step among the addresses this page gave itself; false when it leads out of the page
function walk(n) { const k = at + n, o = url; if (k < 0 || k >= stack.length) return false; at = k; [url, histState] = stack[k]; $.shown(url, 2); fire(W, 'popstate', PopStateEvent, { state: histState }); if (o.split('#')[0] === url.split('#')[0] && o !== url) { const n = url; queue(() => fire(W, 'hashchange', HashChangeEvent, { oldURL: o, newURL: n })); } return true; }

// ---------------------------------------------------------------- timers
const timers = new Map(), frames = new Map(), tasks = []; let ids = 0, deep = 0;
const start = $.now(), nothing = () => [];
const performance = Object.setPrototypeOf({ timeOrigin: start, now: () => $.now() - start, mark: n => ({ name: n, startTime: performance.now() }), measure: n => ({ name: n, duration: 0 }), clearMarks() { }, clearMeasures() { }, getEntries: nothing, getEntriesByType: nothing, getEntriesByName: nothing, timing: { navigationStart: start, domContentLoadedEventEnd: start, loadEventEnd: start, responseStart: start, domInteractive: start, domComplete: start, fetchStart: start }, navigation: { type: 0 }, setResourceTimingBufferSize() { }, toJSON: () => ({}) }, EventTarget.prototype);
const queue = f => { tasks.push(f); };
const timer = (f, ms, a, again) => { ms = Math.max(0, +ms || 0); if (deep > 5 && ms < 4) ms = 4; const id = ++ids; timers.set(id, { f: typeof f === 'function' ? f : () => (0, eval)(String(f)), at: $.now() + ms, ms: Math.max(ms, 4), a, again, deep: deep + 1, id }); return id; };
const setTimeout = (f, ms, ...a) => timer(f, ms, a, false), setInterval = (f, ms, ...a) => timer(f, ms, a, true), clearTimeout = i => { timers.delete(+i); };
const requestAnimationFrame = f => { frames.set(++ids, f); return ids; }, cancelAnimationFrame = i => { frames.delete(i); };
const run = (f, a) => { try { theirs(() => f.apply(W, a)); } catch (x) { report(x); } };

// ---------------------------------------------------------------- the network
class AbortSignal extends EventTarget {
  constructor() { super(); this.aborted = false; this.reason = undefined; } throwIfAborted() { if (this.aborted) throw this.reason; } static abort(r) { const s = new AbortSignal(); cut(s, r); return s; } static timeout(ms) { const s = new AbortSignal(); setTimeout(() => cut(s, err('TimeoutError', 'signal timed out')), ms); return s; }
  static any(l) { const s = new AbortSignal(); for (const x of l) if (x.aborted) cut(s, x.reason); else x.addEventListener('abort', () => cut(s, x.reason)); return s; }
}
addOn(AbortSignal.prototype, ['abort']); const cut = (s, r) => { if (s.aborted) return; s.aborted = true; s.reason = r ?? err('AbortError', 'signal is aborted without reason'); fire(s, 'abort'); };
class AbortController { constructor() { this.signal = new AbortSignal(); } abort(r) { cut(this.signal, r); } }
class Headers {
  #m = new Map(); constructor(i) { if (i instanceof Headers) i.forEach((v, k) => this.append(k, v)); else if (i && typeof i[Symbol.iterator] === 'function') for (const [k, v] of i) this.append(k, v); else if (i) for (const k of Object.keys(i)) this.append(k, i[k]); }
  append(k, v) { k = String(k).toLowerCase(); v = String(v).trim(); this.#m.set(k, this.#m.has(k) ? this.#m.get(k) + ', ' + v : v); } set(k, v) { this.#m.set(String(k).toLowerCase(), String(v).trim()); } get(k) { return this.#m.get(String(k).toLowerCase()) ?? null; } has(k) { return this.#m.has(String(k).toLowerCase()); } delete(k) { this.#m.delete(String(k).toLowerCase()); } getSetCookie() { return []; }
  #s() { return [...this.#m].sort((a, b) => a[0] < b[0] ? -1 : 1); } forEach(f, t) { for (const [k, v] of this.#s()) f.call(t, v, k, this); } keys() { return this.#s().map(x => x[0]).values(); } values() { return this.#s().map(x => x[1]).values(); } entries() { return this.#s().values(); } [Symbol.iterator]() { return this.entries(); }
}
const utf8 = s => new TextEncoder().encode(s), text8 = b => new TextDecoder().decode(b);
const bytesOf = b => b === null || b === undefined ? null : b instanceof Blob ? b.b_ : b instanceof ArrayBuffer ? new Uint8Array(b) : ArrayBuffer.isView(b) ? new Uint8Array(b.buffer, b.byteOffset, b.byteLength) : utf8(b instanceof FormData ? asQuery(b) : String(b));
const latin = b => { let s = ''; for (let i = 0; i < b.length; i += 4096) s += String.fromCharCode(...b.subarray(i, i + 4096)); return s; };
class Blob {
  constructor(p = [], o) { const l = [...p].map(bytesOf), b = new Uint8Array(l.reduce((a, x) => a + x.length, 0)); let k = 0; for (const x of l) { b.set(x, k); k += x.length; } hide(this, 'b_', b); this.size = k; this.type = o && o.type ? String(o.type).toLowerCase() : ''; }
  slice(a, b, t) { return new Blob([this.b_.slice(a, b)], { type: t }); } text() { return Promise.resolve(text8(this.b_)); } arrayBuffer() { return Promise.resolve(this.b_.slice().buffer); } bytes() { return Promise.resolve(this.b_.slice()); } stream() { return streamOf(this.b_); }
}
class File extends Blob { constructor(p, n, o) { super(p, o); this.name = String(n); this.lastModified = o && o.lastModified || Date.now(); } }
// what is dragged, copied or pasted
class DataTransfer {
  #d = new Map(); constructor() { this.dropEffect = 'none'; this.effectAllowed = 'all'; this.files = []; } #k(t) { t = String(t).toLowerCase(); return t === 'text' ? 'text/plain' : t === 'url' ? 'text/uri-list' : t; }
  getData(t) { return this.#d.get(this.#k(t)) || ''; } setData(t, v) { this.#d.set(this.#k(t), String(v)); } clearData(t) { if (t === undefined) this.#d.clear(); else this.#d.delete(this.#k(t)); } get types() { return [...this.#d.keys()]; } setDragImage() { }
  get items() { return [...this.#d].map(([type, v]) => ({ kind: 'string', type, getAsString(f) { queue(() => f(v)); }, getAsFile() { return null; } })); }
}
class FileReader extends EventTarget {
  constructor() { super(); this.readyState = 0; this.result = null; this.error = null; } #go(b, f) { this.readyState = 1; queue(() => { this.result = f(b.b_); this.readyState = 2; fire(this, 'load', ProgressEvent); fire(this, 'loadend', ProgressEvent); }); } abort() { }
  readAsText(b) { this.#go(b, text8); } readAsArrayBuffer(b) { this.#go(b, x => x.slice().buffer); } readAsDataURL(b) { this.#go(b, x => 'data:' + (b.type || 'application/octet-stream') + ';base64,' + btoa(latin(x))); } readAsBinaryString(b) { this.#go(b, latin); }
}
addOn(FileReader.prototype, ['load', 'loadend', 'error', 'progress', 'abort', 'loadstart']);
class ReadableStream {
  #q = []; #w = []; #end = false; #bad; #pull = null;
  constructor(s = {}) {
    this.locked = false; const all = f => { for (const w of this.#w.splice(0)) f(w); };
    const c = { enqueue: v => { const w = this.#w.shift(); if (w) w.f({ value: v, done: false }); else this.#q.push(v); }, close: () => { this.#end = true; all(w => w.f({ value: undefined, done: true })); }, error: e => { this.#bad = [e]; all(w => w.r(e)); }, desiredSize: 1 };
    if (s.pull) this.#pull = () => s.pull(c); if (s.start) s.start(c);
  }
  #read() { if (this.#q.length) return Promise.resolve({ value: this.#q.shift(), done: false }); if (this.#bad) return Promise.reject(this.#bad[0]); if (this.#end) return Promise.resolve({ value: undefined, done: true }); const p = new Promise((f, r) => this.#w.push({ f, r })); if (this.#pull) this.#pull(); return p; }
  getReader() { this.locked = true; return { read: () => this.#read(), releaseLock: () => { this.locked = false; }, cancel: () => this.cancel(), closed: Promise.resolve() }; } cancel() { this.#end = true; this.#q = []; return Promise.resolve(); } async *[Symbol.asyncIterator]() { for (;;) { const { value, done } = await this.#read(); if (done) return; yield value; } }
  pipeThrough(t) { this.pipeTo(t.writable); return t.readable; } async pipeTo(w) { const o = w.getWriter(); for await (const v of this) await o.write(v); await o.close(); }
}
const streamOf = b => new ReadableStream({ start(c) { if (b.length) c.enqueue(b); c.close(); } });
class Body {
  init_(b, h) { hide(this, 'bytes_', bytesOf(b)); this.bodyUsed = false; if (this.bytes_ && !h.has('content-type')) { const t = b instanceof Blob ? b.type : b instanceof FormData || b instanceof URLSearchParams ? 'application/x-www-form-urlencoded;charset=UTF-8' : typeof b === 'string' ? 'text/plain;charset=UTF-8' : ''; if (t) h.set('content-type', t); } }
  bytes() { if (this.bodyUsed) return Promise.reject(new TypeError('body stream already read')); this.bodyUsed = true; return Promise.resolve(this.bytes_ || new Uint8Array(0)); } get body() { return this.bytes_ ? streamOf(this.bytes_) : null; } text() { return this.bytes().then(text8); } json() { return this.text().then(t => JSON.parse(t)); } arrayBuffer() { return this.bytes().then(b => b.slice().buffer); }
  blob() { return this.bytes().then(b => new Blob([b], { type: this.headers.get('content-type') || '' })); } formData() { return this.text().then(t => { const f = new FormData(); for (const [k, v] of new URLSearchParams(t)) f.append(k, v); return f; }); }
}
class Request extends Body {
  constructor(u, o) {
    super(); const r = u instanceof Request ? u : null; o = o || {}; this.url = r ? r.url : new URL(u, document.baseURI).href; this.method = String(o.method || (r ? r.method : 'GET')).toUpperCase(); this.headers = new Headers(o.headers || (r ? r.headers : undefined)); this.credentials = o.credentials || (r ? r.credentials : 'same-origin');
    this.mode = o.mode || 'cors'; this.cache = o.cache || 'default'; this.redirect = o.redirect || 'follow'; this.referrer = 'about:client'; this.signal = o.signal || (r ? r.signal : new AbortSignal()); if (o.body != null && /^(GET|HEAD)$/.test(this.method)) throw new TypeError('Request with GET/HEAD method cannot have body.'); this.init_(o.body !== undefined ? o.body : r ? r.bytes_ : null, this.headers);
  }
  clone() { return new Request(this); }
}
class Response extends Body {
  constructor(b, o) { super(); o = o || {}; this.status = o.status === undefined ? 200 : o.status; this.statusText = o.statusText || ''; this.headers = new Headers(o.headers); this.type = 'default'; this.url = ''; this.redirected = false; this.init_(b, this.headers); } get ok() { return this.status >= 200 && this.status < 300; } clone() { const r = new Response(this.bytes_, this); r.url = this.url; r.type = this.type; return r; }
  static json(d, o) { return new Response(JSON.stringify(d), { ...o, headers: { 'content-type': 'application/json', ...(o && o.headers) } }); } static error() { const r = new Response(); r.status = 0; r.type = 'error'; return r; } static redirect(u, s = 302) { return new Response(null, { status: s, headers: { location: u } }); }
}
// who waits for what was asked of the network, by number. $.ask(number, method, address, headers, body, how) sends it and answer() below hears of
// it. how: 0 with the site's cookies, 1 another site's page asks and wants them sent, 2 without cookies, 3 a script of the page
const calls = new Map(); let callno = 0;
const FORBID = /^(access-control-request-.*|cookie|host|connection|content-length|origin|referer|user-agent|accept-encoding|te|upgrade|via|expect|trailer|transfer-encoding|keep-alive|proxy-.*|sec-.*)$/;
function ask(method, u, h, body, how, done) {
  const n = ++callno, U = new URL(u); let t = '';
  if (U.protocol === 'data:') {
    const m = /^([^,]*?)(;base64)?,([\s\S]*)$/.exec(U.href.slice(5)); queue(() => { if (!m) return done(0); const d = unescape8(m[3]); done(200, 'content-type: ' + (m[1] || 'text/plain'), m[2] ? Uint8Array.from(atob(latin(d)), c => c.charCodeAt(0)) : d, u); }); return n;
  }
  if (h) h.forEach((v, k) => { if (!FORBID.test(k) && !/[\r\n]/.test(v)) t += k + ': ' + v + '\r\n'; });
  // what a form could not send to another site, that site is asked about first
  const own = (how === 1 || how === 2) && U.origin !== location.origin && t && [...h.keys()].filter(k => !(/^(accept|accept-language|content-language)$/.test(k) || (k === 'content-type' && /^(application\/x-www-form-urlencoded|multipart\/form-data|text\/plain)\b/i.test(h.get(k))))).sort();
  if (own && (own.length || !/^(GET|HEAD|POST)$/.test(method)) || ((how === 1 || how === 2) && U.origin !== location.origin && !/^(GET|HEAD|POST)$/.test(method))) {
    calls.set(n, done); const l = own || []; sendOff('OPTIONS', U, 'access-control-request-method: ' + method + '\r\n' + (l.length ? 'access-control-request-headers: ' + l.join(',') + '\r\n' : ''), null, 2, (st, a) => {
      if (!calls.has(n)) return; const g = headersOf(a), list = k => (g.get(k) || '').toLowerCase().split(',').map(x => x.trim()), any = how === 2, M = list('access-control-allow-methods'), K = list('access-control-allow-headers');
      if (st >= 200 && st < 300 && allowed(g, how === 1) && (/^(GET|HEAD|POST)$/.test(method) || M.includes(method.toLowerCase()) || (any && M.includes('*'))) && l.every(k => K.includes(k) || (any && K.includes('*') && k !== 'authorization'))) sendOff(method, U, t, body, how, done, n); else { calls.delete(n); done(0); }
    }); return n;
  }
  return sendOff(method, U, t, body, how, done, n);
}
function sendOff(method, U, t, body, how, done, n = ++callno) {
  calls.set(n, done); if (U.protocol !== 'https:' || !$.ask(n, method, U.href.split('#')[0], t, body || null, how)) queue(() => { if (calls.delete(n)) done(0); }); return n;
}
const unescape8 = s => { const b = utf8(s), r = []; for (let i = 0; i < b.length; i++) { const v = b[i] === 37 ? parseInt(s8(b, i + 1), 16) : NaN; if (isNaN(v)) r.push(b[i]); else { r.push(v); i += 2; } } return new Uint8Array(r); }, s8 = (b, i) => String.fromCharCode(b[i] || 32, b[i + 1] || 32);
const headersOf = t => { const h = new Headers(); for (const l of String(t || '').split(/\r?\n/)) { const i = l.indexOf(':'); if (i > 0 && !/^set-cookie/i.test(l)) h.append(l.slice(0, i), l.slice(i + 1)); } return h; };
// whether another site lets this page read its answer
const far = at => !!at && !/^data:/.test(at) && new URL(at).origin !== location.origin;
const allowed = (h, own) => { const o = h.get('access-control-allow-origin'); return own ? o === location.origin && h.get('access-control-allow-credentials') === 'true' : o === '*' || o === location.origin; };
const fetch = (u, o) => new Promise((f, r) => {
  const q = new Request(u, o), s = q.signal, cross = !/^data:/.test(q.url) && new URL(q.url).origin !== location.origin, inc = q.credentials === 'include'; if (s.aborted) return r(s.reason);
  const n = ask(q.method, q.url, q.headers, q.bytes_, q.credentials === 'omit' || (cross && !inc) ? 2 : cross ? 1 : 0, (st, h, b, at) => {
    const a = headersOf(h); if (!st || ((cross || far(at)) && q.mode !== 'no-cors' && !allowed(a, inc))) return r(new TypeError('Failed to fetch')); const hid = (cross || far(at)) && q.mode === 'no-cors';
    const p = new Response(null, { status: hid ? 200 : st, headers: hid ? {} : a }); if (hid) p.status = 0; else hide(p, 'bytes_', b); p.url = at || q.url; p.redirected = p.url !== q.url.split('#')[0]; p.type = hid ? 'opaque' : cross ? 'cors' : 'basic'; f(p);
  });
  s.addEventListener('abort', () => { if (calls.delete(n)) r(s.reason); });
});
class XMLHttpRequestEventTarget extends EventTarget { } addOn(XMLHttpRequestEventTarget.prototype, ['load', 'loadend', 'loadstart', 'error', 'abort', 'progress', 'timeout']);
class XMLHttpRequest extends XMLHttpRequestEventTarget {
  #m; #u; #h; #n = 0; #a = null; #b = null;
  constructor() { super(); this.readyState = 0; this.status = 0; this.statusText = ''; this.responseType = ''; this.responseURL = ''; this.timeout = 0; this.withCredentials = false; this.upload = new XMLHttpRequestEventTarget(); }
  #st(s) { this.readyState = s; fire(this, 'readystatechange'); } #end(t, p) { fire(this, t, ProgressEvent, p); fire(this, 'loadend', ProgressEvent, p); } #no(t) { this.#n = 0; this.status = 0; this.#st(4); this.#end(t); }
  open(m, u) { if (this.#n) calls.delete(this.#n); this.#n = 0; this.#m = String(m).toUpperCase(); this.#u = new URL(u, document.baseURI).href; this.#h = new Headers(); this.#a = this.#b = null; this.status = 0; this.#st(1); } setRequestHeader(k, v) { if (this.readyState !== 1) throw err('InvalidStateError', "The object's state must be OPENED."); this.#h.append(k, v); } overrideMimeType() { }
  getResponseHeader(k) { return this.#a ? this.#a.get(k) : null; } getAllResponseHeaders() { return this.#a ? [...this.#a].map(([k, v]) => k + ': ' + v + '\r\n').join('') : ''; }
  send(d) {
    if (this.readyState !== 1 || this.#n) throw err('InvalidStateError', "The object's state must be OPENED."); const cross = !/^data:/.test(this.#u) && new URL(this.#u).origin !== location.origin, own = this.withCredentials, b = new Body(); b.init_(/^(GET|HEAD)$/.test(this.#m) ? null : d instanceof Document ? $.html(d, 0) : d, this.#h);
    const n = this.#n = ask(this.#m, this.#u, this.#h, b.bytes_, cross ? (own ? 1 : 2) : 0, (st, h, by, at) => {
      const a = headersOf(h); if (!st || ((cross || far(at)) && !allowed(a, own))) return this.#no('error'); this.#n = 0; this.#a = a; this.#b = by; this.status = st; this.statusText = st === 200 ? 'OK' : ''; this.responseURL = at || this.#u; this.#st(2); this.#st(3); this.#st(4);
      const p = { lengthComputable: true, loaded: by.length, total: by.length }; fire(this, 'progress', ProgressEvent, p); this.#end('load', p);
    });
    fire(this, 'loadstart', ProgressEvent); if (this.timeout) setTimeout(() => { if (this.#n === n && calls.delete(n)) this.#no('timeout'); }, this.timeout);
  }
  abort() { if (this.#n) { calls.delete(this.#n); this.#no('abort'); } this.readyState = 0; }
  get responseText() { return this.#b ? text8(this.#b) : ''; } get responseXML() { return this.#b ? new DOMParser().parseFromString(this.responseText) : null; }
  get response() { const t = this.responseType; if (t === '' || t === 'text') return this.responseText; if (this.readyState !== 4 || !this.#b) return null; if (t === 'json') try { return JSON.parse(this.responseText); } catch (_) { return null; } return t === 'arraybuffer' ? this.#b.slice().buffer : t === 'blob' ? new Blob([this.#b], { type: this.getResponseHeader('content-type') || '' }) : t === 'document' ? this.responseXML : null; }
}
addOn(XMLHttpRequest.prototype, ['readystatechange']);
const states = (C, l) => l.forEach((k, i) => { hide(C, k, i); hide(C.prototype, k, i); }); states(XMLHttpRequest, ['UNSENT', 'OPENED', 'HEADERS_RECEIVED', 'LOADING', 'DONE']);
class DOMParser { parseFromString(t) { const d = new Document(); t = String(t); $.parse(d, t); return d; } } class XMLSerializer { serializeToString(n) { return $.html(n, 1); } }
// not there yet: they say so the way a line that broke does
class WebSocket extends EventTarget { constructor(u) { super(); this.url = String(u); this.readyState = 0; this.protocol = ''; this.bufferedAmount = 0; queue(() => { this.readyState = 3; fire(this, 'error'); const e = new Event('close'); e.code = 1006; e.reason = ''; e.wasClean = false; this.dispatchEvent(e); }); } send() { throw err('InvalidStateError', 'Still in CONNECTING state.'); } close() { this.readyState = 3; } } addOn(WebSocket.prototype, ['open', 'message', 'error', 'close']); states(WebSocket, ['CONNECTING', 'OPEN', 'CLOSING', 'CLOSED']);
class EventSource extends EventTarget { constructor(u) { super(); this.url = String(u); this.readyState = 2; queue(() => fire(this, 'error')); } close() { } } addOn(EventSource.prototype, ['open', 'message', 'error']);
class MessagePort extends EventTarget { postMessage(d) { const o = this.to_; if (o) { d = structuredClone(d); queue(() => fire(o, 'message', MessageEvent, { data: d })); } } start() { } close() { } } addOn(MessagePort.prototype, ['message', 'messageerror']);
class MessageChannel { constructor() { this.port1 = new MessagePort(); this.port2 = new MessagePort(); hide(this.port1, 'to_', this.port2); hide(this.port2, 'to_', this.port1); } }
class BroadcastChannel extends EventTarget { constructor(n) { super(); this.name = String(n); } postMessage() { } close() { } } addOn(BroadcastChannel.prototype, ['message']);
