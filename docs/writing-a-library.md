# Writing a library in another language

A library is correct when it gives the same amounts as `vectors/`. This page says
what the files are and which Lean files to port.

## The contract

* [`schema/`](../schema) has a JSON Schema for a request, a result and the amounts, with the unit of every
  field. The top of [`Oracle.lean`](../Oracle.lean) explains the request fields in more words.
* `specVersion` is in `vectors/summary.json`, `amounts.json` and `editions.json`. Pin a library to one
  version, and state which one it passes. [Versions](maintaining.md#versions) explains the numbers.
* A library must give the amounts from `tax` to `netPay` in the result schema. The steps after them
  help you find a mistake.
* `rules` is not part of the contract. It copies the government calculators, so a library can refuse it.

## The test vectors

Each line of a `.jsonl` file is one case. `input` is the request, and `expected` is the result
to match, with every step. It follows the published formulas.

* `vectors/amounts.json` has every edition's amounts, by the same `edition` name that requests use.
  A library does not need the settings under `pdoc`, which only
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
* `vectors/editions.json` has the edition for pay dates on both sides of every change. A date in a year with
  no edition has `null`. Refuse it, and never use the amounts of another year.
* `vectors/errors.jsonl` has requests to refuse. The wording of `error` is not part of the contract. A typed
  language can skip a line that its types already rule out, such as `"I": 1.5`.
* `vectors/summary.json` has the number of cases in each file, and
  `vectors/disagreements.json` how often each departure matters.
* For a Quebec employee `C` and `C2` are QPP, and `provTax` and `provBonus` are Quebec
  income tax.

For more cases, run the oracle. It reads one JSON object per line:

```sh
echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle
```

## Arithmetic

Use 64-bit integers and no floating point. The rules round each product of a rate and an amount to the
cent, half up:

```text
roundDiv(n, d) = floor((2 × n + d) / (2 × d))      with d > 0
```

The division must round down, toward negative infinity. `/` in Go, Rust, C and Java and `div` in Elixir round
toward zero, which gives another answer when the top is negative. The top can be negative, because annual taxable
income `A` can be. Use `div_euclid` in Rust and `Integer.floor_div` in Elixir. `/` in Ruby and `//` in Python
already round down.

| `n` | `d` | `roundDiv` | Rounding toward zero |
|---:|---:|---:|---:|
| 5 | 10 | 1 | 1 |
| 15 | 10 | 2 | 2 |
| -5 | 10 | 0 | 0 |
| -6 | 10 | -1 | 0 |
| -15 | 10 | -1 | -1 |
| -16 | 10 | -2 | -1 |

The CPP exemption for a period is not rounded. It is the annual exemption divided by `P`, without the part
under a cent.

Rates have different units, so read each one in `schema/amounts.schema.json`. Most are basis points. QPIP
rates are parts per 100,000, the federal abatement is parts per 1,000, and most `hsf` rates are
ten-thousandths of a percent.

## What to port

Start with `TaxLean/Payroll.lean`. It is the interface, with one request, one result and what each
missing field means. The formulas are in `TaxLean/Rules/`, and `Deduction.lean` is the one to read
first. Skip every branch on `e.quirks`, because those copy the calculators.
