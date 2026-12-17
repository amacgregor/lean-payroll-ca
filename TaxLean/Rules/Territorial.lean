import TaxLean.Basic

/-!
# Payroll tax of the Northwest Territories and Nunavut

The employee pays it and the employer withholds it, on top of income tax. It is not
in T4127, and PDOC leaves it out.

Both territories have the same Act, the Payroll Tax Act, 1993. Section 3(1): "2% of the
remuneration paid to the employee in the year". The employer deducts it from each
payment (Payroll Tax Regulations, s. 3).

It is on all remuneration, with taxable benefits, and before any deduction, but not on a
pension (s. 1). An employee who
normally works outside the territory owes it only on the share of days worked there,
and not at all on $5,000 or less in the year. The caller works out that share.

The Acts do not say how to round. We round each pay to the cent.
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

end TaxLean.Territorial
