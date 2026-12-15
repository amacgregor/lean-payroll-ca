import TaxLean.Basic

/-!
# Per-pay-period deductions, T4127 (2027) Option 1, Ontario, salaried

This file encodes the full pay-period calculation: CPP, CPP2, EI, federal tax
and Ontario tax. It follows T4127 chapters 4, 6 and 7 step by step.

All amounts are in **cents**. Rates are written as integer fractions.

## Rounding

T4127 states rounding rules only for CPP, EI and the final tax amount. CRA's
Payroll Deductions Online Calculator (PDOC) does more than that. The rules
below were found by fitting an exact model to PDOC results (see
`PdocVectors.lean`), and they are the only combination tried that matches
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

/-- `n / d` rounded to the nearest integer, half up. Needs `d > 0`. -/
def roundDiv (n d : Int) : Int := (2 * n + d) / (2 * d)

/-- What the employer knows for one pay period. Money is in cents. -/
structure Input where
  /-- Pay periods in the year. -/
  P : Int
  /-- Gross pay for the period. Also the pensionable and insurable earnings. -/
  I : Int
  /-- Employee RRSP / RPP contributions for the period. -/
  F : Int := 0
  /-- Union dues for the period. -/
  U1 : Int := 0
  /-- Federal total claim amount (TD1). -/
  TC : Int := 1687900
  /-- Ontario total claim amount (TD1ON). -/
  TCP : Int := 1326100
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

/-! ## Chapter 6: CPP and CPP2 -/

/-- CPP basic exemption for the period: `$3,500 / P`, third decimal dropped. -/
def cppExemption (P : Int) : Int := 350000 / P

/-- `C`: lesser of (i) `$4,209.00 − D` and (ii) `0.0575 × (PI − exemption)`,
never negative. -/
def cpp (x : Input) : Int :=
  max 0 (min (420900 - x.D) (roundDiv (575 * (x.I - cppExemption x.P)) 10000))

/-- `C2`: lesser of (i) `$428.00 − D2` and (ii) `(PIYTD + PI − W) × 0.04`,
where `W` is the greater of `PIYTD` and the YMPE of `$76,700`. -/
def cpp2 (x : Input) : Int :=
  max 0 (min (42800 - x.D2)
    (roundDiv (4 * (x.PIYTD + x.I - max x.PIYTD 7670000)) 100))

/-! ## Chapter 7: EI -/

/-- `EI`: lesser of (i) `$1,161.12 − D1` and (ii) `0.0164 × IE`. -/
def ei (x : Input) : Int :=
  max 0 (min (116112 - x.D1) (roundDiv (164 * x.I) 10000))

/-! ## Step 1: annual taxable income -/

/-- `F5 = C × (0.0100 / 0.0575) + C2`. The ratio is `4 / 23`. -/
def f5 (x : Input) : Int := roundDiv (4 * cpp x) 23 + cpp2 x

/-- Taxable income for the pay period. -/
def taxablePeriod (x : Input) : Int := x.I - x.F - f5 x - x.U1

/-- `A = P × (I − F − F5 − U1)`. -/
def annualIncome (x : Input) : Int := x.P * taxablePeriod x

/-! ## Credits for CPP and EI (`K2`, `K2P`) -/

/-- Annual base CPP contribution for the credit: `P × C × (0.0475 / 0.0575)`,
maximum `$3,477.00`. The ratio is `19 / 23`. The maximum is used once
pensionable earnings reach the YMPE of `$76,700`. -/
def cppCreditBase (x : Input) : Int :=
  if x.PIYTD + x.I ≥ 7670000 then 347700
  else min 347700 (roundDiv (19 * max (x.P * cpp x) x.D) 23)

/-- Annual EI premium for the credit: `P × EI`, maximum `$1,161.12`. The
maximum is used once insurable earnings pass `$70,800`.

PDOC anomaly: when insurable earnings land exactly on `$70,800.00`, PDOC uses
only the year-to-date premium `D1` and leaves out this period's premium. One
cent more or one cent less gives the full credit. This branch reproduces what
PDOC does; see `ei_ceiling_anomaly` in `DeductionProps.lean`. -/
def eiCreditBase (x : Input) : Int :=
  if x.IEYTD + x.I > 7080000 then 116112
  else if x.IEYTD + x.I = 7080000 then x.D1
  else min 116112 (max (x.P * ei x) x.D1)

/-! ## Steps 2 and 3: federal tax -/

/-- `R × A − K` from Table 8.1, with `R × A` rounded to the cent. -/
def fedRateTax (a : Int) : Int :=
  if a ≤ 6004400 then roundDiv (1400 * a) 10000
  else if a ≤ 12008800 then roundDiv (2050 * a) 10000 - 390300
  else if a ≤ 18615700 then roundDiv (2600 * a) 10000 - 1050800
  else if a ≤ 26520300 then roundDiv (2900 * a) 10000 - 1609200
  else roundDiv (3300 * a) 10000 - 2670100

