import TaxLean.Rules.Employer
import TaxLean.Rules.WorkersComp
import TaxLean.Editions

/-! # Employer amounts are consistent in every edition -/

namespace TaxLean.Employer

/-- Proves `Verified` for one edition. -/
local macro "verify_employer " e:ident : tactic =>
  `(tactic| (constructor
             · decide
             · intro s a b h
               cases s <;> simp only [hsfRate, hsfRateGuide, Bool.false_eq_true, ite_false, $e:ident, roundDiv] <;> omega
             · intro p
               simp only [hsfRate, hsfRateGuide, Bool.false_eq_true, ite_false, $e:ident, roundDiv]
               omega
             · intro p
               simp only [hsfRate, hsfRateGuide, Bool.false_eq_true, ite_false, $e:ident, roundDiv]
               omega
             · intro s p
               cases s <;> simp only [hsfRateWebras, hsfRateGuide, hsfMillions, $e:ident, roundDiv] <;> omega))

theorem verified_jan2024 : Verified jan2024 := by verify_employer jan2024
theorem verified_jan2025 : Verified jan2025 := by verify_employer jan2025
theorem verified_jul2025 : Verified jul2025 := by verify_employer jul2025
theorem verified_jan2026 : Verified jan2026 := by verify_employer jan2026
theorem verified_jul2026 : Verified jul2026 := by verify_employer jul2026
theorem verified_jan2027 : Verified jan2027 := by verify_employer jan2027

/-- Quebec's maximum for workers' compensation is the QPIP maximum of TP-1015.F. -/
theorem wcb_is_qpip : ∀ e ∈ editions,
    WorkersComp.maximum e.effective.year none = some e.quebec.qpipMaxInsurable := by decide

end TaxLean.Employer
