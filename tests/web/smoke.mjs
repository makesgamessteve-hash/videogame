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
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.data': 'application/octet-stream' };
const server = http.createServer((req, res) => {
  const file = path.join(root, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
  if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
}).listen(0);
const url = `http://127.0.0.1:${server.address().port}/index.html`;

// Red channel of a 1x1 PNG (any filter is a no-op on a single pixel with zero neighbours).
function centreRed(png) {
  const idat = [];
  for (let o = 8; o < png.length;) {
    const len = png.readUInt32BE(o), type = png.toString('ascii', o + 4, o + 8);
    if (type === 'IDAT') idat.push(png.subarray(o + 8, o + 8 + len));
    o += 12 + len;
  }
  return zlib.inflateSync(Buffer.concat(idat))[1];
}

const fail = (msg) => { console.error('FAIL', msg); process.exitCode = 1; };
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });

async function run(name, contextOptions) {
  const ctx = await browser.newContext(contextOptions);
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error' || /\[error\]/.test(m.text())) errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(() => document.getElementById('status').style.display === 'none', null, { timeout: 30000 });
  await page.waitForTimeout(1500);
  // Sample the composited page (WebGL buffers are not readable after presenting).
  const vp = page.viewportSize();
  const lit = centreRed(await page.screenshot({ clip: { x: vp.width / 2, y: vp.height / 2, width: 1, height: 1 } }));
  if (shots) await page.screenshot({ path: path.join(shots, `${name}.png`) });
  if (lit < 40) fail(`${name}: centre of the canvas is not lit (red ${lit})`);
  else if (errors.length) fail(`${name}: console errors:\n  ${errors.join('\n  ')}`);
  else console.log(`${name}: ok (centre red ${lit})`);
  await ctx.close();
}

try {
  await run('desktop', { viewport: { width: 960, height: 540 } });
  await run('mobile', { ...devices['Pixel 7'] });
} catch (e) {
  fail(e.stack || String(e));
} finally {
  await browser.close();
  server.close();
}
