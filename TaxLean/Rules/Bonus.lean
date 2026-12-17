import TaxLean.Rules.Annual

/-!
# A bonus paid with a regular pay

T4127, "Tax calculation formulas for bonuses, retroactive pay increases, and
other non-periodic payments", regular method. The tax on the bonus is the
annual tax with the bonus less the annual tax without it. It is not divided
by the number of pay periods.

By T4127:

* CPP and EI are on the regular pay and the bonus together, with one basic
  exemption and one rounding. With no regular pay there is no exemption
  (`Input.noExemption`).
* With no regular pay the two steps use the most recent one (`Input.last`).
* `F5` is split between regular pay (`F5A`) and bonus (`F5B`) in proportion to
  pensionable earnings.
* Tax on the regular pay is the salaried calculation with `F5A` in place of `F5`.
* In the two bonus steps the CPP credit base is `P` times the base share of one
  period's contribution (rounded for the period, then multiplied), and the same
  for EI. Each bonus adds its own base contribution and premium. This is T4127's
  worked example.
* T4127's recommendations for the credits (`Rules/Deduction.lean`) apply to the
  whole pay period: when the pay with the bonus reaches the annual maximum, the
  credit is at the maximum for the regular pay and in both steps.
* If annual taxable income with the bonus is `$5,000` or less, the tax is a
  flat 15% of the bonus less `F3`: here 10% federal and 5% provincial, as PDOC
  divides it.

CRA's calculator does several of these in another way. Those branches have a
switch in `Quirks`, and were fitted to its results (`pdoc/*/bonus*.json`). Some
depend on the edition: `CalculatorRules` (`Params.lean`).

Known differences from PDOC, not modelled: in January 2026 the calculator sometimes
deducts one cent more than the CPP maximum when a bonus reaches it, and a few
results differ by one cent of tax on the bonus. Those records have a
`knownDifference` note in `pdoc/`.

A retroactive pay increase has its own rules: see `Rules/Retro.lean`.
-/

namespace TaxLean.Bonus

open Deduction

/-- A regular pay with a bonus. Money is in cents. -/
structure Input where
  /-- The regular pay for the period, with everything a salaried
  calculation needs. -/
  pay : Deduction.Input
  /-- `B`: the bonus payable now. -/
  B : Int
  /-- `F3`: RRSP, RPP and similar deductions taken from this bonus. -/
  F3 : Int := 0
  /-- `B1`: bonuses paid earlier in the year. -/
  B1 : Int := 0
  /-- `F4`: deductions taken from those earlier bonuses. -/
  F4 : Int := 0
  /-- `F5BYTD`: CPP additional contributions deducted from earlier bonuses. -/
  F5BYTD : Int := 0
  /-- The most recent regular pay, when there is none now: "If I = 0, use the most
  recent I". Only the tax on the bonus uses it, in both steps. -/
  last : Int := 0

/-- CPP at the full rate on an amount, with no exemption. -/
def cppOn (e : Edition) (amount : Int) : Int := roundDiv (e.cpp.rate * amount) 10000

/-- EI on an amount. -/
def eiOn (e : Edition) (amount : Int) : Int := max 0 (roundDiv (e.ei.rate * amount) 10000)

/-- The base-rate share of a CPP contribution. -/
def baseShare (e : Edition) (c : Int) : Int := roundDiv (e.cpp.baseRate * c) e.cpp.rate

/-- CPP on the bonus: not more than the room that the regular pay leaves under
the annual maximum. The calculator works out that room with the whole pay
(`Input.adjGross`), so income on a reserve can use it up without being
pensionable. -/
def cppOnBonus (e : Edition) (y : Input) : Int :=
  min (cppOn e y.B) (max 0 (cppMaxTotal e y.pay - y.pay.D
    - cppRegular e (y.pay.I + y.pay.adjGross - exemptionFor e y.pay)))

/-- `C`: CPP for the period, on regular pay and bonus. -/
def C (e : Edition) (y : Input) : Int :=
  if e.quirks.noBonusCppUnderExemption = true ∧ cppRegular e (y.pay.I + y.pay.adjPI - exemptionFor e y.pay) ≤ 0 then 0
  else max 0 (min (cppMaxTotal e y.pay - y.pay.D)
    (if e.quirks.bonusRoundedApart then
      cppRegular e (y.pay.I + y.pay.adjPI - exemptionFor e y.pay) + cppOnBonus e y
    else cppRegular e (y.pay.I + y.pay.adjPI + y.B - exemptionFor e y.pay)))

/-- `C2`: CPP2 for the period, on regular pay and bonus. -/
def C2 (e : Edition) (y : Input) : Int :=
  max 0 (min (cppMax2 e y.pay - y.pay.D2)
    (roundDiv (e.cpp.rate2 * (y.pay.PIYTD + (y.pay.I + y.pay.adjGross) + y.B - W e y.pay)) 10000))

