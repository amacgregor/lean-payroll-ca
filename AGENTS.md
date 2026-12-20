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
* A library gives every public field a descriptive name, and keeps its name in the spec in the doc comment and in a
  field reference. [docs/writing-a-library.md](docs/writing-a-library.md#names) has the rule.
* Every release, of this repository and of a library, has a "Waiting on a publisher" section in its notes. It lists the
  rules that no government has published yet and what happens until then. [docs/maintaining.md](docs/maintaining.md#versions)
  has what to write.
* Use integers for money. Amounts are in cents and most rates are in basis points. [`schema/`](schema) has every unit.

## Readiness gate

[`docs/readiness.json`](docs/readiness.json) is the source of truth for section completion.

* Before proposing or starting a new domain or roadmap item, run `python3 scripts/readiness.py` and `python3 scripts/readiness.py --gate`.
* Do **not** move to a new domain while `activeDomain` has `open` items, unless the user explicitly approves marking each remaining item `deferred` or `out-of-scope` in `docs/readiness.json`.
* Update `docs/readiness.json` whenever you close a gap or discover a new one, and include the readiness score and remaining `open` count in every release or handoff summary.

## Generated files

Change the source and run the script:

| Files | Source | Script |
|---|---|---|
| `TaxLean/Editions/*/Amounts.lean` | `amounts/` | `scripts/gen_amounts.py` |
| `printed/` | The documents in `spec/` | `scripts/parse_sources.py` |
| `TaxLean/Editions/*/Pdoc.lean` | `pdoc/` | `scripts/gen_pdoc_tests.py` |
| `TaxLean/Editions/QuebecWebras.lean` | `webras/` | `scripts/gen_webras_tests.py` |
| `TaxLean/Editions/Jan2027/Slow{Weekly,SemiMonthly,Monthly}.lean` | `TaxLean/Editions/Jan2027/Slow.lean` | `scripts/gen_slow_periods.py` |
| `vectors/`, except `errors.jsonl` and `*-errors.jsonl` | The oracle and the recorded results | `scripts/export_vectors.py` |
