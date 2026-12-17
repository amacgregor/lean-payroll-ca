import TaxLean.Verified
import TaxLean.Editions.Jan2026.Amounts

/-!
# January 2026: take-home pay is never negative

The proofs bound each deduction by a straight line in pay, then add the
lines. Tax credits other than `K1` and `K1P`, and the provincial reduction,
only lower tax, so the proofs use no more about them than that.
-/

namespace TaxLean.Jan2026

open Deduction

set_option linter.unusedSimpArgs false

/-- Federal tax before credits is at most 33.0% of income. -/
theorem fed_line_on (a : Int) : 10000 * jan2026.fed.brackets.rateTax a ≤ 3300 * max a 0 + 5000 := by
  unfold_edition jan2026
  tax_arith

/-- Ontario tax before credits is at most 13.16% of income. -/
theorem prov_line_on (a : Int) : 10000 * jan2026.on.brackets.rateTax a ≤ 1316 * max a 0 + 5000 := by
  unfold_edition jan2026
  tax_arith

/-- The surtax is at most 56% of tax. -/
theorem surtax_line_on (t : Int) (h : 0 ≤ t) : 0 ≤ jan2026.on.rule.V1 t
    ∧ 100 * jan2026.on.rule.V1 t ≤ 56 * t + 100 ∧ (t = 0 → jan2026.on.rule.V1 t = 0) := by
  simp only [jan2026, ProvRule.V1, roundDiv]
  tax_arith

/-- The premium is zero up to $20,000 of income, and at most 1.5% of it. -/
theorem premium_line_on (a : Int) : 0 ≤ jan2026.on.rule.V2 a
    ∧ (jan2026.on.rule.V2 a = 0 ∨ 2000000 < a ∧ 10000 * jan2026.on.rule.V2 a ≤ 150 * a) := by
  simp only [jan2026, ProvRule.V2, ProvRule.healthPremium, lesser, roundDiv]
  tax_arith

/-- The provincial reduction is never negative. -/
theorem reduction_nonneg_on (t a : Int) (h : 0 ≤ t) : 0 ≤ jan2026.on.rule.S t a := by
  simp only [jan2026, ProvRule.S, lesser, roundDiv]
  tax_arith

