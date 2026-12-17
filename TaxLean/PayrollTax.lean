import TaxLean.Params

/-!
# Provincial payroll taxes that employers pay

One request is one employer and one calendar year. Quebec's health services fund is
in `Rules/Employer.lean`, with each pay. The other provinces and territories have no
such tax. The territories' tax on employees is in `Rules/Territorial.lean`.

* **Ontario**, Employer Health Tax Act, s. 2 and 2.1. The rate depends on the payroll
  before the exemption, and is on everything above the exemption. The exemption is
  lost if the payroll is more than $5,000,000. A registered charity keeps it.
* **British Columbia**, Employer Health Tax Act, s. 8 to 30.
* **Manitoba**, Health and Post Secondary Education Tax Levy Act, s. 3. Associated
  employers count as one employer, so give their payroll together.
* **Newfoundland and Labrador**, Revenue Administration Act, s. 2 and 73.

British Columbia and Manitoba have a band above the exemption with a higher rate, up
to a payroll from which the ordinary rate is on everything.

None of the Acts says how to round. We round a part-year exemption to the cent, and
then the tax.

Rates are in thousandths of a percent: 1950 is 1.95%.
-/

namespace TaxLean.PayrollTax

/-- A higher rate on what is above the exemption, up to `top`, and `rate` on
everything from there. -/
structure Notch where
  exemption : Int
  top : Int
  notchRate : Int
  rate : Int
  deriving DecidableEq, Repr

structure Ontario where
  exemption : Int
  /-- The largest payroll that has the exemption. -/
  limit : Int
  /-- The largest payroll for each lower rate, and the rate. -/
  tiers : List (Int × Int)
  rate : Int
  deriving DecidableEq, Repr

structure Flat where
  exemption : Int
  rate : Int
  deriving DecidableEq, Repr

/-- One year's amounts. -/
structure Amounts where
  on : Ontario
  bc : Notch
  /-- Charities and non-profit employers, for each qualifying location. -/
  bcCharity : Notch
  mb : Notch
  nl : Flat
  deriving DecidableEq, Repr

def amounts2024 : Amounts where
  on := { exemption := 100000000, limit := 500000000, rate := 1950
          tiers := [(20000000, 980), (23000000, 1101), (26000000, 1223), (29000000, 1344),
                    (32000000, 1465), (35000000, 1586), (38000000, 1708), (40000000, 1829)] }
  bc := { exemption := 100000000, top := 150000000, notchRate := 5850, rate := 1950 }
  bcCharity := { exemption := 150000000, top := 450000000, notchRate := 2925, rate := 1950 }
  mb := { exemption := 225000000, top := 450000000, notchRate := 4300, rate := 2150 }
  nl := { exemption := 200000000, rate := 2000 }

/-- Manitoba raised its thresholds on January 1, 2026. -/
def amounts2026 : Amounts :=
  { amounts2024 with mb := { exemption := 250000000, top := 500000000, notchRate := 4300, rate := 2150 } }

def years : List (Nat × Amounts) :=
  [(2024, amounts2024), (2025, amounts2024), (2026, amounts2026), (2027, amounts2026)]

/-! ## The rules -/

structure Result where
  /-- The exemption that was used. -/
  exemption : Int
  /-- What the rate is on. -/
  taxable : Int
  rate : Int
  tax : Int
  deriving DecidableEq, Repr

def result (exemption taxable rate : Int) : Result :=
  { exemption, taxable, rate, tax := roundDiv (rate * taxable) 100000 }

/-- `total` is the payroll of all the associated employers, and `share` this
employer's part of the exemption. For one employer alone they are its payroll and
the whole exemption. -/
def Notch.calc (x : Notch) (total share payroll : Int) : Result :=
  if total ≤ x.exemption then result payroll 0 0
  else if total ≤ x.top then
    let ex := min payroll (min share x.exemption)
    result ex (payroll - ex) x.notchRate
  else result 0 payroll x.rate

