import TaxLean.Rules.Extras
import TaxLean.Rules.Territorial

/-!
# Per-pay-period deductions, T4127 Option 1, salaried

The full pay-period calculation: CPP, CPP2, EI, federal tax and provincial
tax, for any `Edition` and any covered province. It follows T4127 chapters
4, 6 and 7 step by step.

Each definition is named with the symbol T4127 uses for that factor (`C`,
`EI`, `A`, `T3`, `T4`, ...). All amounts are in cents.

## Rounding

T4127 states rounding rules for CPP, EI and the final tax amount, and says that
"the results from formulas are rounded as each parenthesis is resolved". It does
not say how for each step. The rules below were found by fitting results from
CRA's Payroll Deductions Online Calculator (PDOC), and they are the only
combination tried that matches:

* Every product of a rate and an amount is rounded to the cent, half up.
* The CPP additional-contribution deduction `F5` is rounded to the cent.
* The CPP basic exemption per period is truncated to the cent (T4127 says so).

## Published rules and calculators

The rules follow the published text. Where a calculator does something else, the
definition has a branch for it, with a switch in `Quirks` (`Params.lean`).

## CPP and EI tax credits with year-to-date amounts

The credit `K2` is on annualised contributions, `P × C` and `P × EI`, with two
changes that T4127 recommends:

* In the pay period where contributions reach the annual maximum, and after it,
  the credit is on the annual maximum.
* From 2025, the credit is on at least the year-to-date contributions. T4127
  writes `D`; the rules take the base-rate share of `D`, as the year-to-date
  formula on the same page does, because the credit is for base contributions.

PDOC tests the earnings and not the contributions, and did not make the first
change in 2024: see `Quirks.creditByEarnings`.

## Pensionable months

`PM` is the number of months in the year for which CPP is required. The CPP
maximums and the YMPE are multiplied by `PM / 12` and rounded to the cent.
PDOC results for `PM` from 1 to 11 confirm the rounding.

## Moves between Quebec and another province

For an employee that the same employer moved during the year, `DT` and `D2T`
are the contributions to the other plan: QPP and QPP2 for an employee now
outside Quebec, CPP and CPP2 for one now in Quebec. `D` and `D2` are then
those to the present plan only. `PIYTD`, `IEYTD` and `D1` count both places.

* `C` and `C2`: T4127 takes the other plan's contributions, converted to this
  plan's rate, off the annual maximum.
* `K2R`, `K2RP` and `K2RQ`: the maximum of the credit base changes by the same
  contributions times the difference between the two base rates.
* PDOC uses `K2R` only in part: see `cppCeilingBase`.
* The EI maximum: see `EIMoved`.

## Factors that are always zero here

The bonus factors `B` and `B1`.

## Not covered

Quebec. Bonuses are in `Rules/Bonus.lean` and commission pay in
`Rules/Commission.lean`, and retroactive pay increases in `Rules/Retro.lean`.
-/

namespace TaxLean.Deduction

