/* ===== Agent characters: one cute shape + colour per specialist, three live states ===== */
let _am=0;
const AGC=Object.fromEntries(AGCHAR.agents.map(a=>[a.key,a]));
const AMS={idle:'Idle',working:'Working',talking:'Talking',sleep:'Asleep'};
const hx=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16));
const mix=(a,b,t)=>'#'+hx(a).map((v,i)=>Math.round(v+(hx(b)[i]-v)*t).toString(16).padStart(2,'0')).join('');
function agentMark(key,s=56,state='idle'){const a=AGC[key];if(!a)return'';const i='am'+(_am++),dy=a.dy||0,sw=a.sw||0,E='#33191d',OL=mix(a.c2,'#33191d',.62),C1=mix(a.c1,'#d8c8b6',.16),SH=mix(mix(a.c2,'#d8c8b6',.1),a.c1,.15);
 /* flat, hand-made look: matte fills, one offset shade, a slightly wobbly ink outline, simple dot eyes */
 const eye=(x,k)=>`<g transform="translate(${x} ${32+dy+k*.5}) rotate(${k*4})"><ellipse rx="3.2" ry="3.9" fill="${E}"/><circle cx="-1" cy="-1.4" r="1.1" fill="#fff9f2"/></g>`;
 const shut=x=>`<path d="M${x-3.6} ${33+dy}q3.6 3 7.2 0" fill="none" stroke="${E}" stroke-width="1.7" stroke-linecap="round"/>`;
 const mouth=a.nomouth?'':`<path class="ms" d="M29.2 ${39.8+dy}q1.4 1.9 2.8 0q1.4 1.9 2.8 0" fill="none" stroke="${E}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/><g class="mo"><ellipse cx="32" cy="${40.8+dy}" rx="2.5" ry="2.4" fill="#6b2230"/><ellipse cx="32" cy="${41.8+dy}" rx="1.4" ry=".8" fill="#e98795"/></g>`;
 return `<svg class="am" data-ag="${key}" data-s="${state}" width="${s}" height="${s}" viewBox="2 1 60 60" style="overflow:visible"><defs>
 <filter id="${i}w" x="-25%" y="-25%" width="150%" height="150%"><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="${(_am*7)%40+2}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.8"/></filter>
 <g id="${i}b">${a.body}</g>
 <mask id="${i}m"><use href="#${i}b" fill="#fff" stroke="#fff" stroke-width="${sw}" stroke-linejoin="round"/></mask></defs>
 <ellipse class="gs" cx="32" cy="58" rx="16" ry="2.4" fill="${a.c2}" opacity=".22"/>
 <g class="rp" fill="none" stroke="${a.c1}" stroke-width="1.4"><circle cx="32" cy="34" r="27"/><circle cx="32" cy="34" r="27"/></g>
 <g class="orb"><circle cx="32" cy="2" r="2.6" fill="${a.c1}"/><circle cx="62" cy="34" r="2" fill="${a.c1}" opacity=".7"/><circle cx="32" cy="66" r="1.5" fill="${a.c1}" opacity=".45"/></g>
 <g class="bd"><g filter="url(#${i}w)">${a.back?`<g>${a.back}</g>`:''}
  <use href="#${i}b" fill="${OL}" stroke="${OL}" stroke-width="${sw+3.4}" stroke-linejoin="round"/>
  <use href="#${i}b" fill="${SH}" stroke="${SH}" stroke-width="${sw}" stroke-linejoin="round"/>
  <g mask="url(#${i}m)"><use href="#${i}b" fill="${C1}" stroke="${C1}" stroke-width="${sw}" stroke-linejoin="round" transform="translate(-1.5 -2.3)"/></g>
  ${a.front||''}</g>
  <g class="fc"><ellipse cx="17.8" cy="${39.4+dy}" rx="3.2" ry="2" fill="#ee7f90" opacity=".5"/><ellipse cx="46.2" cy="${39+dy}" rx="3.2" ry="2" fill="#ee7f90" opacity=".5"/>
  <g class="ey">${eye(23.8,0)}${eye(40.2,1)}</g><g class="sh">${shut(23.8)}${shut(40.2)}</g>${mouth}</g>
  ${a.fore||''}
 </g><g class="zz" fill="currentColor"><text x="48" y="14" font-size="9" font-weight="600">z</text><text x="55" y="6" font-size="6.5" font-weight="600">z</text></g></svg>`}
