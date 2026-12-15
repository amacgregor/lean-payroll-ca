import TaxLean.Rules.Ontario

/-!
# Per-pay-period deductions, T4127 Option 1, Ontario, salaried

The full pay-period calculation: CPP, CPP2, EI, federal tax and Ontario tax,
for any `Year`. It follows T4127 chapters 4, 6 and 7 step by step.

All amounts are in cents.

## Rounding

T4127 states rounding rules only for CPP, EI and the final tax amount. CRA's
Payroll Deductions Online Calculator (PDOC) does more than that. The rules
below were found by fitting an exact model to PDOC results (see
`Years/*/Pdoc.lean`), and they are the only combination tried that matches
all of them:

* Every product of a rate and an amount is rounded to the cent, half up.
* The CPP additional-contribution deduction `F5` is rounded to the cent.
* The CPP basic exemption per period is truncated to the cent (T4127 says so).

## CPP and EI tax credits with year-to-date amounts

T4127 "recommends" two adjustments to the credit `K2`. PDOC applies both:

* When year-to-date earnings reach the annual ceiling in this pay period
  (the YMPE for CPP, maximum insurable earnings for EI), the credit uses the
  annual maximum. PDOC tests the earnings, not the contributions.
  For CPP the test is "at or above" the ceiling. For EI it is "above".
* Otherwise the credit uses the greater of the annualised amount and the
  year-to-date amount.

## Not covered

Commission pay, Quebec, bonuses, `HD`, `F1`, `F2`, `K3`, `Y`, `L`,
labour-sponsored funds, and pensionable months other than 12.
-/

namespace TaxLean.Deduction

/-- What the employer knows for one pay period. Money is in cents. -/
structure Input where
  /-- Pay periods in the year. -/
  P : Int
  /-- Gross pay for the period. Also the pensionable and insurable earnings. -/
  I : Int
  /-- Federal total claim amount (TD1). -/
  TC : Int
  /-- Ontario total claim amount (TD1ON). -/
  TCP : Int
  /-- Employee RRSP / RPP contributions for the period. -/
  F : Int := 0
  /-- Union dues for the period. -/
  U1 : Int := 0
  /-- Pensionable earnings, year to date. -/
  PIYTD : Int := 0
  /-- CPP contributions, year to date. -/
  D : Int := 0
  /-- CPP2 contributions, year to date. -/
  D2 : Int := 0
  /-- EI premiums, year to date. -/
  D1 : Int := 0
  /-- Insurable earnings, year to date. -/
  IEYTD : Int := 0

/-- An employee with the basic claim amounts for the year and nothing else. -/
def basic (y : Year) (P I : Int) : Input :=
  { P := P, I := I, TC := y.fed.bpaMax, TCP := y.on.basicAmount }

/-! ## Chapter 6: CPP and CPP2 -/

/-- CPP basic exemption for the period: the annual exemption over `P`, third
decimal dropped. -/
def cppExemption (y : Year) (P : Int) : Int := y.cpp.exemption / P

/-- `C`: lesser of (i) the annual maximum less `D` and (ii) the rate times
`(PI − exemption)`, never negative. -/
def cpp (y : Year) (x : Input) : Int :=
  max 0 (min (y.cpp.maxTotal - x.D) (roundDiv (y.cpp.rate * (x.I - cppExemption y x.P)) 10000))

/-- `C2`: lesser of (i) the annual maximum less `D2` and (ii) the CPP2 rate
times `(PIYTD + PI − W)`, where `W` is the greater of `PIYTD` and the YMPE. -/
def cpp2 (y : Year) (x : Input) : Int :=
  max 0 (min (y.cpp.max2 - x.D2)
    (roundDiv (y.cpp.rate2 * (x.PIYTD + x.I - max x.PIYTD y.cpp.ympe)) 10000))

/-! ## Chapter 7: EI -/

/-- `EI`: lesser of (i) the annual maximum less `D1` and (ii) the rate times
insurable earnings. -/
def ei (y : Year) (x : Input) : Int :=
  max 0 (min (y.ei.maxPremium - x.D1) (roundDiv (y.ei.rate * x.I) 10000))

/-! ## Step 1: annual taxable income -/

/-- `F5 = C × (additional rate / total rate) + C2`. -/
def f5 (y : Year) (x : Input) : Int := roundDiv (y.cpp.addRate * cpp y x) y.cpp.rate + cpp2 y x

/-- Taxable income for the pay period. -/
def taxablePeriod (y : Year) (x : Input) : Int := x.I - x.F - f5 y x - x.U1

/-- `A = P × (I − F − F5 − U1)`. -/
def annualIncome (y : Year) (x : Input) : Int := x.P * taxablePeriod y x

/-! ## Credits for CPP and EI (`K2`, `K2P`) -/

