# lean-payroll-ca

Canadian payroll deductions, written and checked in Lean 4.

The rules follow CRA publication T4127, "Payroll Deductions Formulas". The
project covers federal tax, provincial and territorial tax, CPP, CPP2 and EI
for salaried employees, pays with a bonus, and commission payments, with any
number of pensionable months. It has every edition from January 2024 to
January 2027. It covers every province and territory except Quebec, which has its own
provincial formulas outside T4127.

The purpose is to be the reference for payroll libraries in other languages
(Ruby, Elixir, Rust, Go and so on). A library is correct when it gives the
same factors as the oracle on the conformance vectors.

## What is checked

1. **For every edition, proved once.** Contributions never pass the annual
   maximum over any sequence of pay cheques. Tax is never negative, in every
   province. These proofs use no yearly amount, so they hold for editions
   that do not exist yet. See `TaxLean/Rules/`.
2. **For each edition, proved again by one shared tactic.** The published
   `R × A − K` formula stays within 50 cents of the statutory tax. Each
   published constant is the exact one rounded to the dollar. The published
   maximums match the ceilings and rates. These hold for the federal table
   and for each province's table. See `TaxLean/Verified.lean`.
3. **Findings about one edition's amounts.** For example, the largest drop
   in computed tax when income rises. See `TaxLean/Editions/*/Findings.lean`.
4. **Agreement with CRA's online calculator (PDOC).** 2,305 recorded PDOC
   results are replayed against the rules, to the cent. See `pdoc/` and
   `TaxLean/Editions/*/Pdoc.lean`.

## Layout

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Edition` record: every amount CRA changes, keyed by effective date |
| `TaxLean/Rules/Deduction.lean` | The calculation. One definition per T4127 factor, named with CRA's symbol |
| `TaxLean/Rules/Bonus.lean` | A pay with a bonus |
| `TaxLean/Rules/Commission.lean` | A commission payment (Form TD1X) |
| `TaxLean/Rules/Annual.lean` | Annual tax as a function of its inputs, shared by the three calculations |
| `TaxLean/Rules/Claims.lean` | Basic personal amounts that fall as income rises, for employees with no TD1 |
| `TaxLean/Rules/Provinces.lean` | What each province adds: `V1`, `V2`, `S`, `K4P`, `K5P` |
| `TaxLean/Verified.lean` | The properties each edition must satisfy, and the tactic that proves them |
| `TaxLean/Editions.lean` | The editions on file, and which one applies on a pay date |
| `amounts/<yyyy-mm>.json` | Each edition's amounts as T4127 prints them: dollars and decimal rates |
| `TaxLean/Editions/Jan2027/` | `Amounts` (generated), `Verified`, `Findings`, `Pdoc` (generated), `Slow` |
| `Oracle.lean` | Command-line program that runs the rules on JSON input |
| `vectors/` | Conformance vectors and amounts as JSON, for other languages |
| `pdoc/<yyyy-mm>/` | Recorded PDOC results |
| `scripts/` | PDOC runner, case generator, test and vector generators |
| `spec/` | The T4127 editions the amounts were taken from: 119th to 124th |

## Build

    lake build          # checks every proof and every PDOC result
    lake build oracle   # builds the oracle only

A full build takes about six minutes. Almost all of that is the `Slow.lean`
files.

## For a library in another language

* `vectors/amounts.json` has every edition's amounts. Money is in cents and
  rates are in basis points. `calculator` holds the settings that T4127 does
  not give (`CalculatorRules` in `TaxLean/Params.lean`); a library needs them
  to match CRA's calculator.
* `vectors/<yyyy-mm>.jsonl` has one case per line: `input`, `expected`
  (every T4127 factor from the verified rules) and `pdoc` (the five amounts
  CRA's calculator returned, plus `fedB` and `provB` for a bonus).
* `vectors/formula-claims.jsonl` has cases with `"formulaClaims": true`: the
  claim amounts `TC` and `TCP` are not given, and come from the T4127
  formulas for an employee with no TD1 (`BPAF`, `BPAMB`, `BPAYT`). PDOC does
  not use those formulas, so these lines have `expected` and no `pdoc`.
* For more cases, run the oracle. It reads one JSON object per line:

      echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle

Use integer arithmetic. The rules round each product of a rate and an
amount to the cent, half up: `roundDiv n d = (2n + d) / (2d)`, with floor
division. The specification to port is `Deduction.lean`, `Bonus.lean` and
`Commission.lean` in `TaxLean/Rules/`.

## Add an edition

1. Copy `amounts/2027-01.json` to a new file, for example
   `amounts/2027-07.json`. Set `name` and `effective`, and enter the amounts
   from T4127 Chapter 8.
2. Run `python3 scripts/gen_amounts.py`. It writes the edition's
   `Amounts.lean`.
3. Copy `Verified.lean` from another edition and change the names. Add the
   edition to `editions` in `TaxLean/Editions.lean`, to `editionByName` in
   `Oracle.lean`, and its files to `TaxLean.lean`.
4. Run `lake build`. If an amount breaks a property, the build fails and
   names the property. This catches most typing errors in a rate table,
   because each `K` must agree with the rates and thresholds.
5. Record PDOC results for it, with year-to-date amounts and for every
   province (see `scripts/README.md`). Then run
   `python3 scripts/gen_pdoc_tests.py` and build again. A failure here means
   the rules, not only the amounts, changed.
6. Run `python3 scripts/export_vectors.py`.

## Add a province rule

All twelve provinces and territories that T4127 covers are in `Province`.
When one gets a new surtax, premium, reduction or credit:

1. Add a case to `ProvRule` in `TaxLean/Params.lean`, and to the matching
   function in `TaxLean/Rules/Provinces.lean`.
2. Add the rule's `kind` to `scripts/gen_amounts.py` and to `ruleJson` in
   `Oracle.lean`.
3. Set the rule in the edition's `amounts/` file, regenerate, and build.

## Limits

* The rounding rules are not in T4127. They were inferred from PDOC results
  and could be wrong for cases that were not sampled.
* PDOC does not treat the CPP and EI tax credits the same way in every
  edition (`Edition.ceilingCredit` and `CalculatorRules`). The settings
  changed in January 2025, July 2025 and January 2026. A new edition needs
  PDOC results with year-to-date amounts, for salary, bonus and commission,
  before its results can be trusted.
* Five PDOC results differ from the rules by one cent and are left out of the
  tests, marked `knownDifference` in `pdoc/`: three in January 2026, where
  a bonus reaches the CPP maximum and PDOC deducts one cent more than it, and
  two for tax on a 2024 bonus.
* One January 2026 amount is fitted to PDOC and differs from the T4127 text:
  Prince Edward Island's fifth threshold (see `amounts/2026-01.json`).
* Factors that are always zero: `F1`, `F2`, `HD`, `K3`, `K3P`, `L`, `LCF`,
  `LCP` and `Y`.
* The basic personal amounts that depend on income (`BPAF`, Manitoba's
  `BPAMB`, Yukon's `BPAYT`, Nova Scotia's until June 2025) follow the T4127 text
  only (`TaxLean/Rules/Claims.lean`). PDOC uses the claim amount typed in
  and does not apply them, so they are not checked against PDOC.
* The take-home proofs in `Slow.lean` cover Ontario and British Columbia
  for some editions only.
* Quebec is not covered.
* Retroactive pay increases are not covered. PDOC spreads them over the pay
  periods they apply to, and no rounding rule tried so far matches its
  results (`pdoc/2027-01/retro1.json`).
