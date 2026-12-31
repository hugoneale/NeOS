function A(k){ switch(k){ case 1: f1('x',k); break; case 2: { let q=f1; q('y',k); f1('z', k); } } function f1(a,b){ console.log(a,b) } }
A(1);A(2);
(function(){ function l(x){return x+1} var o={m(){ return l(3) }}; console.log(o.m(), (()=>l(4))()); if (o) { l(5); } for (const x of [1]) l(x); try { l(1) } catch(e) { l(2) } })();
