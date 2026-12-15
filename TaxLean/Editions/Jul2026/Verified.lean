import TaxLean.Verified
import TaxLean.Editions.Jul2026.Amounts

/-! # July 2026: every per-edition property holds -/

namespace TaxLean.Jul2026

set_option linter.unusedSimpArgs false in
theorem verified : Verified jul2026 := by verify_edition jul2026

end TaxLean.Jul2026
