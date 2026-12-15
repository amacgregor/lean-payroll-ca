# lean-payroll-ca

Canadian payroll deductions, written and checked in Lean 4.

The rules follow CRA publication T4127, "Payroll Deductions Formulas". The
project covers federal tax, Ontario and British Columbia tax, CPP, CPP2 and
EI for salaried employees, for the January 2024, 2026 and 2027 editions.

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
4. **Agreement with CRA's online calculator (PDOC).** 566 recorded PDOC
   results are replayed against the rules, to the cent. See `pdoc/` and
   `TaxLean/Editions/*/Pdoc.lean`.

## Layout

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Edition` record: every amount CRA changes, keyed by effective date |
| `TaxLean/Rules/Deduction.lean` | The calculation. One definition per T4127 factor, named with CRA's symbol |
| `TaxLean/Rules/Provinces.lean` | What each province adds to `T4`: `V1`, `V2`, `S` |
| `TaxLean/Verified.lean` | The properties each edition must satisfy, and the tactic that proves them |
| `TaxLean/Editions.lean` | The editions on file, and which one applies on a pay date |
| `TaxLean/Editions/Jan2027/` | `Amounts`, `Verified`, `Findings`, `Pdoc` (generated), `Slow` |
| `Oracle.lean` | Command-line program that runs the rules on JSON input |
| `vectors/` | Conformance vectors and amounts as JSON, for other languages |
| `pdoc/<yyyy-mm>/` | Recorded PDOC results |
| `scripts/` | PDOC runner, case generator, test and vector generators |
| `spec/` | The T4127 text the 2026 and 2027 amounts were taken from |

## Build

    lake build          # checks every proof and every PDOC result
    lake build oracle   # builds the oracle only

A full build takes about six minutes. Almost all of that is the `Slow.lean`
files.

## For a library in another language

* `vectors/amounts.json` has every edition's amounts. Money is in cents and
  rates are in basis points.
* `vectors/<yyyy-mm>.jsonl` has one case per line: `input`, `expected`
  (every T4127 factor from the verified rules) and `pdoc` (the five amounts
  CRA's calculator returned).
* For more cases, run the oracle. It reads one JSON object per line:

      echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle

Use integer arithmetic. The rules round each product of a rate and an
amount to the cent, half up: `roundDiv n d = (2n + d) / (2d)`, with floor
division. `TaxLean/Rules/Deduction.lean` is the specification to port.

## Add an edition

1. Copy `TaxLean/Editions/Jan2027/` to a new folder, for example `Jul2027/`.
   Rename `jan2027`, set `effective`, and enter the amounts from T4127
   Chapter 8.
2. Add it to `editions` in `TaxLean/Editions.lean`, to `editionByName` in
   `Oracle.lean`, and its files to `TaxLean.lean`.
3. Run `lake build`. If an amount breaks a property, the build fails and
   names the property.
4. Record PDOC results for it (see `scripts/README.md`), then run
   `python3 scripts/gen_pdoc_tests.py` and build again. A failure here means
   the rules, not only the amounts, changed.
5. Run `python3 scripts/export_vectors.py`.

## Add a province

1. Add the province to `Province` and a field for it to `Edition` in
   `TaxLean/Params.lean`.
2. If it has a surtax, premium or reduction of its own, add a case to
   `ProvRule` and to `V1`, `V2` and `S` in `TaxLean/Rules/Provinces.lean`.
3. Enter its table and amounts in each edition's `Amounts.lean`.
4. Record PDOC results for it and build.

British Columbia was added this way. The shared rules did not change.

## Limits

* The rounding rules are not in T4127. They were inferred from PDOC results
  and could be wrong for cases that were not sampled.
* PDOC does not treat the CPP and EI tax credits the same way in every
  edition (`Edition.ceilingCredit`). A new edition needs PDOC results with
  year-to-date amounts before its results can be trusted.
* Editions on file: January 2024, 2026 and 2027. No 2025. British Columbia
  changed its lowest rate during 2026; that later edition is not on file.
* The 2024 amounts were not taken from the T4127 text.
  PDOC results test them, but only for the amounts those cases reach.
* The 2026 minimum basic personal amount and the 2026 British Columbia
  reduction thresholds are not confirmed against a CRA source.
* Factors that are always zero: `F1`, `F2`, `HD`, `K3`, `K3P`, `L`, `LCF`,
  `LCP`, `Y`, and the bonus factors.
* No commission pay, bonuses, Quebec, or pensionable months other than 12.
