# Writing a library in another language

A library is correct when it gives the same amounts as `vectors/`. This page says
what the files are and which Lean files to port. The top of [`Oracle.lean`](../Oracle.lean)
describes the input and output fields.

## The test vectors

Each line of a `.jsonl` file is one case. `input` is the request, and `expected` is the result
to match, with every step. It follows the published formulas.

* `vectors/amounts.json` has every edition's amounts. Money is in cents and
  rates are in basis points. A library does not need the settings under `pdoc`, which only
  matter to copy CRA's calculator.
* `vectors/<yyyy-mm>.jsonl` has the cases for one edition. `pdoc` is what CRA's calculator
  returned.
* `vectors/quebec-webras.jsonl` is the same for Revenu Québec's calculator, with `webras`.
* When the calculator's result is not the expected one, `departures`
  gives the reasons, by their names in [disagreements.md](disagreements.md). Do not change a library to match the
  calculator in those lines.
* `vectors/quebec-rules.jsonl` has random Quebec cases for every edition: pay
  that varies, commissions, extra credits and deductions, with and without a bonus, very
  small bonuses at bracket edges, and bonuses on very low pay.
* `vectors/t4127-only.jsonl` has what PDOC cannot check: pay that
  varies by Option 2 (`"option2": true`), labour-sponsored fund credits, and
  income on a reserve by T4127's rules.
* `vectors/formula-claims.jsonl` has cases with `"formulaClaims": true`: the
  claim amounts `TC` and `TCP` are not given, and come from the T4127
  formulas for an employee with no TD1 (`BPAF`, `BPAMB`, `BPAYT`), for salary
  and commission.
* The last three have `expected` only, because no calculator was asked.
* `vectors/summary.json` has the number of cases in each file, and
  `vectors/disagreements.json` how often each departure matters.
* For a Quebec employee `C` and `C2` are QPP, and `provTax` and `provBonus` are Quebec
  income tax.

For more cases, run the oracle. It reads one JSON object per line:

```sh
echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle
```

## Arithmetic

Use integer arithmetic. The rules round each product of a rate and an
amount to the cent, half up: `roundDiv n d = (2n + d) / (2d)`, with floor
division.

## What to port

Start with `TaxLean/Payroll.lean`. It is the interface, with one request, one result and what each
missing field means. The formulas are in `TaxLean/Rules/`, and `Deduction.lean` is the one to read
first. Skip every branch on `e.quirks`, because those copy the calculators.
