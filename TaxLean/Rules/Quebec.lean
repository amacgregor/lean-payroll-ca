import TaxLean.Rules.Bonus
import TaxLean.Rules.Commission

/-!
# Employees in Quebec: federal tax, QPP and EI

T4127 gives the federal side for a Quebec employee. It is the calculation
for the other provinces with these changes:

* QPP rates and maximums in place of CPP, and the lower Quebec EI rate and
  maximum. `Edition.forQuebec` makes that swap, so `C`, `C2`, `EI`, `F5`, `A`
  and the credit bases are the same definitions, and their theorems hold.
* The credit `K2Q` adds Quebec Parental Insurance Plan (QPIP) premiums.
* Federal tax is reduced by an abatement of 16.5% of `T3`.
* The flat tax on a small bonus is 10%.

Quebec income tax is not here. Revenu Québec sets it, in TP-1015.F. The QPIP
premium that is deducted from pay is also Revenu Québec's; only its federal
credit is here. The rounding matches results from CRA's calculator
(`pdoc/*/quebec*.json`).

Revenu Québec sets QPP, and its guide says that QPP above zero but under one cent
is one cent, so QPP is never rounded to zero (`Quirks.qppToZero`).

`Input.province` and `Input.TCP` have no effect in this file.
-/

namespace TaxLean

/-- The edition with Quebec's QPP and EI amounts in place of CPP and EI. The
rates in `quebec` become those of CPP, which is the other plan for an
employee who moved to Quebec (`Deduction.lessOther`). -/
def Edition.forQuebec (e : Edition) : Edition :=
  { e with
    cpp := { e.cpp with
      rate := e.quebec.qppRate, baseRate := e.quebec.qppBaseRate,
      maxTotal := e.quebec.qppMaxTotal, maxBase := e.quebec.qppMaxBase,
      minCent := !e.quirks.qppToZero }
    ei := { e.ei with rate := e.quebec.eiRate, maxPremium := e.quebec.eiMaxPremium }
    quebec := { e.quebec with qppRate := e.cpp.rate, qppBaseRate := e.cpp.baseRate } }

namespace Quebec

/-- The QPIP premium on an amount, before the annual maximum. -/
def qpipOn (e : Edition) (amount : Int) : Int :=
  max 0 (roundDiv (e.quebec.qpipRate * amount) 100000)

/-- The annual QPIP premium that the credit is computed on. -/
def qpipBase (e : Edition) (annual : Int) : Int := min e.quebec.qpipMaxPremium annual

/-- The QPIP credit base for a pay. T4127: once premiums reach the annual maximum,
the credit is on the maximum. `now` is the period's eligible pay with any bonus. -/
def qpipCredit (e : Edition) (ytd now annual : Int) : Int :=
  if e.quirks.creditByEarnings = false ∧ e.quebec.qpipMaxPremium ≤ ytd + qpipOn e now then e.quebec.qpipMaxPremium
  else qpipBase e annual

/-- `T3` for a Quebec employee, with `K2Q`. `ip` is the QPIP credit base; the
other arguments are those of `Annual.fedTax`. -/
def T3 (e : Edition) (tc a cb eb ip inc : Int) (x : Extras := {}) : Int :=
  max 0 (e.fed.brackets.rateTax a
    - roundDiv (e.fed.brackets.first.rate * tc) 10000
    - (roundDiv (e.fed.brackets.first.rate * cb) 10000
      + roundDiv (e.fed.brackets.first.rate * eb) 10000
      + roundDiv (e.fed.brackets.first.rate * ip) 10000)
    - x.K3
    - roundDiv (e.fed.brackets.first.rate * min inc e.fed.cea) 10000)

/-- Federal tax after the fund credit and the abatement:
`T1 = (T3 − LCF) − 0.165 × T3`. -/
def abate (e : Edition) (t3 : Int) (lcf : Int := 0) : Int :=
  max 0 (max 0 (t3 - lcf) - roundDiv (e.quebec.abatement * t3) 1000)

