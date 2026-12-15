import TaxLean.Verified
import TaxLean.Years.Y2026.Amounts

/-! # 2026: every per-year property holds -/

namespace TaxLean.Y2026

set_option linter.unusedSimpArgs false in
theorem verified : Verified y2026 := by verify_year y2026

end TaxLean.Y2026