/-- What the employer knows for one pay period. Money is in cents. -/
structure Input where
  /-- Province of employment. -/
  province : Province
  /-- `P`: pay periods in the year. -/
  P : Int
  /-- `I`: pay for the period that income tax is on. -/
  I : Int
  /-- `TC`: federal total claim amount (TD1). -/
  TC : Int
  /-- `TCP`: provincial total claim amount. -/
  TCP : Int
  /-- `F`: employee RRSP / RPP contributions for the period. -/
  F : Int := 0
  /-- `U1`: union dues for the period. -/
  U1 : Int := 0
  /-- `PIYTD`: pensionable earnings, year to date. -/
  PIYTD : Int := 0
  /-- `D`: CPP contributions, year to date. -/
  D : Int := 0
  /-- `D2`: CPP2 contributions, year to date. -/
  D2 : Int := 0
  /-- Contributions to the other plan, year to date, for an employee that this
  employer moved between Quebec and another province: `DQ` in T4127 for an
  employee now outside Quebec, `D` for one now in Quebec. -/
  DT : Int := 0
  /-- The same for the second additional contributions: `D2Q` or `D2`. -/
  D2T : Int := 0
  /-- `D1`: EI premiums, year to date. -/
  D1 : Int := 0
  /-- Insurable earnings, year to date. -/
  IEYTD : Int := 0
  /-- Whether this employer moved the employee between Quebec and another
  province this year. -/
  moved : Bool := false
  /-- QPIP premiums, year to date. Quebec only. -/
  QPIPYTD : Int := 0
  /-- Whether the basic exemption does not apply: a bonus with no regular pay.
  T4127 Chapter 6 says to leave the exemption out then. -/
  noExemption : Bool := false
  /-- `PM`: months in the year for which CPP contributions are required. -/
  PM : Int := 12
  /-- `F2`: alimony or maintenance payments taken from this pay. -/
  F2 : Int := 0
  /-- `L`: extra tax for the pay period that the employee asked for. -/
  L : Int := 0
  /-- Annual deductions and credits that most employees do not have. -/
  extras : Extras := {}
  /-- `PI − I`: what pensionable earnings have more than `I`. An employer's
  RRSP contribution is pensionable and not taxed at source, and income on a
  reserve is usually the opposite, so it can be negative. -/
  adjPI : Int := 0
  /-- `IE − I`: what insurable earnings have more than `I`. -/
  adjIE : Int := 0
  /-- What earnings eligible for Quebec's QPIP have more than `I`. -/
  adjIP : Int := 0
  /-- What the pay for CPP2 and some credits has more than `I`. T4127 uses
  pensionable earnings for all of CPP, so this is the same as `adjPI`. CRA's
  calculator uses the whole pay, with income on a reserve that is not
  pensionable (`Quirks.wholePay`, `pdoc/*/earnings*.json`). -/
  adjGross : Int := 0

/-- An employee with the basic claim amounts and nothing else. -/
def basic (e : Edition) (province : Province) (P I : Int) : Input :=
  { province := province, P := P, I := I,
    TC := e.fed.bpaMax, TCP := (e.prov province).basicAmount }

/-! ## Chapter 6: CPP and CPP2 -/

/-- CPP basic exemption for the period: the annual exemption over `P`, third
decimal dropped. -/
def cppExemption (e : Edition) (P : Int) : Int := e.cpp.exemption / P

/-- The exemption for this pay. -/
def exemptionFor (e : Edition) (x : Input) : Int := if x.noExemption then 0 else cppExemption e x.P

/-- An annual CPP amount for `pm` pensionable months: the amount times
`pm / 12`, rounded to the cent. -/
def prorate (amount pm : Int) : Int := roundDiv (amount * pm) 12

/-- With twelve pensionable months nothing changes. -/
theorem prorate_full (amount : Int) : prorate amount 12 = amount := by
  unfold prorate roundDiv
  omega

/-- Twelve pensionable months or fewer never raise an annual amount. The
oracle refuses more than twelve. -/
theorem prorate_le (amount pm : Int) (ha : 0 ≤ amount) (h : pm ≤ 12) : prorate amount pm ≤ amount := by
  have : amount * pm ≤ amount * 12 := Int.mul_le_mul_of_nonneg_left h ha
  unfold prorate roundDiv
  omega

/-- The annual maximum `m` of this plan less `dt` contributed to the other
plan, converted to this plan's rate: `m − dt × rate / other rate`. Rounded
once, at the end. In `e.forQuebec` the other plan is CPP. -/
def lessOther (e : Edition) (m dt : Int) : Int :=
  if dt = 0 then m else roundDiv (m * e.quebec.qppRate - dt * e.cpp.rate) e.quebec.qppRate

