// node tools/web/smoke.mjs [url|dir] [--mobile] [--shot out.png] [--wait seconds]
import { chromium, devices } from 'playwright-core';
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const args = process.argv.slice(2);
const opt = (n, d) => { const i = args.indexOf(n); return i < 0 ? d : args[i + 1]; };
let target = args[0] && !args[0].startsWith('--') ? args[0] : 'build/web';
let server;
if (!/^https?:/.test(target)) {
  const root = path.resolve(target);
  const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
  server = http.createServer((q, r) => {
    const f = path.join(root, path.normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname)).replace(/\/$/, '/index.html'));
    if (!f.startsWith(root) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); }
    r.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
  });
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  target = `http://127.0.0.1:${server.address().port}/`;
}
const browser = await chromium.launch({ executablePath: process.env.CHROME || '/opt/brave.com/brave/brave', args: ['--no-first-run', '--js-flags=--expose-gc', ...(args.includes('--gpu') ? ['--use-angle=gl-egl', '--ignore-gpu-blocklist'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])] });
const mobile = args.includes('--mobile');
const ctx = await browser.newContext(mobile ? { ...devices['Pixel 7 landscape'] } : { viewport: { width: 1280, height: 720 } });
const page = await ctx.newPage();
// audioProbe: count Web Audio sources Godot starts, to prove sound plays without needing ears.
await page.addInitScript(() => { window.__audio = { started: 0, decoded: 0, states: [] };
  const C = window.AudioContext; if (!C) return;
  const start = AudioBufferSourceNode.prototype.start; AudioBufferSourceNode.prototype.start = function (...a) { window.__audio.started++; return start.apply(this, a); };
  const dec = C.prototype.decodeAudioData; C.prototype.decodeAudioData = function (...a) { window.__audio.decoded++; return dec.apply(this, a); };
  const res = C.prototype.resume; C.prototype.resume = function (...a) { window.__audio.states.push('resume'); return res.apply(this, a); }; });
const errors = [], log = [];
page.on('console', m => { log.push(m.text()); if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', e => errors.push(String(e)));
const t0 = Date.now();
await page.goto(target + (args.includes('--soak') ? '?soak' + (args.includes('--nosfx') ? '&nosfx' : '') : ''));
const soak = Number(opt('--soak-seconds', 0));
let booted = false;
for (let i = 0; i < 240 && !booted; i++) { booted = log.some(l => l.startsWith('state ')); await page.waitForTimeout(250); }
const boot = (Date.now() - t0) / 1000;
await page.waitForTimeout(1000 * Number(opt('--wait', 2)));
// --play dir: clicks through title and creation, plays for a while, screenshots each step
const play = opt('--play');
let reached = !play;
if (play) {
  fs.mkdirSync(play, { recursive: true });
  const tag = mobile ? 'm_' : 'd_';
  const snap = n => page.screenshot({ path: path.join(play, tag + n + '.png') });
  const { width: W, height: H } = page.viewportSize();
  const hit = (x, y) => mobile ? page.touchscreen.tap(x, y) : page.mouse.click(x, y);
  const until = async (s, n = 120) => { for (let i = 0; i < n * 4; i++) { if (log.includes(s)) return true; await page.waitForTimeout(250); } return false; };
  await snap('1_title');
  // UI scales with the canvas height (720 units tall); positions below are in those units.
  const k = H / 720, cx = W / 2;
  const newY = Number(opt('--new-y', 411));
  await hit(cx, newY * k); await until('state CREATING', 10); await page.waitForTimeout(2500); await snap('2_creation');
  const wake = opt('--wake', '1180,696').split(',').map(Number);
  await hit(W - (1280 - wake[0]) * k, wake[1] * k);
  const t1 = Date.now();
  reached = await until('state PLAYING', 180);
  console.log('world load seconds', (Date.now() - t1) / 1000);
  await page.waitForTimeout(4000); await snap('3_spawn');
  if (!mobile) {
    await page.mouse.click(cx, H / 2); await page.keyboard.down('w'); await page.waitForTimeout(6000); await snap('4_walk');
    await page.keyboard.up('w'); await page.mouse.down(); await page.mouse.up(); await page.waitForTimeout(500); await snap('5_attack');
  } else {
    const cdp = await ctx.newCDPSession(page);
    const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts });
    await touch('touchStart', [{ x: 150, y: H - 120, id: 1 }]); await touch('touchMove', [{ x: 150, y: H - 180, id: 1 }]);
    await page.waitForTimeout(5000); await snap('4_walk');
    await touch('touchEnd', []);
  }
  // Frame times while walking, so chunk streaming is included.
  if (!mobile) await page.keyboard.down('w');
  console.log('frames', await page.evaluate(() => new Promise(r => { const t = []; let last = performance.now(); const s = last; const f = now => { t.push(now - last); last = now; now - s < 12000 ? requestAnimationFrame(f) : (t.sort((a, b) => a - b), r(JSON.stringify({ fps: +(1000 * t.length / (last - s)).toFixed(1), p95_ms: +t[Math.floor(t.length * .95)].toFixed(1), worst_ms: +t.at(-1).toFixed(1) }))); }; requestAnimationFrame(f); })));
  if (!mobile) await page.keyboard.up('w');
}
if (soak) { for (let i = 0; i < soak; i += 10) { await page.waitForTimeout(10000); const m = await page.evaluate(() => (window.gc && gc(), performance.memory) ? Math.round(performance.memory.usedJSHeapSize / 1048576) : -1); console.log('js heap MB', m, log.filter(l => l.startsWith('soak leg')).at(-1) || ''); } }
if (play) console.log('audio', JSON.stringify(await page.evaluate(() => window.__audio)));
const shot = opt('--shot'); if (shot) await page.screenshot({ path: shot });
console.log(JSON.stringify({ target, mobile, booted, boot_seconds: boot, errors, log: log.slice(-15) }, null, 1));
await browser.close(); server?.close();
process.exit(booted && reached && errors.length === 0 ? 0 : 1);
