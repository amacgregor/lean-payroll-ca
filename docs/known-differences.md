# Limits

For the places where the calculators and the published formulas give different amounts, see
[disagreements.md](disagreements.md).

## Not covered

* Workers' compensation rates, which each board sets for each employer.
* Deciding which benefits are taxable, pensionable or insurable. Use CRA's benefits chart and enter the parts as
  `I`, `PI` and `IE`.

* RL-1 slips for a corporation (code CE), and the RL-1 codes that aren't an amount: A-14 (a rate) and 200 (a currency).
* The RL-1 summary for 2027. Revenu Québec publishes the guide at the end of that year.
* The work chart in the RL-1 summary's guide, for employers with staff abroad, staff on a reserve or employee trusts. Work
  out lines 50.1, 51 and 71 first.
* RL-1 slips for agency workers (`work` 11). The guide doesn't mention them.
* Employees in Quebec who work abroad and stay in the QPP.
* The pension you promised an employee in a defined benefit plan. Enter the `benefit` earned in the year.
* Past service adjustments for specified multi-employer plans, for years before 1995, and for money purchase plans (the
  permitted corrective contribution). Work out first which part of an increase CRA lets you leave out.
* QPP in the check of T4 slips. Revenu Québec reviews it.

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

* **Payroll taxes of Ontario, Manitoba, and Newfoundland and Labrador.** They follow the Acts and the governments' pages.
  The Acts don't say how to round, so we round to the cent as British Columbia's calculator does.
* **Quebec tax on a bonus with no regular pay.** TP-1015.F asks for the estimated income for the rest of the year. We
  estimate it from `LASTI`, and haven't tried it in WebRAS.
* **The health services fund exemption.** We round half of the contribution once, to the cent. WebRAS does the same: it
  shows 0.74% and $22.20 on $3,000, which is half of its 1.48%. The published formula gives 1.47% and $22.05 there, because
  of how WebRAS rounds the payroll (`hsfRounding` in [disagreements.md](disagreements.md)).
* **CRA's review of T4 slips (PIER).** We follow the verification steps on CRA's payroll pages, and get the same amounts as
  their examples. The steps leave out the maximum contribution and the shorter range of CPP2 earnings for a part-year
  employee, and we apply both, as T4127 does. CRA states no amount that it ignores.
* **T4 slips.** We follow CRA's page for employers. It says both that box 56 goes up to the maximum and that it is blank above
  it, and we leave it blank. Its 2026 example of box 26 for a move gives $46,800 for $85,000 less $35,000. We give $50,000,
  by the same method as its 2025 example.
* **The CPP check after a move from or to Quebec.** It follows sections 4 and 8 of the Canada Pension Plan and section 6.1 of
  its Regulations. CRA's pages don't describe it. We use the QPP you withheld, and the Act uses the QPP that was required.
* **Box 28.** CRA says to mark an exemption that held for the full reporting period. We mark QPIP only on Quebec slips.
* **RL-1 slips and the RL-1 summary.** No calculator gives them. We follow Revenu Québec's guides for 2026. They don't say how
  box G works after a move, so the pays before the move use up the maximum first, as in box 26 of the T4. Box C has only the
  EI from pays in Quebec.
* **Workers who aren't employees.** We get the amounts in CRA's examples for fishers, barbers and taxi drivers. CRA's example of
  a fisher alone has code 78 and its rule has code 80, so we give 80 and you can add 78. CRA doesn't say how to round.
* **RL-1 slips for drivers, barbers and fishers.** The guide wants one for fees that had Quebec tax withheld, and for all
  commissions. It says nothing about EI or QPIP on that slip, so we show what you withheld, as on the T4.
* **The clergy residence deduction.** We follow form T1223, and get the tax and CPP income in CRA's examples. The form doesn't say
  how to round.
* **Past service adjustments.** We get the amounts in the examples of CRA's guide T4104 that we tried. It doesn't say how to
  round, so we round each year's credit to the dollar, as the examples do.
* **The T4 Summary.** The employer's CPP is the employees' total, and its EI is their total times its multiple. CRA's page
  says only "your share" for CPP.
* **The pension adjustment.** We get the amounts in the examples of CRA's guide T4084 that we tried. The guide says to divide
  it between slips by what was earned in each province, and we use box 14.
* **Workers' compensation.** The maximums are from the boards' national association, which says some are preliminary. We
  confirmed all of them on the boards' own pages. We get the amounts in the boards' examples. No board we read says how to round one pay's premium, so we round
  to the cent.
* **The payroll tax of the Northwest Territories and Nunavut.** PDOC leaves it out, so its take-home pay is 2% of the pay
  higher than ours.

The proofs about take-home pay cover every province and territory outside Quebec for January 2027, on weekly, biweekly,
semi-monthly and monthly pay, and Ontario on biweekly pay for January 2026. They are for the basic claim amounts and nothing
year-to-date. In the Northwest Territories and Nunavut they are after the 2% payroll tax. They are proved on the per-pay
rules, not on `calculate`. No proof covers another number of pay periods.