/-- The maximum of the credit base in `K2R`, `K2RP` and `K2RQ`:
`m − dt × base rate / other rate + dt × other base rate / other rate`. -/
def baseAfterMove (e : Edition) (m dt : Int) : Int :=
  if dt = 0 then m
  else roundDiv (m * e.quebec.qppRate + dt * (e.quebec.qppBaseRate - e.cpp.baseRate)) e.quebec.qppRate

/-- Maximum total CPP contribution for the employee's pensionable months, less
what the other plan has had. -/
def cppMaxTotal (e : Edition) (x : Input) : Int := lessOther e (prorate e.cpp.maxTotal x.PM) x.DT

/-- Maximum base CPP contribution for the employee's pensionable months. -/
def cppMaxBase (e : Edition) (x : Input) : Int := baseAfterMove e (prorate e.cpp.maxBase x.PM) x.DT

/-- Maximum CPP2 contribution for the employee's pensionable months, less what
the other plan has had. CPP2 and QPP2 have the same rate. -/
def cppMax2 (e : Edition) (x : Input) : Int := prorate e.cpp.max2 x.PM - x.D2T

/-- The YMPE for the employee's pensionable months. -/
def cppYmpe (e : Edition) (x : Input) : Int := prorate e.cpp.ympe x.PM

/-- CPP at the full rate on regular pay less the exemption. See
`CppParams.minCent`. -/
def cppRegular (e : Edition) (amount : Int) : Int :=
  if e.cpp.minCent then centUp (e.cpp.rate * amount) 10000 else roundDiv (e.cpp.rate * amount) 10000

/-- `C`: lesser of (i) the annual maximum less `D` and (ii) the rate times
`(PI − exemption)`, never negative. -/
def C (e : Edition) (x : Input) : Int :=
  max 0 (min (cppMaxTotal e x - x.D) (cppRegular e (x.I + x.adjPI - exemptionFor e x)))

/-- `W`: the greater of `PIYTD` and the YMPE. -/
def W (e : Edition) (x : Input) : Int := max x.PIYTD (cppYmpe e x)

/-- `C2`: lesser of (i) the annual maximum less `D2` and (ii) the CPP2 rate
times `(PIYTD + PI − W)`, never negative. -/
def C2 (e : Edition) (x : Input) : Int :=
  max 0 (min (cppMax2 e x - x.D2) (roundDiv (e.cpp.rate2 * (x.PIYTD + (x.I + x.adjGross) - W e x)) 10000))

/-! ## Chapter 7: EI -/

/-- The EI rate times an amount. See `EiParams.minCent`. -/
def eiRegular (e : Edition) (amount : Int) : Int :=
  if e.ei.minCent then centUp (e.ei.rate * amount) 10000 else roundDiv (e.ei.rate * amount) 10000

/-- `EI` after a move between Quebec and another province, as T4127 Chapter 7
describes it, on insurable pay `ie` after `iytd` in both places: the annual maximum depends on where the first insurable earnings
up to the ceiling were paid, so this pay is insurable only for what is left of
the ceiling. CRA's calculator does not do this. It compares `D1` with the
full maximum of the present province, which is too much or too little for an
employee who reaches the ceiling (`Quirks.moveEi`). -/
def EIMoved (e : Edition) (ie iytd : Int) : Int :=
  max 0 (eiRegular e (min ie (max 0 (e.ei.maxInsurable - iytd))))

/-- Whether T4127's EI rule for a move applies. -/
def eiMoved (e : Edition) (x : Input) : Bool := x.moved && !e.quirks.moveEi

/-- `EI`: lesser of (i) the annual maximum less `D1` and (ii) the rate times
insurable earnings. After a move, `EIMoved`. -/
def EI (e : Edition) (x : Input) : Int :=
  if eiMoved e x then EIMoved e (x.I + x.adjIE) x.IEYTD
  else max 0 (min (e.ei.maxPremium - x.D1) (eiRegular e (x.I + x.adjIE)))

