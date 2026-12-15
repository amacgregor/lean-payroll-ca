import TaxLean.Verified
import TaxLean.Years.Y2026.Amounts

/-!
# 2026: slow proofs

Kept apart from `Verified` because this file takes about two minutes to check.
-/

namespace TaxLean.Y2026

open Deduction

set_option linter.unusedSimpArgs false in
set_option maxHeartbeats 4000000 in
/-- On biweekly pay with the basic claim amounts and nothing year-to-date,
take-home pay is never negative, for every gross amount. The proof runs
through the whole calculation. -/
theorem netPay_nonneg_biweekly : NetPayNonneg y2026 26 := by
  unfold_year y2026
  intros
  omega

end TaxLean.Y2026
