import TaxLean.Rules.Retro

/-!
# Moves between Quebec and another province

An employee that the same employer moves during the year has paid into two
pension plans. T4127 Chapter 6 and TP-1015.F section 3.1 give the same rule:
contributions to the first plan count toward the maximum of the second, after
conversion to its rate.

The rule is in the definitions that every kind of pay uses
(`Deduction.lessOther`, `Deduction.baseAfterMove`, `Deduction.EIMoved`),
so there is nothing more to calculate here. This file proves what it
guarantees.
-/

namespace TaxLean.Transfer

open Deduction

/-- With no contributions to another plan, the maximums are the usual ones. -/
theorem no_move (e : Edition) (x : Input) (h : x.DT = 0) (h2 : x.D2T = 0) :
    cppMaxTotal e x = prorate e.cpp.maxTotal x.PM ∧ cppMaxBase e x = prorate e.cpp.maxBase x.PM ∧
      cppMax2 e x = prorate e.cpp.max2 x.PM := by
  simp [cppMaxTotal, cppMaxBase, cppMax2, lessOther, baseAfterMove, h, h2]

/-- Contributions to the other plan never raise what this plan can take. -/
theorem lessOther_le (e : Edition) (m dt : Int) (hd : 0 ≤ dt) (hr : 0 ≤ e.cpp.rate) (ho : 0 < e.quebec.qppRate) :
    lessOther e m dt ≤ m := by
  unfold lessOther
  split
  · omega
  · have h0 : 0 ≤ dt * e.cpp.rate := Int.mul_nonneg hd hr
    unfold roundDiv
    have : (2 * (m * e.quebec.qppRate - dt * e.cpp.rate) + e.quebec.qppRate) / (2 * e.quebec.qppRate) < m + 1 := by
      apply Int.ediv_lt_of_lt_mul (by omega)
      have : (m + 1) * (2 * e.quebec.qppRate) = 2 * (m * e.quebec.qppRate) + 2 * e.quebec.qppRate := by
        rw [Int.add_mul, Int.one_mul, Int.mul_left_comm]
      omega
    omega

/-- An employee who paid the whole QPP maximum pays nothing into CPP.
`Editions/Transfer.lean` proves it for every edition, in both directions. -/
def SettledElsewhere (e : Edition) : Prop :=
  lessOther e e.cpp.maxTotal e.quebec.qppMaxTotal = 0

/-- After a move, no sequence of pays takes the two plans past one maximum at
this plan's rate. `cppMaxTotal` is that maximum less the converted
contributions. -/
theorem year_bounded (e : Edition) (x : Input) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ cppMaxTotal e x) :
    0 ≤ cppYear e x d pays ∧ cppYear e x d pays ≤ cppMaxTotal e x :=
  cppYear_bounded e x pays d h0 h1

/-- CPP2 and QPP2 together stay within one maximum. -/
theorem second_cap (e : Edition) (x : Input) (h : x.D2 + x.D2T ≤ prorate e.cpp.max2 x.PM) :
    x.D2 + x.D2T + C2 e x ≤ prorate e.cpp.max2 x.PM := by
  unfold C2 cppMax2
  omega

/-- EI after a move: premiums stop when insurable earnings reach the ceiling,
wherever the earlier ones were paid. -/
theorem ei_stops (e : Edition) (ie iytd : Int) (hi : 0 ≤ ie) (h : e.ei.maxInsurable ≤ iytd) : EIMoved e ie iytd = 0 := by
  have : min ie (max 0 (e.ei.maxInsurable - iytd)) = 0 := by omega
  simp [EIMoved, this, eiRegular, centUp, roundDiv]

/-- Premiums on the pays after a move. `iytd` is the insurable earnings before
each pay, in both places. -/
def eiYearMoved (e : Edition) : Int → List Int → Int
  | _, [] => 0
  | iytd, ie :: rest => EIMoved e ie iytd + eiYearMoved e (iytd + ie) rest

/-- One pay after a move: the premium is never negative, and never more than
the rate on what is left of the ceiling, plus a cent of rounding. In
hundredths of a cent. -/
theorem ei_moved_le (e : Edition) (ie iytd : Int) (hr : 0 ≤ e.ei.rate) (hi : 0 ≤ ie) :
    0 ≤ EIMoved e ie iytd ∧
      10000 * EIMoved e ie iytd ≤ e.ei.rate * min ie (max 0 (e.ei.maxInsurable - iytd)) + 10000 := by
  have hn : 0 ≤ e.ei.rate * min ie (max 0 (e.ei.maxInsurable - iytd)) := Int.mul_nonneg hr (by omega)
  unfold EIMoved eiRegular
  generalize e.ei.rate * min ie (max 0 (e.ei.maxInsurable - iytd)) = n at hn ⊢
  split
  · rw [centUp_eq]; unfold roundDiv; omega
  · unfold roundDiv; omega

/-- The yearly maximum after a move. Over any pays, the premiums are never
more than the rate on the part of the ceiling that was left at the move, plus
a cent of rounding a pay. `Deduction.eiYear_bounded` is the same for an
employee who did not move. -/
theorem ei_year_moved (e : Edition) (pays : List Int) (iytd : Int) (hr : 0 ≤ e.ei.rate)
    (hp : ∀ p ∈ pays, 0 ≤ p) :
    0 ≤ eiYearMoved e iytd pays ∧
      10000 * eiYearMoved e iytd pays ≤
        e.ei.rate * max 0 (e.ei.maxInsurable - iytd) + 10000 * pays.length := by
  induction pays generalizing iytd with
  | nil =>
    have : 0 ≤ e.ei.rate * max 0 (e.ei.maxInsurable - iytd) := Int.mul_nonneg hr (by omega)
    simp only [eiYearMoved, List.length_nil]
    omega
  | cons p ps ih =>
    have h0 : 0 ≤ p := hp p (by simp)
    have h1 := ei_moved_le e p iytd hr h0
    have h2 := ih (iytd + p) (fun q hq => hp q (by simp [hq]))
    have h3 : e.ei.rate * min p (max 0 (e.ei.maxInsurable - iytd)) +
        e.ei.rate * max 0 (e.ei.maxInsurable - (iytd + p)) ≤ e.ei.rate * max 0 (e.ei.maxInsurable - iytd) := by
      rw [← Int.mul_add]
      exact Int.mul_le_mul_of_nonneg_left (by omega) hr
    simp only [eiYearMoved, List.length_cons]
    generalize e.ei.rate * min p (max 0 (e.ei.maxInsurable - iytd)) = a at h1 h3
    generalize e.ei.rate * max 0 (e.ei.maxInsurable - (iytd + p)) = b at h2 h3
    generalize e.ei.rate * max 0 (e.ei.maxInsurable - iytd) = c at h3 ⊢
    omega

end TaxLean.Transfer
