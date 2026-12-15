import TaxLean.Rules.Brackets

/-!
# Ontario: surtax, health premium, tax reduction

The Ontario Health Premium tiers and the surtax rates are fixed by statute
and are not indexed, so they are written here and not in `Year`.
-/

namespace TaxLean.Ontario

/-- `V1`, the Ontario surtax on basic Ontario tax `T4`. Cents. The 20% part
and the 36% part are each rounded to the cent before they are added; one
PDOC result for 2026 (`pdoc/2026/random1.json`) tells this apart from
rounding the sum. -/
def surtax (o : OntarioParams) (t4 : Int) : Int :=
  if t4 ≤ o.surtax1 then 0
  else if t4 ≤ o.surtax2 then roundDiv (20 * (t4 - o.surtax1)) 100
  else roundDiv (20 * (t4 - o.surtax1)) 100 + roundDiv (36 * (t4 - o.surtax2)) 100

/-- `V2`, the Ontario Health Premium on annual taxable income `A`. Cents. -/
def healthPremium (a : Int) : Int :=
  if a ≤ 2000000 then 0
  else if a ≤ 3600000 then lesser 30000 (roundDiv (6 * (a - 2000000)) 100)
  else if a ≤ 4800000 then lesser 45000 (30000 + roundDiv (6 * (a - 3600000)) 100)
  else if a ≤ 7200000 then lesser 60000 (45000 + roundDiv (25 * (a - 4800000)) 100)
  else if a ≤ 20000000 then lesser 75000 (60000 + roundDiv (25 * (a - 7200000)) 100)
  else lesser 90000 (75000 + roundDiv (25 * (a - 20000000)) 100)

/-- `S`, the Ontario tax reduction: lesser of (i) `T4 + V1` and
(ii) `2 × S2 − (T4 + V1)`, never negative. Cents. -/
def reduction (o : OntarioParams) (t : Int) : Int := max 0 (min t (2 * o.reductionBase - t))

/-! These hold for every year, because they use no yearly amount. -/

/-- The health premium is between zero and `$900` a year. -/
theorem healthPremium_bounds (a : Int) : 0 ≤ healthPremium a ∧ healthPremium a ≤ 90000 := by
  unfold healthPremium lesser roundDiv
  tax_arith

/-- The health premium never goes down when income goes up. -/
theorem healthPremium_mono (a b : Int) (h : a ≤ b) : healthPremium a ≤ healthPremium b := by
  unfold healthPremium lesser roundDiv
  tax_arith

/-- The tax reduction never exceeds `S2`. -/
theorem reduction_le (o : OntarioParams) (t : Int) (h : 0 ≤ o.reductionBase) :
    reduction o t ≤ o.reductionBase := by
  unfold reduction
  omega

end TaxLean.Ontario
