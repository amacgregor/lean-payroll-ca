# Recorded PDOC results

Each folder is an edition, and each record is one run of CRA's Payroll Deductions Online Calculator, done with
[`pdoc_run.mjs`](../scripts/README.md#pdoc_runmjs). Amounts are in cents, except in `vectors*.json`, which have dollars as text.

| Record | Meaning | Tests |
|---|---|---|
| `err` | PDOC refused the input | Skipped |
| Empty results | The result page could not be read | Skipped |
| `knownDifference` | Doesn't match, even with PDOC's switches on. See [Not explained](../docs/disagreements.md#not-explained) | Skipped |
| Any other | | Must match to the cent |

## First runs

All in `2027-01/`, for Ontario, salary, pay date January 15, 2027, 12 pensionable months, PDOC version 2026-12-03.

| File | Cases | Contents |
|---|---|---|
| `vectors.json` | 20 | Pay amounts picked by hand, four pay frequencies |
| `vectors2.json` | 22 | Amounts where candidate rounding rules disagree; RRSP, union dues |
| `vectors3.json` | 5 | Year-to-date CPP and EI amounts |
| `stress1.json` | 100 | Random pay, ten pay frequencies, claim amounts, deductions, consistent year-to-date |
| `stress2.json` | 100 | Income on bracket thresholds, inconsistent year-to-date, large claims |
| `stress3.json` | 90 | Earnings one cent below, on, and above the CPP and EI ceilings |

## Later runs

The pay date is January 15, or July 15 for `2025-07/` and `2026-07/`.

| File | Cases | Contents |
|---|---|---|
| `2027-01/bc1.json` | 60 | British Columbia, from `gen_cases.py`. One result page could not be read |
| `2026-01/random1.json` | 45 | Ontario, with random pay, claim amounts, deductions, earnings around the ceilings |
| `2026-01/bc1.json` | 30 | British Columbia, from `gen_cases.py` |
| `2024-01/on1.json` | 40 | Ontario, from `gen_cases.py`. Four result pages could not be read |
| `2024-01/bc1.json` | 30 | British Columbia, from `gen_cases.py` |
| `2024-01/ceilings1.json` | 24 | Earnings one cent below, on, and above the CPP and EI ceilings |
| `2024-01/targeted1.json` | 44 | Ontario and British Columbia: CPP exemption rounding, one-cent tax rounding, and year-to-date credits |
| `2027-01/probe1.json` | 20 | Two cases for each of the ten other provinces and territories |
| `2027-01/provinces1.json` | 300 | 30 cases for each of AB, MB, NB, NL, NS, NT, NU, PE, SK, YT, from `gen_cases.py`. Five result pages could not be read |
| `2026-01/provinces1.json` | 200 | 20 cases for each of the same ten. One result page could not be read |
| `2024-01/provinces1.json` | 200 | 20 cases for each of the same ten |
| `2027-01/alberta1.json` | 12 | Alberta with provincial claim amounts large enough for the supplemental credit (`K5P`) |
| `2026-01/alberta1.json` | 12 | The same for 2026 |
| `2026-07/cliff1.json` | 7 | British Columbia, with pay one cent below and above the income where the prorated reduction stops |
| `2026-07/july1.json` | 115 | July 2026 edition: BC (50, ten of them around the reduction thresholds), NL (20), PE (27, seven above `$142,520`), two for each other province. One result page could not be read |
| `2025-01/jan1.json` | 168 | January 2025 edition, every province, from `gen_cases.py`. Three result pages could not be read |
| `2025-07/jul1.json` | 162 | July 2025 edition, every province, ten with the Alberta supplemental credit. One result page could not be read |
| `2027-01/months1.json` | 42 | Pensionable months from 1 to 11 |
| `2027-01/bonus1.json` | 82 | Pay with a bonus. In ten, the runner typed `F` into the `F3` field by mistake; the records show what it typed |
| `2027-01/commission1.json` | 61 | Commission payments. PDOC refused 28, mostly for zero expenses |
| `2027-01/retro1.json` | 50 | Retroactive pay increases. Two result pages could not be read. Three known differences. The runner made the same mistake in ten, and those records say `F3` |
| `2027-01/retro2.json`, `retro3.json` | 32 | Increases that apply to 60 to 99 pay periods, which magnifies the rounding |
| `2027-01/retro4.json` | 57 | More increases, with year-to-date amounts, Quebec, `F`, annual income near `$5,000`, Yukon at low pay. Four are bonuses. One known difference |
| `2027-01/extras1.json`, `extras2.json` | 82 | Extra tax, prescribed zone, other deductions and credits, alimony, and Ontario dependants, alone and together, for every kind of pay. PDOC refused one |
| `2027-01/transfer1.json` to `transfer6.json` | 186 | Moves between Quebec and another province, both ways, for every kind of pay. PDOC refused four; three result pages could not be read |
| `<every other edition>/transfer*.json` | 155 | The same. Six result pages could not be read. One known difference, in January 2026 |
| `2027-01/earnings1.json`, `earnings2.json` | 135 | Benefits, employer RRSP, vacation pay, tips, income on a reserve, exemptions and pensions, one at a time. PDOC refused 15; one result page could not be read |
| `2027-01/earnings3.json` | 96 | The same in random combinations, for every kind of pay. One result page could not be read |
| `2027-01/earnings4.json`, `earnings5.json` | 26 | Pay near the CPP maximum, with and without income on a reserve. PDOC refused one |
| `<every other edition>/earnings1.json` | 176 | The same in random combinations. PDOC refused 30, for year-to-date amounts above the year's limits |
| `<every other edition>/extras1.json` | 35 | The same, seven for each edition |
| `<every other edition>/retro1.json` | 46 | Retroactive pay increases. One known difference, in July 2025 |
| `2027-01/kinds2.json` | 114 | Bonus and commission, many at the CPP and EI ceilings |
| `2026-01/kinds1.json` | 88 | Bonus, commission and pensionable months. Three known differences |
| `2026-07/kinds1.json` | 18 | Bonus and commission |
| `2025-01/kinds1.json` | 48 | Bonus, commission and pensionable months |
| `2025-07/kinds1.json` | 42 | The same for July 2025 |
| `2024-01/kinds1.json` | 96 | The same for 2024. Two known differences |
| `<every edition>/quebec1.json` | 410 | Quebec, with salary, bonus, commission and pensionable months, from `gen_quebec_cases.py`. Two known differences; two result pages could not be read |
| `<2026-01, 2026-07, 2027-01>/filing1.json` | 17 | Simple cases for `docs/calculator-errors.md`. Two known differences |
| `<every edition>/cent1.json` | 83 | CPP, CPP2, QPP and EI of less than one cent. One result page could not be read |
