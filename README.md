# lean-payroll-ca

Canadian payroll deductions, written and checked in Lean 4.

The rules follow CRA publication T4127, "Payroll Deductions Formulas". The
project covers federal tax, provincial and territorial tax, CPP, CPP2 and EI
for salaried employees, pays with a bonus or a retroactive increase, and
commission payments, with any
number of pensionable months. It has every edition from January 2024 to
January 2027, for every province and territory.

For Quebec, the federal side (federal tax, QPP, EI) follows T4127. Quebec
income tax and the employee's QPIP premium follow Revenu Québec's guide
TP-1015.F, "Formulas to Calculate Source Deductions and Contributions".

The purpose is to be the reference for payroll libraries in other languages
(Ruby, Elixir, Rust, Go and so on). A library is correct when it gives the
same factors as the oracle on the conformance vectors.

## What is checked

1. **For every edition, proved once.** Contributions never pass the annual
   maximum over any sequence of pay cheques. Tax is never negative, in every
   province, on regular pay or on a bonus. These proofs use no yearly amount, so they hold for editions
   that do not exist yet. See `TaxLean/Rules/`.
2. **For each edition, proved again by one shared tactic.** The published
   `R × A − K` formula stays within 50 cents of the statutory tax. Each
   published constant is the exact one rounded to the dollar. The published
   maximums match the ceilings and rates. These hold for the federal table
   and for each province's table. See `TaxLean/Verified.lean`. Quebec drops
   the cents of its constants, so its formula is up to a dollar above the
   statutory tax and never below it. See `TaxLean/Editions/QuebecTax.lean`.
3. **Findings about one edition's amounts.** For example, the largest drop
   in computed tax when income rises. See `TaxLean/Editions/*/Findings.lean`.
4. **Agreement with CRA's online calculator (PDOC).** 3,853 recorded PDOC
   results are replayed against the rules, to the cent. See `pdoc/` and
   `TaxLean/Editions/*/Pdoc.lean`.
5. **Agreement with Revenu Québec's worked examples.** The regular-pay and
   retroactive-pay examples in the 2024 to 2027 guides are replayed to the
   cent. See `TaxLean/Editions/QuebecTax.lean`.
6. **Agreement with Revenu Québec's calculator (WebRAS).** 89 results entered
   by hand, for 2026 and 2027, are replayed to the cent: regular pay, bonuses,
   pay that varies, extra credits and deductions, benefits, exemptions, pensions, commissions
   with expenses, and moves to Quebec. See `webras/` and
   `TaxLean/Editions/QuebecWebras.lean`.
7. **Employer amounts.** Employer CPP and EI are checked against PDOC's
   remittance summary. Employer QPIP is checked
   against 11 WebRAS results, and the health services fund rate against 22. See `TaxLean/Rules/Employer.lean`.

