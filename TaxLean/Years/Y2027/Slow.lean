import TaxLean.Verified
import TaxLean.Years.Y2027.Amounts

/-!
# 2027: slow proofs

Kept apart from `Verified` because this file takes about two minutes to check.
-/

namespace TaxLean.Y2027

open Deduction

set_option linter.unusedSimpArgs false in
set_option maxHeartbeats 4000000 in
/-- On biweekly pay with the basic claim amounts and nothing year-to-date,
take-home pay is never negative, for every gross amount. The proof runs
through the whole calculation. -/
theorem netPay_nonneg_biweekly : NetPayNonneg y2027 26 := by
  unfold_year y2027
  intros
  omega

end TaxLean.Y2027
