// Prints the 3D book's drawings — the fifteen houses, their men and women,
// and the rooms of their houses — to PNGs, using the book's own engine in a
// headless browser. The app bundles the results as `assets/three/*.webp`.
//
//   cd scene && npm install && npm run build
//   cd tools && npm install
//   node render.mjs <outDir> [idRegex]
//
// It needs the built `scene/dist/index.html` (the `?print` hook lives in
// scene/src/print.ts) and a Chromium. `@sparticuz/chromium` ships one for
// serverless Lambda images; on a normal machine you can point the script at
// any Chrome by setting CHROME_PATH.
import chromium from '@sparticuz/chromium';
import puppeteer from 'puppeteer-core';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const here = path.dirname(fileURLToPath(import.meta.url));
const outDir = process.argv[2] || path.join(here, 'out');
const only = process.argv[3] ? new RegExp(process.argv[3]) : null;

const dist = path.resolve(here, '..', 'dist', 'index.html');
if (!fs.existsSync(dist)) {
  console.error(`missing ${dist} — run \`npm run build\` in scene/ first`);
  process.exit(1);
}
fs.mkdirSync(outDir, { recursive: true });
const url = `file://${dist}?print=1`;

// SwiftShader lets the scene paint without a GPU. On a normal desktop Chrome
// these flags are harmless, and CHROME_PATH lets you skip @sparticuz/chromium.
const exe = process.env.CHROME_PATH || (await chromium.executablePath());
const launch = () =>
  puppeteer.launch({
    args: [
      ...(process.env.CHROME_PATH ? [] : chromium.args),
      '--enable-unsafe-swiftshader',
      '--use-gl=angle',
      '--use-angle=swiftshader',
      '--no-sandbox',
      '--disable-gpu-sandbox',
    ],
    executablePath: exe,
    headless: true,
    env: process.env.LD_LIBRARY_PATH ? process.env : { ...process.env, LD_LIBRARY_PATH: '/tmp/al2023/lib:/tmp' },
  });

let browser = await launch();
let page = await browser.newPage();
await page.setViewport({ width: 1280, height: 900 });
page.on('pageerror', (e) => console.log('[pageerror]', String(e).slice(0, 600)));

async function open() {
  await page.goto(url, { waitUntil: 'load', timeout: 120000 });
  // The book builds its fifteen houses first; that takes a while under SwiftShader.
  await page.waitForFunction('Array.isArray(window.__printList)', { timeout: 180000, polling: 500 });
  return page.evaluate(() => window.__printList);
}

let ids = await open();
console.log(`${ids.length} drawings`);

for (const id of ids) {
  if (only && !only.test(id)) continue;
  const file = path.join(outDir, `${id}.png`);
  if (fs.existsSync(file) && fs.statSync(file).size > 1000) {
    console.log('skip', id);
    continue;
  }
  let ok = false;
  for (let attempt = 0; attempt < 2 && !ok; attempt++) {
    try {
      // Each drawing is painted alone: a single page paint of all 62 never
      // finished under SwiftShader, and the frame was detached mid-run.
      const data = await page.evaluate(async (one) => await window.__printOne(one), id);
      const b64 = String(data).split(',')[1];
      if (!b64) throw new Error('no data');
      fs.writeFileSync(file, Buffer.from(b64, 'base64'));
      console.log('wrote', id, fs.statSync(file).size);
      ok = true;
    } catch (e) {
      console.log('fail', id, attempt, String(e).slice(0, 200));
      try {
        await browser.close();
      } catch {}
      browser = await launch();
      page = await browser.newPage();
      await page.setViewport({ width: 1280, height: 900 });
      page.on('pageerror', (err) => console.log('[pageerror]', String(err).slice(0, 600)));
      try {
        ids = await open();
      } catch (e2) {
        console.log('reopen failed', String(e2).slice(0, 200));
        break;
      }
    }
  }
}
await browser.close();
console.log('done');
