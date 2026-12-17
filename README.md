# lean-payroll-ca

Canadian payroll deductions, written as formal rules in [Lean 4](https://lean-lang.org/)
and checked two ways: properties are proved, and results are compared to the cent
with the government's own calculators.

Give it a pay, a province and a date. It returns income tax, CPP or QPP, EI and
QPIP, with every step of the calculation.

## Why

CRA and Revenu Québec publish payroll formulas as documents. They do not publish
a reference implementation, and the documents leave things out, mostly how to
round between steps. Each payroll library has to work that out again.

This project is meant to be that reference. The plan is to write libraries in
Ruby, Elixir, Rust, Go and other languages, and to test each against the results
produced here. None of those libraries exists yet.

## Try it

You need [elan](https://github.com/leanprover/elan), which installs Lean. There
are no other dependencies. `lean-toolchain` pins Lean 4.37.0.

    lake build oracle
    echo '{"edition":"2027-01","province":"ON","P":26,"I":300000}' | .lake/build/bin/oracle

This is $3,000.00 (`I`, in cents) every two weeks (`P`, 26 pays a year) in
Ontario. The answer has these amounts and more than 20 others:

| Field | Cents | |
|---|---:|---|
| `fedTax` | 33486 | Federal income tax |
| `provTax` | 17919 | Ontario income tax |
| `C` | 16476 | CPP |
| `C2` | 0 | Second CPP contribution |
| `EI` | 4920 | EI |
| `netPay` | 227199 | Take-home pay |
| `employerEI` | 6888 | The employer's EI |

Field names are the symbols that CRA uses in its formulas. Every input is
described at the top of [`Oracle.lean`](Oracle.lean).

## What it covers

* **Dates:** pay dates from January 2024, in six editions of CRA's formulas. The
  latest is January 2027.
* **Places:** every province and territory. Quebec includes Quebec income tax, QPP
  and QPIP.
* **Pay:** salary, bonuses, retroactive increases, commissions, pay that varies,
  taxable benefits, pension income and income on a reserve.
* **Situations:** year-to-date maximums, part-year CPP, exemptions from CPP, EI or
  QPIP, and moves between Quebec and another province.
* **Employer amounts:** CPP, QPP, EI, QPIP and Quebec's health services fund.

It does not cover the clergy housing deduction, other provinces' payroll taxes such
as Ontario's Employer Health Tax, or which benefits are taxable.

## How far to trust it

**Proved, for every possible input:**

* CPP, EI and QPIP never pass their yearly maximum, over any sequence of regular
  pays. A bonus cannot push them past it either.
* Tax is never negative.
* CRA's shortcut formula stays within 50 cents a year of the tax that the brackets
  give, before credits. Quebec's stays within a dollar.

**Compared with the official calculators:**

| Calculator | Results that match to the cent | Results that do not |
|---|---:|---:|
| CRA's PDOC | 3,853 | 21 |
| Revenu Québec's WebRAS | 89 cases | 0 |

Of the 21, 14 differ by a cent or two. In the other 7, PDOC appears to leave an
amount out of its own calculation.

**What this does not mean:** the proofs do not show that the rules are the law. They
show that the rules have the properties above. Rounding was worked out from the
calculators' results, so a case unlike those tested could still be off by a
cent. Some rules, such as CRA's method for pay that varies, are in no calculator
and follow the published text only.

[Known differences and limits](docs/known-differences.md) has every case where
the rules, the published formulas and the calculators disagree.

This is not an official product of CRA or Revenu Québec, and it is not tax advice.

## More

* [Writing a library in another language](docs/writing-a-library.md): the test
  vectors and what to port.
* [Maintaining the rules](docs/maintaining.md): the files, what each check covers, and
  how to add a new edition.
* [Scripts](scripts/README.md): running the calculators and generating the tests.

To check every proof and every recorded result, run `lake build`. It takes a few
minutes.