## Layout

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Edition` record: every amount CRA changes, keyed by effective date |
| `TaxLean/Rules/Deduction.lean` | The calculation. One definition per T4127 factor, named with CRA's symbol |
| `TaxLean/Rules/Bonus.lean` | A pay with a bonus |
| `TaxLean/Rules/Retro.lean` | A pay with a retroactive increase |
| `TaxLean/Rules/Commission.lean` | A commission payment (Form TD1X) |
| `TaxLean/Rules/Extras.lean` | Deductions and credits from Form TD1 or a tax services office: `HD`, `F1`, `K3`, `K3P`, `LCF`, `LCP`, and Ontario dependants |
| `TaxLean/Rules/Cumulative.lean` | Pay that varies: T4127 Option 2 |
| `TaxLean/Rules/Transfer.lean` | Moves between Quebec and another province |
| `TaxLean/Rules/Exempt.lean` | Employees exempt from CPP, EI or QPIP, and pension income |
| `TaxLean/Rules/Employer.lean` | What the employer pays: EI, QPIP and Quebec's health services fund |
| `TaxLean/Rules/Quebec.lean` | Federal tax, QPP and EI for an employee in Quebec |
| `TaxLean/Rules/QuebecTax.lean` | Quebec income tax and the QPIP premium, with TP-1015.F's symbols |
| `TaxLean/Rules/Annual.lean` | Annual tax as a function of its inputs, shared by the three calculations |
| `TaxLean/Rules/Claims.lean` | Basic personal amounts that fall as income rises, for employees with no TD1 |
| `TaxLean/Rules/Provinces.lean` | What each province adds: `V1`, `V2`, `S`, `K4P`, `K5P` |
| `TaxLean/Verified.lean` | The properties each edition must satisfy, and the tactic that proves them |
| `TaxLean/Editions.lean` | The editions on file, and which one applies on a pay date |
| `amounts/<yyyy-mm>.json` | Each edition's amounts as T4127 prints them: dollars and decimal rates |
| `TaxLean/Editions/Jan2027/` | `Amounts` (generated), `Verified`, `Findings`, `Pdoc` (generated), `Slow` |
| `Oracle.lean` | Command-line program that runs the rules on JSON input |
| `vectors/` | Conformance vectors and amounts as JSON, for other languages |
| `pdoc/<yyyy-mm>/` | Recorded PDOC results |
| `webras/` | Cases entered by hand in Revenu Québec's calculator, and its results. The `rules` columns are from the guide's rounding, before WebRAS's was known |
| `scripts/` | PDOC runner, case generator, test and vector generators |
| `spec/` | The T4127 editions (119th to 124th) and TP-1015.F guides (2024 to 2027) the amounts were taken from |

## Build

    lake build          # checks every proof and every PDOC result
    lake build oracle   # builds the oracle only

A full build takes a few minutes. Most of that is the `Verified.lean` files.

## For a library in another language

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
division. The specification to port is `Deduction.lean`, `Bonus.lean`,
`Retro.lean`, `Commission.lean`, `Extras.lean`, `Exempt.lean` and `Cumulative.lean` in
`TaxLean/Rules/`.

## Add an edition

1. Copy `amounts/2027-01.json` to a new file, for example
   `amounts/2027-07.json`. Set `name` and `effective`, and enter the amounts
   from T4127 Chapter 8.
2. Run `python3 scripts/gen_amounts.py`. It writes the edition's
   `Amounts.lean`.
3. Copy `Verified.lean` from another edition and change the names. Add the
   edition to `editions` in `TaxLean/Editions.lean`, to `editionByName` in
   `Oracle.lean`, and its files to `TaxLean.lean`.
4. Run `lake build`. If an amount breaks a property, the build fails and
   names the property. This catches most typing errors in a rate table,
   because each `K` must agree with the rates and thresholds.
5. Record PDOC results for it, with year-to-date amounts and for every
   province (see `scripts/README.md`). Then run
   `python3 scripts/gen_pdoc_tests.py` and build again. A failure here means
   the rules, not only the amounts, changed.
6. Run `python3 scripts/export_vectors.py`.

## Add a province rule

All twelve provinces and territories that T4127 covers are in `Province`.
When one gets a new surtax, premium, reduction or credit:

1. Add a case to `ProvRule` in `TaxLean/Params.lean`, and to the matching
   function in `TaxLean/Rules/Provinces.lean`.
2. Add the rule's `kind` to `scripts/gen_amounts.py` and to `ruleJson` in
   `Oracle.lean`.
3. Set the rule in the edition's `amounts/` file, regenerate, and build.

## Limits

* T4127 gives the rounding for the pay-period amounts and the exemption. The
  rounding of the steps between was inferred from PDOC results and could be
  wrong for cases that were not sampled.
* PDOC deducts at least one cent when CPP or EI on regular pay is above zero.
  T4127 does not say this; the rules follow PDOC. PDOC does not do it for
  QPP or CPP2.
* PDOC does not treat the CPP and EI tax credits the same way in every
  edition (`Edition.ceilingCredit` and `CalculatorRules`). The settings
  changed in January 2025, July 2025 and January 2026. A new edition needs
  PDOC results with year-to-date amounts, for salary, bonus and commission,
  before its results can be trusted.
* Thirteen PDOC results differ from the rules by a cent (one by two cents) and
  are left out of the tests, marked `knownDifference` in `pdoc/`: three in January 2026, where
  a bonus reaches the CPP maximum and PDOC deducts one cent more than it, and
  four for tax on a bonus (two in 2024, and two Quebec cases in January 2025
  and January 2026), and six for tax on a retroactive increase (five in
  January 2027 and one in July 2025). Seven more are left out because PDOC
  leaves something out of the tax on a bonus or an increase: tips in Quebec (its
  income, up to $292.31 too little tax at a bracket edge), or benefits that only
  Quebec taxes (their QPP credit, up to $8.21 too much). The rules count both.
* One January 2026 amount is fitted to PDOC and differs from the T4127 text:
  Prince Edward Island's fifth threshold (see `amounts/2026-01.json`).
* PDOC has no fields for labour-sponsored fund credits (`LCF`, `LCP`) and does
  not have Option 2, the method for pay that varies. Those rules follow the
  T4127 text only. T4127 does not say how to round Option 2; the rules round
  as in Option 1.
* British Columbia's tax reduction is tested on income before the prescribed
  zone deduction `HD`, as PDOC does. T4127 says to use `A`, which is after it.
* `K3` and `K3P` are amounts of tax credit, as in PDOC. For an amount of
  medical expenses or donations, work out the credit first.
* The rules take the taxable, pensionable and insurable parts of a pay (`I`, `PI`
  and `IE`). They do not decide which benefit belongs in which part: CRA's
  benefits chart does.
* An employee who is exempt from CPP or EI gets no credit for that plan, as in
  PDOC. PDOC has no field for contributions from before an exemption started,
  so an exemption that starts during the year was not checked.
* For income on a reserve that is not pensionable, PDOC still counts it in some
  places where T4127 uses pensionable earnings: CPP2, the room left under the CPP
  maximum for a bonus, the CPP credit on a bonus or an increase, the division of
  `F5` between the pay and the bonus, and the year's CPP for a commission. So
  PDOC can deduct CPP2 that is not due. The rules follow T4127 unless `GROSS` (and
  `PI1` for a commission) is given; with it they follow PDOC. The vectors
  from PDOC have it.
* For benefits that are not in cash but are insurable, PDOC counts the benefit in
  the QPIP credit. TP-1015.F says such a benefit is usually not eligible for QPIP. Give
  `IP` to leave it out.
* For a Quebec commission with form TP-1015.R.13.1-V, Quebec income tax is by
  section 2.2 of TP-1015.F with the form's percentage of the commission. The
  additional QPP that comes off income is also on that part of the commission in
  WebRAS, but on the QPP withheld in the guide. The oracle gives both: `qcTax`
  and `qcTaxGuide`. Two WebRAS results match to the cent.
* WebRAS has no field for income on a reserve. The one result for it was
  entered as another deduction that is not pensionable.
* Not covered: the clergy housing deduction.
* The basic personal amounts that depend on income (`BPAF`, Manitoba's
  `BPAMB`, Yukon's `BPAYT`, Nova Scotia's until June 2025) follow the T4127 text
  only (`TaxLean/Rules/Claims.lean`). PDOC uses the claim amount typed in
  and does not apply them, so they are not checked against PDOC. T4127 does not
  say which income to use for them when a bonus is paid, so the oracle refuses
  `formulaClaims` with a bonus.
* The take-home proofs in `Slow.lean` cover Ontario and British Columbia
  for some editions only.
* How WebRAS rounds (`QuebecTax.Webras`) was inferred from 67 pay results for 2026
  and 2027. WebRAS no longer offers 2024 or 2025, so those years are checked
  against the guides' examples only. The examples round more steps
  (`QuebecTax.regular`) and can differ from WebRAS by a cent.
* For pay that varies, WebRAS and the guide disagree by more than rounding.
  The guide, from 2025, limits the deduction for workers to the year's share so
  far; WebRAS allows the full annual maximum from the first pay. Early in the
  year WebRAS withholds less, by up to about $385 in all for 2027, and the two agree
  in the last period. The oracle gives both: `qcTax` and `qcTaxGuide`.
* TP-1015.F says a QPP or QPIP amount above zero but under one cent is one
  cent. The QPIP rule does this. The QPP rule follows PDOC and WebRAS, which
  round such an amount to zero.
* For an employee who moves between Quebec and another province with the same
  employer, the pension contributions follow T4127 and TP-1015.F, and PDOC agrees.
  PDOC differs from T4127 in three ways, and the rules follow PDOC in the first
  two:
  * Outside Quebec, when the year's pay had reached the YMPE before this pay, the
    credit for contributions stops at the CPP maximum, not at the higher limit
    in `K2R`. See `cppCeilingBase` in `TaxLean/Rules/Deduction.lean`.
  * The tax on a bonus or a retroactive increase does not use `K2R` or `K2RQ`.
  * PDOC compares EI premiums with the full maximum of the present province. T4127
    says the maximum depends on where the first insurable earnings were paid. In
    its 2027 example PDOC stops $105.00 too early. The oracle gives both: `EI` (as
    PDOC) and `EIMoved` (as T4127).
* Quebec income tax after a move to Quebec matches two WebRAS results.
* Employer EI is the employee's rounded premium times 1.4, rounded, as PDOC
  does. Over a year the total can differ by a few cents from the maximum
  employer premium that T4127 prints.
* WebRAS gives an employer QPIP premium of 1.4 times the employee's rounded
  premium. TP-1015.F multiplies the pay by the employer's rate, which can be a
  cent different. The oracle gives both: `employerQPIP` and
  `employerQPIPGuide`. Before 2026 the two rates are not in that proportion, so
  both follow the guide.
* The exemptions from the health services fund for agriculture, forestry and
  fishing are not applied. Payroll taxes of other provinces, such as Ontario's
  Employer Health Tax, are not covered.
* The rules for a retroactive pay increase (`TaxLean/Rules/Retro.lean`) come
  from more than 179 PDOC results, not from T4127, which treats an increase like a
  bonus. PDOC works out the tax on one pay period's share of the increase and
  multiplies by the number of periods.
* For a Yukon employee with a retroactive increase, PDOC works out the
  employment credit (`K4P`) on one pay period's income. T4127 uses annual
  income. If the pay for a period plus its share of the increase is under the
  Canada employment amount, PDOC charges too much Yukon tax: $8.14 too
  much on a $378.15 increase over 9 weekly pays of $763.16. The rules follow PDOC.
* Quebec income tax on a retroactive increase is the same as on a bonus. It
  has not been checked in WebRAS as a separate case.
* For the health services fund rate, WebRAS rounds the payroll in millions (`S`)
  to two decimals before it works out the rate. TP-1015.F does not mention this
  step. The rate can be 0.01% different, and the rules follow WebRAS. The oracle
  gives both: `HSFRATE` and `HSFRATEGuide`. One WebRAS result shows that the
  primary and manufacturing sectors have the same rounding.