/-- `K1 = 0.14 × TC`. -/
def k1 (x : Input) : Int := roundDiv (1400 * x.TC) 10000

/-- `K2`: 14% of the CPP credit base plus 14% of the EI credit base. -/
def k2 (x : Input) : Int :=
  roundDiv (1400 * cppCreditBase x) 10000 + roundDiv (1400 * eiCreditBase x) 10000

/-- `K4`: 14% of the lesser of annual employment income and the Canada
employment amount of `$1,540`. -/
def k4 (x : Input) : Int := roundDiv (1400 * min (x.P * x.I) 154000) 10000

/-- `T3 = (R × A) − K − K1 − K2 − K4`, never negative. With no
labour-sponsored funds credit, `T1 = T3`. -/
def fedAnnual (x : Input) : Int :=
  max 0 (fedRateTax (annualIncome x) - k1 x - k2 x - k4 x)

/-! ## Steps 4 and 5: Ontario tax -/

/-- `V × A − KP` from Table 8.1, with `V × A` rounded to the cent. -/
def onRateTax (a : Int) : Int :=
  if a ≤ 5502300 then roundDiv (505 * a) 10000
  else if a ≤ 11004900 then roundDiv (915 * a) 10000 - 225600
  else if a ≤ 15000000 then roundDiv (1116 * a) 10000 - 446800
  else if a ≤ 22000000 then roundDiv (1216 * a) 10000 - 596800
  else roundDiv (1316 * a) 10000 - 816800

/-- `K1P = 0.0505 × TCP`. -/
def k1p (x : Input) : Int := roundDiv (505 * x.TCP) 10000

/-- `K2P`: the lowest Ontario rate applied to the same bases as `K2`. -/
def k2p (x : Input) : Int :=
  roundDiv (505 * cppCreditBase x) 10000 + roundDiv (505 * eiCreditBase x) 10000

/-- `T4 = (V × A) − KP − K1P − K2P`, never negative. -/
def onBasic (x : Input) : Int :=
  max 0 (onRateTax (annualIncome x) - k1p x - k2p x)

/-- `V1`, the Ontario surtax on `T4`. -/
def surtax (t4 : Int) : Int :=
  if t4 ≤ 594000 then 0
  else if t4 ≤ 760300 then roundDiv (20 * (t4 - 594000)) 100
  else roundDiv (20 * (t4 - 594000) + 36 * (t4 - 760300)) 100

/-- `V2`, the Ontario Health Premium on `A`. -/
def healthPremium (a : Int) : Int :=
  if a ≤ 2000000 then 0
  else if a ≤ 3600000 then lesser 30000 (roundDiv (6 * (a - 2000000)) 100)
  else if a ≤ 4800000 then lesser 45000 (30000 + roundDiv (6 * (a - 3600000)) 100)
  else if a ≤ 7200000 then lesser 60000 (45000 + roundDiv (25 * (a - 4800000)) 100)
  else if a ≤ 20000000 then lesser 75000 (60000 + roundDiv (25 * (a - 7200000)) 100)
  else lesser 90000 (75000 + roundDiv (25 * (a - 20000000)) 100)

/-- `S`, the Ontario tax reduction: lesser of (i) `T4 + V1` and
(ii) `2 × $306 − (T4 + V1)`, never negative. -/
def reduction (t : Int) : Int := max 0 (min t (61200 - t))

/-- `T2 = T4 + V1 + V2 − S`, never negative. -/
def onAnnual (x : Input) : Int :=
  let t4 := onBasic x
  let t := t4 + surtax t4
  max 0 (t + healthPremium (annualIncome x) - reduction t)

/-! ## Step 6: deductions for the pay period -/

/-- Federal tax for the pay period: `T1 / P`, rounded to the cent. -/
def fedTax (x : Input) : Int := roundDiv (fedAnnual x) x.P

/-- Ontario tax for the pay period: `T2 / P`, rounded to the cent. -/
def onTax (x : Input) : Int := roundDiv (onAnnual x) x.P

/-- The five amounts PDOC reports for a pay period. -/
structure Output where
  fed : Int
  prov : Int
  cpp : Int
  cpp2 : Int
  ei : Int
  deriving DecidableEq, Repr

/-- The whole calculation. -/
def deductions (x : Input) : Output :=
  { fed := fedTax x, prov := onTax x, cpp := cpp x, cpp2 := cpp2 x, ei := ei x }

/-- Pay left after all five deductions. -/
def netPay (x : Input) : Int :=
  x.I - x.F - x.U1 - fedTax x - onTax x - cpp x - cpp2 x - ei x

end TaxLean.Deduction