/-! ## Step 1: annual taxable income -/

/-- `F5 = C × (additional rate / total rate) + C2`. -/
def F5 (e : Edition) (x : Input) : Int := roundDiv (e.cpp.addRate * C e x) e.cpp.rate + C2 e x

/-- Taxable income for the pay period: `I − F − F2 − F5 − U1`. -/
def taxablePeriod (e : Edition) (x : Input) : Int := x.I - x.F - x.F2 - F5 e x - x.U1

/-- `A = P × (I − F − F2 − F5 − U1) − HD − F1`. -/
def A (e : Edition) (x : Input) : Int := x.P * taxablePeriod e x - x.extras.deductions

/-! ## Bases for the CPP and EI credits (`K2`, `K2P`) -/

/-- EI for the period before the annual maximum is applied. -/
def EIuncapped (e : Edition) (x : Input) : Int := max 0 (roundDiv (e.ei.rate * (x.I + x.adjIE)) 10000)

/-- PDOC's CPP credit base without the ceiling rule: the base-rate share of the
greater of the annualised contribution and the year-to-date contribution, up
to the maximum base contribution. -/
def cppRunning (e : Edition) (x : Input) : Int :=
  min (cppMaxBase e x) (roundDiv (e.cpp.baseRate * max (x.P * C e x) (x.D + x.DT)) e.cpp.rate)

/-- PDOC's EI credit base without the ceiling rule: the greater of the
annualised premium and the year-to-date premium, up to the maximum. The
annualised premium uses `EIuncapped`, not `EI`. -/
def eiRunning (e : Edition) (x : Input) : Int :=
  min e.ei.maxPremium (max (x.P * EIuncapped e x) x.D1)

/-- PDOC's credit base once pensionable earnings reach the YMPE: the maximum.
`running` is the base without this rule, and `lump` a bonus or retroactive
increase that counts in the test.

It is not that simple after a move between Quebec and another province.
CRA's calculator does this (`pdoc/*/transfer*.json`):

* If the pay before this one, with `lump`, had reached the YMPE: the plain
  maximum of the present plan.
* If not, so that the regular pay is what reaches it: `running`, if that is
  more than the plain maximum.
* Never more than `cppMaxBase`.

T4127 has only `cppMaxBase`, which is more than the plain maximum outside
Quebec and less in Quebec. -/
def cppCeilingBase (e : Edition) (x : Input) (lump running : Int) : Int :=
  if x.DT = 0 ∨ e.quirks.moveCredit = false then cppMaxBase e x
  else min (cppMaxBase e x) (if cppYmpe e x ≤ x.PIYTD + lump then prorate e.cpp.maxBase x.PM
    else max (prorate e.cpp.maxBase x.PM) running)

/-- The CPP credit base by T4127. `c` is all the CPP for this pay, and `annual`
the annualised base contribution. -/
def cppBaseText (e : Edition) (x : Input) (c annual : Int) : Int :=
  if cppMaxTotal e x ≤ x.D + c then cppMaxBase e x
  else min (cppMaxBase e x)
    (max annual (if e.creditFloor then roundDiv (e.cpp.baseRate * (x.D + x.DT)) e.cpp.rate else 0))

/-- Whether EI for the year has reached its maximum with this pay. `ei` is all the
EI for the pay and `ie` its insurable earnings. After a move the maximum depends
on where the earnings were, so the test is on them. -/
def eiReached (e : Edition) (x : Input) (ei ie : Int) : Bool :=
  if eiMoved e x then decide (e.ei.maxInsurable ≤ x.IEYTD + ie) else decide (e.ei.maxPremium ≤ x.D1 + ei)

/-- The EI credit base by T4127. -/
def eiBaseText (e : Edition) (x : Input) (ei ie annual : Int) : Int :=
  if eiReached e x ei ie then min e.ei.maxPremium (x.D1 + ei)
  else min e.ei.maxPremium (max annual (if e.creditFloor then x.D1 else 0))

