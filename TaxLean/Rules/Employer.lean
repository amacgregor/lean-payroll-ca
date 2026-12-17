import TaxLean.Rules.QuebecTax
import TaxLean.Rules.Commission

/-!
# Employer amounts

What the employer pays on top of the employee's deductions:

* CPP, CPP2, QPP and QPP2: the same as the employee's, so there is no
  definition here.
* EI: 1.4 times the employee's premium, or a lower multiple for an employer
  with a reduced rate. CRA's calculator multiplies the premium after it is
  rounded, and rounds again (`pdoc/2027-01/employer1.json`).
* QPIP and the health services fund, for employees in Quebec: TP-1015.F,
  sections 4.2 and 5.

Payroll taxes of other provinces, such as Ontario's Employer Health Tax, are by the
year and not by the pay. They are in `TaxLean/PayrollTax.lean`.
-/

namespace TaxLean.Employer

/-- The usual employer multiple for EI: 1.4, in parts per 10,000. -/
def eiMultiple : Int := 14000

/-- The employer's EI premium. `ei` is the employee's premium for the period,
and `multiple` the employer's multiple in parts per 10,000. -/
def ei (multiple ei : Int) : Int := roundDiv (multiple * ei) 10000

/-! ## QPIP -/

/-- `Ap1` as the guide gives it: the employer's rate times eligible pay.
`ytd` is the employer's premiums so far this year. -/
def qpipGuide (e : Edition) (eligible ytd : Int) : Int :=
  max 0 (min (e.quebec.qpipEmployerMax - ytd) (roundDiv (e.quebec.qpipEmployerRate * eligible) 100000))

/-- `Ap1`: by the guide, or as WebRAS gives it (`Quirks.employerQpip`): 1.4 times the employee's rounded premium. That
is exact for the 2026 and 2027 rates. WebRAS no longer offers earlier years,
whose rates are not in that proportion, so those use the guide's formula. -/
def qpip (e : Edition) (premium eligible ytd : Int) : Int :=
  if e.quirks.employerQpip = true ∧ 10 * e.quebec.qpipEmployerRate = 14 * e.quebec.qpipRate then
    max 0 (min (e.quebec.qpipEmployerMax - ytd) (roundDiv (14 * premium) 10))
  else qpipGuide e eligible ytd

/-- The employer's premiums so far, when only the employee's are known. -/
def qpipYtd (e : Edition) (employeeYtd : Int) : Int :=
  min e.quebec.qpipEmployerMax (roundDiv (e.quebec.qpipEmployerRate * employeeYtd) e.quebec.qpipRate)

/-! ## Quebec's health services fund -/

/-- The kinds of employer that have their own rate. -/
inductive Sector where
  | general
  /-- More than half of the payroll is in the primary and manufacturing
  sectors. -/
  | primary
  | publicSector
  deriving DecidableEq, Repr

/-- `S` as WebRAS uses it (`Quirks.hsfRounding`): total payroll in millions of dollars, rounded half
up to two decimals. In hundredths, for a payroll in cents. The guide does not
mention this rounding. It was found from WebRAS's results: at $2,814,999.99
the rate is 2.34%, and at $2,815,000.00 it is 2.35%. -/
def hsfMillions (payroll : Int) : Int := roundDiv payroll 1000000

/-- `W`: the contribution rate in hundredths of a percent, from the
employer's total payroll for the year, as WebRAS gives it. -/
def hsfRateWebras (e : Edition) (s : Sector) (payroll : Int) : Int :=
  let h := e.quebec.hsf
  let S := hsfMillions (max 100000000 (min h.upper payroll))
  match s with
  | .general => roundDiv (h.base * 100 + h.slope * S) 10000
  | .primary => roundDiv (h.primaryBase * 100 + h.primarySlope * S) 10000
  | .publicSector => h.publicRate

