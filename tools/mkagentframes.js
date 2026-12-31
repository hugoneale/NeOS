#!/usr/bin/env node
// The flat agent characters of before; the strips NeOS packs now come from tools/icons3d/agents.py. Pre-renders the flat characters (assets/src/agents: agents.json + mascot.js + mascot.css) into PNG strips that
// tools/mkassets.py packs. Each strip is FRAMES frames stacked vertically. Needs Playwright; run by hand after
// changing the artwork, and commit the PNGs: the image build itself needs no browser.
//   node tools/mkagentframes.js
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const DIR = path.join(__dirname, '..', 'assets', 'src', 'agents');
// 4 frames: the asset pack has only 8 MiB of disk before the Bedrock partition (tools/mkdisk.py)
const SIZE = 48, FRAMES = 4;
// the five agents that run in the kernel (ai/agent.p), by their character key
const KEYS = ['quack', 'gremlin', 'wrench', 'herald', 'kestrel'];
// one loop per mood, in ms: the frames sample this much of the CSS animation
const LOOP = { sleep: 3400, idle: 3600, working: 1500 };
(async () => {
  let js = fs.readFileSync(path.join(DIR, 'mascot.js'), 'utf8');
  js = js.slice(0, js.indexOf('/* map the live model'));
  let css = fs.readFileSync(path.join(DIR, 'mascot.css'), 'utf8');
  css = css.slice(0, css.indexOf('.amg{'));
  const data = fs.readFileSync(path.join(DIR, 'agents.json'), 'utf8');
  const browser = await chromium.launch();
  for (const key of KEYS) for (const mood of Object.keys(LOOP)) {
    const parts = [];
    for (let f = 0; f < FRAMES; f++) {
      // a fresh page each frame: the script's top-level constants cannot be declared twice in one window
      const page = await browser.newPage({ viewport: { width: SIZE, height: SIZE } });
      await page.setContent(`<style>:root{--muted:#e9d8de}html,body{margin:0;background:transparent}${css}</style><script>const AGCHAR=${data};${js}
document.write(agentMark('${key}',${SIZE},'${mood}'))</script>`);
      await page.evaluate(t => document.getAnimations().forEach(a => { a.pause(); a.currentTime = t; }), 200 + f * LOOP[mood] / FRAMES);
      parts.push((await page.screenshot({ omitBackground: true, clip: { x: 0, y: 0, width: SIZE, height: SIZE } })).toString('base64'));
      await page.close();
    }
    const page = await browser.newPage({ viewport: { width: SIZE, height: SIZE * FRAMES } });
    await page.setContent(`<style>html,body{margin:0;background:transparent}img{display:block}</style>` +
      parts.map(p => `<img src="data:image/png;base64,${p}">`).join(''));
    await page.screenshot({ path: path.join(DIR, `${key}-${mood}.png`), omitBackground: true });
    await page.close();
  }
  await browser.close();
})();