/-- Annual base CPP contribution for the credit. PDOC uses the maximum once
pensionable earnings reach the YMPE. -/
def cppCreditBase (e : Edition) (x : Input) : Int :=
  match e.quirks.creditByEarnings with
  | false => cppBaseText e x (C e x) (roundDiv (e.cpp.baseRate * (x.P * C e x)) e.cpp.rate)
  | true =>
    match e.pdoc.ceilingCredit with
    | true => if x.PIYTD + (x.I + x.adjPI) ≥ cppYmpe e x then cppCeilingBase e x 0 (cppRunning e x) else cppRunning e x
    | false => cppRunning e x

/-- Annual EI premium for the credit. PDOC uses the maximum once insurable
earnings pass the annual ceiling.

PDOC anomaly (2026 and 2027): when insurable earnings land exactly on the
ceiling, PDOC uses only the year-to-date premium `D1` and leaves out this
period's premium. One cent more or one cent less gives the full credit. See
`ei_ceiling_anomaly` in `Editions/Jan2027/Findings.lean`. -/
def eiCreditBase (e : Edition) (x : Input) : Int :=
  match e.quirks.creditByEarnings with
  | false => eiBaseText e x (EI e x) (x.I + x.adjIE) (x.P * EI e x)
  | true =>
    match e.pdoc.ceilingCredit with
    | true =>
      if x.IEYTD + (x.I + x.adjIE) > e.ei.maxInsurable then e.ei.maxPremium
      else if x.IEYTD + (x.I + x.adjIE) = e.ei.maxInsurable then x.D1
      else eiRunning e x
    | false => eiRunning e x

/-! ## Steps 2 and 3: federal tax -/

/-- The lowest federal rate. Credits are computed at this rate. -/
def fedLow (e : Edition) : Int := e.fed.brackets.first.rate

/-- `K1 = lowest rate × TC`. -/
def K1 (e : Edition) (x : Input) : Int := roundDiv (fedLow e * x.TC) 10000

/-- `K2`: the lowest rate on the CPP credit base plus the same on the EI
credit base. -/
def K2 (e : Edition) (x : Input) : Int :=
  roundDiv (fedLow e * cppCreditBase e x) 10000 + roundDiv (fedLow e * eiCreditBase e x) 10000

/-- `K4`: the lowest rate on the lesser of annual employment income and the
Canada employment amount. -/
def K4 (e : Edition) (x : Input) : Int := roundDiv (fedLow e * min (x.P * x.I) e.fed.cea) 10000

/-- `T3 = (R × A) − K − K1 − K2 − K3 − K4`, never negative. -/
def T3 (e : Edition) (x : Input) : Int :=
  max 0 (e.fed.brackets.rateTax (A e x) - K1 e x - K2 e x - x.extras.K3 - K4 e x)

/-- `T1 = T3 − LCF`, never negative: annual federal tax. -/
def T1 (e : Edition) (x : Input) : Int := max 0 (T3 e x - x.extras.LCF)

/-! ## Steps 4 and 5: provincial tax -/

/-- The amounts of the employee's province. -/
def prov (e : Edition) (x : Input) : ProvinceParams := e.prov x.province

/-- The lowest provincial rate. -/
def provLow (e : Edition) (x : Input) : Int := (prov e x).brackets.first.rate

/-- `K1P = lowest rate × TCP`. -/
def K1P (e : Edition) (x : Input) : Int := roundDiv (provLow e x * x.TCP) 10000

/-- `K2P`: the lowest provincial rate applied to the same bases as `K2`. -/
def K2P (e : Edition) (x : Input) : Int :=
  roundDiv (provLow e x * cppCreditBase e x) 10000 + roundDiv (provLow e x * eiCreditBase e x) 10000

