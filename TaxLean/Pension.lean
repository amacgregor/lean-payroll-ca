import TaxLean.Basic

/-!
# The pension adjustment (box 52 of the T4)

From CRA's Pension Adjustment Guide, T4084. The adjustment is the total of the pension
credits from the employer's plans. Each credit is rounded to the dollar, half up:

* Money purchase (section 5.1): the employee's and employer's contributions, with
  forfeited amounts and surplus allocated to the employee.
* Deferred profit sharing (section 4): the employer's contributions and forfeited amounts,
  less some amounts paid out.
* Defined benefit (section 5.2): 9 times the benefit earned in the year, less $600, and never
  less than zero. The benefit is at most the year's limit.

The employer's plan text decides the benefit earned. It is part of the request, after the
limit of 2% of earnings and the reduction for part of a year.
-/

namespace TaxLean.Pension

inductive Plan where
  | moneyPurchase (contributions forfeitures surplus : Int)
  | profitSharing (contributions forfeitures paidOut : Int)
  /-- `offset` is $600, or this plan's share of it. -/
  | definedBenefit (benefit offset : Int)

/-- The defined benefit limit, a ninth of the money purchase limit. Cents. -/
def benefitLimit : Nat → Option Int
  | 2024 => some 361000
  | 2025 => some 375667
  | 2026 => some 393222
  | 2027 => some 404333
  | _ => none

/-- Rounds cents to whole dollars, half up. -/
def toDollar (x : Int) : Int := 100 * roundDiv x 100

def credit (limit : Int) : Plan → Int
  | .moneyPurchase c f s => toDollar (c + f + s)
  | .profitSharing c f p => toDollar (max 0 (c + f - p))
  | .definedBenefit b o => toDollar (max 0 (9 * min b limit - o))

def adjustment (limit : Int) (plans : List Plan) : Int := (plans.map (credit limit)).sum

/-- Divides the adjustment between slips in proportion to `weights`, in whole dollars.
Each slip has the rounded running total less the one before it, so nothing is lost. -/
def shares (amount total : Int) : Int → List Int → List Int
  | _, [] => []
  | used, w :: rest =>
    (toDollar (roundDiv (amount * (used + w)) total) - toDollar (roundDiv (amount * used) total))
      :: shares amount total (used + w) rest

theorem shares_sum (amount total : Int) (ws : List Int) (used : Int) :
    (shares amount total used ws).sum =
      toDollar (roundDiv (amount * (used + ws.sum)) total) - toDollar (roundDiv (amount * used) total) := by
  induction ws generalizing used with
  | nil => simp [shares]
  | cons w rest ih =>
    simp only [shares, List.sum_cons, ih, Int.add_assoc]
    omega

/-- The shares add up to the adjustment. -/
theorem shares_total (dollars : Int) (ws : List Int) (h : 0 < ws.sum) :
    (shares (100 * dollars) ws.sum 0 ws).sum = 100 * dollars := by
  have h1 : roundDiv (100 * dollars * ws.sum) ws.sum = 100 * dollars := by
    unfold roundDiv
    have : 2 * (100 * dollars * ws.sum) + ws.sum = ws.sum + (100 * dollars) * (2 * ws.sum) := by
      rw [Int.mul_left_comm (100 * dollars) 2, Int.add_comm]
    rw [this, Int.add_mul_ediv_right _ _ (by omega), Int.ediv_eq_zero_of_lt (by omega) (by omega)]
    omega
  have h2 : roundDiv (100 * dollars * 0) ws.sum = 0 := by
    unfold roundDiv
    rw [Int.mul_zero, Int.mul_zero, Int.zero_add]
    exact Int.ediv_eq_zero_of_lt (by omega) (by omega)
  rw [shares_sum, Int.zero_add, h1, h2]
  unfold toDollar roundDiv
  omega

/-! ## T4084's examples, with the limit for 2019 -/

/-- Example 1: deferred profit sharing. -/
example : credit 302556 (.profitSharing 900000 11000 0) = 911000 := by decide
/-- Example 3: money purchase. -/
example : credit 302556 (.moneyPurchase 400000 10000 0) = 410000 := by decide
/-- Example 5: $25 a month for 12 months. -/
example : credit 302556 (.definedBenefit 30000 60000) = 210000 := by decide
/-- Examples 8, 10 and 11: rounding down, up and down. -/
example : [105560, 96950, 81975].map (fun b => credit 302556 (.definedBenefit b 60000)) =
    [890000, 812600, 677800] := by decide
/-- Example 12: two plans that share the $600. -/
example : adjustment 302556 [.definedBenefit 36000 30000, .definedBenefit 39000 30000] = 615000 := by decide
/-- Example 14: a defined benefit reduced by a money purchase plan. -/
example : adjustment 302556 [.moneyPurchase 200000 0 0, .definedBenefit 47778 60000] = 570000 := by decide
/-- Example 19: high earnings, so the benefit is at the limit. -/
example : credit 302556 (.definedBenefit 315000 60000) = 2663000 := by decide
/-- Examples 22 and 23: part of a year. -/
example : [36062, 176491].map (fun b => credit 302556 (.definedBenefit b 60000)) = [264600, 1528400] := by decide

end TaxLean.Pension
