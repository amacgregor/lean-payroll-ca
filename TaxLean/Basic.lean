/-!
# Shared definitions

Source for every figure in this project: CRA T4127, "Payroll Deductions
Formulas", 124th edition, effective January 1, 2027.

## Units

Everything is an exact integer, so no proof depends on floating point.

* Income amounts are in **cents**.
* Rates are in **basis points** (14% = 1400).
* A rate times an income is therefore in units of 10⁻⁶ dollars
  ("micro-dollars"). One dollar of tax is `1000000`.

No Mathlib. All proofs are linear integer arithmetic over every possible
income, closed by `omega`. They are proofs, not tests on sample incomes.
-/

namespace TaxLean

/-- The part of `a` above the threshold `t`, or zero. -/
def over (a t : Int) : Int := if t < a then a - t else 0

/-- "The lesser of" two amounts, as T4127 words it. -/
def lesser (x y : Int) : Int := if x ≤ y then x else y

/-- Closes goals that are piecewise-linear integer arithmetic. -/
macro "tax_arith" : tactic =>
  `(tactic| first | omega | ((repeat' split) <;> omega))

end TaxLean
