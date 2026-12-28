// Render the still part of the plasma globe (tools/globe/still.html) with headless Chromium: node render.js OUT.png [aa]
// Called by tools/bake_globe.py. The streamers are not in it: NeOS draws them as it runs (shell/globe.p).
const { chromium } = require('playwright'); const fs = require('fs');
const NF = 22, z3 = () => Array.from({ length: NF }, () => [0, 1, 0]), z4 = () => Array.from({ length: NF }, () => [0, 0, 0, 0]);
(async () => {
  const out = process.argv[2], aa = Number(process.argv[3] || 3), w = 1920, h = 1080;
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage(); p.on('pageerror', e => { console.log('ERR', e); process.exit(1); });
  await p.goto('file://' + __dirname + '/still.html');
  await p.evaluate(([w, h]) => setup(w, h), [w, h]);
  await p.evaluate(s => begin(s), { D0: z3(), U: z3(), V: z3(), PH: z4(), BRN: z4(), cam: [0, .1, -9.6], tgt: [0, -.42, 0], fov: 1.72, expo: 1.0, aa });
  const th = Math.ceil(h / 24); for (let y = 0; y < h; y += th) await p.evaluate(([y, w, th]) => tile(0, y, w, th), [y, w, th]);
  const u = await p.evaluate(() => finishUp()); fs.writeFileSync(out, Buffer.from(u.split(',')[1], 'base64'));
  await b.close();
})();