/-- On biweekly pay in Ontario, with the basic claim amounts and nothing
year-to-date, take-home pay is never negative, for every gross amount. -/
theorem netPay_nonneg_biweekly_on : NetPayNonneg jan2026 .ON 26 := by
  intro i hi
  generalize hx : basic jan2026 .ON 26 i = x
  have hC : 0 ≤ C jan2026 x ∧ 20000 * C jan2026 x ≤ 2 * 595 * i + 10000 ∨ C jan2026 x ≤ 1 ∧ 13461 < i ∧ 0 ≤ C jan2026 x := by
    subst hx
    simp only [C, basic, jan2026, cppRegular, Bool.false_eq_true, exemptionFor, cppExemption, cppMaxTotal, lessOther, prorate, ↓reduceIte, roundDiv]
    omega
  have hC2 : 0 ≤ C2 jan2026 x ∧ 20000 * C2 jan2026 x ≤ 800 * i + 10000 ∧ (i ≤ 1000000 → C2 jan2026 x = 0) := by
    subst hx
    simp only [C2, W, basic, jan2026, cppMax2, cppYmpe, prorate, roundDiv]
    omega
  have hEI : 0 ≤ EI jan2026 x ∧ EI jan2026 x ≤ i ∧ 20000 * EI jan2026 x ≤ 2 * 163 * i + 20000 := by
    subst hx
    simp only [EI, eiMoved, eiRegular, basic, jan2026, Bool.false_and, Bool.false_eq_true, ↓reduceIte, roundDiv]
    omega
  have hF5 : 0 ≤ F5 jan2026 x := by
    have h : F5 jan2026 x = roundDiv (100 * C jan2026 x) 595 + C2 jan2026 x := rfl
    rw [h]; unfold roundDiv
    omega
  have hA : A jan2026 x ≤ 26 * i := by
    have h : A jan2026 x = 26 * (i - 0 - 0 - F5 jan2026 x - 0) - 0 := by subst hx; rfl
    omega
  have hK2 : 0 ≤ K2 jan2026 x ∧ 0 ≤ K2P jan2026 x := by
    have hb : 0 ≤ cppCreditBase jan2026 x ∧ 0 ≤ eiCreditBase jan2026 x := by
      have h1 : cppCreditBase jan2026 x = cppBaseText jan2026 x (C jan2026 x) (roundDiv (495 * (26 * C jan2026 x)) 595) := by
        subst hx; rfl
      have h2 : eiCreditBase jan2026 x = eiBaseText jan2026 x (EI jan2026 x) (x.I + x.adjIE) (26 * EI jan2026 x) := by
        subst hx; rfl
      have hd : x.D = 0 ∧ x.DT = 0 ∧ x.D1 = 0 := by subst hx; exact ⟨rfl, rfl, rfl⟩
      have hb : cppMaxBase jan2026 x = 351945 := by subst hx; rfl
      have hm : jan2026.ei.maxPremium = 112307 := rfl
      have hf : jan2026.creditFloor = true := rfl
      have hr : jan2026.cpp.rate = 595 ∧ jan2026.cpp.baseRate = 495 := ⟨rfl, rfl⟩
      rw [h1, h2]
      simp only [cppBaseText, eiBaseText, hb, hm, hf, hd, hr, roundDiv]
      constructor <;> split <;> omega
    have hl : fedLow jan2026 = 1400 ∧ provLow jan2026 x = 505 := by subst hx; exact ⟨rfl, rfl⟩
    simp only [K2, K2P, hl, roundDiv]
    omega
  have hK4 : 0 ≤ K4 jan2026 x := by
    subst hx
    simp only [K4, fedLow, basic, jan2026, roundDiv]
    omega
  have hT1 : 0 ≤ T1 jan2026 x ∧ (T1 jan2026 x = 0 ∨ 10000 * T1 jan2026 x ≤ 3300 * (26 * i) + 5000 - 10000 * 230328) := by
    have h := fed_line_on (A jan2026 x)
    have hk : K1 jan2026 x = 230328 ∧ x.extras.K3 = 0 ∧ x.extras.LCF = 0 := by subst hx; exact ⟨rfl, rfl, rfl⟩
    simp only [T1, T3, hk]
    omega
  have hT4 : 0 ≤ T4 jan2026 x ∧ (T4 jan2026 x = 0 ∨ 10000 * T4 jan2026 x ≤ 1316 * (26 * i) + 5000 - 10000 * 65594) := by
    have h := prov_line_on (A jan2026 x)
    have hk : K1P jan2026 x = 65594 ∧ K4P jan2026 x = 0 ∧ K5P jan2026 x = 0 ∧ x.extras.K3P = 0 := by subst hx; exact ⟨rfl, rfl, rfl, rfl⟩
    have hp : Deduction.prov jan2026 x = jan2026.on := by subst hx; rfl
    simp only [T4, hk, hp]
    omega
  have hr : (Deduction.prov jan2026 x).rule = jan2026.on.rule := by subst hx; rfl
  have hV1 := surtax_line_on (T4 jan2026 x) hT4.1
  have hV2 := premium_line_on (A jan2026 x)
  have hS : 0 ≤ S jan2026 x := by
    have hd : x.extras.dependants = 0 := by subst hx; rfl
    simp only [S, V1, hr, hd]
    exact reduction_nonneg_on _ _ (by omega)
  rw [← hr] at hV1 hV2
  change 0 ≤ V1 jan2026 x ∧ 100 * V1 jan2026 x ≤ 56 * T4 jan2026 x + 100 ∧ (T4 jan2026 x = 0 → V1 jan2026 x = 0) at hV1
  change 0 ≤ V2 jan2026 x ∧ (V2 jan2026 x = 0 ∨ 2000000 < A jan2026 x ∧ 10000 * V2 jan2026 x ≤ 150 * A jan2026 x) at hV2
  have hn : netPay jan2026 x = i - 0 - 0 - 0 - roundDiv (T1 jan2026 x) 26
      - roundDiv (max 0 (T4 jan2026 x + V1 jan2026 x + V2 jan2026 x - S jan2026 x - 0)) 26 - 0 - C jan2026 x - C2 jan2026 x - EI jan2026 x := by
    subst hx; rfl
  rw [hn]; unfold roundDiv
  omega

end TaxLean.Jan2026