def Notch.alone (x : Notch) (payroll : Int) : Result := x.calc payroll x.exemption payroll

def tier (top : Int) (payroll : Int) : List (Int × Int) → Int
  | [] => top
  | (upTo, rate) :: rest => if payroll ≤ upTo then rate else tier top payroll rest

/-- `keeps` is a registered charity, which has the exemption on any payroll. -/
def Ontario.calc (x : Ontario) (keeps : Bool) (total share payroll : Int) : Result :=
  let ex := if keeps ∨ total ≤ x.limit then min payroll (min share x.exemption) else 0
  result ex (payroll - ex) (tier x.rate payroll x.tiers)

def Ontario.alone (x : Ontario) (payroll : Int) : Result := x.calc false payroll x.exemption payroll

def Flat.calc (x : Flat) (share payroll : Int) : Result :=
  let ex := min payroll (min share x.exemption)
  result ex (payroll - ex) x.rate

/-! ## One request -/

structure Request where
  year : Nat
  province : Province
  /-- Total remuneration in the province for the year. -/
  payroll : Int
  /-- A registered charity in Ontario; a charity or non-profit employer in British
  Columbia. -/
  charity : Bool := false
  /-- False for an employer that Ontario gives no exemption, such as a public body. -/
  eligible : Bool := true
  /-- The payroll of all the associated employers with this one, and this employer's
  share of the exemption: 0 if they filed no agreement. -/
  group : Option (Int × Int) := none
  /-- Days in the year with a permanent establishment in the province (in Ontario,
  while eligible), if not all. -/
  days : Option Int := none

def daysInYear (y : Nat) : Int := if y % 4 = 0 ∧ (y % 100 ≠ 0 ∨ y % 400 = 0) then 366 else 365

def Notch.prorate (x : Notch) (days base : Int) : Notch :=
  { x with exemption := roundDiv (x.exemption * days) base, top := roundDiv (x.top * days) base }

def Ontario.prorate (x : Ontario) (days base : Int) : Ontario :=
  { x with exemption := roundDiv (x.exemption * days) base, limit := roundDiv (x.limit * days) base }

def refuse (bad : Bool) (why : String) : Except String Unit := if bad then throw why else pure ()

def calculate (r : Request) : Except String Result := do
  let some (_, a) := years.find? (·.1 == r.year) | throw "no amounts on file for that year"
  let full := daysInYear r.year
  refuse (r.payroll < 0) "payroll must not be negative"
  if let some d := r.days then refuse (d < 1 || full < d) "days must be from 1 to the days in the year"
  if let some (total, share) := r.group then
    refuse (total < r.payroll) "groupPayroll must not be less than payroll"
    refuse (share < 0) "exemptionShare must not be negative"
    refuse r.charity "a charity is not counted with associated employers"
    refuse r.days.isSome "days cannot be given with groupPayroll"
  refuse (!r.eligible && r.province != .ON) "eligible is for Ontario only"
  refuse (r.charity && r.province != .ON && r.province != .BC) "charity is for Ontario and British Columbia only"
  -- The whole year is the same as no days. British Columbia divides by 365 in every year.
  let part := r.days.filter (· < full)
  let total := (r.group.map (·.1)).getD r.payroll
  match r.province with
  | .ON =>
    let x := (part.map (a.on.prorate · full)).getD a.on
    let share := if r.eligible then (r.group.map (·.2)).getD x.exemption else 0
    refuse (x.exemption < share) "exemptionShare must not be more than the exemption"
    pure (x.calc r.charity total share r.payroll)
  | .BC =>
    let x := if r.charity then a.bcCharity else a.bc
    let x := (part.map (x.prorate · 365)).getD x
    let share := (r.group.map (·.2)).getD x.exemption
    refuse (x.exemption < share) "exemptionShare must not be more than the exemption"
    pure (x.calc total share r.payroll)
  | .MB =>
    refuse r.group.isSome "Manitoba counts associated employers as one: give their payroll together"
    let x := (part.map (a.mb.prorate · full)).getD a.mb
    pure (x.alone r.payroll)
  | .NL =>
    refuse r.days.isSome "the Act does not divide Newfoundland and Labrador's exemption by days"
    let share := (r.group.map (·.2)).getD a.nl.exemption
    refuse (a.nl.exemption < share) "exemptionShare must not be more than the exemption"
    pure (a.nl.calc share r.payroll)
  | _ => throw "no payroll tax on employers in that province"

