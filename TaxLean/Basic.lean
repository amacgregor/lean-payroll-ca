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

/-- Round to the cent, half up, but never round a positive amount to zero. -/
def centUp (n d : Int) : Int := if 0 < n then max 1 (roundDiv n d) else roundDiv n d

/-- The same without a case split, which keeps long proofs small. -/
theorem centUp_eq (n : Int) : centUp n 10000 = max (roundDiv n 10000) (min 1 n) := by
  unfold centUp roundDiv
  split <;> omega

/-- Enough about a rounded amount for the slow proofs: within half a cent of
the exact amount, or one cent. -/
theorem centUp_bounds {n c : Int} (h : centUp n 10000 = c) :
    2 * n - 10000 < 20000 * c ∧ (20000 * c ≤ 2 * n + 10000 ∨ (0 < n ∧ c = 1)) := by
  subst h
  unfold centUp roundDiv
  split <;> omega

/-- Round to a tenth of a cent, then to the cent, half up each time. From
0.45 of a cent this gives a whole cent. -/
def roundTwice (n d : Int) : Int := roundDiv (roundDiv (10 * n) d) 10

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
