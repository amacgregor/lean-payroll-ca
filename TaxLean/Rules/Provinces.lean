import TaxLean.Rules.Brackets

/-!
# Provincial rules on top of `T4`

Every province computes basic provincial tax `T4` the same way. They differ
in what comes after, `T2 = T4 + V1 + V2 − S`, and in two extra credits
inside `T4`, `K4P` and `K5P`. This file gives each of these for each
province. A province with no such rule gets zero.

The Ontario Health Premium tiers and the surtax rates are fixed by statute
and are not indexed, so they are written here and not in `Edition`.
-/

namespace TaxLean.ProvRule

/-- The Ontario Health Premium on annual taxable income `A`. Cents. -/
def healthPremium (a : Int) : Int :=
  if a ≤ 2000000 then 0
  else if a ≤ 3600000 then lesser 30000 (roundDiv (6 * (a - 2000000)) 100)
  else if a ≤ 4800000 then lesser 45000 (30000 + roundDiv (6 * (a - 3600000)) 100)
  else if a ≤ 7200000 then lesser 60000 (45000 + roundDiv (25 * (a - 4800000)) 100)
  else if a ≤ 20000000 then lesser 75000 (60000 + roundDiv (25 * (a - 7200000)) 100)
  else lesser 90000 (75000 + roundDiv (25 * (a - 20000000)) 100)

/-- `V1`, the surtax on `T4`. Cents.

Ontario: 20% of `T4` above the first threshold plus 36% above the second.
The two parts are each rounded to the cent before they are added; one PDOC
result (`pdoc/2026-01/random1.json`) tells this apart from rounding the sum. -/
def V1 (r : ProvRule) (t4 : Int) : Int :=
  match r with
  | .ontario s1 s2 _ _ =>
    if t4 ≤ s1 then 0
    else if t4 ≤ s2 then roundDiv (20 * (t4 - s1)) 100
    else roundDiv (20 * (t4 - s1)) 100 + roundDiv (36 * (t4 - s2)) 100
  | _ => 0

/-- `V2`, a premium on annual taxable income `A`. Cents. -/
def V2 (r : ProvRule) (a : Int) : Int :=
  match r with
  | .ontario _ _ _ _ => healthPremium a
  | _ => 0

/-- `S`, the provincial tax reduction. `t` is `T4 + V1`. Cents.

Ontario: lesser of (i) `T4 + V1` and (ii) `2 × S2 − (T4 + V1)`, never
negative.

British Columbia: the lesser of `T4` and `S2` up to the first income
threshold; then `S2` shrinks at a fixed rate of the income above it; then
zero. -/
def S (r : ProvRule) (t a : Int) : Int :=
  match r with
  | .ontario _ _ s2 _ => max 0 (min t (2 * s2 - t))
  | .bc s2 lo hi rate =>
    if a ≤ lo then lesser t s2
    else if a ≤ hi then max 0 (lesser t (s2 - roundDiv (rate * (a - lo)) 10000))
    else 0
  | _ => 0

/-- The rule for an employee with `n` dependants. Ontario's reduction base
becomes `S2 + Y`, where `Y` is an amount for each of them. -/
def withDependants (r : ProvRule) (n : Int) : ProvRule :=
  match r with
  | .ontario s1 s2 rb d => .ontario s1 s2 (rb + n * d) d
  | r => r

/-- `K4P`, a provincial credit inside `T4`. Cents.

Yukon: the lowest territorial rate (`low`, basis points) on the lesser of
annual employment income and the federal Canada employment amount. -/
def K4P (r : ProvRule) (low income cea : Int) : Int :=
  match r with
  | .yukon => roundDiv (low * min income cea) 10000
  | _ => 0

/-- `K5P`, a provincial credit inside `T4`. `credits` is `K1P + K2P`. Cents.

Alberta: a rate on the part of `K1P + K2P` above a floor, never negative. -/
def K5P (r : ProvRule) (credits : Int) : Int :=
  match r with
  | .alberta floor num den => max 0 (roundDiv (num * (credits - floor)) den)
  | _ => 0

/-! These hold for every edition, because they use no yearly amount. -/

/-- The health premium is between zero and `$900` a year. -/
theorem healthPremium_bounds (a : Int) : 0 ≤ healthPremium a ∧ healthPremium a ≤ 90000 := by
  unfold healthPremium lesser roundDiv
  tax_arith

/-- The health premium never goes down when income goes up. -/
theorem healthPremium_mono (a b : Int) (h : a ≤ b) : healthPremium a ≤ healthPremium b := by
  unfold healthPremium lesser roundDiv
  tax_arith

/-- The Ontario tax reduction never exceeds `S2`. -/
theorem ontario_S_le (s1 s2 rb d t a : Int) (h : 0 ≤ rb) : S (.ontario s1 s2 rb d) t a ≤ rb := by
  simp only [S]
  omega

end TaxLean.ProvRule
