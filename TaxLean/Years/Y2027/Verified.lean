import TaxLean.Verified
import TaxLean.Years.Y2027.Amounts

/-! # 2027: every per-year property holds -/

namespace TaxLean.Y2027

set_option linter.unusedSimpArgs false in
theorem verified : Verified y2027 := by verify_year y2027

end TaxLean.Y2027
