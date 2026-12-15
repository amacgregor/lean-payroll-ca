// Save the main text of a web page, headless.
//
//   node fetch_text.mjs <url> <out.txt> [links]
//
// With `links`, the file gets the page's links and not its text.
//
// Used to keep a copy of a T4127 edition in spec/.
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [url, out] = process.argv.slice(2);
if (!url || !out) { console.error('usage: node fetch_text.mjs <url> <out.txt>'); process.exit(2); }
function findBrowser() {
  if (process.env.PDOC_CHROMIUM) return process.env.PDOC_CHROMIUM;
  const cache = path.join(os.homedir(), '.cache', 'ms-playwright');
  const dirs = fs.existsSync(cache) ? fs.readdirSync(cache).filter((d) => d.startsWith('chromium_headless_shell-')).sort() : [];
  for (const d of dirs.reverse()) {
    for (const sub of ['chrome-linux/headless_shell', 'chrome-headless-shell-linux64/chrome-headless-shell']) {
      const p = path.join(cache, d, sub);
      if (fs.existsSync(p)) return p;
    }
  }
  return undefined;
}
const browser = await chromium.launch({ headless: true, executablePath: findBrowser() });
const page = await browser.newPage();
const resp = await page.goto(url, { waitUntil: 'domcontentloaded' });
const text = await page.evaluate(() => (document.querySelector('main') || document.body).innerText);
const links = await page.evaluate(() => [...(document.querySelector('main') || document.body).querySelectorAll('a[href]')].map((a) => a.innerText.trim() + ' -> ' + a.href));
fs.writeFileSync(out, process.argv[4] === 'links' ? links.join('\n') + '\n' : text);
console.log(resp.status(), text.length, 'chars');
await browser.close();
