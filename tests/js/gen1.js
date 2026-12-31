function*g(){const x=yield 1;console.log("got",x);try{yield 2}finally{console.log("cleanup")}yield 3;return 4}
let i=g();console.log(JSON.stringify([i.next(),i.next("a"),i.next(),i.next(),i.next()]));
i=g();i.next();i.next();console.log(JSON.stringify(i.return(9)));console.log(JSON.stringify(i.next()));
i=g();i.next();try{i.throw(new Error("t"))}catch(e){console.log(e.message)}
function*d(){const r=yield*[1,2];yield*inner();return r}function*inner(){yield 5;return 6}console.log([...d()].join());
function*rr(){const v=yield*inner();console.log("v",v)}for(const x of rr())console.log(x);
function*fib(){let[a,b]=[0,1];for(;;){yield a;[a,b]=[b,a+b]}}const r=[];for(const x of fib()){if(x>50)break;r.push(x)}console.log(r.join());
const it={from:1,to:4,[Symbol.iterator](){let c=this.from,t=this.to;return{next:()=>c<=t?{value:c++,done:false}:{value:undefined,done:true},return(){console.log("ret");return{}}}}};
console.log([...it].join(),Math.max(...it));for(const x of it){if(x==2)break}const[q]=it;console.log(q);
console.log(Object.prototype.toString.call(g()),typeof g().next,g()[Symbol.iterator]()!==undefined);
const ent=new Map([["a",1],["b",2]]);for(const[k,v]of ent)console.log(k,v);console.log([...ent.keys()].join(),[...ent.values()].join());
function*nested(){try{yield 1;yield 2}catch(e){yield "caught "+e}finally{yield "fin"}}
i=nested();i.next();console.log(i.throw("X").value,i.next().value,i.next().done);
i=nested();i.next();console.log(i.return(5).value,JSON.stringify(i.next()));
console.log(Array.from({length:3},(_, i)=>i*i).join(),Array.from("abc").join(),Array.from(new Set([1,1,2])).join());
function*take(n,it){let i=0;for(const x of it){if(i++>=n)return;yield x}}console.log([...take(5,fib())].join());
var e=[1,2,3].entries();console.log(JSON.stringify([...e]));
(function(){var a=[];for(var x of arguments)a.push(x);console.log(a.join())})(1,2,3);
function*args(){yield arguments.length;yield this===undefined}console.log([...args(1,2)].join());
