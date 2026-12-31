const L=(...a)=>console.log(a.map(x=>typeof x=="string"?"<"+x+">":JSON.stringify(x)).join(" "));
L("abc".charAt(1),"abc"[2],"abc"[5]===undefined,"abc".charCodeAt(0),"😀".codePointAt(0),"😀".length,"abc".at(-1),"a-b-c".split("-"),"abc".split(""),"a,b".split(",",1),"abc".split());
L("Hello".toUpperCase(),"HELLO ÄÖ".toLowerCase(),"straße".toUpperCase(),"ΑΣ".toLowerCase()," a ".trim()," a ".trimStart()," a ".trimEnd(),"abc".padStart(5,"12"),"abc".padEnd(6),"ab".repeat(0));
L("hello world".indexOf("o"),"hello world".lastIndexOf("o"),"hello".indexOf("z"),"hello".includes("ell"),"hello".startsWith("he"),"hello".startsWith("l",2),"hello".endsWith("lo"),"hello".endsWith("l",4),"abc".indexOf(""));
L("hello".slice(1,-1),"hello".slice(-3),"hello".substring(3,1),"hello".substr(-3,2),"hello".substring(-5,2),"hello".slice(3,1));
L("a-b-a".replace("a","x"),"a-b-a".replaceAll("a","x"),"abc".replace("b","[$&$`$'$$]"),"abc".replace("b",(m,i,s)=>m+i+s),"x".concat(1,null));
L("a1b22c333".replace(/\d+/g,m=>`<${m.length}>`),"John Smith".replace(/(\w+)\s(\w+)/,"$2, $1"),"aaa".replace(/a/g,"b"),"abc".search(/c/),"2024-01-31".match(/(\d+)-(\d+)-(\d+)/).slice(1),"a1b2".match(/\d/g),"abc".match(/x/),"x1y2".split(/\d/),"x1y2".split(/(\d)/),"a b  c".split(/\s+/));
const m="2024-05".match(/(?<y>\d{4})-(?<m>\d\d)/);L(m.groups.y,m.groups.m,m.index,m.input,"2024-05".replace(/(?<y>\d{4})-(?<m>\d\d)/,"$<m>/$<y>"));
L([..."a1b2".matchAll(/([a-z])(\d)/g)].map(x=>x[1]+x[2]+x.index),/a.c/.test("abc"),/a.c/.test("a\nc"),/a.c/s.test("a\nc"),/^b/m.test("a\nb"),/ABC/i.test("xabcx"),/\bfoo\b/.test("a foo b"),/^$/.test(""));
const g=/o/g;L(g.test("foo"),g.lastIndex,g.test("foo"),g.lastIndex,g.test("foo"),g.lastIndex);const y=/a/y;y.lastIndex=1;L(y.test("ba"),y.lastIndex);
L(/(a+)+b/.test("aaaaaaaaaaaaaaaaaaaac"),/a{2,3}/.exec("aaaa")[0],/a{2,3}?/.exec("aaaa")[0],/(a|ab)(c|bcd)(d*)/.exec("abcd"),/(?:x|y)+/.exec("zxyx")[0],/[^a-c]+/.exec("abcdef")[0],/[\w.-]+@[\w-]+\.\w+/.exec("me <a.b-c@site-x.com>")[0]);
L(/(?=.*\d)(?=.*[a-z]).{4,}/.test("abc1"),/(?<!\$)\b\d+/.exec("$42 17")[0],/(?<=\$)\d+/.exec("7 $42")[0],/(\w)\1/.exec("hello")[0],/\u{1F600}/u.test("😀"),/^.$/u.test("😀"),/^.$/.test("😀"),/\p{L}+/u.exec("12äbc")[0],/[\u4e00-\u9fff]/.test("中"));
L(String(/a\/b/gi),/a/gi.flags,new RegExp("a/b").source,new RegExp("\\d+","g").test("12"),/[/]/.source);
try{new RegExp("[")}catch(e){L(e.name)}try{new RegExp("(")}catch(e){L(e.name)}try{new RegExp("a","gg")}catch(e){L(e.name)}
L(encodeURIComponent("a b&ü/😀"),encodeURI("http://x/a b?q=ü#h"),decodeURIComponent("a%20b%C3%BC"),escape("ü a"),unescape("%FC%20"));try{decodeURIComponent("%")}catch(e){L(e.name)}
L((1234.5678).toFixed(2),(0.000001234).toString(),(1e21).toLocaleString===undefined,(1234567.891).toLocaleString(),(255).toString(16),(0.5).toString(2),(1.005).toFixed(2),(1234.5).toExponential(2),(0.00015).toPrecision(1),(1e21).toFixed(2),(-1.5).toFixed(0));
L("b".localeCompare("a"),"a".localeCompare("b"),"a".localeCompare("a"),"a"<"B","ab"<"abc");
L(String.fromCharCode(72,105),String.fromCodePoint(128512),String.raw`a\n${1}`,"abc".normalize(),"\u00e9".length,escape("a+b"));
L("  x ".trim().length,"a\tb\n".split("\n").length,"x".codePointAt(5)===undefined,"abcabc".lastIndexOf("abc",2),"%d".replace("%d",()=>"$&"));
let s="";for(let i=0;i<20000;i++)s+=String.fromCharCode(97+i%26);L(s.length,s.indexOf("xyz",5000),s.slice(19990));
L("aBc".replace(/b/i,x=>x.toUpperCase()+"!"),"camelCaseString".replace(/([A-Z])/g," $1").toLowerCase(),"some-kebab-name".replace(/-(\w)/g,(_,c)=>c.toUpperCase()),"<b>".replace(/[<>&]/g,c=>({"<":"&lt;",">":"&gt;","&":"&amp;"}[c])));
L("".split(","),"".split(""),"ab".split(/(?:)/),"abc".split(/(b)/),"A1B2".split(/\d/).length,"test".split("t"));
L(/(?:(\d+)|(\w+))/.exec("ab"),/(z)?(a)/.exec("a"),/(?:(a)|b)*/.exec("ab"),/a*?b/.exec("aab")[0],/[\s\S]*/.exec("a\nb")[0].length,/\x41\u0042\cA?/.test("AB"),/[\d-x]+/.exec("1-x")[0],/a|/.exec("b")[0]);
L(/^(?:\+|-)?\d+(?:\.\d+)?(?:e[+-]?\d+)?$/i.test("-12.5e+3"),/^(([^<>()\[\]\\.,;:\s@"]+(\.[^<>()\[\]\\.,;:\s@"]+)*)|(".+"))@(([^<>()[\]\\.,;:\s@"]+\.)+[^<>()[\]\\.,;:\s@"]{2,})$/i.test("a.b@c.com"));
L("ﬁ".length,"İ".toLowerCase().length>0,"ǆ".length,"абВ".toUpperCase(),"ΑΒΓ".toLowerCase(),"i".toUpperCase(),"Ÿ".toLowerCase(),"ÿ".toUpperCase());
L("a\u2028b".split(/\s/).length,"x".padStart(3,"ab"),"abc".substring(NaN,2),"abc".slice(undefined,2),"z".charAt(-1),"5"*"2","5"+2,"5"-2,+"1e3","b"+"a"+ +"a"+"a");
