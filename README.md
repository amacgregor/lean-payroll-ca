# lean-payroll-ca

Canadian payroll deductions, written and checked in Lean 4.

The rules follow CRA publication T4127, "Payroll Deductions Formulas". The
project covers federal tax, Ontario tax, CPP, CPP2 and EI for salaried
employees, for 2026 and 2027.

## What is checked

1. **For every year, proved once.** Contributions never pass the annual
   maximum over any sequence of pay cheques. Tax is never negative. These
   proofs use no yearly amount, so they hold for years that do not exist yet.
   See `TaxLean/Rules/`.
2. **For each year, proved again by one shared tactic.** The published
   `R × A − K` formula stays within 50 cents of the statutory tax. Each
   published constant is the exact one rounded to the dollar. The published
   maximums match the ceilings and rates. See `TaxLean/Verified.lean`.
3. **Findings about one year's amounts.** For example, the largest drop in
   computed tax when income rises. See `TaxLean/Years/Y*/Findings.lean`.
4. **Agreement with CRA's online calculator (PDOC).** Recorded PDOC results
   are replayed against the rules, to the cent. See `pdoc/` and
   `TaxLean/Years/Y*/Pdoc.lean`.

## Layout

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Year` record: every amount CRA changes yearly |
| `TaxLean/Rules/` | The formulas, for any `Year`. No yearly dollar amounts |
| `TaxLean/Verified.lean` | The properties each year must satisfy, and the tactic that proves them |
| `TaxLean/Years/Y2027/` | `Amounts`, `Verified`, `Findings`, `Pdoc` (generated), `Slow` |
| `pdoc/<year>/` | Recorded PDOC results |
| `scripts/` | PDOC runner and test generator |
| `spec/` | The T4127 text the amounts were taken from |

## Build

    lake build

A full build takes about five minutes. Almost all of that is the two
`Slow.lean` files.

## Add a year

1. Copy `TaxLean/Years/Y2027/Amounts.lean` to `TaxLean/Years/Y2028/Amounts.lean`.
   Rename `y2027` to `y2028` and enter the amounts from T4127 Chapter 8.
2. Copy `Verified.lean` and `Slow.lean` the same way and change the year.
3. Add the new files to `TaxLean.lean`.
4. Run `lake build`. If an amount breaks a property, the build fails and
   names the property.
5. Record PDOC results for the year (see `scripts/README.md`), then run
   `python3 scripts/gen_pdoc_tests.py` and build again. A failure here means
   the rules, not only the amounts, changed.

## Limits

* The rounding rules are not in T4127. They were inferred from PDOC results
  and could be wrong for cases that were not sampled.
* Only Ontario. Other provinces need their own rule modules, not only tables.
* No commission pay, bonuses, Quebec, or pensionable months other than 12.
* The 2026 minimum basic personal amount is not confirmed against a CRA source.
