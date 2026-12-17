import TaxLean.Basic

/-!
# The clergy residence deduction

From Part C of form T1223 (25) and CRA's payroll page on clergy residences, read on December 17,
2026. An employee who is a member of the clergy or of a religious order, or a regular minister,
can deduct the cost of a home:

* If the employer provides it, the deduction is the benefit in code 30 of the T4.
* If the employee owns or rents it, it is the rent, or the fair rental value, with utilities. The
  most is a third of the income, or $1,000 for each month up to 10 if that is more.

It is never more than the income. The deduction is taken off the income that tax and CPP are on,
and not off EI insurable earnings. The form doesn't say how to round, so we round to the cent.
-/

namespace TaxLean.Clergy

structure Year where
  /-- Line 1: income from the employment, with any housing benefit or allowance. -/
  income : Int
  /-- Line 3: months in the employment. -/
  months : Int
  /-- Line 6: rent or fair rental value, with utilities. Line 7: what is claimed for the same home. -/
  cost : Int := 0
  claimed : Int := 0
  /-- The benefit, if the employer provides the home. -/
  provided : Int := 0

structure Output where
  line2 : Int
  line4 : Int
  line5 : Int
  line8 : Int
  line10 : Int
  deduction : Int
  /-- The income that tax and CPP are on. -/
  taxable : Int

def calculate (y : Year) : Output :=
  let line2 := roundDiv y.income 3
  let line4 := min 1000000 (100000 * y.months)
  let line5 := max line2 line4
  let line8 := max 0 (y.cost - y.claimed)
  let line10 := min y.income (min line5 line8)
  let deduction := min y.income (y.provided + line10)
  { line2, line4, line5, line8, line10, deduction, taxable := y.income - deduction }

/-- The deduction is never negative, more than the income, or more than the home costs. -/
theorem deduction_range (y : Year) (hi : 0 ≤ y.income) (hm : 0 ≤ y.months) (hp : 0 ≤ y.provided) :
    let o := calculate y
    0 ≤ o.deduction ∧ o.deduction ≤ y.income ∧ o.deduction ≤ y.provided + o.line8 ∧ 0 ≤ o.taxable := by
  simp only [calculate]
  omega

/-- CRA's example 1: pay of $35,000, with housing of $18,000 and utilities of $1,500 provided. -/
example : (calculate { income := 5450000, months := 12, provided := 1950000 }).taxable = 3500000 := by decide
/-- Examples 2 and 3 give the deductions, $17,000 and $10,000. We get them if that is the cost. -/
example : (calculate { income := 5300000, months := 12, cost := 1700000 }).taxable = 3600000 := by decide
example : (calculate { income := 3500000, months := 12, cost := 1000000 }).taxable = 2500000 := by decide

end TaxLean.Clergy
