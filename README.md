# Canadian payroll deductions in Lean 4

[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/amacgregor/lean-payroll-ca/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/amacgregor/lean-payroll-ca/actions/workflows/ci.yml)

Calculates federal and provincial income tax, CPP, QPP, EI and QPIP for every province and territory, for
pay dates from 2024 to 2027. The rules are written in [Lean 4](https://lean-lang.org/), which also proves
properties of them, such as that tax is never negative.

The rules are the formulas in CRA's T4127 and Revenu Québec's TP-1015.F. Neither agency publishes code for
them, the documents leave some rounding open, and the official calculators sometimes give a different answer.

This repository is the reference for payroll libraries in Ruby, Elixir, Rust, Go and other languages. Two are
public: [payroll-ca-rs](https://github.com/amacgregor/payroll-ca-rs) for Rust and
[payroll-ca-ex](https://github.com/amacgregor/payroll-ca-ex) for Elixir. The others aren't written yet.

## Quick start

Install [elan](https://github.com/leanprover/elan), then run this from the project folder:

```sh
lake build oracle
echo '{"edition":"2027-01","province":"ON","P":26,"I":300000}' | .lake/build/bin/oracle
```

That is $3,000.00 (`I`, in cents) paid 26 times a year (`P`) in Ontario. The result includes:

| Field | Cents | Meaning |
|---|---:|---|
| `fedTax` | 33486 | Federal income tax |
| `provTax` | 17919 | Ontario income tax |
| `C` | 16476 | CPP |
| `C2` | 0 | Second CPP contribution |
| `EI` | 4920 | EI |
| `netPay` | 227199 | Take-home pay |
| `employerEI` | 6888 | The employer's EI |

Add fields for other kinds of pay:

| Add | To get |
|---|---|
| `"B":100000` | A $1,000.00 bonus with the pay |
| `"I":0,"B":100000,"LASTI":300000` | A bonus with no regular pay, when the last regular pay was $3,000.00 |
| `"WCBRATE":1300` | The workers' compensation premium at $1.30 for each $100 |
| `"province":"QC"` | Quebec income tax, QPP and QPIP |
| `"rules":"pdoc"` | The answer CRA's calculator gives |

Fields are named after the symbols in CRA's formulas. [`schema/`](schema) defines them all.

For the yearly payroll tax on an employer, such as Ontario's Employer Health Tax:

```sh
echo '{"year":2027,"province":"ON","payroll":180000000}' | .lake/build/bin/oracle payroll-tax
```

On a payroll of $1,800,000.00 the `tax` is 1560000, or $15,600.00.

For T4 slips, give the year's pays with what was withheld from each:

```sh
echo '{"year":2027,"P":12,"pays":[
  {"province":"ON","I":500000,"fedTax":52000,"provTax":28000,"C":27073,"EI":8200},
  {"province":"BC","I":500000,"fedTax":52000,"provTax":21000,"C":27073,"EI":8200}]}' | tr -d '\n' | .lake/build/bin/oracle t4
```

You get one slip for each province, and the check that CRA makes of CPP and EI each year (PIER). In the check, `shortC` is
how much CPP is missing, and `owed` is the employee's and employer's shares of everything missing. To check a slip you
already have, use `oracle pier`.

For the employer's T4 Summary, give the totals of the slips to `oracle t4-summary`.

With pays in Quebec you also get the RL-1 slip, as `rl1`. For the employer's RL-1 summary, give the totals of the slips to
`oracle rl1-summary`.

`oracle clergy` works out the clergy residence deduction, and `oracle pspa` the past service pension adjustment of a defined
benefit plan.

## Coverage

| | |
|---|---|
| Pay | Salary, bonuses, retroactive increases, commissions, pay that varies, taxable benefits, pension income, income on a reserve |
| Situations | Year-to-date maximums, part-year CPP, exemptions from CPP, EI or QPIP, moves between Quebec and another province |
| Territories | The 2% payroll tax that employees in the Northwest Territories and Nunavut pay |
| Year-end | T4 slips from a year of pays, with the pension adjustment, the T4 Summary, RL-1 slips and the RL-1 summary, and CRA's review of their CPP and EI (PIER) |
| Other | The clergy residence deduction and past service pension adjustments |
| Employer | CPP, QPP, EI, QPIP, Quebec's health services fund, workers' compensation premiums, and the yearly payroll taxes of Ontario, British Columbia, Manitoba, and Newfoundland and Labrador |

You decide which benefits are taxable, and you supply the
workers' compensation rate. See [Limits](docs/known-differences.md).

## Checks

Lean proves the claims below. [`TaxLean/Claims.lean`](TaxLean/Claims.lean) states each one in Lean, and the build fails
if a theorem stops proving it.

* For every request that `calculate` accepts, CPP or QPP, CPP2 or QPP2, EI and QPIP stay within their yearly maximums.
  If the amount so far this year is already past a maximum, the pay adds nothing to it. Over a year of pays of any
  kind, the total stays within the maximum. For EI, this leaves out employees who moved to or from Quebec during the
  year. See `contributions_capped` and `contributions_capped_year`.
* For every request that `calculate` accepts, income tax is never negative. This covers the tax on the pay and on a
  lump sum, and the federal and provincial parts. See `income_tax_nonneg`.
* CPP, CPP2 and EI that were right on every pay are short on the T4 slip by at most half a cent for each pay, and half
  a cent more. For CPP, this is with no more pays than the year's pay periods. It is for an employee with no QPP in
  the year, and for EI, one who didn't move to or from Quebec. It is proved on the rules for regular pay. See
  `year_end_short`.
* Before credits, CRA's shortcut formula is within 50 cents a year of the tax from the brackets, and Quebec's is within
  a dollar. Rounding to the cent adds up to half a cent. See `shortcut_close`.

A proof can't show that an amount or a formula was copied correctly from the document. For the amounts, a script reads
T4127 and TP-1015.F, and a [check](docs/maintaining.md#what-the-build-checks) compares ours with every place that prints
them. For the formulas, we ran the same pays through CRA's calculator (PDOC) and Revenu Québec's (WebRAS) and compared every
amount to the cent:

| Calculator | Pays compared | Same as the published formulas | Same after copying the calculator's differences |
|---|---:|---:|---:|
| PDOC | 3,868 | 2,839 | 3,868 |
| WebRAS | 93 | 50 | 93 |

British Columbia's employer health tax calculator gave the same tax as our rules in all 35 cases we tried. We
found no calculator for the other three provinces' payroll taxes, or for the territories' tax.

We picked most of the PDOC and WebRAS pays to make the calculators disagree with the formulas, so don't read the
table as an error rate. We found [20 differences](docs/disagreements.md), and
[some look like calculator bugs](docs/calculator-errors.md). We have reported nine of them to CRA and one to Revenu Québec.

We left out 23 more PDOC results that we can't explain. Fifteen are off by a cent or two. In the other eight,
PDOC seems to drop an amount from its own calculation.

Where the documents don't say how to round, we followed the calculators, so an unusual pay could be off
by a cent. Neither calculator has CRA's method for pay that varies, so only the document backs those rules.

`lake build` checks every proof and replays every recorded result in a few minutes.

## Documentation

* [Writing a library in another language](docs/writing-a-library.md)
* [Where the calculators disagree with the formulas](docs/disagreements.md)
* [Calculator errors to report](docs/calculator-errors.md)
* [Limits](docs/known-differences.md)
* [Maintaining the rules and adding an edition](docs/maintaining.md)
* [Scripts](scripts/README.md)
* [Sources](docs/sources.md)
* [Contributing](CONTRIBUTING.md)

## Licence

[MIT](LICENSE). The guides belong to CRA and Revenu Québec and [aren't included](docs/sources.md).

This is not an official product of CRA or Revenu Québec, and it is not tax advice.
