// apps/page1.js: what the scripts of a page call, part one: events, nodes, style and selectors. Parts one to four are one script; it runs
// before the scripts of the page, on the few functions of apps/jsdom.p and apps/webjs.p, which it gets as $dom and hides from the page.
// tools/genjs.py packs it into the browser with its comments taken out.
(() => {
'use strict';
const $ = globalThis.$dom, W = globalThis; delete globalThis.$dom;
const ELEMENT = 1, TEXT = 3, COMMENT = 8, DOC = 9, FRAG = 11;
const NAME = 2, DATA = 8, VAL = 10, ON = 11, NS = 12, MORE = 13;
const hide = (o, k, v) => Object.defineProperty(o, k, { value: v, writable: true, configurable: true, enumerable: false });
const err = (name, msg) => new DOMException(msg || name, name);
const str = v => v === null ? '' : String(v);
const HTMLNS = 'http://www.w3.org/1999/xhtml', SVGNS = 'http://www.w3.org/2000/svg';

class DOMException extends Error {
  constructor(m = '', n = 'Error') { super(m); hide(this, 'name', n); this.code = { IndexSizeError: 1, HierarchyRequestError: 3, InvalidCharacterError: 5, NotFoundError: 8, NotSupportedError: 9, InvalidStateError: 11, SyntaxError: 12, AbortError: 20, QuotaExceededError: 22 }[n] || 0; }
}

// ---------------------------------------------------------------- events
class Event {
  #stop = 0; #at = null;
  constructor(type, o) {
    o = o || {}; this.type = String(type); this.bubbles = !!o.bubbles; this.cancelable = !!o.cancelable; this.composed = !!o.composed;
    this.defaultPrevented = false; this.target = null; this.currentTarget = null; this.eventPhase = 0; this.isTrusted = false; this.timeStamp = performance.now();
  }
  preventDefault() { if (this.cancelable && !this.passive_) this.defaultPrevented = true; }
  stopPropagation() { if (!this.#stop) this.#stop = 1; }
  stopImmediatePropagation() { this.#stop = 2; }
  composedPath() { return this.#at ? this.#at.slice() : []; }
  initEvent(t, b, c) { this.type = t; this.bubbles = !!b; this.cancelable = !!c; }
  get returnValue() { return !this.defaultPrevented; }
  set returnValue(v) { if (!v) this.preventDefault(); }
  get cancelBubble() { return this.#stop > 0; }
  set cancelBubble(v) { if (v) this.stopPropagation(); }
  get srcElement() { return this.target; }
  static send_(e, t, path) {
    e.#stop = 0; e.#at = path; e.target = t;
    for (let i = path.length - 1; i >= 0 && !e.#stop; i--) { e.eventPhase = i ? 1 : 2; Event.#ring(e, path[i], true); }
    for (let i = 0; i < path.length && !e.#stop; i++) { if (i && !e.bubbles) break; e.eventPhase = i ? 3 : 2; Event.#ring(e, path[i], false); }
    e.eventPhase = 0; e.currentTarget = null; e.#at = null;
    return !e.defaultPrevented;
  }
  static #ring(e, o, cap) {
    const l = ears.get(o), list = l && l[e.type];
    e.currentTarget = o;
    if (list) for (const h of list.slice()) {
      if (h.cap !== cap || h.gone) continue;
      if (h.once) unhear(o, e.type, h);
      e.passive_ = h.passive;
      try { inside++; if (typeof h.f === 'function') h.f.call(o, e); else if (typeof h.f.handleEvent === 'function') h.f.handleEvent(e); } catch (x) { report(x); } finally { if (!--inside) $.jobs(); }
      e.passive_ = false;
      if (e.#stop === 2) return;
    }
    if (cap) return;
    const f = onOf(o, e.type), bad = e.type === 'error' && o === W;
    if (typeof f === 'function') try {
      inside++;
      const r = bad ? f.call(o, e.message, e.filename, e.lineno, e.colno, e.error) : f.call(o, e);
      if (bad ? r === true : r === false) e.preventDefault();
    } catch (x) { report(x); } finally { if (!--inside) $.jobs(); }
  }
}
['NONE', 'CAPTURING_PHASE', 'AT_TARGET', 'BUBBLING_PHASE'].forEach((k, v) => { hide(Event, k, v); hide(Event.prototype, k, v); });
hide(Event.prototype, 'passive_', false);
// something of the page's own runs; when the outermost of it is done, so is what its promises have waiting
let inside = 0; const theirs = f => { inside++; try { return f(); } finally { if (!--inside) $.jobs(); } };
// who listens: of a node or another target, by the name of the event the list of its listeners; and what stands in o.onclick
const ears = new WeakMap(), ons = new WeakMap();
const unhear = (o, t, h) => { const l = ears.get(o)[t], i = l.indexOf(h); if (i >= 0) { h.gone = true; l.splice(i, 1); } };
// the handler in o.onclick or in the attribute onclick="..."
function onOf(o, t) {
  const m = ons.get(o);
  if (m && t in m) return m[t];
  if (!(o instanceof Element)) return null;
  const c = $.ga(o, 'on' + t);
  if (c === null) return null;
  let f = null;
  try { f = new Function('event', c); } catch (x) { report(x); }
  setOn(o, t, f); return f;
}
const setOn = (o, t, f) => { let m = ons.get(o); if (!m) ons.set(o, m = Object.create(null)); m[t] = typeof f === 'function' ? f : null; };
class EventTarget {
  addEventListener(t, f, o) {
    if (!f) return;
    const at = this || W; t = String(t);
    let l = ears.get(at); if (!l) ears.set(at, l = Object.create(null));
    const cap = typeof o === 'object' && o ? !!o.capture : !!o, list = l[t] || (l[t] = []);
    if (list.some(h => h.f === f && h.cap === cap)) return;
    if (o && o.signal) { if (o.signal.aborted) return; o.signal.addEventListener('abort', () => at.removeEventListener(t, f, cap)); }
    list.push({ f, cap, once: !!(o && o.once), passive: !!(o && o.passive), gone: false });
  }
  removeEventListener(t, f, o) {
    const at = this || W, l = ears.get(at), cap = typeof o === 'object' && o ? !!o.capture : !!o;
    if (l && l[t]) { const h = l[t].find(h => h.f === f && h.cap === cap); if (h) unhear(at, t, h); }
  }
  dispatchEvent(e) {
    const at = this || W, path = [at];
    if (at instanceof Node) {
      for (let p = at; (p = p.parentNode || p.host || null);) path.push(p);
      if (path[path.length - 1] === document && e.type !== 'load') path.push(W);
    }
    return Event.send_(e, at, path);
  }
}
// a kind of event with fields of its own
const EV = (name, up, fields, more) => {
  const c = { [name]: class extends up { constructor(t, o) { super(t, o); o = o || {}; for (const k in fields) this[k] = o[k] === undefined ? fields[k] : o[k]; } } }[name];
  if (more) for (const k in more) hide(c.prototype, k, more[k]);
  hide(W, name, c); return c;
};
const mods = { ctrlKey: false, shiftKey: false, altKey: false, metaKey: false };
const modstate = { getModifierState(k) { return !!{ Control: this.ctrlKey, Shift: this.shiftKey, Alt: this.altKey, Meta: this.metaKey }[k]; } };
const CustomEvent = EV('CustomEvent', Event, { detail: null }, { initCustomEvent(t, b, c, d) { this.initEvent(t, b, c); this.detail = d; } });
const UIEvent = EV('UIEvent', Event, { view: null, detail: 0 });
const MouseEvent = EV('MouseEvent', UIEvent, { ...mods, clientX: 0, clientY: 0, screenX: 0, screenY: 0, button: 0, buttons: 0, relatedTarget: null, movementX: 0, movementY: 0 }, modstate);
const inBox = (e, k) => e.target && e.target.getBoundingClientRect ? e.target.getBoundingClientRect()[k] : 0;
for (const [k, f] of Object.entries({ pageX: e => e.clientX, pageY: e => e.clientY + $.view()[3], x: e => e.clientX, y: e => e.clientY, which: e => e.button + 1, offsetX: e => e.clientX - inBox(e, 'left'), offsetY: e => e.clientY - inBox(e, 'top') }))
  Object.defineProperty(MouseEvent.prototype, k, { get() { return f(this); }, configurable: true });
const PointerEvent = EV('PointerEvent', MouseEvent, { pointerId: 1, width: 1, height: 1, pressure: 0, pointerType: 'mouse', isPrimary: true });
const KeyboardEvent = EV('KeyboardEvent', UIEvent, { ...mods, key: '', code: '', location: 0, repeat: false, isComposing: false, keyCode: 0, charCode: 0, which: 0 }, modstate);
const InputEvent = EV('InputEvent', UIEvent, { data: null, inputType: '', isComposing: false });
const FocusEvent = EV('FocusEvent', UIEvent, { relatedTarget: null });
const MessageEvent = EV('MessageEvent', Event, { data: null, origin: '', lastEventId: '', source: null, ports: [] });
const ErrorEvent = EV('ErrorEvent', Event, { message: '', filename: '', lineno: 0, colno: 0, error: null });
const PopStateEvent = EV('PopStateEvent', Event, { state: null }), HashChangeEvent = EV('HashChangeEvent', Event, { oldURL: '', newURL: '' });
const SubmitEvent = EV('SubmitEvent', Event, { submitter: null }), ProgressEvent = EV('ProgressEvent', Event, { lengthComputable: false, loaded: 0, total: 0 });
const PRE = EV('PromiseRejectionEvent', Event, { promise: null, reason: undefined }), MediaQueryListEvent = EV('MediaQueryListEvent', Event, { matches: false, media: '' });
const PageTransitionEvent = EV('PageTransitionEvent', Event, { persisted: false }), BeforeUnloadEvent = EV('BeforeUnloadEvent', Event, {});
EV('WheelEvent', MouseEvent, { deltaX: 0, deltaY: 0, deltaZ: 0, deltaMode: 0 }); EV('CompositionEvent', UIEvent, { data: '' }); EV('DragEvent', MouseEvent, { dataTransfer: null }); EV('ClipboardEvent', Event, { clipboardData: null });
EV('TouchEvent', UIEvent, { ...mods, touches: [], targetTouches: [], changedTouches: [] }); EV('StorageEvent', Event, { key: null, newValue: null, oldValue: null, url: '', storageArea: null });
EV('TransitionEvent', Event, { propertyName: '', elapsedTime: 0 }); EV('AnimationEvent', Event, { animationName: '', elapsedTime: 0 });
// the browser's own events
const fire = (o, t, C = Event, init) => { const e = new C(t, init); e.isTrusted = true; return EventTarget.prototype.dispatchEvent.call(o, e); };
let inreport = false;
function report(x) {
  if (inreport) return; inreport = true;
  let m = 'error'; try { m = x && x.name && x.message !== undefined ? x.name + ': ' + x.message : String(x); } catch (_) { }
  try { if (fire(W, 'error', ErrorEvent, { message: 'Uncaught ' + m, error: x, cancelable: true })) $.log(2, 'Uncaught ' + m + (x && x.stack ? '\n' + String(x.stack).split('\n').slice(1, 6).join('\n') : '')); } finally { inreport = false; }
}
const HANDLERS = 'abort blur cancel change click close contextmenu dblclick drag dragend dragenter dragleave dragover dragstart drop error focus input invalid keydown keypress keyup load mousedown mouseenter mouseleave mousemove mouseout mouseover mouseup pointerdown pointermove pointerup pointerover pointerout pointerenter pointerleave pointercancel paste copy cut reset resize scroll select submit toggle wheel touchstart touchend touchmove touchcancel transitionend animationend animationstart loadstart progress play pause ended timeupdate canplay loadedmetadata loadeddata volumechange beforeinput'.split(' ');
const addOn = (p, l) => { for (const t of l) Object.defineProperty(p, 'on' + t, { get() { return onOf(this || W, t); }, set(f) { setOn(this || W, t, f); }, configurable: true, enumerable: true }); };

// ---------------------------------------------------------------- lists
class NodeList extends Array { item(i) { return this[i] === undefined ? null : this[i]; } }
class HTMLCollection extends Array { item(i) { return this[i] === undefined ? null : this[i]; } namedItem(n) { return this.find(e => e.id === n || $.ga(e, 'name') === n) || null; } }
for (const C of [NodeList, HTMLCollection]) Object.defineProperty(C, Symbol.species, { get: () => Array, configurable: true });
const nodes = (a, C = NodeList) => Object.setPrototypeOf(a, C.prototype);
class RadioNodeList extends NodeList { get value() { const r = this.find(e => e.type === 'radio' && e.checked); return r ? r.value : ''; } set value(v) { const r = this.find(e => e.type === 'radio' && e.value === String(v)); if (r) r.checked = true; } }
const named = (a, many) => {
  nodes(a, HTMLCollection);
  for (const e of a) for (const k of new Set([$.ga(e, 'id'), $.ga(e, 'name')])) {
    if (!k) continue; const o = Object.hasOwn(a, k) ? a[k] : null;
    if (!o) { if (!(k in a)) hide(a, k, e); } else if (o !== e && many) { if (o instanceof RadioNodeList) o.push(e); else hide(a, k, nodes([o, e], RadioNodeList)); }
  } return a;
};

// ---------------------------------------------------------------- those who want to know what changed
let watchers = [];
const note = (rec, at) => {
  for (const w of watchers) for (const [n, o] of w.on_) {
    if (n !== at && !(o.subtree && n.contains(at))) continue;
    if (!o[rec.type] || (rec.type === 'attributes' && o.attributeFilter && !o.attributeFilter.includes(rec.attributeName))) continue;
    const r = { addedNodes: [], removedNodes: [], previousSibling: null, nextSibling: null, attributeName: null, attributeNamespace: null, oldValue: null, target: at, ...rec };
    if (!(rec.type === 'attributes' ? o.attributeOldValue : o.characterDataOldValue)) r.oldValue = null;
    w.push_(r); break;
  }
};
class MutationObserver {
  #f; #q = []; #due = false;
  constructor(f) {
    this.#f = f; hide(this, 'on_', new Map());
    hide(this, 'push_', r => { this.#q.push(r); if (!this.#due) { this.#due = true; queueMicrotask(() => { this.#due = false; const q = this.takeRecords(); if (q.length) try { this.#f.call(this, q, this); } catch (x) { report(x); } }); } });
  }
  observe(n, o) {
    o = { ...o }; if (o.attributes === undefined && (o.attributeOldValue || o.attributeFilter)) o.attributes = true; if (o.characterData === undefined && o.characterDataOldValue) o.characterData = true;
    this.on_.set(n, o); if (!watchers.includes(this)) watchers.push(this);
  }
  disconnect() { this.on_.clear(); this.#q = []; watchers = watchers.filter(w => w !== this); }
  takeRecords() { const q = this.#q; this.#q = []; return q; }
}

// ---------------------------------------------------------------- nodes
const own = (p, names) => { for (const k of names) Object.defineProperty(p, k, { ...Object.getOwnPropertyDescriptor($, k), enumerable: true, configurable: true }); };
const toNodes = a => { if (a.length === 1) return a[0] instanceof Node ? a[0] : new Text(a[0]); const f = $.node(FRAG); for (const x of a) f.appendChild(x instanceof Node ? x : new Text(x)); return f; };
const connected = n => { while (n) { if (n === document) return true; n = n.parentNode || n.host; } return false; };
class Node extends EventTarget {
  constructor() { throw new TypeError('Illegal constructor'); }
  get nodeName() { return this.tagName || { 3: '#text', 8: '#comment', 9: '#document', 11: '#document-fragment', 10: 'html' }[this.nodeType]; }
  get nodeValue() { return this instanceof CharacterData ? this.data : null; }
  set nodeValue(v) { if (this instanceof CharacterData) this.data = v; }
  get textContent() { return this.nodeType === DOC ? null : $.text(this); }
  set textContent(v) {
    if (this instanceof CharacterData) { this.data = v; return; }
    v = str(v); const old = watchers.length ? [...this.childNodes] : null; empty(this); if (v) $.ins(this, $.node(TEXT, undefined, v));
    if (old) note({ type: 'childList', removedNodes: old, addedNodes: [...this.childNodes] }, this);
  }
  get childNodes() { const a = []; for (let c = this.firstChild; c; c = c.nextSibling) a.push(c); return nodes(a); }
  get parentElement() { const p = this.parentNode; return p && p.nodeType === ELEMENT ? p : null; }
  get ownerDocument() { return this === document ? null : document; }
  get isConnected() { return connected(this); }
  get baseURI() { return document.baseURI; }
  hasChildNodes() { return this.firstChild !== null; }
  getRootNode(o) { let n = this; for (;;) { const p = n.parentNode || (o && o.composed && n.host); if (!p) return n; n = p; } }
  contains(o) { while (o) { if (o === this) return true; o = o.parentNode; } return false; }
  insertBefore(n, ref) {
    if (!(n instanceof Node)) throw new TypeError("Failed to execute 'insertBefore' on 'Node': parameter 1 is not of type 'Node'.");
    if (ref === undefined) ref = null;
    if (ref && ref.parentNode !== this) throw err('NotFoundError', 'The node before which the new node is to be inserted is not a child of this node.');
    if (n.contains(this)) throw err('HierarchyRequestError', 'The new child element contains the parent.');
    if (ref === n) ref = n.nextSibling;
    const list = n.nodeType === FRAG ? [...n.childNodes] : [n], from = watchers.length && n.nodeType !== FRAG ? n.parentNode : null;
    if (from) note({ type: 'childList', removedNodes: [n], previousSibling: n.previousSibling, nextSibling: n.nextSibling }, from);
    const prev = ref ? ref.previousSibling : this.lastChild, was = customs.size ? list.map(connected) : null;
    for (const c of list) $.ins(this, c, ref);
    if (watchers.length && list.length) note({ type: 'childList', addedNodes: list, previousSibling: prev, nextSibling: ref }, this);
    if (list.length && connected(this)) list.forEach((c, i) => entered(c, was && was[i]));
    return n;
  }
  appendChild(n) { return this.insertBefore(n, null); }
  removeChild(n) {
    if (!(n instanceof Node) || n.parentNode !== this) throw err('NotFoundError', 'The node to be removed is not a child of this node.');
    const p = n.previousSibling, x = n.nextSibling, was = customs.size && connected(n);
    $.rem(n); if (watchers.length) note({ type: 'childList', removedNodes: [n], previousSibling: p, nextSibling: x }, this);
    if (was) left(n);
    if (focused && n.contains(focused)) { focused = null; $.focus(null); }
    return n;
  }
  replaceChild(n, o) { if (n === o) return o; const x = o.nextSibling === n ? n.nextSibling : o.nextSibling; this.removeChild(o); this.insertBefore(n, x); return o; }
  cloneNode(deep) {
    const t = this.nodeType; let n;
    if (t === ELEMENT) {
      n = $.node(ELEMENT, $.get(this, NAME)); for (const k of $.names(this)) $.sa(n, k, $.ga(this, k));
      for (const k of [VAL, ON, NS]) { const v = $.get(this, k); if (v !== undefined) $.set(n, k, v); }
      if (!customs.size && Object.getPrototypeOf(n) !== Object.getPrototypeOf(this)) Object.setPrototypeOf(n, Object.getPrototypeOf(this));
      if (this.localName === 'template') $.set(n, MORE, this.content.cloneNode(true));
    } else n = t === DOC ? new Document() : $.node(t, t === 10 ? 'html' : undefined, $.get(this, DATA));
    if (deep) for (let c = this.firstChild; c; c = c.nextSibling) $.ins(n, c.cloneNode(true));
    if (customs.size) upgrade(n);
    return n;
  }
  normalize() { for (let c = this.firstChild; c;) { const x = c.nextSibling; if (c.nodeType !== TEXT) c.normalize(); else if (!c.data) this.removeChild(c); else if (x && x.nodeType === TEXT) { c.data += x.data; this.removeChild(x); continue; } c = x; } }
  isSameNode(o) { return this === o; }
  isEqualNode(o) { return !!o && this.nodeType === o.nodeType && $.html(this, 1) === $.html(o, 1); }
  compareDocumentPosition(o) {
    if (o === this) return 0;
    const up = n => { const l = []; for (; n; n = n.parentNode) l.unshift(n); return l; }, a = up(this), b = up(o);
    if (a[0] !== b[0]) return 37;
    let i = 0; while (i < a.length && i < b.length && a[i] === b[i]) i++;
    if (i === a.length) return 20; if (i === b.length) return 10;
    for (let n = a[i]; n; n = n.nextSibling) if (n === b[i]) return 4;
    return 2;
  }
  lookupNamespaceURI() { return this.namespaceURI || null; }
}
own(Node.prototype, ['nodeType', 'parentNode', 'firstChild', 'lastChild', 'nextSibling', 'previousSibling']);
['ELEMENT', 'ATTRIBUTE', 'TEXT', 'CDATA_SECTION', '', '', 'PROCESSING_INSTRUCTION', 'COMMENT', 'DOCUMENT', 'DOCUMENT_TYPE', 'DOCUMENT_FRAGMENT'].forEach((k, i) => { if (k) { hide(Node, k + '_NODE', i + 1); hide(Node.prototype, k + '_NODE', i + 1); } });
['DISCONNECTED', 'PRECEDING', 'FOLLOWING', 'CONTAINS', 'CONTAINED_BY'].forEach((k, i) => { hide(Node, 'DOCUMENT_POSITION_' + k, 1 << i); hide(Node.prototype, 'DOCUMENT_POSITION_' + k, 1 << i); });
const empty = n => { for (let c; (c = n.firstChild);) { const was = customs.size && connected(c); $.rem(c); if (was) left(c); } };
// a node that came into the document: its scripts run, its style sheets are fetched, elements of the page's own kinds begin
function entered(n, was) {
  if (n.nodeType !== ELEMENT) return;
  const l = n.firstChild ? [n, ...$.find(n, 0, 'script'), ...$.find(n, 0, 'link')] : [n];
  for (const s of l) if (s instanceof HTMLScriptElement) runLater(s); else if (s instanceof HTMLLinkElement) sheetIn(s);
  mediaIn(n);
  if (customs.size && !was) begun(n);
}
const calling = (e, k, ...a) => { if (made.has(e) && typeof e[k] === 'function') try { e[k](...a); } catch (x) { report(x); } };
const begun = n => { for (const e of [n, ...$.find(n, 0, '*')]) { upgrade(e); calling(e, 'connectedCallback'); } };
const left = n => { if (n.nodeType === ELEMENT) for (const e of [n, ...$.find(n, 0, '*')]) calling(e, 'disconnectedCallback'); };

const ChildNode = {
  remove() { const p = this.parentNode; if (p) p.removeChild(this); },
  before(...a) { const p = this.parentNode; if (p) p.insertBefore(toNodes(a), this); },
  after(...a) { const p = this.parentNode; if (p) p.insertBefore(toNodes(a), this.nextSibling); },
  replaceWith(...a) { const p = this.parentNode; if (!p) return; const x = this.nextSibling, n = toNodes(a); if (this.parentNode === p) p.removeChild(this); p.insertBefore(n, x && x.parentNode === p ? x : null); },
};
const ParentNode = {
  append(...a) { this.insertBefore(toNodes(a), null); },
  prepend(...a) { this.insertBefore(toNodes(a), this.firstChild); },
  replaceChildren(...a) { while (this.firstChild) this.removeChild(this.firstChild); if (a.length) this.append(...a); },
  querySelector(s) { return select(this, String(s), true)[0] || null; },
  querySelectorAll(s) { return nodes(select(this, String(s), false)); },
  getElementsByTagName(n) { return named($.find(this, 0, String(n).toLowerCase())); },
  getElementsByTagNameNS(_, n) { return nodes($.find(this, 0, String(n)), HTMLCollection); },
  getElementsByClassName(c) { const l = String(c).trim().split(/\s+/); let r = $.find(this, 1, l[0]); for (const k of l.slice(1)) r = r.filter(e => $.hc(e, k)); return nodes(r, HTMLCollection); },
  get children() { const a = []; for (let c = this.firstElementChild; c; c = c.nextElementSibling) a.push(c); return named(a); },
  get childElementCount() { let n = 0; for (let c = this.firstElementChild; c; c = c.nextElementSibling) n++; return n; },
};
// the functions and getters of M for the class C
const mix = (C, M) => { for (const k of Object.getOwnPropertyNames(M)) Object.defineProperty(C.prototype, k, { ...Object.getOwnPropertyDescriptor(M, k), enumerable: true, configurable: true }); if (M === ParentNode) own(C.prototype, ['firstElementChild', 'lastElementChild']); };
class CharacterData extends Node {
  get data() { return $.get(this, DATA); }
  set data(v) { const o = $.get(this, DATA); v = str(v); $.set(this, DATA, v); if (watchers.length) note({ type: 'characterData', oldValue: o }, this); }
  get length() { return this.data.length; }
  appendData(s) { this.data += s; } deleteData(i, n) { this.replaceData(i, n, ''); } insertData(i, s) { this.replaceData(i, 0, s); } substringData(i, n) { return this.data.substr(i, n); }
  replaceData(i, n, s) { const d = this.data; this.data = d.slice(0, i) + s + d.slice(i + n); }
}
own(CharacterData.prototype, ['nextElementSibling', 'previousElementSibling']); mix(CharacterData, ChildNode);
// classes that a page may make with new
const maker = (name, up, f) => { const C = { [name]: function (...a) { return f(...a); } }[name]; Object.setPrototypeOf(C, up); C.prototype = Object.create(up.prototype, { constructor: { value: C, writable: true, configurable: true } }); return C; };
const Text = maker('Text', CharacterData, (s = '') => $.node(TEXT, undefined, String(s)));
hide(Text.prototype, 'splitText', function (i) { const t = new Text(this.data.slice(i)); this.data = this.data.slice(0, i); if (this.parentNode) this.parentNode.insertBefore(t, this.nextSibling); return t; });
Object.defineProperty(Text.prototype, 'wholeText', { get() { return this.data; } });
const Comment = maker('Comment', CharacterData, (s = '') => $.node(COMMENT, undefined, String(s)));
const DocumentFragment = maker('DocumentFragment', Node, () => $.node(FRAG));
mix(DocumentFragment, ParentNode); hide(DocumentFragment.prototype, 'getElementById', function (i) { return $.find(this, 2, String(i), 1)[0] || null; });
class ShadowRoot extends DocumentFragment { get innerHTML() { return $.html(this, 0); } set innerHTML(v) { setInner(this, v); } get activeElement() { return null; } }
class DocumentType extends Node { get name() { return 'html'; } get publicId() { return ''; } get systemId() { return ''; } }

// ---------------------------------------------------------------- the words of class="", of rel="" and others
class DOMTokenList {
  #e; #k;
  constructor(e, k) { this.#e = e; this.#k = k; }
  #l() { const v = $.ga(this.#e, this.#k); return v ? [...new Set(v.split(/\s+/).filter(Boolean))] : []; }
  #s(l) { this.#e.setAttribute(this.#k, l.join(' ')); }
  static #ok(t) { t = String(t); if (!t) throw err('SyntaxError', 'The token provided must not be empty.'); if (/\s/.test(t)) throw err('InvalidCharacterError', 'The token provided contains HTML space characters.'); return t; }
  get length() { return this.#l().length; }
  get value() { return $.ga(this.#e, this.#k) || ''; }
  set value(v) { this.#e.setAttribute(this.#k, v); }
  item(i) { return this.#l()[i] || null; }
  contains(t) { return this.#k === 'class' ? $.hc(this.#e, String(t)) : this.#l().includes(String(t)); }
  add(...a) { const l = this.#l(), n = l.length; for (const t of a) if (!l.includes(DOMTokenList.#ok(t))) l.push(String(t)); if (l.length !== n) this.#s(l); }
  remove(...a) { const l = this.#l(), r = l.filter(x => !a.some(t => DOMTokenList.#ok(t) === x)); if (r.length !== l.length) this.#s(r); }
  toggle(t, f) { t = DOMTokenList.#ok(t); const h = this.contains(t); if (h && f !== true) { this.remove(t); return false; } if (!h && f !== false) { this.add(t); return true; } return h; }
  replace(a, b) { const l = this.#l(), i = l.indexOf(String(a)); if (i < 0) return false; l[i] = String(b); this.#s(l); return true; }
  supports() { return true; }
  forEach(f, t) { this.#l().forEach((x, i) => f.call(t, x, i, this)); }
  keys() { return this.#l().keys(); } values() { return this.#l().values(); } entries() { return this.#l().entries(); } [Symbol.iterator]() { return this.#l().values(); } toString() { return this.value; }
}

// ---------------------------------------------------------------- style=""
const dash = k => k === 'cssFloat' ? 'float' : k.startsWith('--') ? k : k.replace(/[A-Z]/g, c => '-' + c.toLowerCase()).replace(/^(webkit|moz|ms)-/, '-$1-');
const camel = k => k.replace(/^-(ms-)/, '$1').replace(/-(\w)/g, (_, c) => c.toUpperCase());
// "color: red; ..." as a Map: name, then the value and its "important"
function decls(t) {
  const m = new Map(); let a = 0, q = '', d = 0; t += ';';
  for (let i = 0; i < t.length; i++) {
    const c = t[i];
    if (q) { if (c === '\\') i++; else if (c === q) q = ''; continue; }
    if (c === '"' || c === "'") q = c; else if (c === '(') d++; else if (c === ')') d--;
    if (c !== ';' || d > 0) continue;
    const s = t.slice(a, i), k = s.indexOf(':'); a = i + 1; if (k <= 0) continue;
    let v = s.slice(k + 1).trim(), n = s.slice(0, k).trim(); const im = /\s*!\s*important$/i.exec(v);
    if (im) v = v.slice(0, im.index); if (!n.startsWith('--')) n = n.toLowerCase(); if (v) m.set(n, [v, im ? 'important' : '']);
  }
  return m;
}
const SIDES = ['top', 'right', 'bottom', 'left'];
const inlineOf = e => decls($.ga(e, 'style') || '');
const styleText = m => [...m].map(([k, v]) => k + ': ' + v[0] + (v[1] ? ' !important' : '') + ';').join(' ');
class CSSStyleDeclaration { }
// e.style, or with a function that gives the values the answer of getComputedStyle
function styleOf(e, given) {
  const all = () => given ? new Map() : inlineOf(e);
  const put = m => { const t = styleText(m); if (t || $.ga(e, 'style') !== null) e.setAttribute('style', t); };
  const get = given || (k => {
    const m = all(); if (m.has(k)) return m.get(k)[0];
    if (k === 'margin' || k === 'padding') { const l = SIDES.map(s => m.get(k + '-' + s)); return l.every(Boolean) ? l.map(x => x[0]).join(' ') : ''; }
    const s = /^(margin|padding)-(top|right|bottom|left)$/.exec(k);
    if (s && m.has(s[1])) { const l = m.get(s[1])[0].split(/\s+/), i = SIDES.indexOf(s[2]); return l[i] || l[i - 2] || l[0]; }
    if (k === 'background-color' && m.has('background') && !/url|gradient/.test(m.get('background')[0])) return m.get('background')[0];
    return '';
  });
  const set = (k, v, p) => {
    if (given) return; if (!k.startsWith('--')) k = k.toLowerCase();
    v = str(v).trim(); const m = all(), o = m.get(k); p = p || '';
    if (!v) { if (!m.delete(k)) return; } else { if (/!\s*important$/.test(v) || (o && o[0] === v && o[1] === p)) return; m.set(k, [v, p]); }
    put(m);
  };
  const base = {
    getPropertyValue: k => get(String(k).startsWith('--') ? String(k) : String(k).toLowerCase()), getPropertyPriority: k => (all().get(k) || ['', ''])[1],
    setProperty: (k, v, p) => set(String(k), v, p), removeProperty: k => { const v = get(k); set(k, ''); return v; }, item: i => [...all().keys()][i] || '', parentRule: null,
  };
  return new Proxy(Object.create(CSSStyleDeclaration.prototype), {
    get(t, k) { if (typeof k === 'symbol') return k === Symbol.iterator ? () => all().keys() : t[k]; if (k in base) return base[k]; if (k === 'cssText') return styleText(all()); if (k === 'length') return all().size; if (k in t) return t[k]; if (/^\d+$/.test(k)) return base.item(k); return get(dash(k)); },
    set(t, k, v) { if (k === 'cssText') { if (!given) put(decls(str(v))); } else if (typeof k === 'string') set(dash(k), v); return true; },
    has: (t, k) => typeof k === 'string' && (k in base || k === 'cssText' || known.has(dash(k))),
    ownKeys: () => [...all().keys()].map(camel), getOwnPropertyDescriptor: (t, k) => ({ value: get(dash(String(k))), writable: true, enumerable: true, configurable: true }),
  });
}
const known = new Set('align-content align-items align-self animation animation-delay animation-duration animation-name appearance aspect-ratio background background-color background-image background-position background-repeat background-size border border-bottom border-bottom-color border-bottom-width border-collapse border-color border-left border-radius border-right border-spacing border-style border-top border-width bottom box-shadow box-sizing clear clip clip-path color column-count column-gap content cursor direction display fill filter flex flex-basis flex-direction flex-flow flex-grow flex-shrink flex-wrap float font font-family font-size font-style font-weight gap grid grid-area grid-auto-flow grid-column grid-row grid-template grid-template-areas grid-template-columns grid-template-rows height inset justify-content justify-items justify-self left letter-spacing line-height list-style list-style-type margin margin-bottom margin-left margin-right margin-top max-height max-width min-height min-width object-fit opacity order outline overflow overflow-x overflow-y padding padding-bottom padding-left padding-right padding-top pointer-events position right row-gap stroke table-layout text-align text-decoration text-indent text-overflow text-shadow text-transform top transform transform-origin transition user-select vertical-align visibility white-space width word-break word-spacing word-wrap overflow-wrap z-index zoom'.split(' '));

// ---------------------------------------------------------------- selectors
// a selector read once: a list of chains; a chain is its compounds from left to right, a compound a list of tests, with how it hangs on the one before
const plans = new Map();
function plan(s) {
  const p = plans.get(s); if (p) return p;
  let i = 0; const bad = () => { throw err('SyntaxError', "'" + s + "' is not a valid selector."); };
  const ws = () => { while (i < s.length && ' \t\n\r\f'.includes(s[i])) i++; };
  const ident = () => {
    let r = '';
    for (; i < s.length; i++) {
      const c = s[i];
      if (/[\w-]/.test(c) || c > '\x7f') r += c;
      else if (c === '\\') { const h = /^[0-9a-f]{1,6}\s?/i.exec(s.slice(i + 1)); if (h) { r += String.fromCodePoint(parseInt(h[0], 16)); i += h[0].length; } else r += s[++i]; } else break;
    }
    return r || bad();
  };
  const inside = () => { const a = ++i; let d = 1, q = ''; for (; i < s.length; i++) { const c = s[i]; if (q) { if (c === q) q = ''; } else if (c === '"' || c === "'") q = c; else if (c === '(') d++; else if (c === ')' && !--d) { i++; return s.slice(a, i - 1).trim(); } } return bad(); };
  const attr = () => {
    i++; ws(); const k = ident(), low = k.toLowerCase(); let op = '', v = '', ci = false; ws();
    if (s[i] !== ']') {
      if (s[i] !== '=') op = s[i++]; if (s[i++] !== '=') bad(); op += '='; ws();
      if (s[i] === '"' || s[i] === "'") { const q = s[i++]; while (i < s.length && s[i] !== q) { if (s[i] === '\\') i++; v += s[i++]; } i++; } else v = ident();
      ws(); if (s[i] === 'i' || s[i] === 's') { ci = s[i++] === 'i'; ws(); }
    }
    if (s[i++] !== ']') bad(); if (ci) v = v.toLowerCase();
    return e => {
      let x = $.ga(e, low); if (x === null && low !== k) x = $.ga(e, k); if (x === null) return false; if (!op) return true; if (ci) x = x.toLowerCase();
      switch (op) { case '=': return x === v; case '~=': return !!v && x.split(/\s+/).includes(v); case '|=': return x === v || x.startsWith(v + '-'); case '^=': return !!v && x.startsWith(v); case '$=': return !!v && x.endsWith(v); case '*=': return !!v && x.includes(v); }
      return false;
    };
  };
  const compound = () => {
    const t = []; let n = 0;
    for (; i < s.length; n++) {
      const c = s[i];
      if (c === '*') { i++; if (s[i] === '|') i++; }
      else if (c === '#') { i++; const v = ident(); t.push(e => $.ga(e, 'id') === v); t.id = v; }
      else if (c === '.') { i++; const v = ident(); t.push(e => $.hc(e, v)); t.cls = v; }
      else if (c === '[') t.push(attr());
      else if (c === ':') { i++; if (s[i] === ':') { i++; ident(); if (s[i] === '(') inside(); t.push(() => false); continue; } const k = ident().toLowerCase(), a = s[i] === '(' ? inside() : null; t.push(pseudo(k, a) || bad()); }
      else if (/[\w\\-]/.test(c) || c > '\x7f') { if (n) bad(); const v = ident(), l = v.toLowerCase(); t.push(e => { const x = $.get(e, NAME); return x === l || x === v; }); t.tag = l; }
      else break;
    }
    if (!n) bad(); return t;
  };
  const list = [];
  for (;;) {
    const chain = []; let comb = ' '; ws();
    if (i < s.length && '>+~'.includes(s[i])) { comb = s[i++]; ws(); chain.rel = true; }
    for (;;) { const c = compound(), a = i; c.comb = comb; chain.push(c); ws(); if (i >= s.length || s[i] === ',') break; if ('>+~'.includes(s[i])) { comb = s[i++]; ws(); } else if (i > a) comb = ' '; else bad(); }
    list.push(chain); if (i >= s.length) break; i++;
  }
  if (plans.size > 2000) plans.clear();
  plans.set(s, list); return list;
}
const splitSel = s => { const r = []; let d = 0, a = 0; for (let i = 0; i < s.length; i++) { const c = s[i]; if (c === '(' || c === '[') d++; else if (c === ')' || c === ']') d--; else if (c === ',' && !d) { r.push(s.slice(a, i)); a = i + 1; } } r.push(s.slice(a)); return r; };
const isOff = e => { if ($.ga(e, 'disabled') !== null) return true; const f = e.closest('fieldset[disabled]'); return !!f && f !== e && !(f.firstElementChild.localName === 'legend' && f.firstElementChild.contains(e)); };
const never = () => false, P = 'previousElementSibling', N = 'nextElementSibling';
const place = (e, way, typed, of) => { let n = 1; const t = $.get(e, NAME); for (let p = e[way]; p; p = p[way]) if (of ? hits(p, of) : !typed || $.get(p, NAME) === t) n++; return n; };
const nth = (a, way, typed) => {
  const o = / of (.+)$/.exec(a), of = o ? plan(o[1]) : null; a = (o ? a.slice(0, o.index) : a).replace(/\s+/g, '').toLowerCase();
  const m = /^([+-]?\d*)n([+-]\d+)?$/.exec(a), [x, y] = a === 'odd' ? [2, 1] : a === 'even' ? [2, 0] : m ? [m[1] === '' || m[1] === '+' ? 1 : m[1] === '-' ? -1 : +m[1], +(m[2] || 0)] : [0, +a];
  return e => { if (of && !hits(e, of)) return false; const n = place(e, way, typed, of); return x === 0 ? n === y : (n - y) / x >= 0 && (n - y) % x === 0; };
};
const isLink = e => $.get(e, NAME) === 'a' && $.ga(e, 'href') !== null;
const STATES = {
  'first-child': e => !e[P], 'last-child': e => !e[N], 'only-child': e => !e[P] && !e[N], 'first-of-type': e => place(e, P, true) === 1, 'last-of-type': e => place(e, N, true) === 1, 'only-of-type': e => place(e, P, true) + place(e, N, true) === 2,
  empty: e => { for (let c = e.firstChild; c; c = c.nextSibling) if (c.nodeType === ELEMENT || (c.nodeType === TEXT && c.data)) return false; return true; },
  root: e => e === document.documentElement, scope: (e, s) => s && s !== document ? e === s : e === document.documentElement,
  checked: e => !!(e.checked || (e instanceof HTMLOptionElement && e.selected)), disabled: e => 'disabled' in e && isOff(e), enabled: e => 'disabled' in e && !isOff(e), required: e => !!e.required, optional: e => 'required' in e && !e.required,
  'read-only': e => !('readOnly' in e) || e.readOnly || isOff(e), 'read-write': e => 'readOnly' in e && !e.readOnly && !isOff(e), focus: e => e === focused, 'focus-visible': e => e === focused, 'focus-within': e => !!focused && e.contains(focused),
  link: isLink, 'any-link': isLink, hover: e => !!over && e.contains(over), target: e => !!location.hash && e.id === decodeURIComponent(location.hash.slice(1)),
  'placeholder-shown': e => !!$.ga(e, 'placeholder') && !e.value, valid: e => !!e.checkValidity && !!e.validity && e.validity.valid, invalid: e => !!e.checkValidity && !!e.validity && !e.validity.valid, open: e => $.ga(e, 'open') !== null, defined: e => !e.localName.includes('-') || made.has(e), indeterminate: e => !!e.indeterminate,
};
for (const k of 'visited autofill -webkit-autofill fullscreen modal popover-open playing active host default in-range out-of-range'.split(' ')) STATES[k] = never;
function pseudo(k, a) {
  if (a === null) return Object.hasOwn(STATES, k) ? STATES[k] : null;
  switch (k) {
    case 'not': { const p = plan(a); return (e, s) => !hits(e, p, s); }
    case 'is': case 'where': case 'matches': case '-webkit-any': case '-moz-any': { let p = []; for (const x of splitSel(a)) try { p = p.concat(plan(x)); } catch (_) { } return (e, s) => hits(e, p, s); }
    case 'has': {
      const p = plan(a); for (const ch of p) if (!ch.rel) ch.within = true;
      return e => p.some(ch => { let from = null; if (ch.rel && ch[0].comb !== '>') { from = []; for (let s = e[N]; s; s = s[N]) from.push(s, ...$.find(s, 0, '*')); } return (from || $.find(e, 0, '*')).some(d => chained(d, ch, ch.length - 1, e)); });
    }
    case 'nth-child': return nth(a, P, false); case 'nth-last-child': return nth(a, N, false); case 'nth-of-type': return nth(a, P, true); case 'nth-last-of-type': return nth(a, N, true);
    case 'lang': return e => { const c = e.closest('[lang]'); return !!c && c.lang.toLowerCase().startsWith(a.toLowerCase()); };
    case 'dir': return e => { const c = e.closest('[dir]'); return (c ? c.dir : 'ltr') === a; };
    case 'host': case 'host-context': return never;
  }
  return null;
}
// whether e fits compound k of a chain, and what stands before it the others
function chained(e, ch, k, scope) {
  const c = ch[k], comb = c.comb;
  for (let i = 0; i < c.length; i++) if (!c[i](e, scope)) return false;
  if (k === 0) {
    if (!ch.rel) return true; if (comb === '>') return e.parentNode === scope; if (comb === '+') return e[P] === scope;
    for (let p = e[P]; p; p = p[P]) if (p === scope) return true; return false;
  }
  if (comb === '>') { const p = e.parentElement; return !!p && chained(p, ch, k - 1, scope); }
  if (comb === '+') { const p = e[P]; return !!p && chained(p, ch, k - 1, scope); }
  const way = comb === ' ' ? 'parentElement' : P;
  for (let p = e[way]; p; p = p[way]) if (chained(p, ch, k - 1, scope)) return true;
  return false;
}
const hits = (e, list, scope) => { for (const ch of list) if (chained(e, ch, ch.length - 1, scope)) return true; return false; };
function select(root, s, first) {
  const list = plan(s), ch = list[0], last = ch[ch.length - 1]; let from;
  if (list.length > 1) from = $.find(root, 0, '*');
  else {
    const kind = last.id ? 2 : last.cls ? 1 : 0, w = last.id || last.cls || last.tag || '*', plain = ch.length === 1 && !ch.rel && (last.length === 1 ? w !== '*' : !last.length);
    from = $.find(root, kind, w, first && plain ? 1 : undefined); if (plain) return from;
  }
  const r = []; for (const e of from) if (hits(e, list, root)) { r.push(e); if (first) break; } return r;
}
