import TaxLean.Rules.QuebecTax
import TaxLean.Rules.Employer
import TaxLean.Rules.Retro
import TaxLean.Rules.Commission

/-!
# Employees who do not pay CPP, EI or QPIP, and pension income

An employee can be exempt from CPP or QPP (under 18, over 70, or after Form
CPT30), from EI (for example, related to the employer), or from QPIP. Pension
income has none of the three, and is not employment income.

Each is the same calculation with some annual amounts at zero, so it is a
change to the `Edition` and not a new set of rules. Every theorem for every
edition holds for these editions too.

CRA's calculator does the same (`pdoc/*/exempt*.json`, `pdoc/*/pension*.json`).
In particular, an exempt employee gets no credit for that plan. The calculator
has no field for contributions from before the exemption started, and T4127
does not mention them. The oracle leaves them out.
-/

namespace TaxLean

/-- No CPP or QPP. -/
def Edition.noCpp (e : Edition) : Edition :=
  { e with
    cpp := { e.cpp with maxTotal := 0, maxBase := 0, max2 := 0 }
    quebec := { e.quebec with qppMaxTotal := 0, qppMaxBase := 0 } }

/-- No EI. -/
def Edition.noEi (e : Edition) : Edition :=
  { e with ei := { e.ei with maxPremium := 0, maxInsurable := 0 }, quebec := { e.quebec with eiMaxPremium := 0 } }

/-- No QPIP, for the employee or the employer. -/
def Edition.noQpip (e : Edition) : Edition :=
  { e with quebec := { e.quebec with qpipMaxPremium := 0, qpipEmployerMax := 0 } }

/-- Pension income: no contributions, and neither of the amounts that only
employment income has, the Canada employment amount and Quebec's deduction for
workers. -/
def Edition.pension (e : Edition) : Edition :=
  let z := e.noCpp.noEi.noQpip
  { z with fed := { z.fed with cea := 0 }, quebec := { z.quebec with workersMax := 0 } }

namespace Exempt

/-! ## Theorems for every edition -/

theorem prorate_zero (pm : Int) : Deduction.prorate 0 pm = 0 := by
  unfold Deduction.prorate roundDiv; omega

/-- No CPP is deducted, on regular pay or with a bonus. -/
theorem no_cpp (e : Edition) (y : Bonus.Input) (hd : 0 ≤ y.pay.D) (h2 : 0 ≤ y.pay.D2) (h2t : 0 ≤ y.pay.D2T)
    (ht : y.pay.DT = 0) :
    Deduction.C e.noCpp y.pay = 0 ∧ Deduction.C2 e.noCpp y.pay = 0 ∧
      Bonus.C e.noCpp y = 0 ∧ Bonus.C2 e.noCpp y = 0 := by
  have hm : Deduction.cppMaxTotal e.noCpp y.pay = 0 := by
    simp [Deduction.cppMaxTotal, Deduction.lessOther, ht, Edition.noCpp, prorate_zero]
  have hm2 : Deduction.cppMax2 e.noCpp y.pay ≤ 0 := by
    simp only [Deduction.cppMax2, Edition.noCpp, prorate_zero]; omega
  unfold Deduction.C Deduction.C2 Bonus.C Bonus.C2
  refine ⟨?_, ?_, ?_, ?_⟩ <;> (try split) <;> omega

/-- The same for QPP. -/
theorem no_qpp (e : Edition) (y : Bonus.Input) (hd : 0 ≤ y.pay.D) (h2 : 0 ≤ y.pay.D2) (h2t : 0 ≤ y.pay.D2T)
    (ht : y.pay.DT = 0) : QuebecTax.qpp e.noCpp y = 0 ∧ QuebecTax.qpp2 e.noCpp y = 0 := by
  have h : e.noCpp.forQuebec = e.forQuebec.noCpp := rfl
  unfold QuebecTax.qpp QuebecTax.qpp2
  rw [h]
  have := no_cpp e.forQuebec { y with pay := { y.pay with I := y.pay.I + y.B } } hd h2 h2t ht
  exact ⟨this.1, this.2.1⟩

/-- No EI is deducted, also after a move. `he` is true for every edition. -/
theorem no_ei (e : Edition) (y : Bonus.Input) (hd : 0 ≤ y.pay.D1) (hi : 0 ≤ y.pay.IEYTD)
    (he : 0 ≤ e.ei.rate) :
    Deduction.EI e.noEi y.pay = 0 ∧ Bonus.EI e.noEi y = 0 := by
  have hm : e.noEi.ei.maxPremium = 0 := rfl
  have hr : ∀ a : Int, Deduction.EIMoved e.noEi a y.pay.IEYTD = 0 := by
    intro a
    have h1 : min a (max 0 (e.noEi.ei.maxInsurable - y.pay.IEYTD)) ≤ 0 := by
      have : e.noEi.ei.maxInsurable = 0 := rfl
      omega
    unfold Deduction.EIMoved Deduction.eiRegular
    by_cases hp : 0 ≤ e.ei.rate
    · have h2 := Int.mul_le_mul_of_nonneg_left h1 hp
      have hq : e.noEi.ei.rate = e.ei.rate := rfl
      rw [← hq] at h2
      split
      · simp only [centUp_eq, roundDiv]; omega
      · unfold roundDiv; omega
    · exact absurd he hp
  unfold Deduction.EI Bonus.EI
  simp only [hr]
  constructor <;> split <;> omega

/-- No QPIP is deducted. -/
theorem no_qpip (e : Edition) (s ytd : Int) (h : 0 ≤ ytd) : QuebecTax.qpip e.noQpip s ytd = 0 := by
  have hm : e.noQpip.quebec.qpipMaxPremium = 0 := rfl
  unfold QuebecTax.qpip
  omega

end Exempt
end TaxLean
