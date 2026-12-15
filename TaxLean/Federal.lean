import TaxLean.Basic

/-!
# Federal basic tax, T4127 (2027), Table 8.1

T4127 gives federal tax as `R × A − K`. `R` is the rate of the bracket that
holds the annual taxable income `A`. `K` is a constant per bracket, published
in whole dollars.

The Income Tax Act defines the same tax by marginal brackets: each rate
applies only to the part of income inside its bracket.

This file encodes both and proves how they relate.

Assumption: a bracket includes its upper threshold (`A ≤ 60,044` is bracket 1).
The results do not depend on which side the boundary point falls.
-/

namespace TaxLean.Federal

/-- Federal tax as T4127 publishes it: `R × A − K`. Micro-dollars. -/
def published (a : Int) : Int :=
  if a ≤ 6004400 then 1400 * a
  else if a ≤ 12008800 then 2050 * a - 3903000000
  else if a ≤ 18615700 then 2600 * a - 10508000000
  else if a ≤ 26520300 then 2900 * a - 16092000000
  else 3300 * a - 26701000000

/-- Federal tax by marginal brackets, with no rounding. Micro-dollars.
Each term adds the rate increase on the income above a threshold. -/
def statutory (a : Int) : Int :=
  1400 * a
    + 650 * over a 6004400
    + 550 * over a 12008800
    + 300 * over a 18615700
    + 400 * over a 26520300

/-! ## The published constants are the exact constants, rounded to a dollar -/

/-- The exact `K` values are 3,902.86 / 10,507.70 / 16,092.41 / 26,700.53.
CRA publishes 3,903 / 10,508 / 16,092 / 26,701. -/
theorem K_exact :
    650 * 6004400 = (3902860000 : Int)
    ∧ 3902860000 + 550 * 12008800 = (10507700000 : Int)
    ∧ 10507700000 + 300 * 18615700 = (16092410000 : Int)
    ∧ 16092410000 + 400 * 26520300 = (26700530000 : Int) := by
  decide

/-! ## Published formula against the statute -/

/-- In the first bracket the two agree exactly. -/
theorem published_eq_statutory_first_bracket (a : Int) (h : a ≤ 6004400) :
    published a = statutory a := by
  unfold published statutory over
  tax_arith

/-- For every income, the published formula is within 47 cents below and
41 cents above the statutory tax. These bounds are the best possible. -/
theorem published_close_to_statutory (a : Int) :
    statutory a - 470000 ≤ published a ∧ published a ≤ statutory a + 410000 := by
  unfold published statutory over
  tax_arith

/-! ## Monotonicity -/

/-- Statutory tax never goes down when income goes up. -/
theorem statutory_mono (a b : Int) (h : a ≤ b) : statutory a ≤ statutory b := by
  unfold statutory over
  tax_arith

/-- No extra dollar of income is taxed at more than the top rate of 33%. -/
theorem statutory_marginal_le_top (a b : Int) (h : a ≤ b) :
    statutory b - statutory a ≤ 3300 * (b - a) := by
  unfold statutory over
  tax_arith

/-- The published formula is **not** monotone. One more cent of income at
the first threshold lowers the computed tax by 14 cents. -/
theorem published_not_monotone :
    ∃ a b : Int, a < b ∧ published b < published a :=
  ⟨6004400, 6004401, by decide, by decide⟩

/-- No such drop, anywhere, is more than 88 cents. -/
theorem published_max_dip (a b : Int) (h : a ≤ b) :
    published a - published b ≤ 880000 := by
  unfold published
  tax_arith

/-- The bound is tight: one cent past the $265,203 threshold the drop is
88 cents less the 0.33 cents of tax on that cent. -/
theorem published_max_dip_attained :
    published 26520300 - published 26520301 = 880000 - 3300 := by
  decide

/-! ## Basic personal amount and the hidden bracket

T4127 reduces the federal basic personal amount (BPAF) from $16,879 to
$15,214 as net income goes from $186,157 to $265,203. The credit is 14% of
BPAF. The reduction uses the unrounded ratio `1,665 / 79,046`, so amounts
below are scaled by 79,046 to stay in the integers.

Assumption: net income `NI` equals `A` (the deduction `HD` is zero).
-/

/-- BPAF in cents, times 79,046. -/
def bpaScaled (ni : Int) : Int :=
  if ni ≤ 18615700 then 1687900 * 79046
  else if ni < 26520300 then 1687900 * 79046 - 1665 * (ni - 18615700)
  else 1521400 * 79046

/-- BPAF never rises with income. -/
theorem bpa_antitone (a b : Int) (h : a ≤ b) : bpaScaled b ≤ bpaScaled a := by
  unfold bpaScaled
  tax_arith

/-- BPAF stays between its published minimum and maximum. -/
theorem bpa_bounds (a : Int) :
    1521400 * 79046 ≤ bpaScaled a ∧ bpaScaled a ≤ 1687900 * 79046 := by
  unfold bpaScaled
  tax_arith

/-- The three BPAF pieces meet with no jump at either threshold. -/
theorem bpa_continuous_at_thresholds :
    1687900 * 79046 - 1665 * (26520300 - 18615700) = (1521400 * 79046 : Int) := by
  decide

/-- Statutory tax less the basic personal credit. Micro-dollars times 79,046.
Not clamped at zero, so it is meaningful where the result is positive. -/
def net (a : Int) : Int := 79046 * statutory a - 1400 * bpaScaled a

/-- Net tax never goes down when income goes up. -/
theorem net_mono (a b : Int) (h : a ≤ b) : net a ≤ net b := by
  unfold net statutory over bpaScaled
  tax_arith

/-- Between $186,157 and $265,203 the stated rate is 29%, but the loss of
the personal amount adds to it. The true marginal rate there is exactly
`29% + 14% × 1,665 / 79,046`, about 29.29%. -/
theorem clawback_marginal_rate (a b : Int)
    (ha : 18615700 ≤ a) (hab : a ≤ b) (hb : b ≤ 26520300) :
    net b - net a = (2900 * 79046 + 1400 * 1665) * (b - a) := by
  unfold net statutory over bpaScaled
  tax_arith

/-- Even with the clawback, no extra dollar is taxed at more than 33%. -/
theorem net_marginal_le_top (a b : Int) (h : a ≤ b) :
    net b - net a ≤ 3300 * 79046 * (b - a) := by
  unfold net statutory over bpaScaled
  tax_arith

end TaxLean.Federal
