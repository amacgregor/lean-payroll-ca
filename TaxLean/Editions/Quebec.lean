import TaxLean.Rules.Quebec
import TaxLean.Editions

/-! # Quebec amounts are consistent in every edition -/

namespace TaxLean.Quebec

theorem verified_jan2024 : Verified jan2024 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jan2024, roundDiv]
    omega

theorem verified_jan2025 : Verified jan2025 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jan2025, roundDiv]
    omega

theorem verified_jul2025 : Verified jul2025 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jul2025, roundDiv]
    omega

theorem verified_jan2026 : Verified jan2026 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jan2026, roundDiv]
    omega

theorem verified_jul2026 : Verified jul2026 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jul2026, roundDiv]
    omega

theorem verified_jan2027 : Verified jan2027 where
  qppAndEi := by unfold Deduction.MaximumsConsistent; decide
  qpip := by decide
  abatement := by
    intro t ht
    simp only [abate, jan2027, roundDiv]
    omega

end TaxLean.Quebec