/-- `W` as the guide's formula gives it, with `S` not rounded. -/
def hsfRateGuide (e : Edition) (s : Sector) (payroll : Int) : Int :=
  let h := e.quebec.hsf
  let p := max 100000000 (min h.upper payroll)
  match s with
  | .general => roundDiv (h.base * 100000000 + h.slope * p) 10000000000
  | .primary => roundDiv (h.primaryBase * 100000000 + h.primarySlope * p) 10000000000
  | .publicSector => h.publicRate

/-- `W`: the contribution rate in hundredths of a percent. -/
def hsfRate (e : Edition) (s : Sector) (payroll : Int) : Int :=
  if e.quirks.hsfRounding then hsfRateWebras e s payroll else hsfRateGuide e s payroll

/-- `D2`: the contribution on the pay for a period. The guide does not say
how to round it; WebRAS rounds half up. -/
def hsf (e : Edition) (s : Sector) (payroll pay : Int) : Int :=
  roundDiv (hsfRate e s payroll * pay) 10000

/-- The temporary exemption for agriculture, forestry and fishing, in 2026 and 2027:
full if more than 50% of the employer's own payroll is for eligible activities, and
half from 25% to 50% (TP-1015.F for 2027, section 5). -/
inductive Relief where
  | none
  | half
  | full
  deriving DecidableEq, Repr

def reliefYears : List Nat := [2026, 2027]

/-- The contribution with the exemption. The rate stays the one for the whole payroll. -/
def hsfAfter (x : Relief) (e : Edition) (s : Sector) (payroll pay : Int) : Int :=
  match x with
  | .none => hsf e s payroll pay
  | .half => roundDiv (hsfRate e s payroll * pay) 20000
  | .full => 0

/-! ## Theorems for every edition -/

/-- The employer's EI premium is within half a cent of the exact multiple. -/
theorem ei_error (m p : Int) : -5000 ≤ 10000 * ei m p - m * p ∧ 10000 * ei m p - m * p ≤ 5000 := by
  unfold ei roundDiv
  omega

/-- With the usual multiple, the employer pays nothing only if the employee
does. -/
theorem ei_pos (p : Int) (h : 0 < p) : 0 < ei eiMultiple p := by
  unfold ei eiMultiple roundDiv
  omega

/-- One pay cannot push the employer's QPIP past the annual maximum. -/
theorem qpip_cap (e : Edition) (premium eligible ytd : Int) (h : ytd ≤ e.quebec.qpipEmployerMax) :
    0 ≤ qpip e premium eligible ytd ∧
      ytd + qpip e premium eligible ytd ≤ e.quebec.qpipEmployerMax := by
  unfold qpip qpipGuide
  split <;> omega

/-! ## What should hold for each edition -/

/-- The employer amounts of one edition. -/
structure Verified (e : Edition) : Prop where
  /-- The published maximum is what the rate and the ceiling give. -/
  qpipMax : e.quebec.qpipEmployerMax
    = roundDiv (e.quebec.qpipEmployerRate * e.quebec.qpipMaxInsurable) 100000
  /-- A bigger payroll never has a lower rate. -/
  hsfMono : ∀ (s : Sector) (a b : Int), a ≤ b → hsfRate e s a ≤ hsfRate e s b
  /-- The rates run from 1.65%, or 1.25% for the primary and manufacturing
  sectors, to 4.26%, as the guide's table says. -/
  hsfGeneral : ∀ p : Int, 165 ≤ hsfRate e .general p ∧ hsfRate e .general p ≤ 426
  hsfPrimary : ∀ p : Int, 125 ≤ hsfRate e .primary p ∧ hsfRate e .primary p ≤ 426
  /-- WebRAS's rounding of `S` moves the rate by at most 0.01%. -/
  hsfNearGuide : ∀ (s : Sector) (p : Int),
    hsfRateGuide e s p - 1 ≤ hsfRateWebras e s p ∧ hsfRateWebras e s p ≤ hsfRateGuide e s p + 1

end TaxLean.Employer
