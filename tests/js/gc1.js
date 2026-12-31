let keep=[];for(let i=0;i<300000;i++){const o={i,s:"s"+i,a:[i,i+1]};if(i%1000==0)keep.push(o)}
console.log(keep.length,keep.every((o,j)=>o.i===j*1000&&o.s==="s"+j*1000&&o.a[1]===j*1000+1));
let m=new Map;for(let i=0;i<200000;i++){m.set("k"+(i%5000),{v:i})}let t=0;for(const[k,v]of m)t+=v.v;console.log(m.size,t);
let s="";for(let i=0;i<100000;i++){s=("x"+s).slice(0,50)}console.log(s.length);
function*g(){for(let i=0;i<50000;i++)yield {i}}let q=0;for(const{i}of g())q+=i;console.log(q);
const f=[];for(let i=0;i<30000;i++){f[i%100]=(()=>i)}console.log(f.reduce((a,h)=>a+h(),0));
(async()=>{let z=0;for(let i=0;i<30000;i++)z+=await i;console.log(z)})();
