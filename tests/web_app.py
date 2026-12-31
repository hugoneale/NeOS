"""A page with scripts, as sites have them, for test_page.py (the browser alone, seconds) and test_browser.py (the browser in NeOS): what its script
finds out it tells the server (/said), as JSON. @FAR@ is another site."""
AMBER, TEAL, VIOLET = (224, 138, 0), (0, 128, 128), (128, 0, 200)
APP = '''<html><head><title>App</title><link rel="stylesheet" href="/look/app.css"><script defer src="/app.js"></script></head><body><div id="box">press me</div><div id="low"><form id="f"><input id="in" size="30"> <input type="submit" value="Go"></form><p id="out">nothing yet</p></div><script>window.early = getComputedStyle(document.getElementById('box')).height</script></body></html>'''
APPCSS = 'body{margin:0} #box{background:#%02x%02x%02x;height:120px;color:white} #box.on{background:#%02x%02x%02x} #low{background:#%02x%02x%02x;height:120px;padding:20px}' % (AMBER + VIOLET + TEAL)
APPJS = '''
const say = (k, v) => fetch('/said', { method: 'POST', headers: { 'Content-Type': 'application/json', 'X-App': 'neos' }, body: JSON.stringify({ k, v }) });
const box = document.getElementById('box'), field = document.getElementById('in'), out = document.getElementById('out'), r = box.getBoundingClientRect();
say('start', { early, w: r.width, cookie: document.cookie, was: localStorage.getItem('n'), at: location.pathname, day: new Date().toISOString().slice(0, 10), same: Math.random() === Math.random(), rnd: [...crypto.getRandomValues(new Uint8Array(8))] });
localStorage.setItem('n', String(+(localStorage.getItem('n') || 0) + 1)); document.cookie = 'mine=2; path=/';
box.addEventListener('click', e => { box.classList.toggle('on'); say('click', { x: e.clientX, y: e.clientY, on: box.className }); });
box.addEventListener('mouseover', () => { box.over = 1; });
field.addEventListener('input', () => { out.textContent = field.value.toUpperCase(); });
document.getElementById('f').addEventListener('submit', async e => {
  e.preventDefault(); say('submit', { v: field.value, out: out.textContent, over: box.over });
  const c = confirm('Is this right?'), i = new Image(); i.onload = () => say('picture', [i.naturalWidth, i.naturalHeight]); i.src = '/p/lime.webp'; document.body.appendChild(i);
  const no = await fetch('https://@FAR@/closed').then(() => 'read', x => x.name), yes = await fetch('https://@FAR@/open', { method: 'PUT', headers: { 'x-key': 'a b' }, body: new Uint8Array([0, 13, 10, 255]) }).then(r => r.text());
  await say('asked', { c, no, yes }); history.pushState({ p: 1 }, '', '/app/two'); addEventListener('popstate', e => { say('back', location.pathname).then(() => setTimeout(() => { location.href = '/two.html'; }, 300)); });
});
let n = 0; const t = setInterval(() => { if (++n === 3) { clearInterval(t); say('time', n); } }, 100);
'''