/-- `EI`: the premium for the period, on regular pay and bonus. -/
def EI (e : Edition) (y : Input) : Int :=
  if eiMoved e y.pay then EIMoved e (y.pay.I + y.pay.adjIE + y.B) y.pay.IEYTD
  else max 0 (min (e.ei.maxPremium - y.pay.D1)
    (if e.quirks.bonusRoundedApart then max 0 (eiRegular e (y.pay.I + y.pay.adjIE)) + eiOn e y.B
    else eiRegular e (y.pay.I + y.pay.adjIE + y.B)))

/-- `F5`: the CPP additional contributions, deductible from income. -/
def F5 (e : Edition) (y : Input) : Int := roundDiv (e.cpp.addRate * C e y) e.cpp.rate + C2 e y

/-- `F5A`: the share of `F5` that belongs to the regular pay. -/
def F5A (e : Edition) (y : Input) : Int :=
  roundDiv (F5 e y * (y.pay.I + y.pay.adjGross)) (y.pay.I + y.pay.adjGross + y.B)

/-- `F5B`: the share of `F5` that belongs to the bonus. -/
def F5B (e : Edition) (y : Input) : Int := F5 e y - F5A e y

/-- Annual taxable income from the regular pay alone. -/
def Areg (e : Edition) (y : Input) : Int :=
  y.pay.P * (y.pay.I - y.pay.F - y.pay.F2 - F5A e y - y.pay.U1) - y.pay.extras.deductions

/-- PDOC: whether the edition's ceiling rule gives the maximum CPP credit for the
regular pay: pensionable earnings with this pay, and in some editions with
the bonus, have reached the YMPE. -/
def cppAtCeiling (e : Edition) (y : Input) : Bool :=
  e.pdoc.ceilingCredit && decide (y.pay.PIYTD + (y.pay.I + y.pay.adjPI)
    + (if e.pdoc.bonusInCppCeiling then y.B else 0) ≥ cppYmpe e y.pay)

/-- PDOC: the CPP credit base for the tax on the regular pay, without the ceiling
rule. -/
def regCppRunning (e : Edition) (y : Input) : Int :=
  min (cppMaxBase e y.pay) (baseShare e (max (y.pay.P * Deduction.C e y.pay) (y.pay.D + y.pay.DT)))

/-- CPP credit base for the tax on the regular pay. -/
def regCppBase (e : Edition) (y : Input) : Int :=
  if e.quirks.creditByEarnings = false then
    cppBaseText e y.pay (C e y) (baseShare e (y.pay.P * Deduction.C e y.pay))
  else if cppAtCeiling e y then
    cppCeilingBase e y.pay (if e.pdoc.bonusInCppCeiling then y.B else 0) (regCppRunning e y)
  else regCppRunning e y

/-- EI credit base for the tax on the regular pay. In PDOC the bonus does not
count in the ceiling test. -/
def regEiBase (e : Edition) (y : Input) : Int :=
  if e.quirks.creditByEarnings = false then
    eiBaseText e y.pay (EI e y) (y.pay.I + y.pay.adjIE + y.B) (y.pay.P * Deduction.EI e y.pay)
  else if e.pdoc.ceilingCredit && decide (y.pay.IEYTD + (y.pay.I + y.pay.adjIE) > e.ei.maxInsurable) then e.ei.maxPremium
  else if e.pdoc.ceilingCredit && decide (y.pay.IEYTD + (y.pay.I + y.pay.adjIE) = e.ei.maxInsurable) then y.pay.D1
  else min e.ei.maxPremium (max (y.pay.P * EIuncapped e y.pay) y.pay.D1)

/-- Annual federal tax on the regular pay. -/
def regT1 (e : Edition) (y : Input) : Int :=
  Annual.fedTax e y.pay.TC (Areg e y) (regCppBase e y) (regEiBase e y) (y.pay.P * y.pay.I) y.pay.extras

/-- Annual provincial tax on the regular pay. -/
def regT2 (e : Edition) (y : Input) : Int :=
  Annual.provTax e y.pay.province y.pay.TCP (Areg e y) (regCppBase e y) (regEiBase e y)
    (y.pay.P * y.pay.I) y.pay.extras

/-- Base CPP contribution on a bonus, for the credit. -/
def bonusCppBase (e : Edition) (amount : Int) : Int := baseShare e (cppOn e amount)

/-- The basic exemption in the bonus steps. The most recent pay had one, even if this
pay has none. -/
def stepExemption (e : Edition) (y : Input) : Int :=
  if y.last = 0 then exemptionFor e y.pay else cppExemption e y.pay.P

