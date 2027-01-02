# Writing a library in another language

Port the rules, then run the cases in `vectors/`. A library passes when its amounts are the same to the cent.

## What to port

Start with `TaxLean/Payroll.lean`, which has the request, the result and the defaults. The formulas are in
`TaxLean/Rules/`; read `Deduction.lean` first. Skip every branch on `e.quirks`. Those copy the government
calculators.

Copy the amounts from `vectors/amounts.json` and skip its `pdoc` settings.

The result must match from `tax` to `netPay`, in the order of [`schema/result.schema.json`](../schema/result.schema.json).
The steps after that are for debugging. [`schema/`](../schema) gives the unit of every field, and the comment at
the top of [`Oracle.lean`](../Oracle.lean) explains the request fields at more length.

For a Quebec employee, `C` and `C2` are QPP, and `provTax` and `provBonus` are Quebec income tax.

The yearly payroll taxes on employers are a separate calculation, in `TaxLean/PayrollTax.lean`. Their amounts are
`payrollTaxes` in `vectors/amounts.json`. T4 slips are in
`TaxLean/T4.lean`, CRA's yearly check of them in `TaxLean/Pier.lean`, and the pension adjustment in
`TaxLean/Pension.lean`. Workers who aren't employees are in
`TaxLean/SelfEmployed.lean`. The RL-1 slip and summary are in `TaxLean/RL1.lean`.

You can refuse `rules`. It only exists to copy the calculators.

## Arithmetic

Use 64-bit integers, never floating point. Round each product of a rate and an amount to the cent, half up:

```text
roundDiv(n, d) = floor((2 × n + d) / (2 × d))      with d > 0
```

Annual taxable income `A` can be negative, so the division must round down and not toward zero:

| Language | Use |
|---|---|
| Ruby | `/` |
| Python | `//` |
| Elixir | `Integer.floor_div` (`div` rounds toward zero) |
| Rust | `div_euclid` (`/` rounds toward zero) |
| Go, C, Java | `/` rounds toward zero, so correct it when the top is negative |

| `n` | `d` | `roundDiv` | Rounding toward zero |
|---:|---:|---:|---:|
| 5 | 10 | 1 | 1 |
| 15 | 10 | 2 | 2 |
| -5 | 10 | 0 | 0 |
| -6 | 10 | -1 | 0 |
| -15 | 10 | -1 | -1 |
| -16 | 10 | -2 | -1 |

Don't round the CPP exemption for a period. Divide the annual exemption by `P` and drop the part under a cent.

Most rates are in basis points. QPIP rates, `WCBRATE` and the rates in `payrollTaxes` are parts per 100,000, the federal abatement is parts per 1,000, and
most `hsf` rates are ten-thousandths of a percent.

## Names

The test cases and the schemas use the guides' symbols, such as `F`, `D1` and `box14`. A library does not show
those to its users.

* Give every public field, method and result a name that says what it is, such as `pension_contributions` for `F`
  and `employment_income` for box 14. Use a symbol only where no plain name exists.
* End the doc comment of each one with its name in the spec, as `Spec: F`. A reader can then find it in the guide
  and in the test cases.
* Keep a field reference in the library's `docs/`. It lists every public name with its name in the spec and the
  schema's description. Write it with a script that reads [`schema/`](../schema), and make the script stop if
  the spec has a field that the library lacks.
* Use the same names in every library, in the case style of its language: `pension_contributions` in Rust and
  Elixir, `pensionContributions` in TypeScript. Take them from a library that exists before you invent one.
* Internal code that ports a rule can keep the guide's symbols, so that it reads against the Lean source.

## Test cases

Each line of a `.jsonl` file is one case, with an `input` and the `expected` result by the published formulas.

Compare every key of `expected`, not the tax alone. Some cases catch a wrong rounding only in another key. At the end
of a part-year band in British Columbia or Manitoba, the tax is the same but `exemption`, `rate` and `taxable` are not.

| File in `vectors/` | Cases |
|---|---|
| `<yyyy-mm>.jsonl` | One edition. `pdoc` is what CRA's calculator returned |
| `quebec-webras.jsonl` | Quebec. `webras` is what Revenu Québec's calculator returned |
| `quebec-rules.jsonl` | Quebec, random: pay that varies, commissions, extra credits and deductions, bonuses at bracket edges and on very low pay |
| `t4127-only.jsonl` | Pay that varies (`option2`), labour-sponsored fund credits, and income on a reserve by T4127's rules |
| `brackets.jsonl` | Income one cent below, at and one cent above every threshold of every table. Income at a threshold is in the higher bracket of T4127's tables and in the lower bracket of Quebec's |
| `formula-claims.jsonl` | Employees with no TD1 (`formulaClaims`), where `TC` and `TCP` come from T4127's formulas |
| `lump-alone.jsonl` | Bonuses and retroactive increases with no regular pay (`LASTI`) |
| `employer.jsonl` | Workers' compensation and the health services fund exemption |
| `payroll-tax.jsonl` | Yearly payroll taxes on employers. `calculator` is what British Columbia's calculator returned |
| `payroll-tax-errors.jsonl` | Payroll tax requests to refuse |
| `pier.jsonl` | T4 slips for CRA's yearly review |
| `pier-errors.jsonl` | T4 slips to refuse |
| `t4.jsonl` | Years of pays, with the T4 and RL-1 slips |
| `t4-errors.jsonl` | Years of pays to refuse |
| `t4-summary.jsonl` | Totals of T4 slips, with the T4 Summary |
| `t4-summary-errors.jsonl` | Totals to refuse |
| `rl1-summary.jsonl` | Employers' years in Quebec, with the RL-1 summary |
| `rl1-summary-errors.jsonl` | RL-1 summaries to refuse |
| `clergy.jsonl` | Clergy residence deductions |
| `clergy-errors.jsonl` | Clergy residence deductions to refuse |
| `pspa.jsonl` | Past service pension adjustments |
| `pspa-errors.jsonl` | Past service pension adjustments to refuse |
| `territorial.jsonl` | Employees' years for the payroll tax of the Northwest Territories and Nunavut |
| `territorial-errors.jsonl` | Those years to refuse |
| `errors.jsonl` | Requests to refuse. Your error messages can differ. Skip a line if your types already rule it out, such as `"I": 1.5` |
| `editions.json` | The edition for pay dates around each change. Refuse a date with `null`; don't use another year's amounts |

Always match `expected`, even where the calculator returned something else. `departures` on those lines names
the [reasons](disagreements.md).

`summary.json` counts the cases in each file. `disagreements.json` counts how often each departure changes a result.

For more cases, run the oracle. It reads one JSON object per line:

```sh
echo '{"edition":"2027-01","province":"BC","P":26,"I":250000}' | .lake/build/bin/oracle
```

## Versions

Pin your library to one `specVersion` and say which in its README. The first number changes when your code has
to change, the second for a new edition, field or kind of case, and the third for anything else.

Each release of a library says what is waiting on a publisher, in a section of that name in its release notes and its
changelog. Copy the list from the release notes of the `specVersion` that you pin, and add what it means for your
users. For example: "No July 2027 edition exists yet, so pay dates from July to December 2027 use the January
amounts." Write "Nothing" if the list is empty.
