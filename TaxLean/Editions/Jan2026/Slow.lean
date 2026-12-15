import TaxLean.Verified
import TaxLean.Editions.Jan2026.Amounts

/-!
# January 2026: slow proofs

Kept apart from `Verified` because each theorem takes about two minutes to
check.
-/

namespace TaxLean.Jan2026

open Deduction

set_option linter.unusedSimpArgs false in
set_option maxHeartbeats 4000000 in
/-- On biweekly pay in Ontario, with the basic claim amounts and nothing
year-to-date, take-home pay is never negative, for every gross amount. The
proof runs through the whole calculation. -/
theorem netPay_nonneg_biweekly_on : NetPayNonneg jan2026 .ON 26 := by
  unfold_edition jan2026
  intros
  omega

end TaxLean.Jan2026
