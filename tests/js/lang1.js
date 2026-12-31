// variables, functions, closures, scopes
var a=1; let b=2; const c=3; console.log(a+b*c, a-b/c, (a+b)*c, 7%3, 2**10);
function f(x,y=x+1,...r){return x+"|"+y+"|"+r.join()} console.log(f(1),f(1,2),f(1,2,3,4),f.length,f.name);
const fs=[];for(let i=0;i<3;i++)fs.push(()=>i);console.log(fs.map(g=>g()).join());
var vs=[];for(var i=0;i<3;i++)vs.push(()=>i);console.log(vs.map(g=>g()).join());
console.log(typeof undefinedVar, typeof f, typeof null, typeof 1, typeof "s", typeof {}, typeof Symbol(), typeof undefined, typeof true);
{let a=5;console.log(a)} console.log(a);
try{q1;let q1=1}catch(e){console.log(e.name)}
try{c=5}catch(e){console.log(e.name)}
try{nope}catch(e){console.log(e.name+": "+e.message)}
try{null.x}catch(e){console.log(e.name+": "+e.message)}
try{undefined.foo()}catch(e){console.log(e.message)}
try{({}).foo()}catch(e){console.log(e.name)}
console.log(hoisted()); function hoisted(){return "h"}
var self=this; console.log(typeof self);
const o={a:1,"b c":2,[`d${1+1}`]:3,m(){return this.a},get g(){return 7},set g(v){this.z=v},f,...{q:9}};
console.log(JSON.stringify(o),o.m(),o.g);o.g=5;console.log(o.z,Object.keys(o).join());
const {a:aa,z=10,...rest}=o;console.log(aa,z,Object.keys(rest).join());
const [x,,y=9,...w]=[1,2,undefined,4,5];console.log(x,y,w.join());
let p=1,q=2;[p,q]=[q,p];console.log(p,q);
({a:p,b:[q]}={a:5,b:[6]});console.log(p,q);
function g({a,b:{c=4}={}},[d]=[8]){return [a,c,d].join()}console.log(g({a:1}),g({a:1,b:{c:2}},[3]));
console.log(a?1:2,a&&b,0||5,null??6,0??7,a?.b,null?.b,null?.b.c.d,o.m?.(),o.nm?.(),o?.["a"]);
let n=null;n??=4;console.log(n);n||=5;n&&=6;console.log(n);
console.log(1<2,2<=2,"a"<"b","10"<"9",10<"9",null==undefined,null===undefined,NaN==NaN,"1"==1,[1]==1,0==false,""==0);
label:for(let i=0;i<3;i++){for(let j=0;j<3;j++){if(j==1)continue label;if(i==2)break label;console.log(i,j)}}
let k=0;do{k++;if(k==2)continue;if(k>4)break}while(k<10);console.log(k);
switch(3){case 1:console.log("one");case 3:console.log("three");case 4:console.log("four");break;default:console.log("d")}
switch(9){case 1:console.log(1);break;default:console.log("def");case 2:console.log(2)}
function sw(x){switch(typeof x){case"string":return"S";case"number":return"N"}return"?"}console.log(sw(1),sw("a"),sw({}));
for(const k in {a:1,b:2,1:3})console.log(k);for(const k in [7,8])console.log(k);for(const c of "h\u{1F600}i")console.log(c);
console.log(((a,b)=>a+b)(1,2),(()=>({x:1}))().x,(function(){return arguments.length})(1,2,3));
console.log([..."abc",...[1,2]].join(),Math.max(...[1,5,3]));
console.log(`a${1}b${`n${2}`}c`,`l1
l2`);
function tag(s,...v){return s.raw.join("|")+v.join()}console.log(tag`x${1}\n${2}y`);
var i=5;console.log(i++ + ++i,i--,--i,i);
console.log(~5,!0,!!"a",-"3",+"0x10",+"",+" 12 ",+"1a",void 0);
console.log(1/3,1e21,1e-7,0.1+0.2,String(-0),1/-0,5e-324,123456789012345680000,0xff,0b101,0o17,1_000);
console.log("\x41\u0042\u{43}\n".length,'a\
b',"tab\tq\"");
if(1)function ff(){} ;;; console.log(delete o.a,o.a,"b c" in o,"zz" in o);
console.log((1,2,3),[,].length,[1,,3].length,[1,2,3].at(-1));
console.log(new Function("a","b","return a*b")(6,7),eval("1+1;3+4"));
var getset={get [`x${1}`](){return 5}};console.log(getset.x1);
console.log([1,2,3].includes(2),"x".repeat(3),(5).toFixed(2),1..toString(),(25).toString(36));
(function(){"use strict";console.log(this===undefined)})();(function(){console.log(this===globalThis)})();
console.log([10,9,1].sort().join(),[10,9,1].sort((a,b)=>a-b).join());
var fact=function me(n){return n<2?1:n*me(n-1)};console.log(fact(10),fact(20),fact(25));
console.log(isNaN("x"),parseInt("12px"),parseFloat("3.14abc"),Number("12"),parseInt("ff",16),parseInt("0x1f"));
console.log(((x)=>{try{return x}finally{console.log("fin")}})(3));
function tf(){for(const i of [1,2,3]){try{if(i==2)return i}finally{console.log("f",i)}}}console.log(tf());
function tf2(){try{throw 1}catch(e){return "c"+e}finally{return "F"}}console.log(tf2());
function tf3(){l:try{return 1}finally{break l}return 2}console.log(tf3());
function tf4(){for(;;){try{return 1}finally{break}}return 3}console.log(tf4());
var s="";outer:for(var a1 of [1,2]){for(var b1 of [1,2,3]){if(b1==2)continue outer;s+=a1+""+b1+" "}}console.log(s);
console.log(typeof typeof 1,!function(){}(),new Date(0).getTime());
var {length}="hello";console.log(length);
var fnn=(a,{b,c}={b:1,c:2},[d,e]=[3,4])=>a+b+c+d+e;console.log(fnn(1),fnn(1,{b:0,c:0},[0,0]));
console.log([[1,2],[3,4]].map(([a,b])=>a*b).join());
async function as(){return 1}console.log(as() instanceof Promise);
