// apps/page4.js: what the scripts of a page call, part four: the window, what a site keeps, and what the browser calls when something happened.
// ---------------------------------------------------------------- what is kept between the pages of a site
class Storage { constructor() { throw new TypeError('Illegal constructor'); } }
const storage = k => {
  let m = null; const all = () => { if (!m) { m = new Map(); try { const t = $.keep(k); if (t) m = new Map(JSON.parse(t)); } catch (_) { } } return m; };
  const save = () => { if (!$.keep(k, JSON.stringify([...all()]))) throw err('QuotaExceededError', "Failed to execute 'setItem' on 'Storage': the quota has been exceeded."); };
  const f = {
    getItem: i => all().get(String(i)) ?? null, removeItem: i => { if (all().delete(String(i))) save(); }, clear: () => { if (all().size) { m.clear(); save(); } }, key: n => [...all().keys()][n] ?? null,
    setItem: (i, v) => { i = String(i); v = String(v); const o = all().get(i); if (o === v) return; m.set(i, v); try { save(); } catch (x) { if (o === undefined) m.delete(i); else m.set(i, o); throw x; } },
  };
  return new Proxy(Object.create(Storage.prototype), {
    get: (t, p) => p === 'length' ? all().size : typeof p === 'symbol' ? t[p] : f[p] || all().get(p), set: (t, p, v) => { f.setItem(p, v); return true; }, has: (t, p) => p in f || all().has(p), deleteProperty: (t, p) => { f.removeItem(p); return true; }, ownKeys: () => [...all().keys()],
    getOwnPropertyDescriptor: (t, p) => all().has(p) ? { value: all().get(p), writable: true, enumerable: true, configurable: true } : undefined,
  });
};