## Before you use it

* **A T4 slip can be short when every pay was right.** Rounding gives a few cents. An extra pay in the year gives more:
  with 27 biweekly pays and the exemption for 26, CPP is short by the rate times one exemption, about $7.74 in 2027. Set
  `P` to the real number of pays at the start of the year.
* **Give `P` and `n` to `oracle pier` for an employee hired or let go during the year.** Without them it takes off the whole
  year's exemption, and can miss a shortfall.
* **Set `PI` to 0 in `oracle t4` for pays in months without CPP**, such as those up to the month an employee turns 18.
* **`overC` isn't always a mistake.** An employee paid less than the exemption on some pays loses the rest of it, and so pays
  more CPP than the yearly formula gives.
* **For an employee that you moved between Quebec and another province, use `oracle t4` and not `oracle pier`.** `oracle pier`
  doesn't see what was paid in the other place.
* **Enter each benefit under its code, and in `I` if it is in box 14.** The oracle doesn't decide which code a benefit has.
* **An RL-1 slip has room for four codes.** If there are more in `codes`, put the rest on another slip.
* **Check an RL-1 slip that has box B.B.** The guide says to leave it blank if the employee didn't reach the maximum in box
  B.A. We always show what was withheld.
* **Leave out of `labour` the pay that doesn't count.** Form LE-39.0.2-V lists it, for example directors' fees and pay under
  a construction or parity committee. It also adds pay in lieu of notice.
* **Give `dental` on every T4 request.** It fills box 45, which CRA let employers leave blank only for 2023 and 2024, and only
  for code 1. The oracle leaves the box out without it.
* **Take the clergy residence deduction off before you withhold.** If you provide the home, leave the benefit out of `I` and
  `PI` on each pay. If the employee owns or rents it, you need CRA's letter of authority: enter its yearly amount as `F1`, and
  take each pay's share off `PI`. On the T4, `I` still has the benefit or allowance, and EI isn't reduced.
* **A past service adjustment doesn't go in box 52.** The plan's administrator reports it on a T215 slip or form T1004. CRA's
  guide says one under $50 doesn't have to be reported.
* **Line 19 of the T4 Summary can be a few cents off what you paid.** It is worked out once for the year, and each pay's EI
  is rounded.
* **Look at `pension` in the result of `oracle t4`.** `over` is how far the pension adjustment is above the lesser of the
  money purchase limit and 18% of earnings, and `profitSharingOver` the same for deferred profit sharing, with half that
  limit. CRA can revoke the registration of a plan that goes over. Earnings are box 14 unless you give `compensation`.
* **A bonus with no regular pay needs `LASTI`, the most recent regular pay.** T4127 says to use it, and without it the bonus
  would be taxed as the only income of the year. With `"rules"` set to `"pdoc"` or `"webras"` there is no `LASTI`, so that tax
  is too low. The tax isn't always the same as on a bonus paid with that regular pay: T4127 changes only `I`, so the CPP
  deduction `F5A` is zero, and near a tax bracket that can add some tens of dollars.
* **Decide whether the health services fund exemption applies, and set `HSFEXEMPT`.** It is for agriculture, forestry and
  fishing in 2026 and 2027, and depends on the share of your payroll for eligible activities.
* **Set `WCBPAY` if some pay isn't assessable for workers' compensation.** Each board has its own list.
* **Set `PTPAY` for an employee who works both inside and outside the Northwest Territories or Nunavut.** One who normally
  works outside owes the 2% tax only on the share of days worked there, and nothing if that share is $5,000 or less in the
  year. `oracle territorial` works out the year's share and tax. For one pay you still decide what to withhold: the
  Regulations go by what the employer expects.
* **For associated employers in Ontario or British Columbia that were not all there for the whole year, give `groupDays`.**
  In Ontario it is the most days of any member, and in British Columbia the days on which at least one member had a
  permanent establishment there. Give `days` for this employer too: its share is at most the exemption for its own days.
  The examples in `TaxLean/PayrollTax.lean` are ours, because neither government publishes one with amounts for each member.
* **A bonus with no regular pay in Quebec.** WebRAS refuses a pay of zero, so nothing checks this case.
* **Newfoundland and Labrador taxes each establishment of a charity separately.** Make one request for each.
* **`K3` and `K3P` are credits, not expenses.** Work out the credit on medical expenses or donations first.
* **Employer EI can be a few cents off T4127's yearly maximum.** It is the employee's rounded premium times 1.4, rounded,
  as in PDOC.
* **A benefit not paid in cash usually isn't eligible for QPIP**, even if it is insurable. Enter `IP` to leave it out.
* **`"rules": "pdoc"` needs new PDOC results for each edition.** Its settings (`CalculatorRules`) were fitted to PDOC's
  results, and changed in January 2025, July 2025 and January 2026. The published rules don't use them.
