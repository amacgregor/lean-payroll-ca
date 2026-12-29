import TaxLean.Rules.Annual

/-!
# Commission pay

For an employee paid by commission who has filed Form TD1X. T4127 works
from the year's figures on that form, not from the pay period:

* annual taxable income is the total remuneration `I1` less the estimated
  deductions, the CPP additional contributions on `I1`, and the commission
  expenses `E`;
* the CPP and EI credits are worked out on `I1`;
* the tax on a commission payment `G` is the annual tax times `G / I1`.

CPP and EI are deducted from the payment itself. The CPP basic exemption is
the annual exemption times `N / 365`, where `N` is the number of days since
the last payment, and never less than the weekly exemption. In Quebec,
TP-1015.F has one exemption for regular pay periods, the annual one over `P`, and
it is used when `P` is given.

These rules follow the T4127 text with the same rounding as the salaried
rules. CRA's calculator (`pdoc/*/commission*.json`) has one more rule for the
credits: `Quirks.commissionCredit`.
-/

namespace TaxLean.Commission

open Deduction (EIMoved prorate cppRegular eiRegular lessOther baseAfterMove)

/-- A commission payment. Money is in cents. -/
structure Input where
  province : Province
  /-- `I1`: total remuneration for the year, from Form TD1X. -/
  I1 : Int
  /-- `E`: commission expenses for the year, from Form TD1X. -/
  E : Int
  /-- `G`: the commission payment. -/
  G : Int
  /-- `N`: days since the last commission payment, if known. -/
  N : Option Int := none
  /-- `P`: pay periods in the year, for QPP only. -/
  P : Option Int := none
  /-- Estimated RRSP and RPP contributions for the year. -/
  FA : Int := 0
  /-- `TC`: federal total claim amount. -/
  TC : Int
  /-- `TCP`: provincial total claim amount. -/
  TCP : Int
  /-- Pensionable earnings, year to date. -/
  PIYTD : Int := 0
  /-- `D`: CPP contributions, year to date. -/
  D : Int := 0
  /-- `D2`: CPP2 contributions, year to date. -/
  D2 : Int := 0
  /-- `DT` and `D2T`: contributions to the other plan after a move between
  Quebec and another province. See `Deduction.Input`. -/
  DT : Int := 0
  D2T : Int := 0
  /-- `D1`: EI premiums, year to date. -/
  D1 : Int := 0
  /-- A move between Quebec and another province: see `Deduction.Input`. -/
  moved : Bool := false
  /-- Insurable earnings, year to date. Needed after a move. -/
  IEYTD : Int := 0
  /-- `PM`: pensionable months. -/
  PM : Int := 12
  /-- `F2`: alimony or maintenance payments for the year. -/
  F2 : Int := 0
  /-- `U1`: union dues for the year. -/
  U1 : Int := 0
  /-- `L`: extra tax on this payment that the employee asked for. -/
  L : Int := 0
  /-- Annual deductions and credits that most employees do not have. -/
  extras : Extras := {}
  /-- What pensionable and insurable earnings have more than `G`. See
  `Deduction.Input`. -/
  adjPI : Int := 0
  adjIE : Int := 0
  /-- The same as `adjPI`, or what the whole payment has more than `G` to copy
  CRA's calculator, which uses that for `C2`. -/
  adjGross : Int := 0
  /-- What pensionable and insurable earnings for the year have more than
  `I1`. For income on a reserve CRA's calculator counts all of it in both, also
  when it is not pensionable. -/
  adjPI1 : Int := 0
  adjIE1 : Int := 0
  /-- The same for QPIP. -/
  adjIP1 : Int := 0

/-- The CPP basic exemption for this payment: the annual exemption times
`N / 365`, third decimal dropped, and at least the weekly exemption. With no
`N` it is the weekly exemption. With `P`, the annual exemption over `P`. -/
def exemption (e : Edition) (x : Input) : Int :=
  match x.P, x.N with
  | some p, _ => e.cpp.exemption / p
  | none, some n => max (e.cpp.exemption * n / 365) (e.cpp.exemption / 52)
  | none, none => e.cpp.exemption / 52

/-- `C`: CPP on the payment. -/
def C (e : Edition) (x : Input) : Int :=
  max 0 (min (lessOther e (prorate e.cpp.maxTotal x.PM) x.DT - x.D)
    (cppRegular e (x.G + x.adjPI - exemption e x)))

/-- `C2`: CPP2 on the payment. -/
def C2 (e : Edition) (x : Input) : Int :=
  max 0 (min (prorate e.cpp.max2 x.PM - x.D2T - x.D2)
    (roundDiv (e.cpp.rate2 * (x.PIYTD + (x.G + x.adjGross) - max x.PIYTD (prorate e.cpp.ympe x.PM))) 10000))