// ---------------------------------------------------------------- the window
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
const btoa = s => {
  s = String(s); const r = []; if (/[^\0-\xff]/.test(s)) throw err('InvalidCharacterError', 'The string to be encoded contains characters outside of the Latin1 range.');
  for (let i = 0; i < s.length; i += 3) { const a = s.charCodeAt(i), b = s.charCodeAt(i + 1), c = s.charCodeAt(i + 2); r.push(B64[a >> 2] + B64[(a & 3) << 4 | b >> 4] + (i + 1 < s.length ? B64[(b & 15) << 2 | c >> 6] : '=') + (i + 2 < s.length ? B64[c & 63] : '=')); } return r.join('');
};
const atob = s => {
  s = String(s).replace(/[\t\n\f\r ]/g, ''); if (s.length % 4 === 0) s = s.replace(/==?$/, ''); if (s.length % 4 === 1 || /[^A-Za-z0-9+/]/.test(s)) throw err('InvalidCharacterError', 'The string to be decoded is not correctly encoded.');
  const r = []; let v = 0, n = 0; for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); v = (v << 6 | (c > 96 ? c - 71 : c > 64 ? c - 65 : c > 47 ? c + 4 : c === 43 ? 62 : 63)) & 0xffffff; n += 6; if (n >= 8) { n -= 8; r.push(String.fromCharCode((v >> n) & 255)); } } return r.join('');
};
const crypto = { getRandomValues(a) { const b = new Uint8Array(a.buffer, a.byteOffset, a.byteLength); for (let i = 0; i < b.length; i++) b[i] = $.random(); return a; }, randomUUID() { const h = [...crypto.getRandomValues(new Uint8Array(16))].map((x, i) => (i === 6 ? x & 15 | 64 : i === 8 ? x & 63 | 128 : x).toString(16).padStart(2, '0')).join(''); return [h.slice(0, 8), h.slice(8, 12), h.slice(12, 16), h.slice(16, 20), h.slice(20)].join('-'); } };
// the value of property k that the page's styles came to for e, as text; what the page's reader does not know is as its style attribute says
const DISPLAY = ['none', 'block', 'inline', 'inline-block', 'list-item', 'table', 'table-row', 'table-cell', 'table-row-group', 'flex', 'grid', 'inline-flex', 'inline-grid', 'block'];
const PLACES = ['', 'flex-start', 'flex-end', 'center', 'space-between', 'space-around', 'space-evenly', 'stretch', 'baseline'];
const rgb = c => 'rgb(' + (c >> 16 & 255) + ', ' + (c >> 8 & 255) + ', ' + (c & 255) + ')', px = v => v + 'px';
const long = (v, none) => v >= 0x20000000000 || v == null ? none : v >= 0x18000000000 ? none : v >= 0x10000000000 - 1e8 ? (v - 0x10000000000) / 1000 + '%' : v + 'px';
const BOXY = { 'margin-top': 10, 'margin-right': 11, 'margin-bottom': 12, 'margin-left': 13, 'padding-top': 14, 'padding-right': 15, 'padding-bottom': 16, 'padding-left': 17, 'border-top-width': 18, 'border-right-width': 19, 'border-bottom-width': 20, 'border-left-width': 21, top: 41, right: 42, bottom: 43, left: 44 };
const SHOWN = {
  display: s => DISPLAY[s(0)], color: s => rgb(s(1)), 'background-color': s => s(2) < 0 ? 'rgba(0, 0, 0, 0)' : rgb(s(2)), 'font-size': s => px(s(3)), 'font-weight': s => s(4) & 1 ? '700' : '400', 'font-style': s => s(4) & 2 ? 'italic' : 'normal',
  visibility: s => s(4) & 32 ? 'hidden' : 'visible', 'text-decoration-line': s => [s(4) & 4 ? 'underline' : '', s(4) & 8 ? 'line-through' : ''].filter(Boolean).join(' ') || 'none', 'text-decoration': s => SHOWN['text-decoration-line'](s), 'text-align': s => ['start', 'center', 'right'][s(5)] || 'start',
  'white-space': s => ['normal', 'pre-wrap', 'nowrap'][s(6)] || 'normal', 'text-transform': s => ['none', 'uppercase', 'lowercase', 'capitalize'][s(9)] || 'none', 'line-height': s => { const v = s(8); return v === 0 ? 'normal' : v < 0 ? Math.round(-v * s(3) / 10) / 100 + 'px' : px(v); },
  'max-width': s => long(s(25), 'none'), 'min-width': s => long(s(26), 'auto'), 'min-height': s => long(s(48), 'auto'), 'max-height': s => long(s(49), 'none'), 'border-radius': s => long(s(27), '0px'), 'box-sizing': s => s(29) & 1 ? 'border-box' : 'content-box', 'flex-direction': s => (s(29) & 2 ? 'column' : 'row') + (s(29) & 16 ? '-reverse' : ''), 'flex-wrap': s => s(29) & 4 ? 'wrap' : 'nowrap',
  'flex-grow': s => String(s(31) / 1000), 'flex-shrink': s => String(s(32) / 1000), 'justify-content': s => PLACES[s(34)] || 'normal', 'align-items': s => PLACES[s(35)] || 'normal', 'align-self': s => PLACES[s(36)] || 'auto', order: s => String(s(38)), 'row-gap': s => s(39) ? px(s(39)) : 'normal', 'column-gap': s => s(40) ? px(s(40)) : 'normal',
  position: s => ['static', 'relative', 'absolute', 'fixed', 'sticky'][s(60)] || 'static', float: s => ['none', 'left', 'right'][s(61)] || 'none', 'z-index': s => Math.abs(s(45)) > 2e9 ? 'auto' : String(s(45)), opacity: s => String(1 - s(71) / 1000), overflow: s => s(46) ? 'hidden' : 'visible',
};
for (const k of ['x', 'y']) SHOWN['overflow-' + k] = SHOWN.overflow; for (const k of ['top', 'right', 'bottom', 'left']) { SHOWN['border-' + k + '-color'] = s => rgb(s(22)); SHOWN['border-' + k + '-style'] = s => s(BOXY['border-' + k + '-width']) ? 'solid' : 'none'; } for (const k of ['top-left', 'top-right', 'bottom-left', 'bottom-right']) SHOWN['border-' + k + '-radius'] = SHOWN['border-radius'];
const PLAIN = { transform: 'none', 'transition-duration': '0s', 'transition-delay': '0s', 'transition-property': 'all', transition: 'all', 'animation-name': 'none', 'animation-duration': '0s', 'animation-delay': '0s', animation: 'none', cursor: 'auto', 'pointer-events': 'auto', 'user-select': 'auto', 'box-shadow': 'none', filter: 'none', 'background-image': 'none', content: 'normal', direction: 'ltr', 'letter-spacing': 'normal', 'writing-mode': 'horizontal-tb', 'will-change': 'auto', 'object-fit': 'fill', clip: 'auto', 'scroll-behavior': 'auto', 'font-family': 'sans-serif', outline: 'none', 'outline-width': '0px', 'backdrop-filter': 'none', contain: 'none', resize: 'none', 'vertical-align': 'baseline', 'word-break': 'normal', 'overflow-wrap': 'normal', 'text-overflow': 'clip', perspective: 'none', zoom: '1' };
const sides = (e, k, f) => { const v = ['top', 'right', 'bottom', 'left'].map(s => computed(e, f(s))); return v[3] !== v[1] ? v.join(' ') : v[2] !== v[0] ? v.slice(0, 3).join(' ') : v[1] !== v[0] ? v.slice(0, 2).join(' ') : v[0]; };
const computed = (e, k) => {
  const s = i => $.st(e, i), n = BOXY[k];
  if ($.st(e, 0) === null) { const v = inlineOf(e).get(k); if (!connected(e)) return ''; for (let p = e; p; p = p.parentElement) if ($.st(p, 0) !== null) { e = p; break; } if (k === 'display') return v ? v[0] : e.localName === 'script' || $.st(e, 0) === 0 ? 'none' : 'block'; if (v) return v[0]; if ($.st(e, 0) === null) return ''; }
  if (n !== undefined) { const b = n < 18 && s(n) >= 0x10000000000 - 1e8 ? $.box(e) : null; return b && n < 14 ? '0px' : b ? px(0) : long(s(n), n > 40 ? 'auto' : '0px'); }
  if (k === 'width' || k === 'height') { const b = $.box(e), w = k === 'width'; if (!b || s(0) === 2) return b ? 'auto' : long(s(w ? 23 : 24), 'auto'); const x = s(29) & 1 ? 0 : (w ? s(15) + s(17) + s(19) + s(21) : s(14) + s(16) + s(18) + s(20)); return px(Math.max(0, b[w ? 2 : 3] - (x < 1e9 ? x : 0))); }
  if (SHOWN[k]) return SHOWN[k](s); if (k === 'margin' || k === 'padding') return sides(e, k, x => k + '-' + x); if (/^border-(width|color|style)$/.test(k)) return sides(e, k, x => 'border-' + x + k.slice(6)); if (/^border(-top|-right|-bottom|-left)?$/.test(k)) { const x = k === 'border' ? 'border-top' : k; return computed(e, x + '-width') + ' ' + computed(e, x + '-style') + ' ' + computed(e, x + '-color'); }
  if (k === 'flex') return SHOWN['flex-grow'](s) + ' ' + SHOWN['flex-shrink'](s) + ' auto'; const v = inlineOf(e).get(k); return v ? v[0] : PLAIN[k] ?? '';
};
const getComputedStyle = e => styleOf(e, k => { if (k.startsWith('--')) { for (let p = e; p; p = p.parentElement) { const m = inlineOf(p); if (m.has(k)) return m.get(k)[0]; } return ($.cvar(k) ?? '').trim(); } return computed(e, k); });
class MediaQueryList extends EventTarget { constructor(q) { super(); this.media = String(q); } get matches() { return $.media(this.media); } addListener(f) { this.addEventListener('change', f); } removeListener(f) { this.removeEventListener('change', f); } } addOn(MediaQueryList.prototype, ['change']); const lists = [];
const matchMedia = q => { const m = new MediaQueryList(q); lists.push(m); hide(m, 'was_', m.matches); return m; };
// both of these look each time the page was laid out or scrolled
const seers = new Set();
class IntersectionObserver {
  #f; #on = new Map();
  constructor(f, o) { this.#f = f; this.root = o && o.root || null; this.rootMargin = o && o.rootMargin || '0px 0px 0px 0px'; this.thresholds = [].concat(o && o.threshold || 0); hide(this, 'look_', () => this.#look()); }
  observe(e) { if (!this.#on.has(e)) { this.#on.set(e, -1); seers.add(this); lookSoon = true; } } unobserve(e) { this.#on.delete(e); } disconnect() { this.#on.clear(); seers.delete(this); } takeRecords() { return []; }
  #look() {
    const l = [], v = $.view(), side = (i, n) => { const p = this.rootMargin.trim().split(/\s+/), s = p[i] || p[i - 2] || p[0]; return s.endsWith('%') ? parseFloat(s) * n / 100 : parseFloat(s) || 0; }, up = side(0, v[1]), down = side(2, v[1]);
    for (const [e, was] of this.#on) {
      const b = boxOf(e), r = e.getBoundingClientRect(), h = Math.min(r.bottom, v[1] + down) - Math.max(r.top, -up), inn = !!b && h >= 0 && r.right >= 0 && r.left <= v[0], part = inn ? r.height ? Math.min(1, h / r.height) : 1 : 0; let step = inn ? 1 : 0; for (const t of this.thresholds) if (t && inn && part >= t) step++;
      if (step === was) continue; this.#on.set(e, step); l.push({ target: e, isIntersecting: inn && part >= Math.min(...this.thresholds), intersectionRatio: part, boundingClientRect: r, intersectionRect: new DOMRect(r.x, Math.max(r.y, -up), r.width, Math.max(0, h)), rootBounds: new DOMRect(0, -up, v[0], v[1] + up + down), time: performance.now() });
    }
    if (l.length) run(this.#f, [l, this]);
  }
}
class ResizeObserver {
  #f; #on = new Map(); constructor(f) { this.#f = f; hide(this, 'look_', () => this.#look()); } observe(e) { this.#on.set(e, ''); seers.add(this); lookSoon = true; } unobserve(e) { this.#on.delete(e); } disconnect() { this.#on.clear(); seers.delete(this); }
  #look() { const l = []; for (const [e, was] of this.#on) { const w = e.clientWidth, h = e.clientHeight, s = [{ inlineSize: w, blockSize: h }]; if (was === w + 'x' + h) continue; this.#on.set(e, w + 'x' + h); l.push({ target: e, contentRect: new DOMRect(0, 0, w, h), contentBoxSize: s, borderBoxSize: s, devicePixelContentBoxSize: s }); } if (l.length) run(this.#f, [l, this]); }
}
let lookSoon = false; const look = () => { lookSoon = false; for (const s of [...seers].sort((a, b) => (b instanceof ResizeObserver) - (a instanceof ResizeObserver))) s.look_(); };
class PerformanceObserver { observe() { } disconnect() { } takeRecords() { return []; } static get supportedEntryTypes() { return []; } }
class Selection {
  constructor() { throw new TypeError('Illegal constructor'); } get r_() { return picked && connected(picked.startContainer) ? picked : null; }
  get rangeCount() { return this.r_ ? 1 : 0; } getRangeAt(i) { const r = this.r_; if (i || !r) throw err('IndexSizeError', "Failed to execute 'getRangeAt' on 'Selection': " + i + ' is not a valid index.'); return r; } get isCollapsed() { const r = this.r_; return !r || r.collapsed; } get type() { const r = this.r_; return !r ? 'None' : r.collapsed ? 'Caret' : 'Range'; }
  get anchorNode() { const r = this.r_; return r ? turned ? r.endContainer : r.startContainer : null; } get anchorOffset() { const r = this.r_; return r ? turned ? r.endOffset : r.startOffset : 0; } get focusNode() { const r = this.r_; return r ? turned ? r.startContainer : r.endContainer : null; } get focusOffset() { const r = this.r_; return r ? turned ? r.startOffset : r.endOffset : 0; } get direction() { return this.isCollapsed ? 'none' : turned ? 'backward' : 'forward'; }
  removeAllRanges() { if (picked) pick(null); } empty() { this.removeAllRanges(); } removeRange(r) { if (r === picked) pick(null); } addRange(r) { if (!this.r_) pick(r); } collapse(n, o = 0) { if (n) this.setBaseAndExtent(n, o, n, o); else pick(null); } setPosition(n, o) { this.collapse(n, o); }
  setBaseAndExtent(a, i, b, j) { const r = new Range(), back = order(a, i, b, j) > 0; if (back) { r.setStart(b, j); r.setEnd(a, i); } else { r.setStart(a, i); r.setEnd(b, j); } pick(r, back); } selectAllChildren(n) { const r = new Range(); r.selectNodeContents(n); pick(r); } extend(n, o = 0) { if (this.r_) this.setBaseAndExtent(this.anchorNode, this.anchorOffset, n, o); }
  collapseToStart() { const r = this.r_; if (r) this.collapse(r.startContainer, r.startOffset); } collapseToEnd() { const r = this.r_; if (r) this.collapse(r.endContainer, r.endOffset); } containsNode(n, part) { const r = this.r_; if (!r) return false; if (part) return r.intersectsNode(n); const q = new Range(); q.selectNode(n); return r.comparePoint(q.startContainer, q.startOffset) === 0 && r.comparePoint(q.endContainer, q.endOffset) === 0; }
  deleteFromDocument() { const r = this.r_; if (r) r.deleteContents(); } modify() { } toString() { const r = this.r_; return r ? r.toString() : ''; }
}
let picked = null, turned = false; const pick = (r, back) => { picked = r; turned = !!back; queue(() => fire(document, 'selectionchange')); }, selection = Object.create(Selection.prototype);
const UA = 'Mozilla/5.0 (X11; NeOS x86_64) AppleWebKit/537.36 (KHTML, like Gecko) NeOS/1.0 Safari/537.36', no = m => () => Promise.reject(err('NotAllowedError', m));
class Navigator {
  get userAgent() { return UA; } get appVersion() { return UA.slice(8); } get appName() { return 'Netscape'; } get appCodeName() { return 'Mozilla'; } get product() { return 'Gecko'; } get productSub() { return '20030107'; } get platform() { return 'NeOS x86_64'; } get vendor() { return ''; } get language() { return 'en-US'; } get languages() { return ['en-US', 'en']; } get onLine() { return true; } get cookieEnabled() { return true; }
  get hardwareConcurrency() { return 1; } get maxTouchPoints() { return 0; } get doNotTrack() { return '1'; } get webdriver() { return false; } get plugins() { return []; } get mimeTypes() { return []; } javaEnabled() { return false; } vibrate() { return false; } sendBeacon(u, d) { fetch(u, { method: 'POST', body: d, mode: 'no-cors' }).catch(() => { }); return true; }
  get clipboard() { return { writeText: t => { $.copy(String(t)); return Promise.resolve(); }, readText: no('Read permission denied.') }; } get permissions() { return { query: () => Promise.resolve({ state: 'denied', addEventListener() { } }) }; } get storage() { return { estimate: () => Promise.resolve({ quota: 262144, usage: 0 }), persist: () => Promise.resolve(false), persisted: () => Promise.resolve(false) }; }
  get geolocation() { const f = (_, e) => { if (e) queue(() => e({ code: 1, message: 'User denied Geolocation' })); return 0; }; return { getCurrentPosition: f, watchPosition: f, clearWatch() { } }; } get mediaDevices() { return { getUserMedia: no('Permission denied'), enumerateDevices: () => Promise.resolve([]) }; }
}
class Screen { get width() { return $.view()[0]; } get height() { return $.view()[1]; } get availWidth() { return $.view()[0]; } get availHeight() { return $.view()[1]; } get colorDepth() { return 24; } get pixelDepth() { return 24; } get orientation() { return { type: 'landscape-primary', angle: 0, addEventListener() { } }; } }
class Window extends EventTarget { } Object.setPrototypeOf(Window.prototype, $.named(EventTarget.prototype)); Object.setPrototypeOf(W, Window.prototype);
const document = new HTMLDocument(); hide(document, 'currentScript', null);
const topOf = (a, b) => typeof a === 'object' && a ? a.top : b;
const frame = {
  scrollTo(a, b) { const y = +topOf(a, b); if (!isNaN(y)) glide(y); }, scrollBy(a, b) { const y = +topOf(a, b); if (!isNaN(y)) glide($.view()[3] + y); }, scroll(a, b) { frame.scrollTo(a, b); }, postMessage(d) { d = structuredClone(d); queue(() => fire(W, 'message', MessageEvent, { data: d, origin: location.origin, source: W })); },
  alert(m) { $.say(0, m === undefined ? '' : String(m), ''); }, confirm(m) { return $.say(1, m === undefined ? '' : String(m), ''); }, prompt(m, d) { return $.say(2, m === undefined ? '' : String(m), d === undefined ? '' : String(d)); }, open(u) { if (u) $.go(absURL(u), 3); return null; }, getSelection: () => selection, clearInterval(i) { timers.delete(+i); }, find: () => false,
  requestIdleCallback: f => setTimeout(() => f({ didTimeout: false, timeRemaining: () => 10 }), 1), cancelIdleCallback: clearTimeout, reportError: report, getComputedStyle, matchMedia, setTimeout, setInterval, clearTimeout, requestAnimationFrame, cancelAnimationFrame, fetch, atob, btoa,
}; for (const k of ['print', 'close', 'stop', 'focus', 'blur', 'moveTo', 'moveBy', 'resizeTo', 'resizeBy']) frame[k] = () => { };
for (const k in frame) hide(W, k, frame[k]);
// values that are looked at each time, and that a page may write over
const seen = { innerWidth: () => $.view()[0], innerHeight: () => $.view()[1], outerWidth: () => $.view()[0], outerHeight: () => $.view()[1], scrollX: () => 0, scrollY: () => $.view()[3], pageXOffset: () => 0, pageYOffset: () => $.view()[3], devicePixelRatio: () => 1, screenX: () => 0, screenY: () => 0, screenLeft: () => 0, screenTop: () => 0 };
for (const k in seen) Object.defineProperty(W, k, { get: seen[k], set(v) { Object.defineProperty(W, k, { value: v, writable: true, configurable: true, enumerable: true }); }, configurable: true, enumerable: true });
Object.defineProperty(W, 'location', { get: () => location, set: v => { location.href = v; }, enumerable: true });
const maybe = (n, C, f) => { const F = { [n]: function (...a) { return f(...a); } }[n]; F.prototype = C.prototype; hide(W, n, F); };
maybe('Image', HTMLImageElement, (w, h) => { const e = make('img'); if (w !== undefined) e.width = w; if (h !== undefined) e.height = h; return e; }); maybe('Audio', H.HTMLAudioElement, s => { const e = make('audio'); if (s) e.src = s; return e; }); maybe('Option', HTMLOptionElement, (t = '', v, d, s) => { const e = make('option'); e.textContent = t; if (v !== undefined) e.value = v; if (d) e.defaultSelected = true; if (s) $.set(e, ON, true); return e; });
const bar = { visible: true }, vv = Object.setPrototypeOf({ scale: 1, offsetTop: 0, offsetLeft: 0, pageLeft: 0 }, EventTarget.prototype); for (const [k, i] of [['width', 0], ['height', 1], ['pageTop', 3]]) Object.defineProperty(vv, k, { get: () => $.view()[i] });
for (const [k, v] of Object.entries({
  window: W, self: W, top: W, parent: W, frames: W, document, history, navigator: new Navigator(), screen: new Screen(), performance, localStorage: storage(0), sessionStorage: storage(1), crypto, customElements, origin: location.origin, closed: false, length: 0, name: '', status: '', opener: null, frameElement: null, isSecureContext: true, crossOriginIsolated: false, menubar: bar, toolbar: bar, locationbar: bar, scrollbars: bar, statusbar: bar, personalbar: bar, visualViewport: vv, external: {}, event: undefined,
  CSS: { supports: (a, b) => { const k = b !== undefined ? String(a) : (/([\w-]+)\s*:/.exec(a) || [])[1] || ''; return k.startsWith('--') || known.has(k); }, escape: s => String(s).replace(/[^\w-]/g, c => c > '\x7f' ? c : '\\' + c).replace(/^(-?)(\d)/, (_, a, b) => a + '\\3' + b + ' ') },
  NodeFilter: { FILTER_ACCEPT: 1, FILTER_REJECT: 2, FILTER_SKIP: 3, SHOW_ALL: 4294967295, SHOW_ELEMENT: 1, SHOW_TEXT: 4, SHOW_COMMENT: 128 }, NodeIterator: TreeWalker, WebKitMutationObserver: MutationObserver, webkitURL: URL,
})) hide(W, k, v);
const isA = (C, n) => Object.defineProperty(C.prototype, Symbol.toStringTag, { value: n, configurable: true, writable: true });
for (const C of [NodeList, HTMLCollection, NamedNodeMap]) if (Object.getPrototypeOf(C.prototype) === Array.prototype) hide(C.prototype, 'toString', Object.prototype.toString);
for (const C of [DOMException, Event, EventTarget, Node, NodeList, HTMLCollection, MutationObserver, CharacterData, Text, Comment, DocumentFragment, ShadowRoot, DocumentType, DOMTokenList, CSSStyleDeclaration, CSSStyleSheet, Attr, NamedNodeMap, DOMRect, DOMRectReadOnly, Element, HTMLElement, SVGElement, SVGSVGElement, Document, HTMLDocument, TreeWalker, Range, URL, URLSearchParams, FormData, AbortController, AbortSignal, Headers, Request, Response, Blob, File, FileReader, ReadableStream, XMLHttpRequest, XMLHttpRequestEventTarget, DOMParser, XMLSerializer, WebSocket, EventSource, MessagePort, MessageChannel, BroadcastChannel, Storage, IntersectionObserver, ResizeObserver, PerformanceObserver, MediaQueryList, Navigator, Screen, Location, History, Window, Selection, CustomEvent, MouseEvent, KeyboardEvent, InputEvent]) { hide(W, C.name, C); isA(C, C.name); }
for (const n in H) isA(H[n], n);
const winOn = ['load', 'error', 'blur', 'focus', 'resize', 'scroll', 'beforeunload', 'unload', 'pagehide', 'pageshow', 'popstate', 'hashchange', 'message', 'unhandledrejection', 'rejectionhandled', 'online', 'offline', 'storage', 'languagechange']; addOn(W, new Set([...HANDLERS, ...winOn]));
// <body onload="..."> is the window's
for (const l of winOn) Object.defineProperty(H.HTMLBodyElement.prototype, 'on' + l, { get: () => W['on' + l], set: f => { W['on' + l] = f; }, configurable: true });

// ---------------------------------------------------------------- the scripts of the page, one after the other
const ran = new WeakSet(), scripts = [], late = []; let ready = 0, busy = false, loaded = false, pending = 0;
const isJS = s => /^(|(text|application)\/(x-)?(java|ecma)script)$/.test(($.ga(s, 'type') || '').trim().toLowerCase());
const exec = (s, code) => { const o = document.currentScript; document.currentScript = s; after = null; try { theirs(() => $.run(code)); } catch (x) { report(x); } document.currentScript = o; };
const load = (s, done) => ask('GET', s.src, null, null, 3, (st, h, b) => { done(); if (st >= 200 && st < 300) { exec(s, text8(b)); fire(s, 'load'); } else fire(s, 'error'); });
// a script that a script put into the page: its own text runs at once, a file when it has come
function runLater(s) {
  if (ran.has(s) || !isJS(s)) return; const src = $.ga(s, 'src'), t = src === null ? $.text(s) : ''; if (src === null ? !t : !src) return; ran.add(s);
  if (src === null) exec(s, t); else { pending++; load(s, () => { pending--; }); }
}
// the next script that the page itself has; true when there was one
function nextScript() {
  while (!busy && (scripts.length || late.length)) {
    if (!scripts.length && state === 'loading') { state = 'interactive'; fire(document, 'readystatechange'); ready = 1; }
    const s = scripts.shift() || late.shift(), src = $.ga(s, 'src'); if (ran.has(s) || !connected(s) || !isJS(s) || src === '') continue; ran.add(s);
    if (src === null) exec(s, $.text(s)); else { busy = true; load(s, () => { busy = false; }); } return true;
  }
  return false;
}
// after the last of them: the page is there; then, when all else has come too, it is complete
function finish() {
  if (ready < 2) { if (!ready) { state = 'interactive'; fire(document, 'readystatechange'); } ready = 2; fire(document, 'DOMContentLoaded', Event, { bubbles: true }); return true; }
  if (loaded || pending || $.loading()) return false;
  loaded = true; state = 'complete'; fire(document, 'readystatechange'); fire(W, 'load'); fire(W, 'pageshow', PageTransitionEvent); return true;
}

// to a place in the page; who listens hears of it once in a turn
let moved = false;
const scrolled = () => { moved = false; fire(document, 'scroll', Event, { bubbles: true }); look(); };
const glide = y => { const o = $.view()[3]; $.scroll(Math.max(0, y)); if ($.view()[3] !== o && !moved) { moved = true; queue(() => { if (moved) scrolled(); }); } };

// ---------------------------------------------------------------- what the browser calls
const at_ = (e, x, y, b, m) => ({ bubbles: true, cancelable: true, composed: true, view: W, detail: 1, clientX: x, clientY: y, screenX: x, screenY: y, button: b, buttons: 0, ctrlKey: !!(m & 1), shiftKey: !!(m & 2), altKey: !!(m & 4) });
const pair = (o, t, i) => { fire(o, 'pointer' + t, PointerEvent, i); return fire(o, 'mouse' + t, MouseEvent, i); };
$.hooks({
  // the page as it came: its nodes, and its scripts put in order
  begin() {
    $.page(document); const b = document.body; for (const l of winOn) { const c = b && $.ga(b, 'on' + l); if (c) try { setOn(W, l, new Function('event', c)); } catch (x) { report(x); } }
    for (const f of $.find(document, 0, 'form')) formHas(f);
    for (const s of $.find(document, 0, 'script')) ($.ga(s, 'src') !== null && ($.ga(s, 'defer') !== null || $.ga(s, 'async') !== null) ? late : scripts).push(s); for (const l of $.find(document, 0, 'link')) seenLinks.set(l, l.rel.toLowerCase() + ' ' + l.href);
  },
  // a turn of work. Returns in how many ms there is more to do, -1 when it only waits to be told of something
  tick() {
    let more = nextScript(); if (!more && !busy && !scripts.length && !late.length) more = finish(); for (let n = tasks.length; n > 0; n--) run(tasks.shift(), []); const now = $.now();
    for (const t of [...timers.values()].filter(t => t.at <= now).sort((a, b) => a.at - b.at || a.id - b.id)) { if (!timers.has(t.id)) continue; if (t.again) t.at = Math.max(now, t.at + t.ms); else timers.delete(t.id); deep = t.deep; run(t.f, t.a); deep = 0; }
    if (more || tasks.length) return 0; let w = frames.size ? 16 : -1; for (const t of timers.values()) { const d = Math.max(0, t.at - now); if (w < 0 || d < w) w = d; } return w;
  },
  // before the page is painted
  frame() { if (frames.size) { const l = [...frames.values()], t = performance.now(); frames.clear(); for (const f of l) run(f, [t]); } if (lookSoon) look(); },
  answer(n, st, h, b, u) { const f = calls.get(n); if (calls.delete(n)) try { f(st, h, b || new Uint8Array(0), u); } catch (x) { report(x); } },
  laid() { look(); for (const m of lists) { const v = m.matches; if (v !== m.was_) { m.was_ = v; fire(m, 'change', MediaQueryListEvent, { matches: v, media: m.media }); } } },
  resized() { fire(W, 'resize'); }, scrolled, back: n => walk(n), place() { const u = new URL(url); if (u.hash) toPlace(u); },
  // a press of the mouse button b on e: what the element does, it does here
  press(e, x, y, b, m) {
    e = e && connected(e) ? e : document.body || document.documentElement; const i = at_(e, x, y, b, m); i.buttons = 1;
    if (pair(e, 'down', i)) { let f = e; while (f && !canFocus(f)) f = f.parentElement; if (f !== focused) { setFocus(f); $.focus(f); } } i.buttons = 0; pair(e, 'up', i); if (!connected(e)) return; if (b) fire(e, b === 2 ? 'contextmenu' : 'auxclick', PointerEvent, i); else if (!('disabled' in e && isOff(e))) press(e, i);
  },
  hover(e, x, y) {
    const o = over && connected(over) ? over : null, i = at_(e, x, y, 0, 0); e = e && connected(e) ? e : null; over = e; const up = (n, not) => { const l = []; for (; n && n.nodeType === ELEMENT && !(not && n.contains(not)); n = n.parentNode) l.push(n); return l; };
    if (o !== e) { const quiet = { ...i, bubbles: false }; if (o) { pair(o, 'out', { ...i, relatedTarget: e }); for (const p of up(o, e)) pair(p, 'leave', quiet); } if (e) { pair(e, 'over', { ...i, relatedTarget: o }); for (const p of up(e, o).reverse()) pair(p, 'enter', quiet); } } if (e) pair(e, 'move', i);
  },
  // a key; true when the page used it up
  key(k, c, n, m) {
    if (c === k && k.length === 1) { const u = k.toUpperCase(); if (/[a-z]/i.test(k)) { c = 'Key' + u; n = u.charCodeAt(0); } else if (/\d/.test(k)) { c = 'Digit' + k; n = 48 + +k; } else if (k === ' ') { c = 'Space'; n = 32; } else { const d = ')!@#$%^&*('.indexOf(k); if (d >= 0) { c = 'Digit' + d; n = 48 + d; } else { const w = { ';': ['Semicolon', 186], ':': ['Semicolon', 186], '=': ['Equal', 187], '+': ['Equal', 187], ',': ['Comma', 188], '<': ['Comma', 188], '-': ['Minus', 189], '_': ['Minus', 189], '.': ['Period', 190], '>': ['Period', 190], '/': ['Slash', 191], '?': ['Slash', 191], '`': ['Backquote', 192], '~': ['Backquote', 192], '[': ['BracketLeft', 219], '{': ['BracketLeft', 219], '\\': ['Backslash', 220], '|': ['Backslash', 220], ']': ['BracketRight', 221], '}': ['BracketRight', 221], "'": ['Quote', 222], '"': ['Quote', 222] }[k]; if (w) [c, n] = w; } } }
    const e = document.activeElement || document.documentElement, i = { ...at_(e, 0, 0, 0, m), detail: 0, key: k, code: c, keyCode: n, which: n }; let go = fire(e, 'keydown', KeyboardEvent, i);
    if (go && (k.length === 1 || k === 'Enter') && !(m & 1)) { const ch = k === 'Enter' ? 13 : k.charCodeAt(0); go = fire(e, 'keypress', KeyboardEvent, { ...i, keyCode: ch, which: ch, charCode: ch }); } const t = document.activeElement || e, r = go ? hand(() => type(t, k, m)) : true; fire(t, 'keyup', KeyboardEvent, i); return r;
  },
  sheet(e, ok) { fire(e, ok ? 'load' : 'error'); }, picture(e, w, h) { hide(e, 'size_', [w, h]); fire(e, w ? 'load' : 'error'); }, leave() { fire(W, 'beforeunload', BeforeUnloadEvent, { cancelable: true }); fire(W, 'pagehide', PageTransitionEvent); fire(W, 'unload'); },
  rejected(p, r) { queue(() => { if (p.then === undefined) return; let m = ''; try { m = r && r.name ? r.name + ': ' + r.message : String(r); } catch (_) { } if (fire(W, 'unhandledrejection', PRE, { promise: p, reason: r, cancelable: true })) $.log(2, 'Uncaught (in promise) ' + m); }); }, report,
});
// a key in the element that has the keys; true when it was used up
function type(e, k, m) {
  const area = e instanceof HTMLTextAreaElement, field = area || (e instanceof HTMLInputElement && !/^(checkbox|radio|submit|button|reset|image|file|range|color|hidden)$/.test(e.type));
  if (field && !isOff(e)) {
    const v = e.value, n = v.length; let a = e.selectionStart, b = e.selectionEnd; const go = p => { p = Math.min(n, Math.max(0, p)); e.setSelectionRange(p, p); $.caret(e); return true; };
    const put = (t, how) => {
      if (e.readOnly || !fire(e, 'beforeinput', InputEvent, { bubbles: true, cancelable: true, data: t || null, inputType: how })) return true; const x = +$.ga(e, 'maxlength'); if (t && x > 0 && n - (b - a) + t.length > x) return true;
      $.set(e, VAL, v.slice(0, a) + t + v.slice(b)); e.setSelectionRange(a + t.length, a + t.length); $.caret(e); fire(e, 'input', InputEvent, { bubbles: true, data: t || null, inputType: how }); return true;
    };
    if (m & 1) { if (k !== 'a') return false; e.select(); $.caret(e); return true; } if (k.length === 1) return put(k, 'insertText'); if (k === 'Enter' && area) return put('\n', 'insertLineBreak');
    if (k === 'Backspace') { if (a === b && !a--) return true; return put('', 'deleteContentBackward'); } if (k === 'Delete') { if (a === b && b++ >= n) return true; return put('', 'deleteContentForward'); } if (k === 'ArrowLeft') return go(a < b ? a : a - 1); if (k === 'ArrowRight') return go(a < b ? b : b + 1); if (k === 'Home') return go(0); if (k === 'End') return go(n);
  }
  if (e instanceof HTMLSelectElement && /^Arrow(Up|Down)$/.test(k)) { const i = e.selectedIndex + (k === 'ArrowDown' ? 1 : -1); if (i >= 0 && i < e.length) { e.selectedIndex = i; fire(e, 'input', Event, { bubbles: true }); fire(e, 'change', Event, { bubbles: true }); } return true; }
  if (k === 'Enter' && field) { typed(e); const f = formOf(e); if (f) { const b = f.elements.find(x => x.type === 'submit') || select(f, 'input[type=image]', true)[0]; if (b) b.click(); else f.requestSubmit(); } return true; }
  const button = e instanceof HTMLButtonElement || e.localName === 'summary' || (e instanceof HTMLInputElement && !field); if ((k === 'Enter' && (button || (e.localName === 'a' && e.href))) || (k === ' ' && button)) { e.click(); return true; }
  if (k === 'Tab') { const l = $.find(document, 0, '*').filter(x => canFocus(x) && x.tabIndex >= 0 && x.type !== 'hidden' && boxOf(x)); if (!l.length) return false; const i = l.indexOf(e), n = l[m & 2 ? (i < 1 ? l.length : i) - 1 : (i + 1) % l.length]; n.focus(); n.scrollIntoView({ block: 'nearest' }); return true; }
  return false;
}
