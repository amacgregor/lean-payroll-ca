import TaxLean.Verified
import TaxLean.Editions.Jan2026.Amounts

/-! # January 2026: every per-edition property holds -/

namespace TaxLean.Jan2026

set_option linter.unusedSimpArgs false in
theorem verified : Verified jan2026 := by verify_edition jan2026

end TaxLean.Jan2026
