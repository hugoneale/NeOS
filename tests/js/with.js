const o = { a: 1, f() { return this === o }, n: { b: 2 }, g: undefined }; var z = 9;
with (o) { console.log(a, f(), z, typeof a, typeof nope, typeof g); a = 5; z = 10; a++; a += 2; var q = 3; const w = x => x + a; console.log(w(1)); { let a = 'in'; console.log(a); } with (n) { console.log(b, a); b = 7; } (function (a) { console.log(a, n.b); this.z; })('arg'); }
console.log(o.a, z, q, o.n.b, 'q' in o);
const F = new Function('_ctx', 'with (_ctx) { return (function () { const { h: _h } = Q; return _h(msg, items.map((i, k) => i + k + n)) })() }'); globalThis.Q = { h: (m, l) => m + l.join() };
console.log(F({ msg: 'M', items: [1, 2], n: 5 })); console.log(F(new Proxy({ msg: 'P', items: [3], n: 1 }, { has: (t, k) => k in t })));
function t() { with ({ x: 1 }) { return () => { x++; return x } } } const u = t(); u(); console.log(u());
with ([1, 2]) console.log(length, join('-'));
