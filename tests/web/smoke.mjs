// Web end-to-end smoke test: serves the web build, loads it in headless Chromium,
// checks that the game boots and renders, and that mobile emulation works.
// usage: node tests/web/smoke.mjs <web-build-dir> [screenshot-dir]
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');

const root = path.resolve(process.argv[2] || 'build/web');
const shots = process.argv[3];
const types = { '.kitecart': 'application/json', '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.data': 'application/octet-stream' };
const server = http.createServer((req, res) => {
  const file = path.join(root, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
  if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
}).listen(0);
const url = `http://127.0.0.1:${server.address().port}/index.html`;

// Red channel of a 1x1 PNG (any filter is a no-op on a single pixel with zero neighbours).
function centreBrightness(png) {
  const idat = [];
  for (let o = 8; o < png.length;) {
    const len = png.readUInt32BE(o), type = png.toString('ascii', o + 4, o + 8);
    if (type === 'IDAT') idat.push(png.subarray(o + 8, o + 8 + len));
    o += 12 + len;
  }
  const px = zlib.inflateSync(Buffer.concat(idat));
  return px[1] + px[2] + px[3];
}

const fail = (msg) => { console.error('FAIL', msg); process.exitCode = 1; };
let stage = 'start';
const step = (s) => { stage = s; console.log('..', s); };
// a hung browser must fail the job, not stall it
setTimeout(() => { console.error('FAIL watchdog: stuck at', stage); process.exit(1); }, 240000);
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });

async function run(name, contextOptions) {
  const ctx = await browser.newContext(contextOptions);
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error' || /\[error\]|GL_INVALID/.test(m.text())) errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  step(`${name}: load`);
  await page.goto(url);
  await page.waitForFunction(() => document.getElementById('status').style.display === 'none', null, { timeout: 30000 });
  await page.waitForTimeout(1500);
  step(`${name}: screenshot`);
  // Sample the composited page (WebGL buffers are not readable after presenting).
  const vp = page.viewportSize();
  const lit = centreBrightness(await page.screenshot({ clip: { x: vp.width / 2, y: vp.height / 2, width: 1, height: 1 } }));
  if (contextOptions.hasTouch) {
    // A tap switches the game to on-screen controls: the "Use" button appears bottom right.
    // centre of the "Use" button (internal 440,188 in the 480x270 image), letterbox aware
    const sc = Math.min(vp.width / 480, vp.height / 270);
    const probe = { x: Math.floor((vp.width - 480 * sc) / 2 + 440 * sc), y: Math.floor((vp.height - 270 * sc) / 2 + 180 * sc), width: 1, height: 1 };
    const before = centreBrightness(await page.screenshot({ clip: probe }));
    await page.touchscreen.tap(vp.width * 0.3, vp.height * 0.5);
    await page.waitForTimeout(500);
    const after = centreBrightness(await page.screenshot({ clip: probe }));
    if (after === before) fail(`${name}: touch controls did not appear after a tap`);
  }
  if (shots) await page.screenshot({ path: path.join(shots, `${name}.png`) });
  if (lit < 60) fail(`${name}: centre of the canvas is too dark (rgb sum ${lit})`);
  else if (errors.length) fail(`${name}: console errors:\n  ${errors.join('\n  ')}`);
  else console.log(`${name}: ok (centre rgb sum ${lit})`);
  await ctx.close();
}

// A fake headset: navigator.xr with one stereo view pair, so the WebXR path runs end to end.
const fakeXr = () => {
  const I = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1];
  const P = [1,0,0,0, 0,1.7,0,0, 0,0,-1,-1, 0,0,-0.2,0];
  window.__xrFrames = 0;
  WebGL2RenderingContext.prototype.makeXRCompatible = () => Promise.resolve();
  window.XRWebGLLayer = function () { this.framebuffer = null; this.getViewport = (v) => ({ x: v.i * 240, y: 0, width: 240, height: 270 }); };
  const session = {
    inputSources: [{ handedness: 'left', gamepad: { axes: [0, 0, 0, -1], buttons: [] } }],
    listeners: {}, addEventListener(e, f) { this.listeners[e] = f; },
    updateRenderState() {}, requestReferenceSpace: () => Promise.resolve({}),
    requestAnimationFrame(cb) {
      if (window.__xrFrames++ < 10) setTimeout(() => cb(performance.now(), { getViewerPose: () => ({
        views: [0, 1].map((i) => ({ i, transform: { inverse: { matrix: I } }, projectionMatrix: P })) }) }), 16);
      else this.listeners.end();
    },
  };
  // navigator.xr is a read-only getter in Chromium, so redefine it
  Object.defineProperty(Navigator.prototype, 'xr', { configurable: true, get: () => ({
    isSessionSupported: () => Promise.resolve(true), requestSession: () => Promise.resolve(session) }) });
};

async function runXr() {
  const ctx = await browser.newContext({ viewport: { width: 960, height: 540 } });
  await ctx.addInitScript(fakeXr);
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error' || /\[error\]|GL_INVALID/.test(m.text())) errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  step('webxr: load');
  await page.goto(url);
  await page.waitForFunction(() => document.getElementById('status').style.display === 'none', null, { timeout: 30000 });
  step('webxr: session');
  page.on('console', (m) => { if (/WebXR/.test(m.text())) errors.push(m.text()); });
  await page.locator('#vr-button').click({ timeout: 5000 });
  await page.waitForFunction(() => window.__xrFrames > 10, null, { timeout: 30000 }).catch(async () => { throw new Error(`xr frames: ${await page.evaluate(() => window.__xrFrames)} / ${errors.join(' / ')}`); });
  await page.waitForTimeout(300);
  if (errors.length) fail(`webxr: console errors:\n  ${errors.join('\n  ')}`);
  else console.log('webxr: ok (10 stereo frames, session ended cleanly)');
  await ctx.close();
}

// Sharing: the gallery page lists the example cart, and "Import cart" puts a file into the imports folder.
async function runShare() {
  const ctx = await browser.newContext({ viewport: { width: 960, height: 540 } });
  const page = await ctx.newPage();
  step('share: gallery');
  await page.goto(url.replace('index.html', 'gallery/index.html'));
  if (!(await page.content()).includes('Firefly Dash')) fail('share: gallery page does not list Firefly Dash');
  step('share: import');
  await page.goto(url);
  await page.waitForFunction(() => document.getElementById('status').style.display === 'none', null, { timeout: 30000 });
  await page.setInputFiles('#import-file', path.join(root, 'gallery', 'carts', 'firefly_dash.kitecart'));
  await page.waitForFunction(() => FS.analyzePath('/save/user/imports/firefly_dash.kitecart').exists, null, { timeout: 10000 })
    .then(() => console.log('share: ok (gallery page, import into the save folder)'))
    .catch(() => fail('share: the imported cart did not reach /save/user/imports'));
  await ctx.close();
}

try {
  await runShare();
  await runXr();
  await run('desktop', { viewport: { width: 960, height: 540 } });
  await run('mobile', { ...devices['Pixel 7'] });
} catch (e) {
  fail(e.stack || String(e));
} finally {
  step('close');
  await browser.close();
  server.close();
  process.exit(process.exitCode ?? 0);
}