/-- `K4P`: provincial Canada employment credit (Yukon). -/
def K4P (e : Edition) (x : Input) : Int :=
  (prov e x).rule.K4P (provLow e x) (x.P * x.I) e.fed.cea

/-- `K5P`: provincial supplemental credit (Alberta). -/
def K5P (e : Edition) (x : Input) : Int := (prov e x).rule.K5P (K1P e x + K2P e x)

/-- `T4 = (V × A) − KP − K1P − K2P − K3P − K4P − K5P`, never negative. -/
def T4 (e : Edition) (x : Input) : Int :=
  max 0 ((prov e x).brackets.rateTax (A e x) - K1P e x - K2P e x - x.extras.K3P - K4P e x - K5P e x)

/-- `V1`: provincial surtax. -/
def V1 (e : Edition) (x : Input) : Int := (prov e x).rule.V1 (T4 e x)

/-- `V2`: provincial premium. -/
def V2 (e : Edition) (x : Input) : Int := (prov e x).rule.V2 (A e x)

/-- `S`: provincial tax reduction. Only British Columbia has an income test. -/
def S (e : Edition) (x : Input) : Int :=
  ((prov e x).rule.withDependants x.extras.dependants).S (T4 e x + V1 e x)
    (A e x + (if e.quirks.bcReductionBeforeHD then x.extras.HD else 0))

/-- `T2 = T4 + V1 + V2 − S − LCP`, never negative. -/
def T2 (e : Edition) (x : Input) : Int := max 0 (T4 e x + V1 e x + V2 e x - S e x - x.extras.LCP x.province)

/-! ## Step 6: deductions for the pay period -/

/-- Federal tax for the pay period: `T1 / P`, rounded to the cent. -/
def fedTax (e : Edition) (x : Input) : Int := roundDiv (T1 e x) x.P

/-- Provincial tax for the pay period: `T2 / P`, rounded to the cent. -/
def provTax (e : Edition) (x : Input) : Int := roundDiv (T2 e x) x.P

/-- `T`: total tax for the pay period, with the extra tax `L`. -/
def T (e : Edition) (x : Input) : Int := fedTax e x + provTax e x + x.L

/-- The five amounts PDOC reports for a pay period. -/
structure Output where
  fed : Int
  prov : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- The whole calculation. -/
def deductions (e : Edition) (x : Input) : Output :=
  { fed := fedTax e x, prov := provTax e x, cpp := C e x, cpp2 := C2 e x, ei := EI e x }

/-- Pay left after everything taken from it. -/
def netPay (e : Edition) (x : Input) : Int :=
  x.I - x.F - x.F2 - x.U1 - fedTax e x - provTax e x - x.L - C e x - C2 e x - EI e x

/-- Every factor of one calculation, for audit. Field names are the T4127
symbols. Cents. -/
structure Breakdown where
  C : Int
  C2 : Int
  EI : Int
  F5 : Int
  A : Int
  K1 : Int
  K2 : Int
  K4 : Int
  T3 : Int
  T1 : Int
  K1P : Int
  K2P : Int
  K4P : Int
  K5P : Int
  T4 : Int
  V1 : Int
  V2 : Int
  S : Int
  T2 : Int
  fedTax : Int
  provTax : Int
  T : Int
  netPay : Int
  deriving DecidableEq, Repr

/-- The calculation with every factor shown. -/
def breakdown (e : Edition) (x : Input) : Breakdown :=
  { C := C e x, C2 := C2 e x, EI := EI e x, F5 := F5 e x, A := A e x,
    K1 := K1 e x, K2 := K2 e x, K4 := K4 e x, T3 := T3 e x, T1 := T1 e x,
    K1P := K1P e x, K2P := K2P e x, K4P := K4P e x, K5P := K5P e x, T4 := T4 e x, V1 := V1 e x, V2 := V2 e x,
    S := S e x, T2 := T2 e x, fedTax := fedTax e x, provTax := provTax e x,
    T := T e x, netPay := netPay e x }

