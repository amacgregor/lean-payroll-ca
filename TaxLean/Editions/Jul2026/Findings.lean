import TaxLean.Verified
import TaxLean.Editions.Jan2026.Amounts
import TaxLean.Editions.Jul2026.Amounts

/-!
# July 2026: findings

The July 2026 edition prorates three mid-year changes: it collects a full
year's change in the last six months of pay.
-/

namespace TaxLean.Jul2026

/-- British Columbia's prorated reduction has a cliff. It starts at `$805`
and shrinks at 3.56%, which reaches zero at `$48,182`. But the edition stops
it at `$44,952`, the income where the legislated `$690` reduction ends. At
that income the reduction is still `$115.00`; one cent more and it is zero.
So one more cent of annual income raises the computed annual tax by `$115`. -/
theorem bc_reduction_cliff :
    jul2026.bc.rule.S 200000 4495200 = 11500 ∧ jul2026.bc.rule.S 200000 4495201 = 0 := by
  decide

/-- The cliff as an employee sees it, on monthly pay with the basic claim
amounts: a raise of one cent, from `$3,780.89` to `$3,780.90`, raises the
British Columbia tax taken from each cheque by `$9.58`. CRA's calculator
gives the same two amounts (`pdoc/2026-07/cliff1.json`). -/
theorem bc_cliff_monthly :
    Deduction.provTax jul2026 (Deduction.basic jul2026 .BC 12 378090)
      - Deduction.provTax jul2026 (Deduction.basic jul2026 .BC 12 378089) = 958 := by
  decide

/-- In the January edition the reduction reached zero where it stopped. (The
formula gives minus one cent there after rounding; the rules hold it at zero.) -/
theorem jan_bc_reduction_no_cliff :
    jan2026.bc.rule.S 200000 4172200 = 0 ∧ jan2026.bc.rule.S 200000 4172201 = 0 := by
  decide

/-- Only British Columbia, Newfoundland and Labrador, and Prince Edward
Island differ from the January 2026 edition. Federal, CPP and EI amounts are
the same. -/
theorem same_as_january_elsewhere :
    jul2026.fed.bpaMax = jan2026.fed.bpaMax ∧ jul2026.cpp.maxTotal = jan2026.cpp.maxTotal ∧
    jul2026.ei.maxPremium = jan2026.ei.maxPremium ∧
    jul2026.on.basicAmount = jan2026.on.basicAmount ∧
    jul2026.nl.basicAmount = 1500000 ∧ jan2026.nl.basicAmount = 1118800 := by
  decide

end TaxLean.Jul2026
