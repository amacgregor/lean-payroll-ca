# Scripts

## `gen_pdoc_tests.py`

Writes `TaxLean/Years/Y<year>/Pdoc.lean` from every file in `pdoc/<year>/`. Run it after you
add or change a results file:

    python3 scripts/gen_pdoc_tests.py && lake build

## `pdoc_run.mjs`

Runs cases through CRA's Payroll Deductions Online Calculator in a headless
browser. No window opens.

    cd scripts && npm install
    node pdoc_run.mjs cases.json out.json 2000 2027

`cases.json` is a list of inputs in integer cents (`P`, `I`, and optionally
`F`, `U1`, `TC`, `TCP`, `PIYTD`, `D`, `D2`, `IEYTD`, `D1`).
The third argument is the pause between cases in milliseconds. The fourth
is the tax year. To add the results to the Lean tests, save `out.json` in
`pdoc/<year>/` under any name that does not start with `vectors`.

## Where the PDOC results came from

Each record in `pdoc/2027/` is one run of CRA's Payroll Deductions Online
Calculator, 2027 edition (version 2026-12-03), Ontario, salary, pay date
2027-01-15, 12 pensionable months. A Playwright-driven browser filled in the form and
read the result page.

| File | Cases | How the inputs were chosen |
|---|---|---|
| `vectors.json` | 20 | Hand-picked pay amounts, four pay frequencies |
| `vectors2.json` | 22 | Amounts where candidate rounding rules disagree; RRSP, union dues |
| `vectors3.json` | 5 | Year-to-date CPP and EI amounts |
| `stress1.json` | 100 | Random: pay, ten pay frequencies, claim amounts, deductions, consistent year-to-date |
| `stress2.json` | 100 | Adversarial: income on bracket thresholds, inconsistent year-to-date, large claims |
| `stress3.json` | 90 | Targeted: earnings one cent below, on, and above the CPP and EI ceilings |

Records with an `err` key are inputs that PDOC refused. One record in
`stress2.json` has empty results because the result page could not be read.
The generator skips both kinds.

`vectors*.json` hold dollar strings. `stress*.json` hold integer cents.

`pdoc/2026/random1.json` holds 45 cases for 2026, run headless with
`pdoc_run.mjs`: random pay, claim amounts, deductions, and earnings on and
around the CPP and EI ceilings.
