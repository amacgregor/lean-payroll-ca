# Known differences and limits

What the rules do not cover, and where CRA, Revenu Québec and their own calculators
disagree. PDOC is CRA's Payroll Deductions Online Calculator. WebRAS is Revenu
Québec's calculator. T4127 and TP-1015.F are the published formulas.

## Not covered

* The clergy housing deduction.
* The exemptions from the health services fund for agriculture, forestry and
  fishing are not applied. Payroll taxes of other provinces, such as Ontario's
  Employer Health Tax, are not covered.
* The rules take the taxable, pensionable and insurable parts of a pay (`I`, `PI`
  and `IE`). They do not decide which benefit belongs in which part: CRA's
  benefits chart does.

## Rules that no calculator checks

* PDOC has no fields for labour-sponsored fund credits (`LCF`, `LCP`) and does
  not have Option 2, the method for pay that varies. Those rules follow the
  T4127 text only. T4127 does not say how to round Option 2; the rules round
  as in Option 1.
* The basic personal amounts that depend on income (`BPAF`, Manitoba's
  `BPAMB`, Yukon's `BPAYT`, Nova Scotia's until June 2025) follow the T4127 text
  only (`TaxLean/Rules/Claims.lean`). PDOC uses the claim amount typed in
  and does not apply them, so they are not checked against PDOC. T4127 does not
  say which income to use for them when a bonus is paid, so the oracle refuses
  `formulaClaims` with a bonus.
* An employee who is exempt from CPP or EI gets no credit for that plan, as in
  PDOC. PDOC has no field for contributions from before an exemption started,
  so an exemption that starts during the year was not checked.
* WebRAS has no field for income on a reserve. The one result for it was
  entered as another deduction that is not pensionable.
* Quebec income tax on a retroactive increase is the same as on a bonus. It
  has not been checked in WebRAS as a separate case.
* The take-home proofs in `Slow.lean` cover Ontario and British Columbia
  for some editions only.

## Where the rules and CRA's calculator (PDOC) differ

* Fourteen PDOC results differ from the rules by a cent (one by two cents) and
  are left out of the tests, marked `knownDifference` in `pdoc/`: three in January 2026, where
  a bonus reaches the CPP maximum and PDOC deducts one cent more than it, and
  four for tax on a bonus (two in 2024, and two Quebec cases in January 2025
  and January 2026), and seven for tax on a retroactive increase (five in
  January 2027, one in July 2025 and one in January 2026). Seven more are left out because PDOC
  leaves something out of the tax on a bonus or an increase: tips in Quebec (its
  income, up to $292.31 too little tax at a bracket edge), or benefits that only
  Quebec taxes (their QPP credit, up to $8.21 too much). The rules count both.
* For income on a reserve that is not pensionable, PDOC still counts it in some
  places where T4127 uses pensionable earnings: CPP2, the room left under the CPP
  maximum for a bonus, the CPP credit on a bonus or an increase, the division of
  `F5` between the pay and the bonus, and the year's CPP for a commission. So
  PDOC can deduct CPP2 that is not due. The rules follow T4127 unless `GROSS` (and
  `PI1` for a commission) is given; with it they follow PDOC. The vectors
  from PDOC have it.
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
* For benefits that are not in cash but are insurable, PDOC counts the benefit in
  the QPIP credit. TP-1015.F says such a benefit is usually not eligible for QPIP. Give
  `IP` to leave it out.

## Where the rules follow PDOC and T4127 says something else, or nothing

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
* One January 2026 amount is fitted to PDOC and differs from the T4127 text:
  Prince Edward Island's fifth threshold (see `amounts/2026-01.json`).
* British Columbia's tax reduction is tested on income before the prescribed
  zone deduction `HD`, as PDOC does. T4127 says to use `A`, which is after it.
* `K3` and `K3P` are amounts of tax credit, as in PDOC. For an amount of
  medical expenses or donations, work out the credit first.
* Employer EI is the employee's rounded premium times 1.4, rounded, as PDOC
  does. Over a year the total can differ by a few cents from the maximum
  employer premium that T4127 prints.
* The rules for a retroactive pay increase (`TaxLean/Rules/Retro.lean`) come
  from more than 179 PDOC results, not from T4127, which treats an increase like a
  bonus. PDOC works out the tax on one pay period's share of the increase and
  multiplies by the number of periods.
* For a Yukon employee with a retroactive increase, PDOC works out the
  employment credit (`K4P`) on one pay period's income. T4127 uses annual
  income. If the pay for a period plus its share of the increase is under the
  Canada employment amount, PDOC charges too much Yukon tax: $8.14 too
  much on a $378.15 increase over 9 weekly pays of $763.16. The rules follow PDOC.

## Quebec: the guide and WebRAS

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
* For a Quebec commission with form TP-1015.R.13.1-V, Quebec income tax is by
  section 2.2 of TP-1015.F with the form's percentage of the commission. The
  additional QPP that comes off income is also on that part of the commission in
  WebRAS, but on the QPP withheld in the guide. The oracle gives both: `qcTax`
  and `qcTaxGuide`. Two WebRAS results match to the cent.
* WebRAS gives an employer QPIP premium of 1.4 times the employee's rounded
  premium. TP-1015.F multiplies the pay by the employer's rate, which can be a
  cent different. The oracle gives both: `employerQPIP` and
  `employerQPIPGuide`. Before 2026 the two rates are not in that proportion, so
  both follow the guide.
* For the health services fund rate, WebRAS rounds the payroll in millions (`S`)
  to two decimals before it works out the rate. TP-1015.F does not mention this
  step. The rate can be 0.01% different, and the rules follow WebRAS. The oracle
  gives both: `HSFRATE` and `HSFRATEGuide`. One WebRAS result shows that the
  primary and manufacturing sectors have the same rounding.
* Quebec income tax after a move to Quebec matches two WebRAS results.
