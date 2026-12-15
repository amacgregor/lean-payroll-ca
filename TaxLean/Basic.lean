/-!
# Shared definitions

## Units

Everything is an exact integer, so no proof depends on floating point.

* Money is in **cents**.
* Rates are in **basis points** (14% = 1400).
* A rate times an amount in cents is in units of 10⁻⁶ dollars
  ("micro-dollars"). One dollar is `1000000`, one cent is `10000`.

No Mathlib. Proofs are linear integer arithmetic over every possible input.
-/

namespace TaxLean

/-- The part of `a` above the threshold `t`, or zero. -/
def over (a t : Int) : Int := if t < a then a - t else 0

/-- "The lesser of" two amounts, as T4127 words it. -/
def lesser (x y : Int) : Int := if x ≤ y then x else y

/-- `n / d` rounded to the nearest integer, half up. Needs `d > 0`. -/
def roundDiv (n d : Int) : Int := (2 * n + d) / (2 * d)

/-- Closes goals that are piecewise-linear integer arithmetic. -/
macro "tax_arith" : tactic =>
  `(tactic| first | omega | ((repeat' split) <;> omega))

/-- Rounding never makes a non-negative amount negative. -/
theorem roundDiv_nonneg (n d : Int) (hn : 0 ≤ n) (hd : 0 < d) : 0 ≤ roundDiv n d :=
  Int.ediv_nonneg (by omega) (by omega)

/-- Rounding to the cent moves an amount by at most half a cent. Here `n` is
an amount in hundredths of a cent. -/
theorem roundDiv_error (n : Int) :
    -50 < 100 * roundDiv n 100 - n ∧ 100 * roundDiv n 100 - n ≤ 50 := by
  unfold roundDiv
  omega

end TaxLean