/-- Annual base CPP contribution for the credit:
`P × C × (base rate / total rate)`, up to the maximum base contribution. The
maximum is used once pensionable earnings reach the YMPE. -/
def cppCreditBase (y : Year) (x : Input) : Int :=
  if x.PIYTD + x.I ≥ y.cpp.ympe then y.cpp.maxBase
  else min y.cpp.maxBase (roundDiv (y.cpp.baseRate * max (x.P * cpp y x) x.D) y.cpp.rate)

/-- Annual EI premium for the credit: `P × EI`, up to the maximum premium.
The maximum is used once insurable earnings pass the annual ceiling.

PDOC anomaly: when insurable earnings land exactly on the ceiling, PDOC uses
only the year-to-date premium `D1` and leaves out this period's premium. One
cent more or one cent less gives the full credit. This branch reproduces what
PDOC does; see `ei_ceiling_anomaly` in `Years/Y2027/Findings.lean`. -/
def eiCreditBase (y : Year) (x : Input) : Int :=
  if x.IEYTD + x.I > y.ei.maxInsurable then y.ei.maxPremium
  else if x.IEYTD + x.I = y.ei.maxInsurable then x.D1
  else min y.ei.maxPremium (max (x.P * ei y x) x.D1)

/-! ## Steps 2 and 3: federal tax -/

/-- The lowest federal rate. Credits are computed at this rate. -/
def fedLow (y : Year) : Int := y.fed.brackets.first.rate

/-- `K1 = lowest rate × TC`. -/
def k1 (y : Year) (x : Input) : Int := roundDiv (fedLow y * x.TC) 10000

/-- `K2`: the lowest rate on the CPP credit base plus the same on the EI
credit base. -/
def k2 (y : Year) (x : Input) : Int :=
  roundDiv (fedLow y * cppCreditBase y x) 10000 + roundDiv (fedLow y * eiCreditBase y x) 10000

/-- `K4`: the lowest rate on the lesser of annual employment income and the
Canada employment amount. -/
def k4 (y : Year) (x : Input) : Int := roundDiv (fedLow y * min (x.P * x.I) y.fed.cea) 10000

/-- `T3 = (R × A) − K − K1 − K2 − K4`, never negative. With no
labour-sponsored funds credit, `T1 = T3`. -/
def fedAnnual (y : Year) (x : Input) : Int :=
  max 0 (y.fed.brackets.rateTax (annualIncome y x) - k1 y x - k2 y x - k4 y x)

/-! ## Steps 4 and 5: Ontario tax -/

/-- The lowest Ontario rate. -/
def onLow (y : Year) : Int := y.on.brackets.first.rate

/-- `K1P = lowest rate × TCP`. -/
def k1p (y : Year) (x : Input) : Int := roundDiv (onLow y * x.TCP) 10000

/-- `K2P`: the lowest Ontario rate applied to the same bases as `K2`. -/
def k2p (y : Year) (x : Input) : Int :=
  roundDiv (onLow y * cppCreditBase y x) 10000 + roundDiv (onLow y * eiCreditBase y x) 10000

/-- `T4 = (V × A) − KP − K1P − K2P`, never negative. -/
def onBasic (y : Year) (x : Input) : Int :=
  max 0 (y.on.brackets.rateTax (annualIncome y x) - k1p y x - k2p y x)

/-- `T2 = T4 + V1 + V2 − S`, never negative. -/
def onAnnual (y : Year) (x : Input) : Int :=
  max 0 (onBasic y x + Ontario.surtax y.on (onBasic y x)
    + Ontario.healthPremium (annualIncome y x)
    - Ontario.reduction y.on (onBasic y x + Ontario.surtax y.on (onBasic y x)))

/-! ## Step 6: deductions for the pay period -/

/-- Federal tax for the pay period: `T1 / P`, rounded to the cent. -/
def fedTax (y : Year) (x : Input) : Int := roundDiv (fedAnnual y x) x.P

/-- Ontario tax for the pay period: `T2 / P`, rounded to the cent. -/
def onTax (y : Year) (x : Input) : Int := roundDiv (onAnnual y x) x.P

/-- The five amounts PDOC reports for a pay period. -/
structure Output where
  fed : Int
  prov : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- The whole calculation. -/
def deductions (y : Year) (x : Input) : Output :=
  { fed := fedTax y x, prov := onTax y x, cpp := cpp y x, cpp2 := cpp2 y x, ei := ei y x }

/-- Pay left after all five deductions. -/
def netPay (y : Year) (x : Input) : Int :=
  x.I - x.F - x.U1 - fedTax y x - onTax y x - cpp y x - cpp2 y x - ei y x

/-! ## Theorems for every year

These use no yearly amount in their proofs, so they hold for any `Year`
value at all, including years that do not exist yet. -/

/-- One pay period cannot push CPP contributions past the annual maximum. -/
theorem cpp_cap (y : Year) (x : Input) (h1 : x.D ≤ y.cpp.maxTotal) :
    0 ≤ cpp y x ∧ x.D + cpp y x ≤ y.cpp.maxTotal := by
  unfold cpp
  omega

