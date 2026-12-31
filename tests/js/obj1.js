const L=(...a)=>console.log(a.map(x=>typeof x=="string"?x:JSON.stringify(x)).join(" "));
const o={};Object.defineProperty(o,"x",{value:1});L(o.x,Object.keys(o),JSON.stringify(Object.getOwnPropertyDescriptor(o,"x")));o.x=5;L(o.x);
try{(function(){"use strict";Object.defineProperty(o,"x",{value:2})})()}catch(e){L(e.message)}
Object.defineProperty(o,"y",{get(){return 7},configurable:true,enumerable:true});L(o.y,o);
const f=Object.freeze({a:1,b:[1]});f.a=2;f.c=3;f.b.push(2);delete f.a;L(f,Object.isFrozen(f),Object.isSealed(f),Object.isExtensible(f));
const s=Object.seal({a:1});s.a=2;s.b=1;delete s.a;L(s,Object.isSealed(s),Object.isFrozen(s));
const p={a:1};const c=Object.create(p,{b:{value:2,enumerable:true}});L(c.a,c.b,Object.keys(c),"a" in c,c.hasOwnProperty("a"),Object.hasOwn(c,"b"),p.isPrototypeOf(c));for(const k in c)L(k);
L(Object.getPrototypeOf(c)===p,Object.getOwnPropertyNames("ab"),Object.is(-0,0),Object.is(NaN,NaN));
const sy=Symbol("d");const so={[sy]:1,a:2};L(so[sy],sy.toString(),sy.description,Object.keys(so),Object.getOwnPropertySymbols(so).length,Symbol.for("a")===Symbol.for("a"),Symbol.keyFor(Symbol.for("q")));
L(Object.prototype.toString.call([]),Object.prototype.toString.call(null),Object.prototype.toString.call(new Date),Object.prototype.toString.call(/x/),`${{}}`,Object.prototype.toString.call(function(){}));
const conv={valueOf(){return 42},toString(){return "str"}};L(conv+1,`${conv}`,conv*2,conv>41,String(conv),[conv]+"");
const tp={[Symbol.toPrimitive](h){return h=="number"?1:h=="string"?"S":"D"}};L(+tp,`${tp}`,tp+"");
class T{get [Symbol.toStringTag](){return "TT"}}L(String(new T));
const px=new Proxy({a:1},{get(t,k,r){return k in t?t[k]:"no "+String(k)},has(t,k){return k=="z"||k in t},set(t,k,v){t[k]=v*2;return true},deleteProperty(t,k){delete t[k];return true},ownKeys(t){return [...Reflect.ownKeys(t),"extra"]}});
L(px.a,px.b,"z" in px,"y" in px);px.n=4;L(px.n);delete px.n;L(px.n,Object.keys(px),Reflect.ownKeys(px));
const fp=new Proxy(function(a){return a+1},{apply(t,th,args){return t(...args)*10},construct(t,a){return{made:a[0]}}});L(fp(1),new fp(5));
L(Reflect.has({a:1},"a"),Reflect.get({get a(){return this.b}},"a",{b:3}),Reflect.apply(Math.max,null,[1,2]),Reflect.construct(Date,[0]).getTime());
function b1(a,b,c){return [this.v,a,b,c]}const bd=b1.bind({v:1},2);L(bd(3,4),bd.length,bd.name,b1.call({v:0},1),b1.apply({v:9},[1,2,3]),new (function(){this.q=1}.bind({}))().q);
L(JSON.stringify({d:new Date(0),n:null,u:undefined,f(){},i:Infinity,s:"q\"\n\u2028",nest:{a:[1,{b:2}]}}),JSON.stringify([1,{a:2}],null,2),JSON.stringify({a:1,b:2},["a"]),JSON.stringify({a:5},(k,v)=>typeof v=="number"?v+1:v),JSON.stringify("x"),JSON.stringify(undefined)===undefined,JSON.stringify([],null,2),JSON.stringify({},null,2),JSON.stringify({toJSON(){return 5}}));
L(JSON.parse('{"a":[1,2.5,-3e2,true,null,"\\u0041\\n"],"b":{}}'),JSON.parse(" 1 "),JSON.parse('{"a":1}',(k,v)=>k=="a"?v+1:v),JSON.parse('[]'),JSON.parse('"\\ud83d\\ude00"'));
for(const bad of ["{","[1,]","{a:1}","01","'a'","tru","","[1 2]","1x",'"\\x"',"-"])try{JSON.parse(bad);L("ok?",bad)}catch(e){L(e.name)}
const cy={};cy.c=cy;try{JSON.stringify(cy)}catch(e){L(e.name)}
L(structuredClone({a:[1,{b:2}],d:new Date(5),m:new Map([[1,2]])}).a[1].b,structuredClone(new Map([[1,2]])).get(1));
var acc={_v:1,get v(){return this._v},set v(x){this._v=x}};acc.v+=5;acc.v++;L(acc.v);
L(Object.entries([7,8]),Object.getOwnPropertyDescriptors({get a(){return 1}}).a.set===undefined);
try{Object.defineProperty(1,"a",{})}catch(e){L(e.name)}try{Symbol()+""}catch(e){L(e.name)}try{new Symbol}catch(e){L(e.name)}
var e1=new Error("m",{cause:"c"});L(e1.cause,e1.message,Object.keys(e1),e1.stack.split("\n")[0]);
L(typeof globalThis,globalThis.Array===Array,new Boolean(false)?1:2,new Number(5)+1,new String("ab").length,Object("s") instanceof String);
var getter=Object.getOwnPropertyDescriptor({get x(){return 1}},"x").get;L(getter.name);
L([1,2,3]+"",(function(){return typeof this}).call(5),(function(){"use strict";return typeof this}).call(5));
L(Number.MAX_SAFE_INTEGER,Number.EPSILON>0,Number.MIN_VALUE,0.1*3,9007199254740993,2**53,1e300*1e10,-1e-320);
