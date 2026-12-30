# Contributing

The published formulas decide every rule. When CRA's or Revenu Québec's calculator gives another amount, we
[record the difference](docs/maintaining.md#when-a-calculator-disagrees) and keep the rule.

To change a rule, quote the passage in T4127 or TP-1015.F, with the edition and the chapter or section.

## Reporting a wrong amount

Open an issue with the request as JSON, the result you got, the result you expected, and its source. Don't post a
real person's pay. Change the amounts first.

## Before you open a pull request

```sh
python3 scripts/check_amounts.py
python3 scripts/check_pdoc.py
python3 scripts/gen_amounts.py
python3 scripts/gen_pdoc_tests.py
python3 scripts/gen_webras_tests.py
python3 scripts/gen_slow_periods.py
lake build TaxLean oracle
lake env lean scripts/lint_defaults.lean
python3 scripts/export_vectors.py
python3 scripts/test_oracle.py
python3 scripts/readiness.py --check
uv run --no-project --with jsonschema python scripts/check_schemas.py
```

Commit the generated files. CI fails if one is out of date, if a proof uses `sorry` or `native_decide`, or if a Lean file
lists editions by name instead of using `editions`.

## Running the calculators

Run one PDOC session at a time with `scripts/pdoc_run.mjs`, and keep the pause between cases. Never script
WebRAS. Revenu Québec doesn't allow it, so enter those cases by hand.
