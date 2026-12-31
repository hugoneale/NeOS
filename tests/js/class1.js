class A{constructor(x){this.x=x}get dbl(){return this.x*2}static make(x){return new this(x)}m(){return "A.m "+this.x}toString(){return `A(${this.x})`}}
class B extends A{#priv=5;static count=0;y=this.x+1;static{B.sb="static block"}constructor(x){super(x*10);B.count++}m(){return "B>"+super.m()}get p(){return this.#priv}set p(v){this.#priv=v}#pm(){return "pm"+this.#priv}callpm(){return this.#pm()}static #sp=3;static gsp(){return B.#sp}has(o){return #priv in o}}
const a=new A(3),b=new B(4);console.log(a.dbl,a.m(),String(a),b.m(),b.y,b.p,B.count,B.sb,B.make(1).x,B.gsp());
b.p=9;console.log(b.p,b.callpm(),b.has(b),b.has(a),b instanceof A,B.name,A.name,Object.getPrototypeOf(B)===A);
try{A()}catch(e){console.log(e.name)}
try{new (class extends A{constructor(){}})}catch(e){console.log(e.name)}
class C extends B{}const c=new C(2);console.log(c.x,c.y,c.m(),c.constructor.name);
class E2 extends Error{constructor(m){super(m);this.name="E2"}}try{throw new E2("boo")}catch(e){console.log(e instanceof E2,e instanceof Error,e.name,e.message,String(e))}
class Arr extends Array{sum(){return this.reduce((a,b)=>a+b,0)}}const ar=new Arr(1,2,3);console.log(ar.sum(),ar.length,ar instanceof Arr,ar.map(x=>x*2).length);ar.push(4);console.log(ar.length,ar.sum());
const o={__proto__:{hi(){return "proto hi"}},hi(){return "own "+super.hi()}};console.log(o.hi());
function F(){if(!new.target)return new F;this.v=1}F.prototype.g=function(){return this.v};console.log(F().g(),new F().g(),new F instanceof F);
class G{static #c=0;static inc(){return ++G.#c}['comp'+1](){return 1}static async sa(){return 2}*gen(){yield 1;yield 2}}console.log(G.inc(),G.inc(),new G().comp1(),[...new G().gen()].join());
const anon=class{};console.log(anon.name,(class Named{}).name);
class H{a=1;b=()=>this.a;static s=H.name}const h=new H;console.log(h.b.call(null),H.s);
class Animal{speak(){return `${this.constructor.name} speaks`}}class Dog extends Animal{speak(){return super.speak()+" woof"}}console.log(new Dog().speak());
console.log(Object.getOwnPropertyNames(A.prototype).join(),JSON.stringify(b),typeof A);
class I{get a(){return 1}static get b(){return 2}}console.log(new I().a,I.b,Object.keys(new I()).length);
class J extends null{}console.log(Object.getPrototypeOf(J.prototype));
class K{constructor(){return {z:1}}}console.log(new K().z);
class L extends K{q=5;constructor(){super();}}console.log(new L().z,new L().q);
const mix=Base=>class extends Base{mixed(){return "mixed"}};class M extends mix(A){}console.log(new M(1).mixed(),new M(7).x);
console.log(class{}.prototype.constructor.name==="",a.constructor===A);
var ob={async am(){return 1},*gm(){yield 3},async *agm(){yield 1},get x(){return 1},set x(v){}};console.log(Object.keys(ob).join(),ob.gm().next().value);
class P1{static x=1;static y=this.x+1}console.log(P1.y);
class Counter{#n=0;inc(){this.#n++;this.#n+=2;return this.#n}}console.log(new Counter().inc());
