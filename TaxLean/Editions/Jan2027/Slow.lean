import TaxLean.Verified
import TaxLean.Editions.Jan2027.Amounts

/-!
# January 2027: slow proofs

Kept apart from `Verified` because each theorem takes about two minutes to
check.
-/

namespace TaxLean.Jan2027

open Deduction

set_option linter.unusedSimpArgs false in
set_option maxHeartbeats 4000000 in
/-- On biweekly pay in Ontario, with the basic claim amounts and nothing
year-to-date, take-home pay is never negative, for every gross amount. The
proof runs through the whole calculation. -/
theorem netPay_nonneg_biweekly_on : NetPayNonneg jan2027 .ON 26 := by
  unfold_edition jan2027
  intros
  omega

set_option linter.unusedSimpArgs false in
set_option maxHeartbeats 4000000 in
/-- On biweekly pay in British Columbia, with the basic claim amounts and nothing
year-to-date, take-home pay is never negative, for every gross amount. The
proof runs through the whole calculation. -/
theorem netPay_nonneg_biweekly_bc : NetPayNonneg jan2027 .BC 26 := by
  unfold_edition jan2027
  intros
  omega

end TaxLean.Jan2027
