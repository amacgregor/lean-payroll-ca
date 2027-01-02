import TaxLean.Verified
import TaxLean.Editions.Jan2027.Amounts

/-!
# January 2027: findings

Facts about the 2027 amounts in particular. Unlike `Verified`, these are not
expected to carry over to another year unchanged.
-/

namespace TaxLean.Jan2027

open Deduction

/-- The published federal formula is not monotone. The last cent of income
up to the first threshold lowers the computed tax by about 14 cents. -/
theorem fed_published_not_monotone :
    ∃ a b : Int, a < b ∧ jan2027.fed.brackets.published b < jan2027.fed.brackets.published a :=
  ⟨6004399, 6004400, by decide, by decide⟩

/-- The largest federal drop is from one cent below the `$265,203` threshold
to the threshold: 88 cents, less the 0.29 cents of tax on that cent. -/
theorem fed_published_largest_dip :
    jan2027.fed.brackets.published 26520299 - jan2027.fed.brackets.published 26520300
      = 880000 - 2900 := by
  decide

set_option linter.unusedSimpArgs false in
/-- No federal drop in 2027 is more than 88 cents. -/
theorem fed_published_dip_le (a b : Int) (h : a ≤ b) :
    jan2027.fed.brackets.published a - jan2027.fed.brackets.published b ≤ 880000 := by
  unfold_edition jan2027
  tax_arith

/-- The published Ontario formula is not monotone either. -/
theorem on_published_not_monotone :
    ∃ a b : Int, a < b ∧ jan2027.on.brackets.published b < jan2027.on.brackets.published a :=
  ⟨5502299, 5502300, by decide, by decide⟩

set_option linter.unusedSimpArgs false in
/-- Between `$186,157` and `$265,203` the stated rate is 29%, but the loss of
the personal amount adds to it. The true marginal rate there is exactly
`29% + 14% × 1,665 / 79,046`, about 29.29%. Amounts are scaled by the width
of the range in cents, `7,904,600`. -/
theorem clawback_marginal_rate (a b : Int)
    (ha : 18615700 ≤ a) (hab : a ≤ b) (hb : b ≤ 26520300) :
    jan2027.fed.net b - jan2027.fed.net a = (2900 * 7904600 + 1400 * 166500) * (b - a) := by
  unfold_edition jan2027
  tax_arith

/-- On monthly pay, a raise of one cent at `$15,666.83` lowers take-home pay
by six cents. This comes from rounding, not from the statute. -/
theorem raise_lowers_net_pay :
    netPay jan2027 (basic jan2027 .ON 12 1566684) = netPay jan2027 (basic jan2027 .ON 12 1566683) - 6 := by
  decide

/-- A monthly employee whose insurable earnings will land exactly on the
`$70,800.00` ceiling this period. `i` is the gross pay. -/
def atEiCeiling (i : Int) : Input :=
  { basic jan2027 .ON 12 i with PIYTD := 6130578, D := 332383, IEYTD := 6130578, D1 := 100541 }

/-- In CRA's calculator (`Quirks.creditByEarnings`), at exactly the EI ceiling, federal and Ontario tax together are `$2.61`
higher than one cent below it and one cent above it. The EI premium itself
is the same in all three cases. The middle case is a recorded PDOC result
(`pdoc/2027-01/stress3.json`); five more recorded cases show the same behaviour. -/
theorem ei_ceiling_anomaly :
    fedTax jan2027.asPdoc (atEiCeiling 949422) + provTax jan2027.asPdoc (atEiCeiling 949422)
        = fedTax jan2027.asPdoc (atEiCeiling 949421) + provTax jan2027.asPdoc (atEiCeiling 949421) + 261
    ∧ fedTax jan2027.asPdoc (atEiCeiling 949423) + provTax jan2027.asPdoc (atEiCeiling 949423)
        = fedTax jan2027.asPdoc (atEiCeiling 949421) + provTax jan2027.asPdoc (atEiCeiling 949421)
    ∧ EI jan2027.asPdoc (atEiCeiling 949421) = EI jan2027.asPdoc (atEiCeiling 949422)
    ∧ EI jan2027.asPdoc (atEiCeiling 949422) = EI jan2027.asPdoc (atEiCeiling 949423) := by
  decide

/-- The published rules have no such jump. -/
theorem no_ei_ceiling_anomaly :
    fedTax jan2027 (atEiCeiling 949422) = fedTax jan2027 (atEiCeiling 949421)
    ∧ fedTax jan2027 (atEiCeiling 949423) = fedTax jan2027 (atEiCeiling 949422) := by
  decide

end TaxLean.Jan2027
