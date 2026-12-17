# Writing a library in another language

A library is correct when it gives the same amounts as `vectors/`. This page says
what the files are and which Lean files to port. The input and output fields
are described at the top of `Oracle.lean`.

* `expected` is the result to match. It follows the published formulas.
* `vectors/amounts.json` has every edition's amounts. Money is in cents and
  rates are in basis points. `pdoc` holds settings that only matter to copy CRA's
  calculator; a library does not need them.
* `vectors/<yyyy-mm>.jsonl` has one case per line: `input`, `expected`
  (with every step) and `pdoc`, what CRA's calculator returned.
* `vectors/quebec-webras.jsonl` is the same for Revenu Québec's calculator, with `webras`.
* When the calculator's result is not the expected one, the line has `departures`: the reasons, by
  their names in [disagreements.md](disagreements.md). Do not change a library to match the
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
* The last three have `expected` only: no calculator was asked.
* `vectors/summary.json` has the number of cases in each file, and
  `vectors/disagreements.json` how often each departure matters.
* For a Quebec employee `C` and `C2` are QPP, and `provTax` and `provBonus` are Quebec
  income tax.
* For more cases, run the oracle. It reads one JSON object per line:

      echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle

Use integer arithmetic. The rules round each product of a rate and an
amount to the cent, half up: `roundDiv n d = (2n + d) / (2d)`, with floor
division.

Port `TaxLean/Payroll.lean` for the interface: one request, one result, and what each
missing field means. The formulas are in `TaxLean/Rules/`; start with `Deduction.lean`. Skip
every branch on `e.quirks`: those copy the calculators.
