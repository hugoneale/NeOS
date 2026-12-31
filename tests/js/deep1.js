function r(n){return n?1+r(n-1):0}console.log(r(1500));try{(function f(){f()})()}catch(e){console.log(e.name,e.message)}
let d=[];for(let i=0;i<20;i++)d=[d];console.log(JSON.stringify(d).length);
function viaSort(n){return n?[1,2].map(()=>viaSort(n-1))[0]:"bottom"}console.log(viaSort(12));
let o={};let c=o;for(let i=0;i<30;i++){c.n={};c=c.n}console.log(JSON.stringify(o).length,JSON.parse(JSON.stringify(o)).n.n.n!==undefined);
try{(function f(){[1].forEach(f)})()}catch(e){console.log(e.name)}
try{const p=new Proxy({},{get(t,k,r){return r[k]}});p.x}catch(e){console.log(e.name)}
class X{toString(){return "a"+[this.y]}get y(){return 5}}console.log(`${new X}`);
console.log("(".repeat(30)+")".repeat(30)===eval("'"+"(".repeat(30)+")".repeat(30)+"'"),eval("(".repeat(20)+"1"+")".repeat(20)));
