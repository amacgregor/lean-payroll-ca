// Run cases through CRA's Payroll Deductions Online Calculator, headless.
//
//   node pdoc_run.mjs <cases.json> <out.json> [delayMs] [year or yyyy-mm-dd]
//
// <cases.json> is a list of objects in integer cents:
//   P, I, and optionally province (two-letter code, default "ON"),
//   F, U1, TC, TCP, PIYTD, D, D2, IEYTD, D1
//   PM         pensionable months (a count, not cents; default 12)
//   ER         the employer's EI premium as ten-thousandths of the employee's
//              (default 14000, which is 1.4)
//   B, F3, B1, F4, F5BYTD   a bonus payable now, deductions from it, earlier
//              bonuses, deductions from them, and the CPP additional
//              contributions already deducted from them
//   L          extra tax asked for on Form TD1, for the pay period
//   HD         the year's deduction for living in a prescribed zone
//   F1         other deductions for the year (child care, support payments)
//   F2         alimony or maintenance payments from this pay
//   K3A, K3PA  other federal and provincial credit amounts for the year, as
//              typed in the form (medical expenses, donations)
//   DT, D2T    for an employee that this employer moved between Quebec and
//              another province this year: the contributions to the other plan
//              (QPP and QPP2 outside Quebec, CPP and CPP2 in Quebec). D and D2
//              are then the contributions to the plan of `province` only
//   CHILD, DIS numbers of children under 19 and of dependants with an impairment
//   RETRO, RETRON, F3       a retroactive pay increase, the pay periods it
//              applies to (a count), and deductions from it
//   VAC        vacation pay paid with this pay
//   TBC, TBI, TBN   taxable benefits: in cash, not in cash but insurable, and
//              not in cash and not insurable
//   RRSPER, LOCKED   the employer's contribution to the employee's RRSP, and
//              true if the employee cannot withdraw it
//   RES, RESP  income from the pay that is situated on a reserve and exempt from
//              tax, and true if it counts as pensionable. For a commission, RES
//              is for this payment and RESA for the year
//   TIPS       Quebec only: tips and gratuities declared by the employee
//   QTB        Quebec only: benefits taxable in Quebec but not federally
//   CPPX, EIX, QPIPX   true if exempt from CPP or QPP, EI, QPIP (Quebec only)
//   CPPMAX, EIMAX      true to tick "maximum reached" for CPP or EI
//   PENSION    true for PDOC's pension calculation; I is the pension
//   CLERGY     BENEFIT, ALLOWANCE or NONE: member of the clergy and their housing
// A commission case has no P and I. It has:
//   I1, E      total remuneration and commission expenses for the year (TD1X)
//   G, N       the commission payment, and days since the last payment (a count)
//   FA         estimated RRSP contributions for the year
// Any result fields already in a case (fed, prov, cpp, cpp2, ei) are ignored.
// <out.json> gets each case with the five amounts PDOC reports, or "err".
// A bonus or retroactive case also gets fedB and provB, the tax on that payment.
// cppR, cpp2R and eiR are the employer's CPP, CPP2 and EI.
// f5 and taxable are two more amounts PDOC shows, when it shows them.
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
  QC: 'Quebec',
};
const INPUTS = ['province', 'P', 'I', 'F', 'U1', 'TC', 'TCP', 'PIYTD', 'D', 'D2', 'IEYTD', 'D1', 'PM', 'ER',
  'B', 'F3', 'B1', 'F4', 'F5BYTD', 'RETRO', 'RETRON', 'I1', 'E', 'G', 'N', 'FA',
  'L', 'HD', 'F1', 'F2', 'K3A', 'K3PA', 'CHILD', 'DIS', 'DT', 'D2T',
  'VAC', 'TBC', 'TBI', 'TBN', 'RRSPER', 'LOCKED', 'RES', 'RESP', 'RESA', 'TIPS', 'QTB', 'CPPX', 'EIX', 'QPIPX', 'CPPMAX', 'EIMAX', 'PENSION', 'CLERGY'];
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

  const tickName = async (name) => {
    const ok = await page.evaluate((n) => { const e = document.querySelector(`main input[name=${n}]`); if (!e) return false; if (!e.checked) e.labels[0].click(); return true; }, name);
    if (!ok) throw new Error('checkbox not found: ' + name);
    await page.waitForTimeout(400);
  };

  const commission = c.G !== undefined;
  const radio = (sel) => page.evaluate((q) => document.querySelector(q).labels[0].click(), sel);
  await page.goto(ENTRY); await page.waitForTimeout(700);
  if (commission) await radio('main input[type=radio][value=COMMISSION]');
  if (c.PENSION) await radio('main input[type=radio][value=PENSION]');
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step1/);
  await page.getByLabel(/Province or territory/).selectOption({ label: PROVINCES[c.province] });
  if (!commission) await page.getByLabel(/Pay period frequency/).selectOption({ label: FREQ[c.P] });
  await page.locator('#datePaidYear').selectOption({ label: year });
  const sels = page.locator('main select');
  const nsel = await sels.count();
  await sels.nth(nsel - 2).selectOption({ label: month }); await sels.nth(nsel - 1).selectOption({ label: day });
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step2/);
  if (commission) {
    await fillBy('^Enter total annual remuneration', fmt(c.I1));
    await fillBy('^Enter total annual commission expenses', fmt(c.E ?? 0));
    if (c.FA) await fillBy('^Annual estimated contributions', fmt(c.FA));
    await fillBy('^Commission income for this pay period', fmt(c.G));
    if (c.N !== undefined) await fillBy('^Number of days since last payment', String(c.N));
  } else {
    await fillBy(c.PENSION ? '^Pension income per pay period' : '^Salary or wages income per pay period', fmt(c.I));
  }
  if (c.B !== undefined) {
    await radio('#WITH_BONUS_ID'); await page.waitForTimeout(500);
    await fillBy('^Total current bonus payable', fmt(c.B));
    if (c.F3) await fillBy('deduction amounts from current bonus', fmt(c.F3));
    if (c.B1) await fillBy('^Previous bonus', fmt(c.B1));
    if (c.F4) await fillBy('deductions amounts from previous bonus', fmt(c.F4));
    if (c.F5BYTD) await fillBy('^Deductions for (Canada|Quebec|[CQ]PP).*additional contributions? deducted from previous', fmt(c.F5BYTD));
  }
  if (c.RETRO !== undefined) {
    await radio('#WITH_RETROACTIVE_PAY_ID'); await page.waitForTimeout(500);
    await fillBy('^Total retroactive pay increase', fmt(c.RETRO));
    await fillBy('^Number of pay periods applied', String(c.RETRON));
    if (c.F3) await fillBy('deduction amounts from retroactive pay', fmt(c.F3));
    if (c.F5BYTD) await fillBy('^Deductions for (Canada|Quebec|[CQ]PP).*additional contributions? deducted from previous', fmt(c.F5BYTD));
  }
  if (c.F) { await tick("Employee's contributions to RRSPs"); await page.waitForTimeout(400); await fillBy('^(?!.*(bonus|retroactive)).*(RRSP|RPP)', fmt(c.F)); }
  if (c.U1) { await tick('^\\s*Union dues'); await page.waitForTimeout(400); await fillBy('^Union dues', fmt(c.U1)); }
  if (c.HD) { await tick('Annual deduction for living in a prescribed zone'); await page.waitForTimeout(400); await fillBy('^Annual deduction for living in a prescribed zone', fmt(c.HD)); }
  if (c.CHILD || c.DIS) {
    await tick('^\\s*Number of dependent children'); await page.waitForTimeout(400);
    if (c.CHILD) await fillBy('^Number of dependent children', String(c.CHILD));
    if (c.DIS) await fillBy('^Number of dependent of any age', String(c.DIS));
  }
  if (c.F2) { await tick('Alimony or maintenance payments'); await page.waitForTimeout(400); await fillBy('^Use if payments are required by a court order', fmt(c.F2)); }
  if (c.F1 || c.K3A || c.K3PA) {
    await tick('Other annual deductions and non-refundable'); await page.waitForTimeout(400);
    if (c.F1) await fillBy('^Other annual deduction amounts', fmt(c.F1));
    if (c.K3A) await fillBy('^Other federal non-refundable', fmt(c.K3A));
    if (c.K3PA) await fillBy('^Other provincial or territorial non-refundable', fmt(c.K3PA));
  }
  if (c.DT !== undefined) { await radio('main input[name=cppEqualizationOption][value=TRUE]'); await page.waitForTimeout(400); }
  if (c.VAC) await fillBy('^Vacation pay', fmt(c.VAC));
  if (c.TBC || c.TBI || c.TBN) {
    await tickName('taxableBenefitsFlag');
    if (c.TBC) await fillBy('^Cash, insurable for EI', fmt(c.TBC));
    if (c.TBI) await fillBy('^Non-cash, insurable for EI', fmt(c.TBI));
    if (c.TBN) await fillBy('^Non-cash, not insurable for EI', fmt(c.TBN));
  }
  if (c.QTB) { await tickName('quebecTaxableBenefitsFlag'); await fillBy('^Quebec taxable benefits', fmt(c.QTB)); }
  if (c.TIPS) { await tickName('tipsFlag'); await fillBy('^Tips and gratuities', fmt(c.TIPS)); }
  if (c.RRSPER) {
    await tickName('contributionEmployerRrspFlag'); await fillBy("^Employer's contributions to the employee's RRSP", fmt(c.RRSPER));
    if (c.LOCKED) await tickName('employeeCannotWithdrawAmountsFlag');
  }
  if (c.RES || c.RESA) {
    await tickName('taxIndigenousFlag');
    if (commission) {
      if (c.RESA) await fillBy('total annual remuneration situated on a reserve', fmt(c.RESA));
      if (c.RES) await fillBy('commission income situated on a reserve', fmt(c.RES));
      if (c.RESP) for (const k of ['AnnualRemuneration', 'CommissionIncome']) await tickName(`pensionableForIndigenousExempt${k}AmountFlag`);
    } else {
      await fillBy('income situated on a reserve for this pay period', fmt(c.RES));
      if (c.RESP) await tickName('pensionableForIndigenousExemptAmountFlag');
    }
  }
  if (c.CLERGY) {
    await radio('main input[name=clergyBenefitOption][value=TRUE]'); await page.waitForTimeout(400);
    await radio(`main input[name=clergyType][value=${{ BENEFIT: 'HOUSING_BENEFIT', ALLOWANCE: 'HOUSING_ALLOWANCE', NONE: 'NO_HOUSING' }[c.CLERGY]}]`); await page.waitForTimeout(400);
  }
  if (process.env.PDOC_DEBUG) console.log(await page.evaluate(() => document.querySelector('main').innerText.replace(/\n\s*\n/g, '\n')));
  await page.getByRole('button', { name: 'Next' }).click(); await page.waitForURL(/step3/);
  if (c.TC !== undefined) await fillBy("^Total claim amount from (employee|recipient)'s federal", fmt(c.TC));
  if (c.TCP !== undefined) await fillBy("^Total claim amount from (employee|recipient)'s provincial", fmt(c.TCP));
  const readBy = async (re) => page.evaluate((src) => { const r = new RegExp(src); const e = [...document.querySelectorAll('main input[type=text]')].find((x) => x.labels && x.labels[0] && r.test(x.labels[0].innerText.replace(/\s+/g, ' ').trim())); return e ? Math.round(parseFloat(e.value.replace(/,/g, '')) * 100) : null; }, re);
  const TC = await readBy("^Total claim amount from (employee|recipient)'s federal");
  const TCP = await readBy("^Total claim amount from (employee|recipient)'s provincial");
  if (c.L) await fillBy('^Requested additional tax deductions', fmt(c.L));
  if (c.CPPX) { await radio('main input[name=cppQppType][value=CPP_QPP_EXEMPT]'); await page.waitForTimeout(400); }
  if (c.CPPMAX) { await radio('main input[name=cppQppType][value=CPP_QPP_MAX_ANNUAL_CONTRIBUTION_REACHED]'); await page.waitForTimeout(400); }
  const ei = c.EIX && c.QPIPX ? 'EI_AND_QPIP_EXEMPT' : c.EIX ? 'EI_EXEMPT' : c.QPIPX ? 'QPIP_EXEMPT' : c.EIMAX ? 'EI_MAX_ANNUAL_CONTRIBUTION_REACHED' : null;
  if (ei) { await radio(`main input[name=employmentInsuranceType][value=${ei}]`); await page.waitForTimeout(400); }
  if (c.PM !== undefined) await fillBy('^Number of pensionable months', String(c.PM));
  if (c.PIYTD) await fillBy('^Pensionable earnings year-to-date', fmt(c.PIYTD));
  const [own, other] = c.province === 'QC' ? ['QPP', 'CPP'] : ['CPP', 'QPP'];
  if (c.D) await fillBy(`^${own} contributions deducted year-to-date`, fmt(c.D));
  if (c.D2) await fillBy(`^Second additional ${own} contributions deducted`, fmt(c.D2));
  if (c.DT) await fillBy(`^${other} contributions deducted year-to-date`, fmt(c.DT));
  if (c.D2T) await fillBy(`^Second additional ${other} contributions deducted`, fmt(c.D2T));
  if (c.IEYTD) await fillBy('^Insurable earnings year-to-date', fmt(c.IEYTD));
  if (c.D1) await fillBy('^EI premiums deducted year-to-date', fmt(c.D1));
  if (c.ER !== undefined) await fillBy("^The employer's EI premium", String(c.ER / 10000));
  await page.getByRole('button', { name: 'Calculate' }).click();
  await page.waitForURL(/results/, { timeout: 12000 }); await page.waitForTimeout(500);
  const t = await page.evaluate(() => document.querySelector('main').innerText);
  const g = (re) => { const m = t.match(re); return m ? Math.round(parseFloat(m[1].replace(/,/g, '')) * 100) : null; };
  const r = { TC, TCP, fed: g(/Federal tax deduction\s+([\d,.]+)/), prov: g(/(?:Provincial|Territorial) tax deduction\s+([\d,.]+)/), cpp: g(/[CQ]PP deductions?(?: \(1\))?\s+([\d,.]+)/), cpp2: g(/[CQ]PP2 deductions(?: \(1\))?\s+([\d,.]+)/), ei: g(/EI deductions?\s+([\d,.]+)/) };
  const extra = { fedB: g(/Federal tax deduction on (?:bonus|retroactive[ a-z]*)\s+([\d,.]+)/), provB: g(/(?:Provincial|Territorial) tax deduction on (?:bonus|retroactive[ a-z]*)\s+([\d,.]+)/), f5: g(/Deductions for [CQ]PP additional contribution\s+([\d,.]+)/), taxable: g(/Taxable income for the pay period\s+([\d,.]+)/), f5b: g(/previous bonus\(es\) and retroactive payment\(s\) \*\s+[\d,.]+\s+([\d,.]+)/) };
  for (const [k, v] of Object.entries(extra)) if (v !== null) r[k] = v;
  if (c.PENSION) { if (process.env.PDOC_DEBUG) r.text = t.replace(/\n\s*\n/g, '\n').slice(0, 6000); return r; }
  const summary = /^Employer Remittance Summary$/i;
  await page.getByRole('button', { name: summary }).or(page.getByRole('link', { name: summary })).first().click();
  await page.waitForURL(/summary/i, { timeout: 12000 }); await page.waitForTimeout(300);
  const s = await page.evaluate(() => document.querySelector('main').innerText);
  const gs = (re) => { const m = s.match(re); return m ? Math.round(parseFloat(m[1].replace(/,/g, '')) * 100) : null; };
  Object.assign(r, { cppR: gs(/Employer [CQ]PP contributions(?: \(1\))?\s+([\d,.]+)/), cpp2R: gs(/Employer [CQ]PP2 contributions(?: \(1\))?\s+([\d,.]+)/), eiR: gs(/Employer EI contributions\s+([\d,.]+)/) });
  if (process.env.PDOC_DEBUG) r.text = t.replace(/\n\s*\n/g, '\n').slice(0, 6000);
  return r;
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
    const msg = await page.evaluate(() => [...document.querySelectorAll('main .label-danger')].map((x) => x.innerText.slice(0, 600)).slice(0, 3)).catch(() => null);
    out.push({ ...c, err: String(e).slice(0, 80), msg });
  }
  fs.writeFileSync(outFile, JSON.stringify(out));
  console.log(`${n + 1}/${cases.length}${out.at(-1).err ? ' rejected' : ''}`);
  await page.waitForTimeout(delay);
}
await browser.close();
console.log(`done: ${out.length} cases, ${errs} rejected`);