/-- PDOC: CPP on the regular pay alone, as the bonus steps count it: negative when
the pay is below the exemption for the period, and not limited by what is left
under the annual maximum (`pdoc/2027-01/earnings5.json`). The calculator also
counts income on a reserve here, even when that income is not pensionable
(`Input.adjGross`). -/
def stepRegularC (e : Edition) (y : Input) : Int :=
  (cppOn e (y.pay.I + y.last + y.pay.adjGross - stepExemption e y))

/-- PDOC: the lower limit on the CPP credit base in a bonus step. -/
def stepCppFloor (e : Edition) (y : Input) : Int :=
  match e.pdoc.bonusCppFloor with
  | .ignored => 0
  | .whole => y.pay.D + y.pay.DT
  | .baseShare => baseShare e (y.pay.D + y.pay.DT)

/-- PDOC: annual EI premium on the regular pay, as the bonus steps count it. -/
def stepRegularEi (e : Edition) (y : Input) : Int :=
  if e.pdoc.bonusEiPerPeriod then y.pay.P * eiOn e (y.pay.I + y.last + y.pay.adjIE)
  else eiOn e (y.pay.P * (y.pay.I + y.last + y.pay.adjIE))

/-- CPP credit base in a bonus step. `extra` is the base contribution on the
bonuses counted in that step. PDOC does not use the maximum early here, and
after a move between Quebec and another province its limit is the plain maximum
and not `K2R` (`pdoc/2027-01/transfer2.json`, `transfer3.json`). -/
def stepCppBase (e : Edition) (y : Input) (extra : Int) : Int :=
  if e.quirks.bonusStepCredit = false then
    cppBaseText e y.pay (C e y)
      (y.pay.P * baseShare e (max 0 (cppOn e (y.pay.I + y.last + y.pay.adjPI - stepExemption e y))) + extra)
  else min (if e.quirks.moveCredit then prorate e.cpp.maxBase y.pay.PM else cppMaxBase e y.pay)
    (max (y.pay.P * baseShare e (stepRegularC e y) + extra) (stepCppFloor e y))

/-- EI credit base in a bonus step. `extra` is the premium on the bonuses
counted in that step. -/
def stepEiBase (e : Edition) (y : Input) (extra : Int) : Int :=
  if e.quirks.bonusStepCredit = false then
    eiBaseText e y.pay (EI e y) (y.pay.I + y.pay.adjIE + y.B)
      (y.pay.P * eiOn e (y.pay.I + y.last + y.pay.adjIE) + extra)
  else min e.ei.maxPremium (max (stepRegularEi e y + extra) y.pay.D1)

/-- Step 2 income: annual taxable income without the bonus payable now. -/
def A2 (e : Edition) (y : Input) : Int :=
  max 0 (Areg e y + y.pay.P * y.last) + max 0 (y.B1 - y.F4 - y.F5BYTD)

/-- Step 1 income: annual taxable income with the bonus payable now. -/
def A1 (e : Edition) (y : Input) : Int := A2 e y + max 0 (y.B - y.F3 - F5B e y)

/-- Annual federal tax without the bonus (step 2). -/
def step2T1 (e : Edition) (y : Input) : Int :=
  Annual.fedTax e y.pay.TC (A2 e y) (stepCppBase e y (bonusCppBase e y.B1))
    (stepEiBase e y (eiOn e y.B1)) (y.pay.P * (y.pay.I + y.last) + y.B1) y.pay.extras

/-- Annual federal tax with the bonus (step 1). -/
def step1T1 (e : Edition) (y : Input) : Int :=
  Annual.fedTax e y.pay.TC (A1 e y) (stepCppBase e y (bonusCppBase e y.B1 + bonusCppBase e y.B))
    (stepEiBase e y (eiOn e y.B1 + eiOn e y.B)) (y.pay.P * (y.pay.I + y.last) + y.B1 + y.B) y.pay.extras

/-- Annual provincial tax without the bonus (step 2). -/
def step2T2 (e : Edition) (y : Input) : Int :=
  Annual.provTax e y.pay.province y.pay.TCP (A2 e y) (stepCppBase e y (bonusCppBase e y.B1))
    (stepEiBase e y (eiOn e y.B1)) (y.pay.P * (y.pay.I + y.last) + y.B1) y.pay.extras

/-- Annual provincial tax with the bonus (step 1). -/
def step1T2 (e : Edition) (y : Input) : Int :=
  Annual.provTax e y.pay.province y.pay.TCP (A1 e y)
    (stepCppBase e y (bonusCppBase e y.B1 + bonusCppBase e y.B))
    (stepEiBase e y (eiOn e y.B1 + eiOn e y.B)) (y.pay.P * (y.pay.I + y.last) + y.B1 + y.B) y.pay.extras

/-- Annual taxable income at or below this gets the flat rate. `$5,000`,
fixed in T4127 and not indexed. -/
def flatLimit : Int := 500000

