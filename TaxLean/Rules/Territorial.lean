import TaxLean.Basic

/-!
# Payroll tax of the Northwest Territories and Nunavut

The employee pays it and the employer withholds it, on top of income tax. It is not
in T4127, and PDOC leaves it out.

Both territories have the same Act, the Payroll Tax Act, 1993. Section 3(1): "2% of the
remuneration paid to the employee in the year". The employer deducts it from each
payment (Payroll Tax Regulations, s. 3).

It is on all remuneration, with taxable benefits, and before any deduction, but not on a
pension (s. 1).

An employee who normally works outside the territory owes it only on a share of the
remuneration: the days worked in the territory, with parts of days, over the days employed
by that employer in the year (s. 3(2)). That is an employee whose position requires work
outside for more than half of those days (s. 3(2.1)). Such an employee owes nothing if the
share is not more than $5,000 (s. 3(2.2); Payroll Tax Regulations, s. 2), and the tax on
all of the share if it is more. `year` is that rule. For one pay, give the part of the pay
that the tax is on.

The Acts do not say how to round. We round each pay, and the share, to the cent.
-/

namespace TaxLean.Territorial

/-- 2%, in basis points, in both territories. -/
def rate : Int := 200

/-- The tax on one pay. -/
def tax (pay : Int) : Int := roundDiv (rate * pay) 10000

theorem tax_nonneg (pay : Int) (h : 0 ≤ pay) : 0 ≤ tax pay := by
  simp only [tax, rate, roundDiv]; omega

theorem tax_mono (a b : Int) (h : a ≤ b) : tax a ≤ tax b := by
  simp only [tax, rate, roundDiv]; omega

/-- Over any pays, what is withheld is within half a cent a pay of 2% of the total.
In hundredths of a cent. -/
theorem year_close (pays : List Int) :
    -(50 * (pays.length : Int)) ≤ 100 * (pays.map tax).sum - 2 * pays.sum ∧
      100 * (pays.map tax).sum - 2 * pays.sum ≤ 50 * pays.length := by
  induction pays with
  | nil => simp
  | cons x xs ih =>
    have : -50 ≤ 100 * tax x - 2 * x ∧ 100 * tax x - 2 * x ≤ 50 := by
      simp only [tax, rate, roundDiv]; omega
    simp only [List.map_cons, List.sum_cons, List.length_cons]
    omega

/-! ## The year, for an employee who works outside the territory too -/

/-- The prescribed amount of section 3(2.2). -/
def threshold : Int := 500000

structure Year where
  /-- Remuneration from this employer in the year. -/
  remuneration : Int
  /-- Days worked in the territory, and days employed by this employer in the year. -/
  days : Int
  employed : Int
  /-- Normally works outside the territory. -/
  outside : Bool
  deriving DecidableEq, Repr

structure YearResult where
  /-- The remuneration that the tax is on. -/
  share : Int
  tax : Int
  deriving DecidableEq, Repr

def share (y : Year) : Int :=
  if y.outside then roundDiv (y.remuneration * y.days) y.employed else y.remuneration

def year (y : Year) : YearResult :=
  { share := share y, tax := if y.outside ∧ share y ≤ threshold then 0 else tax (share y) }

/-- An employee who normally works in the territory owes the tax on everything. -/
theorem year_inside (y : Year) (h : y.outside = false) :
    year y = { share := y.remuneration, tax := tax y.remuneration } := by
  simp [year, share, h]

/-- The share is never negative and never more than the remuneration. -/
theorem share_le (y : Year) (hr : 0 ≤ y.remuneration) (hd : 0 ≤ y.days) (hde : y.days ≤ y.employed)
    (he : 0 < y.employed) : 0 ≤ share y ∧ share y ≤ y.remuneration := by
  unfold share
  split
  · have h1 : y.remuneration * y.days ≤ y.remuneration * y.employed := Int.mul_le_mul_of_nonneg_left hde hr
    have h0 : 0 ≤ y.remuneration * y.days := Int.mul_nonneg hr hd
    unfold roundDiv
    constructor
    · exact Int.ediv_nonneg (by omega) (by omega)
    · have : (2 * (y.remuneration * y.days) + y.employed) / (2 * y.employed) < y.remuneration + 1 := by
        apply Int.ediv_lt_of_lt_mul (by omega)
        have : (y.remuneration + 1) * (2 * y.employed) = 2 * (y.remuneration * y.employed) + 2 * y.employed := by
          rw [Int.add_mul, Int.one_mul, Int.mul_left_comm]
        omega
      omega
  · omega

/-- The year's tax is never negative and never more than the tax on all the remuneration. -/
theorem year_tax_le (y : Year) (hr : 0 ≤ y.remuneration) (hd : 0 ≤ y.days) (hde : y.days ≤ y.employed)
    (he : 0 < y.employed) : 0 ≤ (year y).tax ∧ (year y).tax ≤ tax y.remuneration := by
  have h := share_le y hr hd hde he
  have a := tax_nonneg (share y) h.1
  have b := tax_mono (share y) y.remuneration h.2
  have c := tax_nonneg y.remuneration hr
  simp only [year]
  split <;> omega

/-- At $5,000 nothing is owed, and a cent more makes all of it taxable. Neither government
publishes an example with amounts, so these are ours: $40,000 for 240 days, 30 of them in the
territory, and $40,008. -/
example : year { remuneration := 4000000, days := 30, employed := 240, outside := true } = { share := 500000, tax := 0 } := by decide
example : year { remuneration := 4000800, days := 30, employed := 240, outside := true } = { share := 500100, tax := 10002 } := by decide

end TaxLean.Territorial
