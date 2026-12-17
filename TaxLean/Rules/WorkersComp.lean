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
Canada. Quebec's are the same as the QPIP maximum in TP-1015.F. Saskatchewan had no
amount for 2027 on December 17, 2026.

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
    | some .SK => some [99945, 104531, 108223]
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

end TaxLean.WorkersComp