/-! ## Theorems for every edition

These use no yearly amount in their proofs, so they hold for any `Edition`
value at all, including editions that do not exist yet, and for every
province. -/

/-- One pay period cannot push CPP contributions past the annual maximum. -/
theorem C_cap (e : Edition) (x : Input) (h1 : x.D ≤ cppMaxTotal e x) :
    0 ≤ C e x ∧ x.D + C e x ≤ cppMaxTotal e x := by
  unfold C
  omega

/-- One pay period cannot push CPP2 contributions past the annual maximum. -/
theorem C2_cap (e : Edition) (x : Input) (h1 : x.D2 ≤ cppMax2 e x) :
    0 ≤ C2 e x ∧ x.D2 + C2 e x ≤ cppMax2 e x := by
  unfold C2
  omega

/-- One pay period cannot push EI premiums past the annual maximum. -/
theorem EI_cap (e : Edition) (x : Input) (hm : x.moved = false) (h1 : x.D1 ≤ e.ei.maxPremium) :
    0 ≤ EI e x ∧ x.D1 + EI e x ≤ e.ei.maxPremium := by
  simp only [EI, eiMoved, hm, Bool.false_and, Bool.false_eq_true, ite_false]
  omega

/-- CPP year-to-date after a list of pay cheques. `x` gives everything
except the pay and the year-to-date amount. -/
def cppYear (e : Edition) (x : Input) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest => cppYear e x (d + C e { x with I := i, D := d }) rest

/-- EI year-to-date after a list of pay cheques. -/
def eiYear (e : Edition) (x : Input) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest => eiYear e x (d + EI e { x with I := i, D1 := d }) rest

/-- Over any sequence of pay cheques, of any amounts and any length, total
CPP deducted stays between zero and the annual maximum for the employee's
pensionable months. -/
theorem cppYear_bounded (e : Edition) (x : Input) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ cppMaxTotal e x) :
    0 ≤ cppYear e x d pays ∧ cppYear e x d pays ≤ cppMaxTotal e x := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ C e { x with I := i, D := d } ∧ d + C e { x with I := i, D := d } ≤ cppMaxTotal e x :=
      C_cap e { x with I := i, D := d } h1
    exact ih _ (by omega) (by omega)

/-- Over any sequence of pay cheques, total EI deducted stays between zero
and the annual maximum. -/
theorem eiYear_bounded (e : Edition) (x : Input) (pays : List Int) (d : Int) (hm : x.moved = false)
    (h0 : 0 ≤ d) (h1 : d ≤ e.ei.maxPremium) :
    0 ≤ eiYear e x d pays ∧ eiYear e x d pays ≤ e.ei.maxPremium := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ EI e { x with I := i, D1 := d } ∧ d + EI e { x with I := i, D1 := d } ≤ e.ei.maxPremium :=
      EI_cap e { x with I := i, D1 := d } hm h1
    exact ih _ (by omega) (by omega)

/-- Federal tax for the period is never negative. -/
theorem fedTax_nonneg (e : Edition) (x : Input) (hP : 0 < x.P) : 0 ≤ fedTax e x :=
  roundDiv_nonneg _ _ (by unfold T1; omega) hP

/-- Provincial tax for the period is never negative, in every province. -/
theorem provTax_nonneg (e : Edition) (x : Input) (hP : 0 < x.P) : 0 ≤ provTax e x :=
  roundDiv_nonneg _ _ (by unfold T2; omega) hP

/-! ## What should hold for each edition

These depend on the edition's amounts, so each edition proves them again. -/

