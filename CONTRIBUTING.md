# Contributing

[Maintaining the rules](docs/maintaining.md) explains the files, and how to add an edition or a province rule.

## What decides a rule

The published formulas do. If CRA's or Revenu Québec's calculator gives another result, the rule does
not change. The calculator's behaviour goes behind a switch in `Quirks`, and
[disagreements.md](docs/disagreements.md) describes it. A result that looks like a calculator error also goes in
[calculator-errors.md](docs/calculator-errors.md).

A pull request that changes a rule needs the passage in T4127 or TP-1015.F that supports it, with the edition and the
chapter or section.

## Reporting a wrong amount

Open an issue with the request as JSON, the result you got, the result you expected, and where the expected one
comes from. Change the amounts if they come from a real person's pay.

## Before you open a pull request

```sh
python3 scripts/gen_amounts.py
python3 scripts/gen_pdoc_tests.py
python3 scripts/gen_webras_tests.py
lake build TaxLean oracle
python3 scripts/export_vectors.py
python3 scripts/test_oracle.py
uv run --no-project --with jsonschema python scripts/check_schemas.py
```

Commit the generated files with your change. CI runs the same checks and fails if a generated file is
out of date. Proofs must not use `sorry` or `native_decide`.

## Calculators

`scripts/pdoc_run.mjs` runs CRA's calculator. Keep the pause between cases, and run one session at a time. Do not
script Revenu Québec's WebRAS, because the site does not allow automated access. Enter those cases by hand.
