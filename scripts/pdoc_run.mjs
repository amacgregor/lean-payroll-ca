// Run cases through CRA's Payroll Deductions Online Calculator, headless.
//
//   node pdoc_run.mjs <cases.json> <out.json> [delayMs] [year or yyyy-mm-dd]
//
// <cases.json> is a list of objects in integer cents:
//   P, I, and optionally province (two-letter code, default "ON"),
//   F, U1, TC, TCP, PIYTD, D, D2, IEYTD, D1
// Any result fields already in a case (fed, prov, cpp, cpp2, ei) are ignored.
// <out.json> gets each case with the five amounts PDOC reports, or "err".
// TC and TCP are always written out: when a case does not give them, they are
// the defaults PDOC shows for that pay date. The pay date is the date given, or
// January 15 of the year given (default 2027).
// No window opens. Set PDOC_CHROMIUM to use a specific browser binary.
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [casesFile, outFile, delayArg, yearArg] = process.argv.slice(2);
const [year, monthNo, dayNo] = String(yearArg ?? 2027).split('-');
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const month = MONTHS[Number(monthNo ?? 1) - 1];
const day = String(Number(dayNo ?? 15));
if (!casesFile || !outFile) { console.error('usage: node pdoc_run.mjs <cases.json> <out.json> [delayMs] [year or yyyy-mm-dd]'); process.exit(2); }
const delay = Number(delayArg ?? 2000);
const ENTRY = 'https://apps.cra-arc.gc.ca/ebci/rhpd/beta/entry';
const FREQ = { 52: 'Weekly (52 pay periods a year)', 26: 'Biweekly (26 pay periods a year)', 24: 'Semi-monthly (24 pay periods a year)', 12: 'Monthly (12 pay periods a year)', 10: '(10 pay periods a year)', 13: '(13 pay periods a year)', 22: '(22 pay periods a year)', 53: 'Weekly (53 pay periods a year)', 27: 'Biweekly (27 pay periods a year)', 240: 'Daily (240 pay periods a year)' };
const PROVINCES = {
  AB: 'Alberta', BC: 'British Columbia', MB: 'Manitoba', NB: 'New Brunswick',
  NL: 'Newfoundland and Labrador', NS: 'Nova Scotia', NT: 'Northwest Territories',
  NU: 'Nunavut', ON: 'Ontario', PE: 'Prince Edward Island', SK: 'Saskatchewan', YT: 'Yukon',
};
const INPUTS = ['province', 'P', 'I', 'F', 'U1', 'TC', 'TCP', 'PIYTD', 'D', 'D2', 'IEYTD', 'D1'];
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
  return undefined; // let Playwright use its own default
}

async function runCase(page, c) {
  const fillBy = async (re, val) => {
    const i = await page.evaluate((src) => { const r = new RegExp(src); return [...document.querySelectorAll('main input[type=text]')].findIndex((e) => e.labels && e.labels[0] && r.test(e.labels[0].innerText.replace(/\s+/g, ' ').trim())); }, re);
    if (i < 0) throw new Error('field not found: ' + re);
    await page.locator('main input[type=text]').nth(i).fill(val);
  };
  const tick = (re) => page.evaluate((src) => { const r = new RegExp(src); const cb = [...document.querySelectorAll('main input[type=checkbox]')].find((e) => e.labels && e.labels[0] && r.test(e.labels[0].innerText.replace(/\s+/g, ' '))); if (cb && !cb.checked) cb.labels[0].click(); }, re);

  await page.goto(ENTRY); await page.waitForTimeout(700);
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step1/);
  await page.getByLabel(/Province or territory/).selectOption({ label: PROVINCES[c.province] });
  await page.getByLabel(/Pay period frequency/).selectOption({ label: FREQ[c.P] });
  await page.locator('#datePaidYear').selectOption({ label: year });
  const sels = page.locator('main select');
  await sels.nth(3).selectOption({ label: month }); await sels.nth(4).selectOption({ label: day });
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step2/);
  await fillBy('^Salary or wages income per pay period', fmt(c.I));
  if (c.F) { await tick("Employee's contributions to RRSPs"); await page.waitForTimeout(400); await fillBy('RRSP|RPP', fmt(c.F)); }
  if (c.U1) { await tick('^\\s*Union dues'); await page.waitForTimeout(400); await fillBy('^Union dues', fmt(c.U1)); }
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step3/);
  if (c.TC !== undefined) await fillBy("^Total claim amount from employee's federal", fmt(c.TC));
  if (c.TCP !== undefined) await fillBy("^Total claim amount from employee's provincial", fmt(c.TCP));
  const readBy = async (re) => page.evaluate((src) => { const r = new RegExp(src); const e = [...document.querySelectorAll('main input[type=text]')].find((x) => x.labels && x.labels[0] && r.test(x.labels[0].innerText.replace(/\s+/g, ' ').trim())); return e ? Math.round(parseFloat(e.value.replace(/,/g, '')) * 100) : null; }, re);
  const TC = await readBy("^Total claim amount from employee's federal");
  const TCP = await readBy("^Total claim amount from employee's provincial");
  if (c.PIYTD) await fillBy('^Pensionable earnings year-to-date', fmt(c.PIYTD));
  if (c.D) await fillBy('^CPP contributions deducted year-to-date', fmt(c.D));
  if (c.D2) await fillBy('^Second additional CPP contributions deducted', fmt(c.D2));
  if (c.IEYTD) await fillBy('^Insurable earnings year-to-date', fmt(c.IEYTD));
  if (c.D1) await fillBy('^EI premiums deducted year-to-date', fmt(c.D1));
  await page.getByRole('button', { name: 'Calculate' }).click();
  await page.waitForURL(/results/, { timeout: 12000 }); await page.waitForTimeout(500);
  const t = await page.evaluate(() => document.querySelector('main').innerText);
  const g = (re) => { const m = t.match(re); return m ? Math.round(parseFloat(m[1].replace(/,/g, '')) * 100) : null; };
  return { TC, TCP, fed: g(/Federal tax deduction\s+([\d,.]+)/), prov: g(/Provincial tax deduction\s+([\d,.]+)/), cpp: g(/CPP deductions\s+([\d,.]+)/), cpp2: g(/CPP2 deductions\s+([\d,.]+)/), ei: g(/EI deductions\s+([\d,.]+)/) };
}

const cases = JSON.parse(fs.readFileSync(casesFile, 'utf8'));
const browser = await chromium.launch({ headless: true, executablePath: findBrowser() });
const page = await browser.newPage();
const out = [];
let errs = 0;
for (const [n, raw] of cases.entries()) {
  const c = Object.fromEntries(INPUTS.filter((k) => raw[k] !== undefined).map((k) => [k, raw[k]]));
  c.province ??= 'ON';
  try {
    out.push({ ...c, ...(await runCase(page, c)) });
  } catch (e) {
    errs++;
    const msg = await page.evaluate(() => [...document.querySelectorAll('main .label-danger')].map((x) => x.innerText.slice(0, 160)).slice(0, 3)).catch(() => null);
    out.push({ ...c, err: String(e).slice(0, 80), msg });
  }
  fs.writeFileSync(outFile, JSON.stringify(out));
  console.log(`${n + 1}/${cases.length}${out.at(-1).err ? ' rejected' : ''}`);
  await page.waitForTimeout(delay);
}
await browser.close();
console.log(`done: ${out.length} cases, ${errs} rejected`);