/-- Federal tax on the bonus. Never negative: a small bonus that crosses a
bracket edge can lower the annual tax by the rounding of `K`, and CRA's
calculator then gives zero. -/
def fedBonus (e : Edition) (y : Input) : Int :=
  if A1 e y ≤ flatLimit then max 0 (roundDiv (10 * (y.B - y.F3)) 100) else max 0 (step1T1 e y - step2T1 e y)

/-- Provincial tax on the bonus, never negative. -/
def provBonus (e : Edition) (y : Input) : Int :=
  if A1 e y ≤ flatLimit then max 0 (roundDiv (5 * (y.B - y.F3)) 100) else max 0 (step1T2 e y - step2T2 e y)

/-- What PDOC reports for a pay with a bonus. -/
structure Output where
  /-- Federal tax on the regular pay. -/
  fed : Int
  /-- Provincial tax on the regular pay. -/
  prov : Int
  /-- Federal tax on the bonus. -/
  fedB : Int
  /-- Provincial tax on the bonus. -/
  provB : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- The whole calculation. -/
def deductions (e : Edition) (y : Input) : Output :=
  { fed := roundDiv (regT1 e y) y.pay.P, prov := roundDiv (regT2 e y) y.pay.P,
    fedB := fedBonus e y, provB := provBonus e y,
    cpp := C e y, cpp2 := C2 e y, ei := EI e y }

/-! ## Theorems for every edition -/

/-- A pay with a bonus cannot push CPP contributions past the annual
maximum. -/
theorem C_cap (e : Edition) (y : Input) (h1 : y.pay.D ≤ cppMaxTotal e y.pay) :
    0 ≤ C e y ∧ y.pay.D + C e y ≤ cppMaxTotal e y.pay := by
  unfold C
  split
  · omega
  · split <;> omega

/-- A pay with a bonus cannot push CPP2 contributions past the annual
maximum. -/
theorem C2_cap (e : Edition) (y : Input) (h1 : y.pay.D2 ≤ cppMax2 e y.pay) :
    0 ≤ C2 e y ∧ y.pay.D2 + C2 e y ≤ cppMax2 e y.pay := by
  unfold C2
  omega

/-- A pay with a bonus cannot push EI premiums past the annual maximum. -/
theorem EI_cap (e : Edition) (y : Input) (hm : y.pay.moved = false) (h1 : y.pay.D1 ≤ e.ei.maxPremium) :
    0 ≤ EI e y ∧ y.pay.D1 + EI e y ≤ e.ei.maxPremium := by
  simp only [EI, eiMoved, hm, Bool.false_and, Bool.false_eq_true, ite_false]
  omega

/-- By the published rules a bonus is the same as more regular pay for CPP, CPP2
and EI. -/
theorem contributions_as_pay (e : Edition) (y : Input) (h : e.quirks = {}) :
    C e y = Deduction.C e { y.pay with I := y.pay.I + y.B }
    ∧ C2 e y = Deduction.C2 e { y.pay with I := y.pay.I + y.B }
    ∧ EI e y = Deduction.EI e { y.pay with I := y.pay.I + y.B } := by
  have e1 : y.pay.I + y.B + y.pay.adjPI = y.pay.I + y.pay.adjPI + y.B := by omega
  have e2 : y.pay.PIYTD + (y.pay.I + y.B + y.pay.adjGross) = y.pay.PIYTD + (y.pay.I + y.pay.adjGross) + y.B := by omega
  have e3 : y.pay.I + y.B + y.pay.adjIE = y.pay.I + y.pay.adjIE + y.B := by omega
  simp only [C, C2, EI, Deduction.C, Deduction.C2, Deduction.EI, cppMaxTotal, cppMax2, W, cppYmpe,
    eiMoved, exemptionFor, h, e1, e2, e3]
  simp

/-- `F5A` and `F5B` add up to `F5`: nothing is lost in the split. -/
theorem F5_split (e : Edition) (y : Input) : F5A e y + F5B e y = F5 e y := by
  unfold F5B
  omega

/-- Tax on a bonus is never negative. -/
theorem bonusTax_nonneg (e : Edition) (y : Input) :
    0 ≤ fedBonus e y ∧ 0 ≤ provBonus e y := by
  unfold fedBonus provBonus roundDiv
  constructor <;> split <;> omega

/-- At or below the flat-rate limit, the tax is 15% of the bonus less `F3`, to
within a cent. -/
theorem flat_is_15_percent (e : Edition) (y : Input) (h : A1 e y ≤ flatLimit) (hB : y.F3 ≤ y.B) :
    -100 ≤ 100 * (fedBonus e y + provBonus e y) - 15 * (y.B - y.F3) ∧
    100 * (fedBonus e y + provBonus e y) - 15 * (y.B - y.F3) ≤ 100 := by
  unfold fedBonus provBonus
  simp only [h, ite_true, roundDiv]
  omega

end TaxLean.Bonus
