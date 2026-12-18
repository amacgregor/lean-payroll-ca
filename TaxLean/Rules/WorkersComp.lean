import TaxLean.Params

/-!
# Workers' compensation premiums

The employer pays them: a rate for its industry times each worker's assessable
earnings, up to the province's maximum for the calendar year. The boards set the rate
for each employer, so it is part of the request.

The maximum is for one worker with one employer. It is not reduced for a worker who
was employed for part of the year, or by another employer too (WorkSafeBC, practice
directive 5-245-2(A); WCB Alberta, WCB-529; WorkSafeNB, "Assessable earnings").

The amounts are from the table of the Association of Workers' Compensation Boards of
Canada, checked against the boards' own pages (`docs/sources.md`). Quebec's are the same
as the QPIP maximum in TP-1015.F. Saskatchewan's for 2027 is from the board's policy
POL 22/2026, which the table did not have on December 17, 2026.

Rates are in thousandths of a percent, so $1.30 for each $100 is 1300. No board says
how to round the premium on one pay. We round to the cent.
-/

namespace TaxLean.WorkersComp

/-- The maximum assessable earnings, in cents. `none` is for Quebec. -/
def maximum (year : Nat) (p : Option Province) : Option Int :=
  let row : Option (List Int) := match p with
    | none => some [94000, 98000, 103000, 106000]
    | some .AB => some [104600, 106400, 110900, 114500]
    | some .BC => some [116700, 121500, 127500, 130800]
    | some .MB => some [160510, 167050, 171500, 178020]
    | some .NB => some [76900, 84200, 85800, 88200]
    | some .NL => some [76955, 79345, 80935, 82800]
    | some .NS => some [72500, 76300, 79900, 83300]
    | some .NT => some [110600, 112600, 116000, 116900]
    | some .NU => some [110600, 113900, 117300, 120800]
    | some .ON => some [112500, 117000, 121700, 126700]
    | some .PE => some [78400, 82900, 89300, 93100]
    | some .SK => some [99945, 104531, 108223, 112477]
    | some .YT => some [102017, 104975, 107599, 111580]
  if year < 2024 then none else (row.bind (·[year - 2024]?)).map (100 * ·)

/-- The part of this pay that a premium is on. `ytd` is the worker's assessable
earnings before it. -/
def assessable (max' pay ytd : Int) : Int := max 0 (min pay (max' - ytd))

def premium (rate assessable : Int) : Int := roundDiv (rate * assessable) 100000

/-- Assessable earnings after a list of pays. -/
def year (max' : Int) : Int → List Int → Int
  | ytd, [] => ytd
  | ytd, pay :: rest => year max' (ytd + assessable max' pay ytd) rest

/-- Over any pays, assessable earnings stay within the maximum. -/
theorem year_bounded (max' : Int) (pays : List Int) (ytd : Int) (h : ytd ≤ max') :
    ytd ≤ year max' ytd pays ∧ year max' ytd pays ≤ max' := by
  induction pays generalizing ytd with
  | nil => simp [year, h]
  | cons p ps ih =>
    have := ih (ytd + assessable max' p ytd) (by unfold assessable; omega)
    unfold year
    have h0 : 0 ≤ assessable max' p ytd := by unfold assessable; omega
    omega

theorem sum_nonneg (l : List Int) (h : ∀ p ∈ l, 0 ≤ p) : 0 ≤ l.sum := by
  induction l with
  | nil => simp
  | cons x xs ih =>
    have h1 := h x (by simp)
    have h2 := ih (fun p hp => h p (by simp [hp]))
    simp only [List.sum_cons]
    omega

/-- And they are the lesser of total pay and the maximum, however the pay is split. -/
theorem year_eq (max' : Int) (pays : List Int) (ytd : Int) (h : ytd ≤ max') (hp : ∀ p ∈ pays, 0 ≤ p) :
    year max' ytd pays = min max' (ytd + pays.sum) := by
  induction pays generalizing ytd with
  | nil => simp [year]; omega
  | cons p ps ih =>
    have h1 : 0 ≤ p := hp p (by simp)
    have h2 : 0 ≤ ps.sum := sum_nonneg ps (fun q hq => hp q (by simp [hq]))
    unfold year
    rw [ih _ (by unfold assessable; omega) (fun q hq => hp q (by simp [hq]))]
    simp only [List.sum_cons, assessable]
    omega

theorem premium_nonneg (rate a : Int) (hr : 0 ≤ rate) (ha : 0 ≤ a) : 0 ≤ premium rate a :=
  roundDiv_nonneg _ _ (Int.mul_nonneg hr ha) (by omega)

/-! ## Examples that the boards publish

Rates are for each $100, so $1.89 is 1890, and 3.5% is 3500. -/

/-- All the pay of the workers in a year that is assessable. -/
def payroll (max' : Int) (workers : List Int) : Int := (workers.map fun w => assessable max' w 0).sum

-- Manitoba's fact sheet: $170,000 and $135,000 in 2025, and $178,000 and $142,000 in 2026.
example : (maximum 2025 (some .MB)).map (payroll · [17000000, 13500000]) = some 30205000 := by decide
example : (maximum 2026 (some .MB)).map (payroll · [17800000, 14200000]) = some 31350000 := by decide
-- Saskatchewan: one worker with $125,000 in 2026, and two.
example : (maximum 2026 (some .SK)).map (payroll · [12500000]) = some 10822300 := by decide
example : (maximum 2026 (some .SK)).map (payroll · [12500000, 12500000]) = some 21644600 := by decide
-- British Columbia's guide to form 1810 for 2025: $125,000 and $130,000 leave out $12,000.
example : (maximum 2025 (some .BC)).map (payroll · [12500000, 13000000]) = some (25500000 - 1200000) := by decide
-- Alberta's WCB-529: $120,000 in 2026 leaves out $9,100.
example : (maximum 2026 (some .AB)).map (payroll · [12000000]) = some (12000000 - 910000) := by decide
-- Prince Edward Island: $94,000 in 2026 leaves out $4,700.
example : (maximum 2026 (some .PE)).map (payroll · [9400000]) = some (9400000 - 470000) := by decide
-- British Columbia: $50,000 at 3.5% is $1,750. Nova Scotia: $300,000 at $1.89 is $5,670.
-- Alberta: $300,000 at $1.50 is $4,500.
example : premium 3500 5000000 = 175000 := by decide
example : premium 1890 30000000 = 567000 := by decide
example : premium 1500 30000000 = 450000 := by decide

end TaxLean.WorkersComp