/-- `T1`: annual federal tax for a Quebec employee. -/
def T1 (e : Edition) (tc a cb eb ip inc : Int) (x : Extras := {}) : Int :=
  abate e (T3 e tc a cb eb ip inc x) x.LCF

/-- What PDOC reports for a Quebec employee. `cpp` and `cpp2` are QPP. -/
structure Output where
  fed : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- `T1` for a salaried pay period. -/
def salaryT1 (e : Edition) (x : Deduction.Input) : Int :=
  T1 e x.TC (Deduction.A e.forQuebec x) (Deduction.cppCreditBase e.forQuebec x)
    (Deduction.eiCreditBase e.forQuebec x) (qpipCredit e x.QPIPYTD (x.I + x.adjIP) (x.P * qpipOn e (x.I + x.adjIP))) (x.P * x.I) x.extras

/-- A salaried pay period. -/
def deductions (e : Edition) (x : Deduction.Input) : Output :=
  { fed := roundDiv (salaryT1 e x) x.P, cpp := Deduction.C e.forQuebec x,
    cpp2 := Deduction.C2 e.forQuebec x, ei := Deduction.EI e.forQuebec x }

/-- `T1` for a commission payment. -/
def commissionT1 (e : Edition) (x : Commission.Input) : Int :=
  T1 e x.TC (Commission.A e.forQuebec x) (Commission.cppBase e.forQuebec x)
    (Commission.eiBase e.forQuebec x) (qpipBase e (qpipOn e (x.I1 + x.adjIP1))) x.I1 x.extras

/-- A commission payment. -/
def commission (e : Edition) (x : Commission.Input) : Output :=
  { fed := roundDiv (commissionT1 e x * x.G) x.I1, cpp := Commission.C e.forQuebec x,
    cpp2 := Commission.C2 e.forQuebec x, ei := Commission.EI e.forQuebec x }

/-- What PDOC reports for a Quebec pay with a bonus. `cpp` is QPP. -/
structure BonusOutput where
  fed : Int
  fedB : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- `T1` on the regular pay when a bonus is paid with it. -/
def bonusRegT1 (e : Edition) (y : Bonus.Input) : Int :=
  T1 e y.pay.TC (Bonus.Areg e.forQuebec y) (Bonus.regCppBase e.forQuebec y)
    (Bonus.regEiBase e.forQuebec y) (qpipCredit e y.pay.QPIPYTD (y.pay.I + y.pay.adjIP + y.B)
      (y.pay.P * qpipOn e (y.pay.I + y.pay.adjIP))) (y.pay.P * y.pay.I) y.pay.extras

/-- `T1` without the bonus payable now (step 2). -/
def bonusStep2 (e : Edition) (y : Bonus.Input) : Int :=
  T1 e y.pay.TC (Bonus.A2 e.forQuebec y)
    (Bonus.stepCppBase e.forQuebec y (Bonus.bonusCppBase e.forQuebec y.B1))
    (Bonus.stepEiBase e.forQuebec y (Bonus.eiOn e.forQuebec y.B1))
    (qpipCredit e y.pay.QPIPYTD (y.pay.I + y.pay.adjIP + y.B)
      (y.pay.P * qpipOn e (y.pay.I + y.last + y.pay.adjIP) + qpipOn e y.B1)) (y.pay.P * (y.pay.I + y.last) + y.B1) y.pay.extras

/-- `T1` with the bonus payable now (step 1). -/
def bonusStep1 (e : Edition) (y : Bonus.Input) : Int :=
  T1 e y.pay.TC (Bonus.A1 e.forQuebec y)
    (Bonus.stepCppBase e.forQuebec y
      (Bonus.bonusCppBase e.forQuebec y.B1 + Bonus.bonusCppBase e.forQuebec y.B))
    (Bonus.stepEiBase e.forQuebec y (Bonus.eiOn e.forQuebec y.B1 + Bonus.eiOn e.forQuebec y.B))
    (qpipCredit e y.pay.QPIPYTD (y.pay.I + y.pay.adjIP + y.B)
      (y.pay.P * qpipOn e (y.pay.I + y.last + y.pay.adjIP) + qpipOn e y.B1 + qpipOn e y.B))
    (y.pay.P * (y.pay.I + y.last) + y.B1 + y.B) y.pay.extras

