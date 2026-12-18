import TaxLean.Rules.Transfer
import TaxLean.Editions

/-! # Moves between Quebec and another province, in every edition -/

namespace TaxLean.Transfer

/-- The two plans' maximums convert to each other exactly: a full year in one
leaves nothing to pay in the other, in both directions. -/
theorem settled : ∀ e ∈ [jan2024, jan2025, jul2025, jan2026, jul2026, jan2027],
    SettledElsewhere e ∧ Deduction.lessOther e.forQuebec e.quebec.qppMaxTotal e.cpp.maxTotal = 0 := by
  unfold SettledElsewhere
  decide

/-- In every edition the rate on the whole ceiling is the yearly maximum, in
Quebec and elsewhere. So `ei_year_moved` from the start of a year is the usual
maximum. -/
theorem ei_ceiling : ∀ e ∈ [jan2024, jan2025, jul2025, jan2026, jul2026, jan2027],
    roundDiv (e.ei.rate * e.ei.maxInsurable) 10000 = e.ei.maxPremium ∧
      roundDiv (e.forQuebec.ei.rate * e.forQuebec.ei.maxInsurable) 10000 = e.quebec.eiMaxPremium := by
  decide

/-! T4127 Chapter 7's example for 2027: $30,000 of insurable earnings in
Ontario, then $50,000 in Quebec. The premiums are $492.00 and $526.32. -/

private def move : Deduction.Input :=
  { province := .ON, P := 1, I := 5000000, TC := 0, TCP := 0, IEYTD := 3000000, D1 := 49200 }

example : Deduction.EI jan2027 { move with I := 3000000, IEYTD := 0, D1 := 0 } = 49200 := by decide
example : Deduction.EIMoved jan2027.forQuebec 5000000 3000000 = 52632 := by decide

/-! CRA's calculator stops at Quebec's own maximum instead, $105.00 less. -/
example : Deduction.EI jan2027.forQuebec move = 42132 := by decide

end TaxLean.Transfer
