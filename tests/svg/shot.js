// makes the pictures tests/test_svg.py compares with: node tests/svg/shot.js (needs Playwright and its Chromium)
const {chromium} = require('playwright'), fs = require('fs'), dir = __dirname + '/';
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.svg'))) {
    await p.setContent('<body style="margin:0;background:#f4f0e8"><img style="display:block" src="data:image/svg+xml;base64,' + fs.readFileSync(dir + f).toString('base64') + '">');
    await p.waitForFunction(() => document.images[0].complete);
    await (await p.$('img')).screenshot({path: dir + f.replace('.svg', '.png')});
  }
  await b.close();
})();