/-- More pay never means less CPP, all else equal. -/
def CMono (e : Edition) : Prop :=
  ∀ (x : Input) (i' : Int), x.I ≤ i' → C e x ≤ C e { x with I := i' }

/-- More pay never means less EI, all else equal. -/
def EIMono (e : Edition) : Prop :=
  ∀ (x : Input) (i' : Int), x.I ≤ i' → EI e x ≤ EI e { x with I := i' }

/-- A rate that is not negative is enough for `CMono`. -/
theorem cMono_of (e : Edition) (hr : 0 ≤ e.cpp.rate) : CMono e := by
  intro x i' h
  have hm : e.cpp.rate * (x.I + x.adjPI - exemptionFor e x) ≤ e.cpp.rate * (i' + x.adjPI - exemptionFor e x) :=
    Int.mul_le_mul_of_nonneg_left (by omega) hr
  have hc : cppRegular e (x.I + x.adjPI - exemptionFor e x) ≤ cppRegular e (i' + x.adjPI - exemptionFor e x) := by
    unfold cppRegular
    split
    · simp only [centUp_eq, roundDiv]; omega
    · unfold roundDiv; omega
  have h1 : C e { x with I := i' } = max 0 (min (cppMaxTotal e x - x.D)
    (cppRegular e (i' + x.adjPI - exemptionFor e x))) := rfl
  rw [h1]
  unfold C
  omega

/-- The same for `EIMono`, also after a move. -/
theorem eiMono_of (e : Edition) (hr : 0 ≤ e.ei.rate) : EIMono e := by
  intro x i' h
  have hm : ∀ a b : Int, a ≤ b → eiRegular e a ≤ eiRegular e b := by
    intro a b hab
    have := Int.mul_le_mul_of_nonneg_left hab hr
    unfold eiRegular
    split
    · simp only [centUp_eq, roundDiv]; omega
    · unfold roundDiv; omega
  have h1 : EI e { x with I := i' } = if eiMoved e x then EIMoved e (i' + x.adjIE) x.IEYTD
    else max 0 (min (e.ei.maxPremium - x.D1) (eiRegular e (i' + x.adjIE))) := rfl
  rw [h1]
  unfold EI EIMoved
  have h2 := hm (x.I + x.adjIE) (i' + x.adjIE) (by omega)
  have h3 := hm (min (x.I + x.adjIE) (max 0 (e.ei.maxInsurable - x.IEYTD)))
    (min (i' + x.adjIE) (max 0 (e.ei.maxInsurable - x.IEYTD))) (by omega)
  split <;> omega

/-- No CPP2 is due until year-to-date pensionable earnings pass the YMPE. -/
def C2ZeroBelowYmpe (e : Edition) : Prop :=
  ∀ x : Input, x.PIYTD + (x.I + x.adjGross) ≤ cppYmpe e x → C2 e x = 0

/-- The published maximums are what the published ceilings and rates give. -/
def MaximumsConsistent (e : Edition) : Prop :=
  e.cpp.maxTotal = roundDiv (e.cpp.rate * (e.cpp.ympe - e.cpp.exemption)) 10000
  ∧ e.cpp.maxBase = roundDiv (e.cpp.baseRate * (e.cpp.ympe - e.cpp.exemption)) 10000
  ∧ e.cpp.max2 = roundDiv (e.cpp.rate2 * (e.cpp.yampe - e.cpp.ympe)) 10000
  ∧ e.ei.maxPremium = roundDiv (e.ei.rate * e.ei.maxInsurable) 10000

/-- With the basic claim amounts and nothing year-to-date, take-home pay on
`P` pay periods is never negative, for every gross amount. -/
def NetPayNonneg (e : Edition) (province : Province) (P : Int) : Prop :=
  ∀ i : Int, 0 ≤ i → 0 ≤ netPay e (basic e province P i)

/-- Take-home pay is never negative after the payroll tax that employees in the Northwest
Territories and Nunavut pay on the same pay. -/
def NetPayNonnegTerritorial (e : Edition) (province : Province) (P : Int) : Prop :=
  ∀ i : Int, 0 ≤ i → 0 ≤ netPay e (basic e province P i) - Territorial.tax i

end TaxLean.Deduction
