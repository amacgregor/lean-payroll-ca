import TaxLean.Verified
import TaxLean.Editions.Jan2025.Amounts

/-! # January 2025: every per-edition property holds -/

namespace TaxLean.Jan2025

set_option linter.unusedSimpArgs false in
theorem verified : Verified jan2025 := by verify_edition jan2025

end TaxLean.Jan2025
