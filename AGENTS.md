# Instructions for coding agents

This repository has Canadian payroll rules in Lean 4, and the test cases for libraries in other languages. Read
[CONTRIBUTING.md](CONTRIBUTING.md) for the checks to run before you commit, and [docs/maintaining.md](docs/maintaining.md)
for the files and how to change a rule. To write a library, start with [docs/writing-a-library.md](docs/writing-a-library.md).

## Rules

* The formulas in T4127 and TP-1015.F decide every rule. Never change a rule to match a calculator. Put the calculator's
  behaviour behind a switch in `Quirks`.
* Never script WebRAS or fetch pages from revenuquebec.ca. Ask a person to enter the cases.
* Run one PDOC session at a time, with `scripts/pdoc_run.mjs`, and keep the pause between cases.
* Never edit recorded results in `pdoc/` or `webras/` to make a test pass.
* Never use `sorry` or `native_decide`.
* Use integers for money. Amounts are in cents and most rates are in basis points. [`schema/`](schema) has every unit.

## Generated files

Change the source and run the script:

| Files | Source | Script |
|---|---|---|
| `TaxLean/Editions/*/Amounts.lean` | `amounts/` | `scripts/gen_amounts.py` |
| `TaxLean/Editions/*/Pdoc.lean` | `pdoc/` | `scripts/gen_pdoc_tests.py` |
| `TaxLean/Editions/QuebecWebras.lean` | `webras/` | `scripts/gen_webras_tests.py` |
| `vectors/`, except `errors.jsonl`, `payroll-tax-errors.jsonl` and `pier-errors.jsonl` | The oracle and the recorded results | `scripts/export_vectors.py` |
