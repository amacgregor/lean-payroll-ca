# Writing a library in another language

A library is correct when it gives the same amounts as `vectors/`. This page says
what the files are and which Lean files to port. The input and output fields
are described at the top of `Oracle.lean`.

* `vectors/amounts.json` has every edition's amounts. Money is in cents and
  rates are in basis points. `calculator` holds the settings that T4127 does
  not give (`CalculatorRules` in `TaxLean/Params.lean`); a library needs them
  to match CRA's calculator.
* `vectors/<yyyy-mm>.jsonl` has one case per line: `input`, `expected`
  (every T4127 factor from the verified rules) and `pdoc` (the five amounts
  CRA's calculator returned, plus `fedB` and `provB` for a bonus or a
  retroactive increase).
* `vectors/quebec-webras.jsonl` has the results from Revenu Québec's
  calculator: `input`, `expected`, and `webras`, the amounts WebRAS returned.
  Pay that varies takes two lines, one for QPP and QPIP and one for the tax.
* `vectors/quebec-rules.jsonl` has random Quebec cases for every edition: pay
  that varies, extra credits and deductions, with and without a bonus, very
  small bonuses at bracket edges, and bonuses on very low pay.
  These have `expected` and no calculator result.
* In both, `qcTax` and `qcBonus` are the results to match. `qcTaxGuide` and
  `qcBonusGuide` follow the TP-1015.F text and can differ.
* For a Quebec employee, withhold `QPP` and `QPP2`. `C` and `C2` are what CRA's
  calculator shows for QPP. With a bonus they can be a cent different, and
  they are zero when the regular pay is under the exemption, where WebRAS
  takes QPP on the total.
* `vectors/summary.json` has the number of cases in each file and the
  calculator they were checked against. In a checked file, only the amounts in
  `pdoc` or `webras` were compared with the calculator. The other factors in
  `expected` come from the rules.
* `vectors/t4127-only.jsonl` has cases that no calculator can check: pay that
  varies by Option 2 (`"option2": true`), labour-sponsored fund credits, and
  income on a reserve by T4127's rules.
* `vectors/formula-claims.jsonl` has cases with `"formulaClaims": true`: the
  claim amounts `TC` and `TCP` are not given, and come from the T4127
  formulas for an employee with no TD1 (`BPAF`, `BPAMB`, `BPAYT`), for salary
  and commission. PDOC does
  not use those formulas, so these lines have `expected` and no `pdoc`.
* For more cases, run the oracle. It reads one JSON object per line:

      echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle

Use integer arithmetic. The rules round each product of a rate and an
amount to the cent, half up: `roundDiv n d = (2n + d) / (2d)`, with floor
division. The specification to port is all of `TaxLean/Rules/`.
Start with `Deduction.lean`.