/-- A pay with a bonus. -/
def bonus (e : Edition) (y : Bonus.Input) : BonusOutput :=
  { fed := roundDiv (bonusRegT1 e y) y.pay.P
    fedB := if Bonus.A1 e.forQuebec y ≤ Bonus.flatLimit then max 0 (roundDiv (10 * (y.B - y.F3)) 100)
      else max 0 (bonusStep1 e y - bonusStep2 e y)
    cpp := Bonus.C e.forQuebec y, cpp2 := Bonus.C2 e.forQuebec y, ei := Bonus.EI e.forQuebec y }

/-! ## Theorems for every edition -/

/-- Over any sequence of pay cheques, total QPP deducted stays between zero
and the annual maximum for the employee's pensionable months. -/
theorem qppYear_bounded (e : Edition) (x : Deduction.Input) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ Deduction.cppMaxTotal e.forQuebec x) :
    0 ≤ Deduction.cppYear e.forQuebec x d pays ∧
      Deduction.cppYear e.forQuebec x d pays ≤ Deduction.cppMaxTotal e.forQuebec x :=
  Deduction.cppYear_bounded e.forQuebec x pays d h0 h1

/-- Over any sequence of pay cheques, total EI deducted stays between zero
and Quebec's annual maximum. -/
theorem eiYear_bounded (e : Edition) (x : Deduction.Input) (pays : List Int) (d : Int) (hm : x.moved = false)
    (h0 : 0 ≤ d) (h1 : d ≤ e.quebec.eiMaxPremium) :
    0 ≤ Deduction.eiYear e.forQuebec x d pays ∧
      Deduction.eiYear e.forQuebec x d pays ≤ e.quebec.eiMaxPremium :=
  Deduction.eiYear_bounded e.forQuebec x pays d hm h0 h1

/-- Annual federal tax is never negative, with or without extra deductions and credits. -/
theorem T1_nonneg (e : Edition) (tc a cb eb ip inc : Int) (x : Extras := {}) :
    0 ≤ T1 e tc a cb eb ip inc x := by
  unfold T1 abate
  omega

/-- Federal tax on a commission payment is never negative. -/
theorem commission_fed_nonneg (e : Edition) (x : Commission.Input) (hG : 0 ≤ x.G) (hI : 0 < x.I1) :
    0 ≤ (commission e x).fed := by
  have h : 0 ≤ commissionT1 e x := by unfold commissionT1; apply T1_nonneg
  exact roundDiv_nonneg _ _ (Int.mul_nonneg h hG) hI

/-- Federal tax on a bonus is never negative. -/
theorem fedB_nonneg (e : Edition) (y : Bonus.Input) : 0 ≤ (bonus e y).fedB := by
  unfold bonus roundDiv
  simp only
  split <;> omega

/-! ## What should hold for each edition -/

/-- The published QPP, EI and QPIP maximums are what the published ceilings
and rates give, and the abatement leaves 83.5% of `T3`, to within half a
cent. -/
structure Verified (e : Edition) : Prop where
  qppAndEi : Deduction.MaximumsConsistent e.forQuebec
  qpip : e.quebec.qpipMaxPremium
    = roundDiv (e.quebec.qpipRate * e.quebec.qpipMaxInsurable) 100000
  abatement : ∀ t : Int, 0 ≤ t →
    -500 ≤ 1000 * abate e t - 835 * t ∧ 1000 * abate e t - 835 * t ≤ 500

end Quebec

end TaxLean
