import TaxLean.Verified
import TaxLean.Editions.Jan2027.Amounts

/-! # January 2027: every per-edition property holds -/

namespace TaxLean.Jan2027

set_option linter.unusedSimpArgs false in
theorem verified : Verified jan2027 := by verify_edition jan2027

end TaxLean.Jan2027
