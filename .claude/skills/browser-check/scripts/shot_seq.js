// Plays a tap sequence against the local Arcana web build and saves screenshots.
// Usage: node shot_seq.js <out_dir> '<url query>' '<steps json>'
// Steps: ["tap", x, y, wait, shot] or ["drag", x, y, wait, shot, to_x, to_y] (CSS pixels).
// Hover checks while dragging: ["press", x, y, wait, shot], ["move", x, y, wait, shot], ["release", 0, 0, wait, shot].
// Only talks to http://localhost:8765 (the locally served build).
const { chromium, devices } = require('playwright');
(async () => {
  const [out, query, stepsJson] = process.argv.slice(2);
  const steps = JSON.parse(stepsJson || '[]');
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const device = { ...devices[process.env.DEVICE || 'iPhone 13 landscape'] };  // DEVICE=... picks another phone
  if (process.env.VIEWPORT) {  // VIEWPORT=852x393: e.g. an iPhone 14 Pro home-screen app (no browser bars)
    const [w, h] = process.env.VIEWPORT.split('x').map(Number);
    device.viewport = { width: w, height: h };
  }
  const ctx = await browser.newContext(device);
  const page = await ctx.newPage();
  page.on('console', m => { if (m.type() === 'error' || m.text().includes('ERROR')) console.log('ERR', m.text().slice(0, 300)); });
  await page.goto('http://localhost:8765/index.html' + (query || ''));
  await page.waitForTimeout(11000);  // the Godot web build needs a while to start
  let n = 0;
  for (const s of steps) {
    if (s[0] === 'tap') await page.touchscreen.tap(s[1], s[2]);
    // ["drag", x, y, wait_ms, shot, to_x, to_y]: press, move in small steps, release.
    if (s[0] === 'drag') {
      await page.mouse.move(s[1], s[2]);
      await page.mouse.down();
      await page.mouse.move(s[5], s[6], { steps: 20 });
      await page.waitForTimeout(150);
      await page.mouse.up();
    }
    if (s[0] === 'press') { await page.mouse.move(s[1], s[2]); await page.mouse.down(); }
    if (s[0] === 'move') await page.mouse.move(s[1], s[2], { steps: 15 });
    if (s[0] === 'release') await page.mouse.up();
    await page.waitForTimeout(s[3] || 300);
    if (s[4]) await page.screenshot({ path: `${out}/${String(n++).padStart(2, '0')}.png` });
  }
  await browser.close();
})();