/-! ## Examples that the governments publish -/

-- ontario.ca: $1,300,000, and $175,000 with no exemption.
example : (amounts2026.on.alone 130000000).tax = 585000 := by decide
example : (amounts2026.on.calc false 17500000 0 17500000).tax = 171500 := by decide
-- gov.bc.ca: $1,550,000, and a charity with $2,500,000.
example : (amounts2026.bc.alone 155000000).tax = 3022500 := by decide
example : (amounts2026.bcCharity.alone 250000000).tax = 2925000 := by decide

/-! ## Theorems -/

/-- British Columbia's and Manitoba's taxes do not jump where the band ends: both
rates give the same tax there, in every year. -/
theorem no_jump : ∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb],
    x.notchRate * (x.top - x.exemption) = x.rate * x.top := by decide

/-- Ontario's tax does: one cent more of payroll, $19,500 more of tax. -/
theorem ontario_jump : (amounts2026.on.alone 500000000).tax = 7800000 ∧
    (amounts2026.on.alone 500000001).tax = 9750000 := by decide

/-- The tax of one employer alone, written out. -/
theorem Notch.alone_tax (x : Notch) (p : Int) : (x.alone p).tax =
    if p ≤ x.exemption then 0
    else if p ≤ x.top then roundDiv (x.notchRate * (p - x.exemption)) 100000
    else roundDiv (x.rate * p) 100000 := by
  unfold Notch.alone Notch.calc
  split
  · simp [result, roundDiv]
  · split
    · have : min p (min x.exemption x.exemption) = x.exemption := by omega
      simp only [result, this]
    · rfl

/-- In British Columbia and Manitoba, in every year, a larger payroll never has a
smaller tax. -/
theorem notch_mono : ∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb], ∀ a b : Int, a ≤ b →
    (x.alone a).tax ≤ (x.alone b).tax := by
  intro y hy x hx a b h
  simp only [years, List.mem_cons, List.not_mem_nil, or_false] at hy hx
  rcases hy with rfl | rfl | rfl | rfl <;> rcases hx with rfl | rfl | rfl <;>
    simp only [Notch.alone_tax, amounts2026, amounts2024, roundDiv] <;>
    (repeat' split) <;> omega

/-- And the tax is never more than the ordinary rate on the whole payroll. -/
theorem notch_le : ∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb], ∀ p : Int, 0 ≤ p →
    0 ≤ (x.alone p).tax ∧ (x.alone p).tax ≤ roundDiv (x.rate * p) 100000 := by
  intro y hy x hx p hp
  simp only [years, List.mem_cons, List.not_mem_nil, or_false] at hy hx
  rcases hy with rfl | rfl | rfl | rfl <;> rcases hx with rfl | rfl | rfl <;>
    simp only [Notch.alone_tax, amounts2026, amounts2024, roundDiv] <;>
    (repeat' split) <;> omega

/-- The same for Newfoundland and Labrador, with the whole exemption. -/
theorem nl_mono (a b : Int) (h : a ≤ b) :
    (amounts2026.nl.calc 200000000 a).tax ≤ (amounts2026.nl.calc 200000000 b).tax := by
  simp only [Flat.calc, result, amounts2026, amounts2024, roundDiv]
  omega

end TaxLean.PayrollTax