/-- One pay period cannot push CPP2 contributions past the annual maximum. -/
theorem cpp2_cap (y : Year) (x : Input) (h1 : x.D2 ≤ y.cpp.max2) :
    0 ≤ cpp2 y x ∧ x.D2 + cpp2 y x ≤ y.cpp.max2 := by
  unfold cpp2
  omega

/-- One pay period cannot push EI premiums past the annual maximum. -/
theorem ei_cap (y : Year) (x : Input) (h1 : x.D1 ≤ y.ei.maxPremium) :
    0 ≤ ei y x ∧ x.D1 + ei y x ≤ y.ei.maxPremium := by
  unfold ei
  omega

/-- CPP year-to-date after a list of pay cheques, starting from `d`. -/
def cppYear (y : Year) (P tc tcp : Int) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest =>
    cppYear y P tc tcp (d + cpp y { P := P, I := i, TC := tc, TCP := tcp, D := d }) rest

/-- EI year-to-date after a list of pay cheques, starting from `d`. -/
def eiYear (y : Year) (P tc tcp : Int) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest =>
    eiYear y P tc tcp (d + ei y { P := P, I := i, TC := tc, TCP := tcp, D1 := d }) rest

/-- Over any sequence of pay cheques, of any amounts and any length, total
CPP deducted stays between zero and the annual maximum. -/
theorem cppYear_bounded (y : Year) (P tc tcp : Int) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ y.cpp.maxTotal) :
    0 ≤ cppYear y P tc tcp d pays ∧ cppYear y P tc tcp d pays ≤ y.cpp.maxTotal := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ cpp y { P := P, I := i, TC := tc, TCP := tcp, D := d }
        ∧ d + cpp y { P := P, I := i, TC := tc, TCP := tcp, D := d } ≤ y.cpp.maxTotal :=
      cpp_cap y { P := P, I := i, TC := tc, TCP := tcp, D := d } h1
    exact ih _ (by omega) (by omega)

/-- Over any sequence of pay cheques, total EI deducted stays between zero
and the annual maximum. -/
theorem eiYear_bounded (y : Year) (P tc tcp : Int) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ y.ei.maxPremium) :
    0 ≤ eiYear y P tc tcp d pays ∧ eiYear y P tc tcp d pays ≤ y.ei.maxPremium := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ ei y { P := P, I := i, TC := tc, TCP := tcp, D1 := d }
        ∧ d + ei y { P := P, I := i, TC := tc, TCP := tcp, D1 := d } ≤ y.ei.maxPremium :=
      ei_cap y { P := P, I := i, TC := tc, TCP := tcp, D1 := d } h1
    exact ih _ (by omega) (by omega)

/-- Federal tax for the period is never negative. -/
theorem fedTax_nonneg (y : Year) (x : Input) (hP : 0 < x.P) : 0 ≤ fedTax y x :=
  roundDiv_nonneg _ _ (by unfold fedAnnual; omega) hP

/-- Ontario tax for the period is never negative. -/
theorem onTax_nonneg (y : Year) (x : Input) (hP : 0 < x.P) : 0 ≤ onTax y x :=
  roundDiv_nonneg _ _ (by unfold onAnnual; omega) hP

/-! ## What should hold for each year

These depend on the year's amounts, so each year proves them again. -/

/-- More pay never means less CPP, all else equal. -/
def CppMono (y : Year) : Prop :=
  ∀ (x : Input) (i' : Int), x.I ≤ i' → cpp y x ≤ cpp y { x with I := i' }

/-- More pay never means less EI, all else equal. -/
def EiMono (y : Year) : Prop :=
  ∀ (x : Input) (i' : Int), x.I ≤ i' → ei y x ≤ ei y { x with I := i' }

/-- No CPP2 is due until year-to-date pensionable earnings pass the YMPE. -/
def Cpp2ZeroBelowYmpe (y : Year) : Prop :=
  ∀ x : Input, x.PIYTD + x.I ≤ y.cpp.ympe → cpp2 y x = 0

/-- The published maximums are what the published ceilings and rates give. -/
def MaximumsConsistent (y : Year) : Prop :=
  y.cpp.maxTotal = roundDiv (y.cpp.rate * (y.cpp.ympe - y.cpp.exemption)) 10000
  ∧ y.cpp.maxBase = roundDiv (y.cpp.baseRate * (y.cpp.ympe - y.cpp.exemption)) 10000
  ∧ y.cpp.max2 = roundDiv (y.cpp.rate2 * (y.cpp.yampe - y.cpp.ympe)) 10000
  ∧ y.ei.maxPremium = roundDiv (y.ei.rate * y.ei.maxInsurable) 10000

/-- With the basic claim amounts and nothing year-to-date, take-home pay on
`P` pay periods is never negative, for every gross amount. -/
def NetPayNonneg (y : Year) (P : Int) : Prop :=
  ∀ i : Int, 0 ≤ i → 0 ≤ netPay y (basic y P i)

end TaxLean.Deduction
