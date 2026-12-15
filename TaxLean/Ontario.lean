import TaxLean.Basic

/-!
# Ontario basic tax and health premium, T4127 (2027)

Same method as `Federal.lean`: the published `V × A − KP` formula against the
marginal-bracket definition. The Ontario Health Premium (`V2`) follows the
tiers as T4127 writes them.

The surtax (`V1`) is not encoded.
-/

namespace TaxLean.Ontario

/-- Ontario basic tax as T4127 publishes it: `V × A − KP`. Micro-dollars. -/
def published (a : Int) : Int :=
  if a ≤ 5502300 then 505 * a
  else if a ≤ 11004900 then 915 * a - 2256000000
  else if a ≤ 15000000 then 1116 * a - 4468000000
  else if a ≤ 22000000 then 1216 * a - 5968000000
  else 1316 * a - 8168000000

/-- Ontario basic tax by marginal brackets, with no rounding. Micro-dollars. -/
def statutory (a : Int) : Int :=
  505 * a
    + 410 * over a 5502300
    + 201 * over a 11004900
    + 100 * over a 15000000
    + 100 * over a 22000000

/-- The exact `KP` values are 2,255.943 / 4,467.9279 / 5,967.9279 / 8,167.9279.
CRA publishes 2,256 / 4,468 / 5,968 / 8,168. -/
theorem KP_exact :
    410 * 5502300 = (2255943000 : Int)
    ∧ 2255943000 + 201 * 11004900 = (4467927900 : Int)
    ∧ 4467927900 + 100 * 15000000 = (5967927900 : Int)
    ∧ 5967927900 + 100 * 22000000 = (8167927900 : Int) := by
  decide

/-- The published formula never exceeds the statutory tax, and is at most
7.21 cents below it. -/
theorem published_close_to_statutory (a : Int) :
    statutory a - 72100 ≤ published a ∧ published a ≤ statutory a := by
  unfold published statutory over
  tax_arith

/-- Statutory tax never goes down when income goes up. -/
theorem statutory_mono (a b : Int) (h : a ≤ b) : statutory a ≤ statutory b := by
  unfold statutory over
  tax_arith

/-- The published formula is not monotone: one more cent at the first
threshold lowers the computed tax by about 5.6 cents. -/
theorem published_not_monotone :
    ∃ a b : Int, a < b ∧ published b < published a :=
  ⟨5502300, 5502301, by decide, by decide⟩

/-- No drop anywhere is more than 5.7 cents. -/
theorem published_max_dip (a b : Int) (h : a ≤ b) :
    published a - published b ≤ 57000 := by
  unfold published
  tax_arith

/-! ## Ontario Health Premium (V2) -/

/-- Ontario Health Premium. Units: cents times 100, so `0.06` is `6` and
`$300` is `30000 * 100`. -/
def healthPremium (a : Int) : Int :=
  if a ≤ 2000000 then 0
  else if a ≤ 3600000 then lesser (30000 * 100) (6 * (a - 2000000))
  else if a ≤ 4800000 then lesser (45000 * 100) (30000 * 100 + 6 * (a - 3600000))
  else if a ≤ 7200000 then lesser (60000 * 100) (45000 * 100 + 25 * (a - 4800000))
  else if a ≤ 20000000 then lesser (75000 * 100) (60000 * 100 + 25 * (a - 7200000))
  else lesser (90000 * 100) (75000 * 100 + 25 * (a - 20000000))

/-- The premium is never negative and never more than $900. -/
theorem healthPremium_bounds (a : Int) :
    0 ≤ healthPremium a ∧ healthPremium a ≤ 90000 * 100 := by
  unfold healthPremium lesser
  tax_arith

/-- The premium never goes down when income goes up, across all six tiers. -/
theorem healthPremium_mono (a b : Int) (h : a ≤ b) :
    healthPremium a ≤ healthPremium b := by
  unfold healthPremium lesser
  tax_arith

end TaxLean.Ontario
