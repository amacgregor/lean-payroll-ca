import TaxLean.Pension

/-!
# The past service pension adjustment (PSPA)

From CRA's guide T4104. A defined benefit plan has one when it gives an employee better benefits
for past years. The plan's administrator reports it, on a T215 slip or form T1004, and it lowers the
employee's RRSP room.

* The pension credit of each past year is worked out with the benefits before the event and after
  it. Both use the benefit limit of the year of the event.
* Basic method: the credits after, less those before, less qualifying transfers, plus excess money
  purchase transfers.
* Modified method, for a transfer between defined benefit plans or a membership that ended before
  1997.
* Individual pension plans compare the basic method with the employee's other savings.

Then CRA certifies it if it is at most $8,000 more than the employee's room.
-/

namespace TaxLean.Pspa

open Pension

/-- A past year, with the benefit earned in it before the event and after. -/
structure Past where
  year : Nat
  before : Int
  after : Int

/-- $600 since 1997, and $1,000 until then. -/
def offset (year : Nat) : Int := if year < 1997 then 100000 else 60000

def credits (limit : Int) (f : Past → Int) (xs : List Past) : Int :=
  (xs.map fun x => credit limit (.definedBenefit (f x) (offset x.year))).sum

def basic (after before transfers excess : Int) : Int := max 0 (after - before - transfers + excess)

/-- `nonVested` is the credit that the rule for the year of termination took off, and `paid` the
benefits already paid or transferred elsewhere. -/
def modified (after before nonVested paid transfers : Int) : Int :=
  max 0 (max 0 (after - before) + nonVested + max 0 (paid - max 0 (before - after)) - transfers)

/-- What CRA's test uses: unused RRSP room at the end of last year, which can be negative, PSPAs
already counted this year, qualifying withdrawals, and any pension adjustment reversal. -/
structure Room where
  unused : Int
  accumulated : Int := 0
  withdrawals : Int := 0
  reversal : Int := 0

/-- The most that CRA certifies. -/
def Room.most (r : Room) : Int := 800000 + r.unused + r.withdrawals - r.accumulated + r.reversal

/-- The assets in the employee's other plans, years of past service, age, and the cost of the
past service. -/
structure Individual where
  assets : Int
  years : Int
  age : Int
  liability : Int

/-- The transfer that an individual plan needs, and the PSPA after it. `increase` is by the basic method
with no transfer. -/
def individual (increase : Int) (x : Individual) (r : Room) : Int × Int :=
  let savings := toDollar (roundDiv (x.assets * x.years) (min 35 (x.age - 18))) + max 0 r.unused
  let a := max increase (min savings x.liability)
  let transfer := max 0 (a - max 0 r.most)
  (transfer, a - transfer)

/-! ## The guide's examples -/

/-- Example 7: two years bought in 2021 by an employee over the limit. -/
example : credits 324556 (·.after) [⟨2004, 0, 330000⟩, ⟨2005, 0, 330000⟩] = 5722000 := by decide
/-- Example 13: from 1% to 1.5% of earnings. -/
example : let xs : List Past := [⟨2018, 35000, 52500⟩, ⟨2019, 36000, 54000⟩, ⟨2020, 37000, 55500⟩]
    (credits 309222 (·.after) xs, credits 309222 (·.before) xs, basic 1278000 792000 0 0) =
      (1278000, 792000, 486000) := by decide
/-- Example 14: past service is recognized, with $2,000 from an RRSP. -/
example : basic (credits 324556 (·.after) [⟨2017, 0, 48100⟩, ⟨2018, 0, 49400⟩, ⟨2019, 0, 50700⟩, ⟨2020, 0, 52000⟩])
    0 200000 0 = 1361800 := by decide
/-- Example 17: a flat rate for each month, with $3.30 that isn't counted. -/
example : let xs := [2017, 2018, 2019, 2020].map fun y => (⟨y, 72000, 80040⟩ : Past)
    basic (credits 324556 (·.after) xs) (credits 324556 (·.before) xs) 0 0 = 289600 := by decide
/-- Examples 18 and 19: new memberships, the second with an excess transfer. -/
example : [basic 1000000 0 600000 0, basic 6000000 0 3600000 0, basic 6490000 0 5000000 2530000] =
    [400000, 2400000, 4020000] := by decide
/-- Examples 20 and 21: the modified method. -/
example : [modified 5620000 5620000 0 0 0, modified 1800000 1980000 350000 850000 0] = [0, 1020000] := by decide
/-- Example 22: an individual pension plan from 1996 to 2019. -/
example : let xs := (List.range 24).map fun i => (⟨1996 + i, 0, 400000⟩ : Past)
    (credits 309222 (·.after) xs,
      individual 65312000 ⟨90000000, 24, 59, 92938700⟩ { unused := 2000000 }) =
      (65312000, 62512000, 2800000) := by decide
/-- Examples 24 and 25: what CRA can certify. -/
example : [({ unused := 250000, accumulated := 100000 } : Room).most, ({ unused := 50000 } : Room).most] =
    [950000, 850000] := by decide

/-! ## Theorems -/

/-- If nothing was earned elsewhere or transferred, both methods are the same. -/
theorem modified_basic (after before : Int) : modified after before 0 0 0 = basic after before 0 0 := by
  unfold modified basic
  omega

/-- After the transfer, the PSPA of an individual plan is at most what CRA can certify. When
that is negative, the PSPA is at most zero. -/
theorem individual_certified (increase : Int) (x : Individual) (r : Room) :
    (individual increase x r).2 ≤ max 0 r.most := by
  simp only [individual]
  omega

end TaxLean.Pspa
