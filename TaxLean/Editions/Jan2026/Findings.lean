import TaxLean.Verified
import TaxLean.Editions.Jan2026.Amounts

/-!
# January 2026: findings

Facts about the 2026 amounts in particular.
-/

namespace TaxLean.Jan2026

/-- The published federal formula is not monotone in 2026 either. The exact
second-bracket constant is `$3,803.995`; CRA publishes `$3,804`. The
last cent of income up to the first threshold lowers the computed tax. -/
theorem fed_published_not_monotone :
    ∃ a b : Int, a < b ∧ jan2026.fed.brackets.published b < jan2026.fed.brackets.published a :=
  ⟨5852299, 5852300, by decide, by decide⟩

set_option linter.unusedSimpArgs false in
/-- No federal drop in 2026 is more than 80 cents. The largest is at the
`$181,440` threshold, where the next bracket starts. In 2027 the bound is 88 cents, at a different threshold. -/
theorem fed_published_dip_le (a b : Int) (h : a ≤ b) :
    jan2026.fed.brackets.published a - jan2026.fed.brackets.published b ≤ 800000 := by
  unfold_edition jan2026
  tax_arith

end TaxLean.Jan2026
