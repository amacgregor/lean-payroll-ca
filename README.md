# lean-payroll-ca

[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)
[![Lean 4.37.0](https://img.shields.io/badge/Lean-4.37.0-blue.svg)](lean-toolchain)

Canadian payroll deductions as formal rules in [Lean 4](https://lean-lang.org/).

Give it a pay, a province and a date. It returns income tax, CPP or QPP, EI and
QPIP, with every step of the calculation. It covers every province and territory,
for pay dates from January 2024.

The rules follow the formulas that CRA and Revenu Québec publish. Lean proves
properties of them, such as that CPP never passes its yearly maximum. Scripts then
compare the results to the cent with the two agencies' own calculators.

## Why

CRA and Revenu Québec publish payroll formulas as documents, with no reference
implementation. The documents leave some rounding open, and the official
calculators do not always follow them. Every payroll library has to work that out
again.

This project is meant to be the reference. Libraries in Ruby, Elixir, Rust, Go and
other languages are planned, each tested against the results produced here. None of
them exists yet.

## Quick start

Install [elan](https://github.com/leanprover/elan), the Lean version manager. The
project has no other dependencies. From the project folder, build the command-line
program and give it a pay as JSON:

```sh
lake build oracle
echo '{"edition":"2027-01","province":"ON","P":26,"I":300000}' | .lake/build/bin/oracle
```

This is $3,000.00 every two weeks in Ontario. `I` is the pay in cents, and `P` is the
number of pays in a year. The answer includes:

| Field | Cents | Meaning |
|---|---:|---|
| `fedTax` | 33486 | Federal income tax |
| `provTax` | 17919 | Ontario income tax |
| `C` | 16476 | CPP |
| `C2` | 0 | Second CPP contribution |
| `EI` | 4920 | EI |
| `netPay` | 227199 | Take-home pay |
| `employerEI` | 6888 | The employer's EI |

Other kinds of pay use the same request with more fields:

| Add | To get |
|---|---|
| `"B":100000` | A $1,000.00 bonus with the pay |
| `"province":"QC"` | Quebec income tax, QPP and QPIP |
| `"rules":"pdoc"` | What CRA's calculator gives, where it departs from the formulas |

Field names are the symbols in CRA's formulas. The top of
[`Oracle.lean`](Oracle.lean) describes every field, and [`schema/`](schema) has them as JSON Schemas.

## Coverage

| | |
|---|---|
| Pay | Salary, bonuses, retroactive increases, commissions, pay that varies, taxable benefits, pension income, income on a reserve |
| Situations | Year-to-date maximums, part-year CPP, exemptions from CPP, EI or QPIP, moves between Quebec and another province |
| Employer | CPP, QPP, EI, QPIP, Quebec's health services fund |

It does not cover the clergy housing deduction or the payroll taxes of other
provinces, such as Ontario's Employer Health Tax. It does not decide which
benefits are taxable. [Limits](docs/known-differences.md) has the full list.

## How far to trust it

Lean proves these for every possible input:

* CPP, EI and QPIP never pass their yearly maximum, over any sequence of regular
  pays. A bonus cannot push them past it either.
* Tax is never negative.
* CRA's shortcut formula stays within 50 cents a year of the tax that the brackets
  give, before credits. Quebec's stays within a dollar.

The proofs do not show that the rules are the law. For that, the results are
compared with CRA's calculator (PDOC) and Revenu Québec's (WebRAS):

| Calculator | Recorded results | Match the published rules | Match with its departures copied |
|---|---:|---:|---:|
| PDOC | 3,868 | 2,839 | 3,868 |
| WebRAS | 89 | 47 | 89 |

The middle column is low because most cases were chosen to find disagreements. The
calculators depart from the published formulas in 20 known ways, and
[one page](docs/disagreements.md) describes them all. Ten look like mistakes
and are [ready to report](docs/calculator-errors.md).

Another 23 PDOC results match neither column, and no test uses them. Fifteen are off by a
cent or two. In the other eight, PDOC seems to leave an amount out of its own
calculation.

Some rounding was settled with the calculators' results, so a case unlike those
tested could be off by a cent. No calculator has CRA's method for pay that varies,
so those rules rest on the published text.

## Documentation

* [Writing a library in another language](docs/writing-a-library.md)
* [Where the calculators disagree with the formulas](docs/disagreements.md)
* [Calculator errors to report](docs/calculator-errors.md)
* [Limits](docs/known-differences.md)
* [Maintaining the rules and adding an edition](docs/maintaining.md)
* [Scripts](scripts/README.md)
* [Sources](docs/sources.md)
* [Contributing](CONTRIBUTING.md)

To check every proof and replay every recorded result, run `lake build`. It takes a
few minutes.

## Licence

The code and documentation are under the [MIT licence](LICENSE). The published
guides belong to CRA and Revenu Québec and are not included. [Sources](docs/sources.md) lists them.

This is not an official product of CRA or Revenu Québec, and it is not tax advice.
