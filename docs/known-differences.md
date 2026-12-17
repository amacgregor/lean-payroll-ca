# Limits

What the rules do not cover, and what could not be checked. Where the calculators
and the published formulas disagree is in [disagreements.md](disagreements.md). PDOC is
CRA's Payroll Deductions Online Calculator. WebRAS is Revenu Québec's calculator. T4127
and TP-1015.F are the published formulas.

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

## Choices to know about

* With no regular pay in the period, T4127 says to use the most recent regular pay to work out the
  tax on a bonus. The rules do not do this: with `I` of 0 they tax the bonus as the only income,
  which withholds too little.
* `K3` and `K3P` are amounts of tax credit, as in PDOC. For an amount of
  medical expenses or donations, work out the credit first.
* Employer EI is the employee's rounded premium times 1.4, rounded, as in PDOC. Over a year
  the total can differ by a few cents from the maximum employer premium that T4127 prints.
* TP-1015.F says that a benefit not paid in cash is usually not eligible for QPIP, even when it
  is insurable. Give `IP` to leave it out.
* To copy PDOC, the settings in `CalculatorRules` were fitted to its results and
  changed in January 2025, July 2025 and January 2026. A new edition needs new PDOC results before
  `"rules": "pdoc"` can be trusted for it. The published rules do not depend on them.
* WebRAS no longer offers 2024 or 2025. Those years are checked against the guides' worked
  examples only.
