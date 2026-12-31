const h={ownKeys:()=>['a','b'],getOwnPropertyDescriptor:(t,k)=>({value:1,enumerable:true,configurable:true,writable:true}),get:(t,k)=>k};
const p=new Proxy({},h); console.log(Object.keys(p).join(), JSON.stringify(p), Object.entries(p).join(';')); for(const k in p) console.log(k); console.log({...p}.a);
const f=(...a)=>{const r=[];for(const x of a) r.push(typeof x==='string'?'s':x);return r}; console.log(f('t',1).join());