/* map the live model to a character state */
function agState(a){if(a.talk)return'talking';return a.st==='dormant'?'sleep':a.st==='active'?'working':'idle'}
let _mbk='';
function agSync(){$$('.am[data-ag]').forEach(e=>{if(e.dataset.lock)return;const a=AG.find(x=>x.id===e.dataset.ag);if(a)e.dataset.s=agState(a)});
 const m=$('#mbAg');if(m){const on=AG.filter(a=>a.st!=='dormant'),k=on.map(a=>a.id).join();if(k!==_mbk){_mbk=k;m.innerHTML=on.slice(0,6).map(a=>`<span class="mbam" title="${AGC[a.id].nick} · ${a.task}">${agentMark(a.id,20,agState(a))}</span>`).join('');m.style.display=on.length?'flex':'none'}}}
/* an agent speaks in the VEGA panel: its character turns talkative while it types */
function agentSay(id,text,ms){const a=AG.find(x=>x.id===id);if(!a){return}const c=AGC[id];
 const m=addMsg(0,'');m.querySelector('.who').innerHTML=agentMark(id,28,'talking')+` <b>${c.nick}</b> <span class="muted">· ${c.name}</span>`;m.classList.add('ag');m.style.setProperty('--agc',c.c1);const t=$('.mt',m);
 a.talk=true;agSync();const ws=text.split(' ');let i=0;const iv=setInterval(()=>{i+=2;t.textContent=ws.slice(0,i).join(' ');$('#vC').scrollTop=1e9;if(i>=ws.length){clearInterval(iv);setTimeout(()=>{a.talk=false;agSync();const w=m.querySelector('.am');if(w){w.dataset.lock=1;w.dataset.s='idle'}},ms||700)}},60)}
/* design page: every character, every state */
function agentsPage(){const t=$('#s-agents'),fam=AGCHAR.families;let st='idle';
 const draw=()=>{t.innerHTML=`<div class="pgp"><div class="glass" style="padding:28px;max-width:1180px;margin:0 auto">
 <h2 class="disp" style="margin:0;font-weight:normal;font-size:30px">Agent characters</h2>
 <p class="muted" style="margin:4px 0 14px;max-width:720px">One soft shape and colour per specialist, based on its role, so you can tell who is working or talking at a glance. They sleep when dormant, bob and orbit while working, and speak with a ripple. Source: design/agents.json.</p>
 <div class="row" style="gap:12px;margin-bottom:18px;flex-wrap:wrap"><button class="pill primary" id="amDemo">Watch the agents in the OS</button><div class="seg" id="amSeg">${Object.keys(AMS).map(k=>`<button data-k="${k}" class="${k===st?'on':''}">${AMS[k]}</button>`).join('')}</div></div>
 ${Object.keys(fam).map(f=>`<h4 class="muted" style="font-weight:500;margin:16px 0 8px">${fam[f]}</h4><div class="amg">${AGCHAR.agents.filter(a=>a.family===f).map(a=>`<div class="amc"><div class="amv">${agentMark(a.key,96,st)}</div><b>${a.nick}</b><small>${a.name} · ${a.role}</small><i style="background:${a.c1}"></i></div>`).join('')}</div>`).join('')}
 <h4 class="muted" style="font-weight:500;margin:22px 0 8px">At small sizes (panel, activity feed, dock badge)</h4><div class="row" style="gap:14px;flex-wrap:wrap;align-items:flex-end">${[16,24,32,48].map(z=>`<div class="row" style="gap:6px">${AGCHAR.agents.map(a=>agentMark(a.key,z,'idle')).join('')}</div>`).join('')}</div></div></div>`;
  $$('#s-agents .am').forEach(e=>e.dataset.lock=1);
  $('#amDemo').onclick=()=>{go('desktop');agentDemo()};
  $('#amSeg').onclick=e=>{const k=e.target.dataset.k;if(k){st=k;draw()}}};
 draw()}
