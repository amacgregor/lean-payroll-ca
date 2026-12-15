import TaxLean.Verified
import TaxLean.Editions.Jan2024.Amounts

/-! # January 2024: every per-edition property holds -/

namespace TaxLean.Jan2024

set_option linter.unusedSimpArgs false in
theorem verified : Verified jan2024 := by verify_edition jan2024

end TaxLean.Jan2024
