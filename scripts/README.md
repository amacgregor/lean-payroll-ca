# Scripts

Run these from the project folder. Those marked with the oracle need `lake build oracle` first.

| To | Run |
|---|---|
| Change an edition's amounts | `gen_amounts.py` |
| Add PDOC results | `pdoc_run.mjs`, then `gen_pdoc_tests.py` |
| Add WebRAS results | Enter cases by hand, then `gen_webras_tests.py` |
| Update the test vectors | `export_vectors.py` (oracle) |
| Test the command-line program | `test_oracle.py` (oracle) |
| Check the vectors against the schemas | `check_schemas.py` (oracle) |
| Write new cases to try | `gen_cases.py`, `gen_quebec_cases.py`, `gen_webras_cases.py` (oracle) |

`webras_cases.py` and `pdoc_cases.py` are used by the others.

## `gen_pdoc_tests.py`

Writes `TaxLean/Editions/<Edition>/Pdoc.lean` from every file in
`pdoc/<yyyy-mm>/`. Run it after you add or change a results file:

```sh
python3 scripts/gen_pdoc_tests.py && lake build
```

## `gen_amounts.py`

Writes each edition's `Amounts.lean` from `amounts/<yyyy-mm>.json`:

```sh
python3 scripts/gen_amounts.py
```

## `export_vectors.py`

Writes the test vectors and the amounts in `vectors/`, as JSON, for libraries in other
languages. `expected` is by the published rules. The script stops if the oracle, with a
calculator's departures, does not give that calculator's recorded results. It also measures
each departure, for `docs/disagreements.md`.

```sh
lake build oracle && python3 scripts/export_vectors.py
```

## `test_oracle.py`

Tests that the oracle refuses the requests in `vectors/errors.jsonl`, the edition for a date, a set of
known results, and that it answers each line before it reads the next. `errors.jsonl` is written by hand, so add
a line there for each new kind of mistake.

```sh
lake build oracle && python3 scripts/test_oracle.py
```

## `check_schemas.py`

Checks the files in `vectors/` against `schema/`, and that the schema has the same request fields as
the oracle.

```sh
lake build oracle && uv run --no-project --with jsonschema python scripts/check_schemas.py
```

## `gen_cases.py`

Writes random cases for one year and province:

```sh
python3 scripts/gen_cases.py 2027 BC 60 11 > cases.json
```

## `gen_quebec_cases.py`

Writes PDOC cases for Quebec employees, with salary, bonus or commission.

```sh
python3 scripts/gen_quebec_cases.py 2027-01 60 32 15 21 > cases.json
```

## `gen_webras_cases.py`

Writes `webras/cases-<yyyy-mm>.csv`: 20 cases to enter by hand in Revenu
Québec's WebRAS, with the results the rules give. The site does not allow
automated access, so do not script it.

```sh
python3 scripts/gen_webras_cases.py 2027-01
```

It does not replace a file that has results in it.

## `gen_webras_more.py`

Writes `webras/more-1.csv`: 26 more WebRAS cases, for 2024 and 2025, bonuses
later in the year, extra credits and deductions, and pay that varies.

```sh
python3 scripts/gen_webras_more.py
```

## `gen_webras_employer.py`

Writes `webras/cases-2027-01-employer.csv`: 9 WebRAS cases for employer QPIP
and the health services fund.

```sh
python3 scripts/gen_webras_employer.py
```

`webras/cases-2027-01-fund-rate.csv` was made once, to find how WebRAS rounds
the health services fund rate. Its `rules` column has the rates from before that
rounding was known. So does case 6 of the employer file.

## `gen_webras_gaps.py`

Writes `webras/gaps-1.csv`: 12 WebRAS cases for benefits, reserve income,
exemptions, pensions, commissions with expenses, moves to Quebec and the primary
sector's fund rate.

```sh
python3 scripts/gen_webras_gaps.py
```

Each row has its own oracle input, in the form the oracle had then: `request` in
`webras_cases.py` translates it. For cases 10 and 11, the `rules` column is from
before it was known how WebRAS works out the additional QPP on a commission.

## `gen_webras_tests.py`

Writes `TaxLean/Editions/QuebecWebras.lean` from the results in `webras/`:

```sh
python3 scripts/gen_webras_tests.py
```

It and `export_vectors.py` read the results with `webras_cases.py`, which stops
if a row contradicts itself. A row with earlier bonuses needs the QPP and QPP2
that WebRAS reported on them, in the two `WebRAS: earlier …` columns.

## `pdoc_run.mjs`

Runs cases through CRA's Payroll Deductions Online Calculator in a headless
browser. No window opens.

```sh
cd scripts && npm ci
node pdoc_run.mjs cases.json out.json 2000 2027
```

`cases.json` is a list of inputs in integer cents (`P`, `I`, and optionally
`province`, `F`, `U1`, `TC`, `TCP`, `PIYTD`, `D`, `D2`, `IEYTD`, `D1`).
`province` is a two-letter code, `"ON"` by default. The third argument is the pause
between cases in milliseconds. The fourth is the tax year, for a pay date of
January 15, or a full pay date such as `2026-07-15`.

To add the results to the Lean tests, save `out.json` in `pdoc/<yyyy-mm>/` under any name that
does not start with `vectors`.

## `fetch_text.mjs`

Saves the main text of a web page, headless. Use it to keep a local copy of a
T4127 edition in `spec/`, which git ignores. [Sources](../docs/sources.md) has the addresses.

```sh
node fetch_text.mjs <url> ../spec/t4127-2026-07.txt
```

CRA lists earlier editions under "Previous-year T4127 Payroll Deductions
Formulas". With a third argument `links`, the file gets the page's links.

## Where the PDOC results came from

Each record in `pdoc/2027-01/` is one run of CRA's Payroll Deductions Online
Calculator, 2027 edition (version 2026-12-03), Ontario, salary, pay date
2027-01-15, 12 pensionable months. A Playwright-driven browser filled in the form and
read the result page.

| File | Cases | How the inputs were chosen |
|---|---|---|
| `vectors.json` | 20 | Hand-picked pay amounts, four pay frequencies |
| `vectors2.json` | 22 | Amounts where candidate rounding rules disagree; RRSP, union dues |
| `vectors3.json` | 5 | Year-to-date CPP and EI amounts |
| `stress1.json` | 100 | Random pay, ten pay frequencies, claim amounts, deductions, consistent year-to-date |
| `stress2.json` | 100 | Chosen to break the rules, with income on bracket thresholds, inconsistent year-to-date, large claims |
| `stress3.json` | 90 | Earnings one cent below, on, and above the CPP and EI ceilings |

Records with an `err` key are inputs that PDOC refused. One record in
`stress2.json` has empty results because the result page could not be read.
The generator skips both kinds.

`vectors*.json` hold dollar strings. `stress*.json` hold integer cents.

Every other file was run headless with `pdoc_run.mjs`, pay date January 15
(July 15 for `2025-07/` and `2026-07/`):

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
| `2027-01/bonus1.json` | 82 | Pay with a bonus. In ten, a runner fault typed `F` into the `F3` field; the records show what was submitted |
| `2027-01/commission1.json` | 61 | Commission payments. PDOC refused 28, mostly for zero expenses |
| `2027-01/retro1.json` | 50 | Retroactive pay increases. Two result pages could not be read. Three known differences. The same runner fault typed `F` into the `F3` field in ten; those records now say `F3` |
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

A record with a `knownDifference` note does not match, even with PDOC's departures. The
generators skip it.
