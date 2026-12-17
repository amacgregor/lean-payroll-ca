import TaxLean.Basic

/-!
# Employment codes in box 29 of the T4

Some workers get a T4 although they are not the payer's employees. From CRA's pages on special
situations, read on December 17, 2026. The code in box 29 is:

* 11: a worker that a placement or employment agency placed with a client.
* 12: a self-employed driver of a taxi or another passenger vehicle.
* 13: a self-employed barber or hairdresser.
* 17: a self-employed fisher.

Box 14 is blank. The gross income is under "Other information" instead. The payer withholds CPP
for code 11 only. For 12 and 13 it pays both shares of EI.

Three codes are for employees, whose other boxes are as usual:

* 14: pay under a prescribed salary deferral plan, such as a leave that the employee saves for.
* 15: the Seasonal Agricultural Workers Program.
* 16: an employee who works abroad and stays in the CPP under a social security agreement. Box 10 is
  US or ZZ. Box 14 is blank if the slip has no other income.
-/

namespace TaxLean.SelfEmployed

/-- The codes under "Other information" for each code in box 29. 88 is income that is exempt
under the Indian Act. -/
def codesFor : Nat → List Nat
  | 11 => [81]
  | 12 => [82, 88]
  | 13 => [83, 88]
  | 17 => [78, 79, 80, 88]
  | _ => []

/-- Codes for workers who are not employees. -/
def notEmployees : List Nat := [11, 12, 13, 17]

/-- All the codes for gross income. -/
def all : List Nat := [78, 79, 80, 81, 82, 83, 88]

/-- A week's insurable earnings of a driver or a barber whose real earnings and expenses are
not known: 1/390 of the year's maximum for each day worked, and at most 1/78 of it. -/
def week (top days : Int) : Int := min (roundDiv (days * top) 390) (roundDiv top 78)

/-- A fisher's part of a catch. `share` is in hundredths of a percent.

* Type 1 owns or leases the boat or gear, or employs others: 25% of the gross value comes off,
  then what the other crew members get, then wages.
* Type 2 is any other: the share is of `gross`. -/
def fisher (owner : Bool) (gross crew wages share : Int) : Int :=
  if owner then roundDiv (max 0 (3 * gross - 4 * crew - 4 * wages) * share) 40000
  else roundDiv (gross * share) 10000

/-! ## CRA's examples -/

/-- Three days in 2024: $486.15, which is under the most for a week, $810.26. -/
example : (week 6320000 3, roundDiv 6320000 78) = (48615, 81026) := by decide
/-- Fishers, examples 1 and 2: one owner, and two who share 65% and 35%. -/
example : [fisher true 120000 0 0 10000, fisher true 100000 0 0 6500, fisher true 100000 0 0 3500] =
    [90000, 48750, 26250] := by decide
/-- Example 3: a fisher alone, with no boat. -/
example : fisher false 10000 0 0 10000 = 10000 := by decide
/-- Example 4: the owner, after two crew members with 20% each. -/
example : (fisher false 100000 0 0 2000, fisher true 100000 40000 0 10000) = (20000, 35000) := by decide
/-- Example 5: 15% is taken off for the boat before the crew's shares, and two owners have 60% and 40%. -/
example : [fisher false 85000 0 0 1500, fisher true 100000 25500 0 6000, fisher true 100000 25500 0 4000] =
    [12750, 29700, 19800] := by decide

/-- More days never give less, and a week is never over its maximum. -/
theorem week_mono (top a b : Int) (h0 : 0 ≤ top) (h : a ≤ b) :
    week top a ≤ week top b ∧ week top b ≤ roundDiv top 78 := by
  have : a * top ≤ b * top := Int.mul_le_mul_of_nonneg_right h h0
  unfold week roundDiv
  omega

end TaxLean.SelfEmployed
