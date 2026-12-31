const L=console.log, T=f=>{try{L(String(f()))}catch(e){L(e.name+': '+e.message)}};
let s=7n; const rnd=()=>{s=(s*6364136223846793005n+1442695040888963407n)&((1n<<64n)-1n);return s};
const big=n=>{let r=0n;for(let i=0;i<n;i++)r=(r<<64n)|rnd();return rnd()&1n?-r:r};
let h=0n; const mix=x=>{h=(h*31n+x)%((1n<<127n)-1n)};
for(let i=0;i<300;i++){const a=big(Number(rnd()%5n)),b=big(Number(rnd()%4n))>>(rnd()%64n);
  mix(a+b);mix(a-b);mix(a*b);if(b)
  {const q=a/b,r=a%b;mix(q);mix(r);if(q*b+r!==a||(r<0n?-r:r)>=(b<0n?-b:b))L('bad',a,b)}
  mix(a&b);mix(a|b);mix(a^b);mix(~a);const k=rnd()%200n;mix(a<<k);mix(a>>k);mix(BigInt.asIntN(Number(k),a));mix(BigInt.asUintN(Number(k),a));
  const n=Number(a);mix(BigInt(n));if(BigInt(a.toString())!==a||a.toString(36).length<1)L('text',a);mix(BigInt('0x'+(a<0n?-a:a).toString(16)))}
L(String(h)); L((0xffffffffffffffffffffn*0x100000001n-1n).toString(),(-255n).toString(16),(12345678901234567890n).toString(7),(1n<<100n).toString(2).length);
L(typeof 1n,typeof Object(1n),1n==1,1n===1,1n=='1',2n>1,2n<'3',1n<1.5,-1n>-1.5,1n==true,0n?1:2,!0n,1n<NaN,1n>=NaN,10n**30n>1e30,10n**22n==1e22,1n<Infinity,'a'+1n,`${5n}`,1n+'2');
T(()=>1n+1);T(()=>1n>>>0n);T(()=>+1n);T(()=>1n/0n);T(()=>{try{2n**-1n}catch(e){return e.name}});T(()=>BigInt(1.5));T(()=>BigInt('x1'));T(()=>BigInt(undefined));T(()=>new BigInt(1));T(()=>JSON.stringify({a:1n}));T(()=>Math.max(1n));T(()=>BigInt('  -12 '));T(()=>BigInt(''));T(()=>BigInt('0b101'));T(()=>BigInt(Number.MAX_VALUE));T(()=>BigInt(-(2**53)));T(()=>BigInt(true));T(()=>isNaN(1n));
let x=5n;L(String(x++),String(++x),String(x--),String(-x),String(~x));x+=10n;x*=2n;x**=2n;x-=1n;x/=3n;x%=100n;x<<=3n;x>>=1n;x|=1n;x&=0xffn;x^=5n;L(String(x));
L(Number(9007199254740993n),Number(2n**1024n),Number(-(2n**1023n)),Number(0x1fffffffffffff8n),Number((1n<<200n)+(1n<<147n)+1n),Number((1n<<200n)+(1n<<147n)),parseInt('12n'),parseInt(77n));
const m=new Map([[1n,'a'],[2n**70n,'b']]);L(m.get(1n),m.get(1n<<70n),m.get(1),new Set([1n,1n,1]).size,[1n,2n].includes(2n),[1n].indexOf(1n),Object.is(1n,1n));
L(String([3n,1n,2,10n].sort((a,b)=>a<b?-1:a>b?1:0)),String([3n,1n,10n].sort()),Object.prototype.toString.call(1n),({1n:3})[1n],[5,6][1n]);
const t=new BigInt64Array(3);t[0]=-1n;t[1]=2n**63n;t[2]=5n;L(String(t),String(new BigUint64Array(t.buffer)));T(()=>{t[0]=1});const d=new DataView(t.buffer);d.setBigUint64(8,0x0102030405060708n);L(d.getUint8(8),String(d.getBigInt64(8,true)),String(d.getBigUint64(8)));L(String(BigUint64Array.of(1n,-1n)),BigInt64Array.BYTES_PER_ELEMENT);
L(1_000n+1n===1001n,0b11n===3n,0o17n===15n,0xFFn===255n,BigInt.name,BigInt.length,BigInt.prototype.constructor===BigInt,(5n).constructor===BigInt);
T(()=>{let f=1n;for(let i=1n;i<=200n;i++)f*=i;return f});T(()=>1n<<(1n<<70n));T(()=>1n>>(1n<<70n));T(()=>-5n>>(1n<<70n));T(()=>{const g=(b,e,m)=>{let r=1n;for(;e;e>>=1n){if(e&1n)r=r*b%m;b=b*b%m}return r};const p=(1n<<521n)-1n;return g(3n,p-1n,p)});T(()=>(-7n)%3n+' '+(-7n)/3n+' '+(7n/-3n));
