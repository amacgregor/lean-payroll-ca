// Run cases through British Columbia's employer health tax calculator, headless.
//
//   node bc_eht_run.mjs <cases.json> <out.json> [delayMs]
//
// A case has payroll, and charity, or groupPayroll and exemptionShare, as for
// `oracle payroll-tax`, in cents. The output adds `tax`, what the calculator showed.
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [casesFile, outFile, delayArg] = process.argv.slice(2);
if (!casesFile || !outFile) { console.error('usage: node bc_eht_run.mjs <cases.json> <out.json> [delayMs]'); process.exit(2); }
const delay = Number(delayArg ?? 2000);
const URL = 'https://forms.gov.bc.ca/taxes/employer-health-tax-calculator';
const fmt = (c) => (c / 100).toFixed(2);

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

async function runCase(page, c) {
  await page.goto(URL, { waitUntil: 'networkidle' });
  await page.locator(c.charity ? '#choice_83_6_1' : '#choice_83_6_0').check();
  if (!c.charity) {
    const g = c.groupPayroll;
    const i = g === undefined ? 0 : g <= 100000000 ? 1 : g <= 150000000 ? 2 : 3;
    await page.locator(`#choice_83_35_${i}`).check();
  }
  await page.waitForTimeout(400);
  // The calculator shows one field for the payroll, and one for the share of the exemption.
  const fields = page.locator('form input[type=text]:visible');
  const labels = await fields.evaluateAll((es) => es.map((e) => (e.labels[0]?.innerText ?? '').replace(/\s+/g, ' ')));
  for (let i = 0; i < labels.length; i += 1) {
    await fields.nth(i).fill(fmt(/allotted|exemption amount/i.test(labels[i]) ? c.exemptionShare : c.payroll));
    await fields.nth(i).blur();
  }
  await page.waitForTimeout(400);
  await page.locator('#gform_next_button_83_23').click();
  await page.waitForTimeout(2500);
  const text = await page.evaluate(() => (document.querySelector('form') || document.body).innerText);
  const shown = await page.evaluate(() => [...document.querySelectorAll('form input[type=text]')].filter((e) => e.offsetParent !== null).map((e) => [(e.labels[0]?.innerText ?? '').trim(), e.value]));
  return { labels, text, shown };
}

const browser = await chromium.launch({ headless: true, executablePath: findBrowser() });
const page = await browser.newPage();
const out = [];
for (const c of JSON.parse(fs.readFileSync(casesFile, 'utf8'))) {
  try {
    const r = await runCase(page, c);
    const m = r.shown.filter(([label]) => /^Your estimated employer health tax/.test(label)).map(([, v]) => v);
    if (m.length === 0 && /amount (for this qualifying location )?is zero/.test(r.text)) m.push('$ 0.00');
    out.push({ ...c, tax: m.length === 1 ? Math.round(Number(m[0].replace(/[^0-9.-]/g, '')) * 100) : null, ...(m.length === 1 ? {} : { raw: r }) });
  } catch (e) { out.push({ ...c, err: String(e).split('\n')[0] }); }
  fs.writeFileSync(outFile, JSON.stringify(out, null, 1) + '\n');
  await page.waitForTimeout(delay);
}
await browser.close();
console.log(out.length, 'cases,', out.filter((x) => x.tax === null || x.err).length, 'with no result');
