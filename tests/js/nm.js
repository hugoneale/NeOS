const k='ab'; const o={[k]:class{}, ['c'+1]:function(){}, ['d']:()=>1, [Symbol.iterator]:()=>2, [k+'x'](){}, e:class{}}; console.log(o.ab.name,o.c1.name,o.d.name,o[Symbol.iterator].name,o.abx.name,o.e.name);
class Q{static ['s'+1]=()=>1; ['m'+2](){} get ['g'+3](){return 1}} console.log(Q.s1.name,Q.prototype.m2.name,Object.getOwnPropertyDescriptor(Q.prototype,'g3').get.name);
