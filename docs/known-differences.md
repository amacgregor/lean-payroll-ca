# Limits

For the places where the calculators and the published formulas give different amounts, see
[disagreements.md](disagreements.md).

## Not covered

* The clergy housing deduction.
* Health services fund exemptions for agriculture, forestry and fishing.
* Payroll taxes of other provinces, such as Ontario's Employer Health Tax.
* Deciding which benefits are taxable, pensionable or insurable. Use CRA's benefits chart and enter the parts as
  `I`, `PI` and `IE`.

## Not checked against a calculator

PDOC is CRA's calculator and WebRAS is Revenu Québec's. We couldn't check these against either, or only in part:

* **Pay that varies (T4127 Option 2).** PDOC doesn't have it. T4127 doesn't say how to round it, so we round as in Option 1.
* **Labour-sponsored fund credits** (`LCF`, `LCP`). PDOC has no field for them.
* **Basic personal amounts that depend on income**, which are `BPAF`, Manitoba's `BPAMB`, Yukon's `BPAYT` and Nova Scotia's
  until June 2025. PDOC uses the claim amount you type. T4127 doesn't say which income to use when there is a bonus, so
  `formulaClaims` with a bonus is refused.
* **A CPP or EI exemption that starts during the year.** PDOC has no field for the contributions from before it. An exempt
  employee gets no credit for that plan, as in PDOC.
* **Quebec tax on income on a reserve.** WebRAS has no field for it. We entered the one case as another deduction that
  isn't pensionable.
* **Quebec tax on a retroactive increase.** We treat it as a bonus and didn't try it separately in WebRAS.
* **Quebec tax in 2024 and 2025.** WebRAS no longer offers those years, so we used the guides' worked examples.

The proofs about take-home pay in `Slow.lean` cover Ontario and British Columbia only, for some editions.

## Before you use it

* **A bonus with no regular pay withholds too little.** T4127 says to use the most recent regular pay. The rules don't,
  and with `I` of 0 they tax the bonus as the only income.
* **`K3` and `K3P` are credits, not expenses.** Work out the credit on medical expenses or donations first.
* **Employer EI can be a few cents off T4127's yearly maximum.** It is the employee's rounded premium times 1.4, rounded,
  as in PDOC.
* **A benefit not paid in cash usually isn't eligible for QPIP**, even if it is insurable. Enter `IP` to leave it out.
* **`"rules": "pdoc"` needs new PDOC results for each edition.** Its settings (`CalculatorRules`) were fitted to PDOC's
  results, and changed in January 2025, July 2025 and January 2026. The published rules don't use them.
