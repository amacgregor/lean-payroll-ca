import TaxLean.Verified
import TaxLean.Editions.Jul2025.Amounts

/-! # July 2025: every per-edition property holds -/

namespace TaxLean.Jul2025

set_option linter.unusedSimpArgs false in
theorem verified : Verified jul2025 := by verify_edition jul2025

end TaxLean.Jul2025
