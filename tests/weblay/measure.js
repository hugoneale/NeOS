// usage: node tests/weblay/measure.js pages.json chromium.json   (Playwright with Chromium): where Chromium puts every box with a background
const {chromium}=require('playwright'),fs=require('fs');
(async()=>{const P=JSON.parse(fs.readFileSync(process.argv[2]));const b=await chromium.launch();const p=await b.newPage({viewport:{width:800,height:600}});const o={};
for(const n in P){await p.setContent(P[n]);o[n]=await p.evaluate(()=>{const r={};for(const e of document.querySelectorAll('body *')){const c=getComputedStyle(e).backgroundColor;const m=c.match(/^rgb\((\d+), (\d+), (\d+)\)$/);if(m){const q=e.getBoundingClientRect();r[m.slice(1).map(x=>(+x).toString(16).padStart(2,'0')).join('')]=[q.x,q.y,q.width,q.height].map(v=>Math.round(v*100)/100)}}return r})}
fs.writeFileSync(process.argv[3],JSON.stringify(o).replace(/\},/g,'},\n'));await b.close()})()