/-- `EI`: the premium on the payment. -/
def EI (e : Edition) (x : Input) : Int :=
  if x.moved && !e.quirks.moveEi then EIMoved e (x.G + x.adjIE) x.IEYTD
  else max 0 (min (e.ei.maxPremium - x.D1) (eiRegular e (x.G + x.adjIE)))

/-- `F5`: the CPP additional contributions for the year, estimated from
`I1`: the first additional contribution up to its maximum, plus CPP2. -/
def F5 (e : Edition) (x : Input) : Int :=
  min (prorate e.cpp.maxTotal x.PM - prorate e.cpp.maxBase x.PM)
      (max 0 (roundDiv (e.cpp.addRate * (x.I1 + x.adjPI1 - e.cpp.exemption)) 10000))
  + min (prorate e.cpp.max2 x.PM)
      (max 0 (roundDiv (e.cpp.rate2 * (x.I1 + x.adjPI1 - prorate e.cpp.ympe x.PM)) 10000))

/-- `A = I1 − F − F2 − F5 − U1 − HD − F1 − E`. -/
def A (e : Edition) (x : Input) : Int := 
  x.I1 - x.FA - x.F2 - F5 e x - x.U1 - x.extras.deductions - x.E

/-- Annual base CPP contribution on `I1`, for the credit. From July 2025 PDOC
takes year-to-date contributions if they are more. -/
def cppBase (e : Edition) (x : Input) : Int :=
  min (baseAfterMove e (prorate e.cpp.maxBase x.PM) x.DT)
    (max (if e.quirks.commissionCredit && e.pdoc.commissionCppFloor then x.D + x.DT else 0)
      (max 0 (roundDiv (e.cpp.baseRate * (x.I1 + x.adjPI1 - e.cpp.exemption)) 10000)))

/-- Annual EI premium on `I1`, for the credit. PDOC takes the year-to-date
premiums if they are more. -/
def eiBase (e : Edition) (x : Input) : Int :=
  min e.ei.maxPremium (max (if e.quirks.commissionCredit then x.D1 else 0) (roundDiv (e.ei.rate * (x.I1 + x.adjIE1)) 10000))

/-- `T1`: annual federal tax. -/
def T1 (e : Edition) (x : Input) : Int :=
  Annual.fedTax e x.TC (A e x) (cppBase e x) (eiBase e x) x.I1 x.extras

/-- `T2`: annual provincial tax. -/
def T2 (e : Edition) (x : Input) : Int :=
  Annual.provTax e x.province x.TCP (A e x) (cppBase e x) (eiBase e x) x.I1 x.extras

/-- Federal tax on the payment: `T1 / (I1 / G)`. -/
def fedTax (e : Edition) (x : Input) : Int := roundDiv (T1 e x * x.G) x.I1

/-- Provincial tax on the payment: `T2 / (I1 / G)`. -/
def provTax (e : Edition) (x : Input) : Int := roundDiv (T2 e x * x.G) x.I1

/-- The whole calculation. -/
def deductions (e : Edition) (x : Input) : Deduction.Output :=
  { fed := fedTax e x, prov := provTax e x, cpp := C e x, cpp2 := C2 e x, ei := EI e x }

/-! ## Theorems for every edition -/

/-- A commission payment cannot push CPP contributions past the annual
maximum. -/
theorem C_cap (e : Edition) (x : Input) (h1 : x.D ≤ lessOther e (prorate e.cpp.maxTotal x.PM) x.DT) :
    0 ≤ C e x ∧ x.D + C e x ≤ lessOther e (prorate e.cpp.maxTotal x.PM) x.DT := by
  unfold C
  omega

/-- A commission payment cannot push EI premiums past the annual maximum. -/
theorem EI_cap (e : Edition) (x : Input) (hm : x.moved = false) (h1 : x.D1 ≤ e.ei.maxPremium) :
    0 ≤ EI e x ∧ x.D1 + EI e x ≤ e.ei.maxPremium := by
  simp only [EI, hm, Bool.false_and, Bool.false_eq_true, ite_false]
  omega

/-- Federal tax on a commission payment is never negative. -/
theorem fedTax_nonneg (e : Edition) (x : Input) (hG : 0 ≤ x.G) (hI : 0 < x.I1) : 0 ≤ fedTax e x :=
  roundDiv_nonneg _ _ (Int.mul_nonneg (Annual.fedTax_nonneg ..) hG) hI

/-- Provincial tax on a commission payment is never negative. -/
theorem provTax_nonneg (e : Edition) (x : Input) (hG : 0 ≤ x.G) (hI : 0 < x.I1) : 0 ≤ provTax e x :=
  roundDiv_nonneg _ _ (Int.mul_nonneg (Annual.provTax_nonneg ..) hG) hI

/-- The exemption for a payment is never less than the weekly exemption. -/
theorem exemption_min (e : Edition) (x : Input) (h : x.P = none) : e.cpp.exemption / 52 ≤ exemption e x := by
  unfold exemption
  rw [h]
  cases x.N <;> simp only <;> omega

end TaxLean.Commission
