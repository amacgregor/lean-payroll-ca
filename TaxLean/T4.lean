import TaxLean.Payroll
import TaxLean.Pier

/-!
# T4 slips from a year of pays

Adds up what one employer paid one employee and withheld in a calendar year, by the rules
on CRA's page "T4 slip – Information for employers":

* One slip for each province of employment.
* Boxes 24 (EI) and 26 (CPP or QPP) have earnings up to the year's maximum. The slips share
  it, and the earliest pays use it first. For box 26 it is the second CPP maximum.
* Box 22 is income tax without Quebec's.
* Box 56 (QPIP) is blank if it is the same as box 14 or over the maximum.
* A box with nothing in it is blank, but 24 and 26, and 56 in Quebec, show 0.

Then it makes CRA's yearly check (`Pier.lean`). For an employee who worked in and outside
Quebec, the check is for EI only. CRA does not say how the basic exemption is divided between
CPP and QPP.
-/

namespace TaxLean.T4

open Payroll

/-- One pay. Money is in cents. -/
structure Pay where
  place : Place
  /-- Employment income for box 14, with taxable benefits and any bonus. -/
  income : Int
  /-- Pensionable earnings, EI insurable earnings, and QPIP insurable earnings. -/
  PI : Int
  IE : Int
  IP : Int := 0
  /-- Income tax that the federal government collects, and Quebec's. -/
  tax : Int := 0
  C : Int := 0
  C2 : Int := 0
  EI : Int := 0
  QPIP : Int := 0
  /-- The employee's pension plan contributions, union dues and donations from the pay. -/
  RPP : Int := 0
  dues : Int := 0
  donations : Int := 0
  /-- Whether this is a bonus or retroactive increase paid on its own. -/
  alone : Bool := false

/-- What is left of a maximum for an amount. -/
def room (top used amount : Int) : Int := max 0 (min amount (top - used))

/-- Cuts insurable and pensionable earnings at the year's maximums, in the order of the pays. -/
def limit (topE topP : Int) : Int → Int → List Pay → List Pay
  | _, _, [] => []
  | e, p, x :: rest =>
    { x with IE := room topE e x.IE, PI := room topP p x.PI }
      :: limit topE topP (e + room topE e x.IE) (p + room topP p x.PI) rest

/-- The pays of one province. -/
structure Group where
  place : Place
  pays : List Pay

def insert (x : Pay) : List Group → List Group
  | [] => [⟨x.place, [x]⟩]
  | g :: rest => if g.place = x.place then { g with pays := x :: g.pays } :: rest else g :: insert x rest

/-- One group for each province. -/
def groups (pays : List Pay) : List Group := pays.foldl (fun gs x => insert x gs) []

def sum (f : Pay → Int) (pays : List Pay) : Int := (pays.map f).sum

/-- The boxes of a slip. `none` is blank. -/
structure Slip where
  box10 : Place
  box14 : Option Int
  box16 : Option Int
  box16A : Option Int
  box17 : Option Int
  box17A : Option Int
  box18 : Option Int
  box20 : Option Int
  box22 : Option Int
  box24 : Int
  box26 : Int
  box44 : Option Int
  box46 : Option Int
  box55 : Option Int
  box56 : Option Int

def filled (x : Int) : Option Int := if x = 0 then none else some x

def slip (e : Edition) (g : Group) : Slip :=
  let s f := sum f g.pays
  let quebec := decide (g.place = .quebec)
  let inQuebec (x : Option Int) := if quebec then x else none
  let outside (x : Option Int) := if quebec then none else x
  let ip := s (·.IP)
  { box10 := g.place, box14 := filled (s (·.income))
    box16 := outside (filled (s (·.C))), box16A := outside (filled (s (·.C2)))
    box17 := inQuebec (filled (s (·.C))), box17A := inQuebec (filled (s (·.C2)))
    box18 := filled (s (·.EI)), box20 := filled (s (·.RPP)), box22 := filled (s (·.tax))
    box24 := s (·.IE), box26 := s (·.PI)
    box44 := filled (s (·.dues)), box46 := filled (s (·.donations))
    box55 := inQuebec (filled (s (·.QPIP)))
    box56 := inQuebec (if ip ≠ 0 ∧ (ip = s (·.income) ∨ e.quebec.qpipMaxInsurable < ip) then none else some ip) }

structure Year where
  year : Nat
  /-- Pay periods in the year, and pensionable months. -/
  P : Int
  PM : Int := 12
  /-- The employer's EI multiple, in parts per 10,000. -/
  ER : Int := 14000
  pays : List Pay

/-- The slips, and CRA's check of them. -/
def calculate (y : Year) : Except String (List Slip × Pier.Output) := do
  let some e := editions.find? (·.effective.year == y.year) | throw s!"no edition for {y.year}"
  if y.pays.isEmpty then throw "pays must not be empty"
  let pays := limit e.ei.maxInsurable e.cpp.yampe 0 0 y.pays
  let (inside, outside) := pays.partition (fun x => decide (x.place = .quebec))
  let check (quebec : Bool) (xs : List Pay) := Pier.check {
    year := y.year, quebec, PM := y.PM, P := y.P, ER := y.ER
    n := (xs.filter fun x => decide (0 < x.PI) && !x.alone).length
    box16 := sum (·.C) xs, box16A := sum (·.C2) xs, box18 := sum (·.EI) xs
    box24 := sum (·.IE) xs, box26 := sum (·.PI) xs }
  let a ← check false outside
  -- The check for Quebec is for EI only.
  let b ← check true (inside.map ({ · with PI := 0 }))
  let ei : Pier.Line := { required := a.ei.required + b.ei.required
                          short := a.ei.short + b.ei.short, over := a.ei.over + b.ei.over }
  let eiOwed (l : Pier.Line) := l.short + roundDiv (y.ER * l.short) 10000
  let out : Pier.Output := if inside.isEmpty then a else { cpp := none, ei, owed := eiOwed a.ei + eiOwed b.ei }
  pure ((groups pays).map (slip e), out)

/-! ## Theorems -/

theorem sum_insert (f : Pay → Int) (x : Pay) (gs : List Group) :
    ((insert x gs).map fun g => sum f g.pays).sum = (gs.map fun g => sum f g.pays).sum + f x := by
  induction gs with
  | nil => simp [insert, sum]
  | cons g rest ih =>
    unfold insert
    split
    · simp only [List.map_cons, List.sum_cons, sum]
      omega
    · simp only [List.map_cons, List.sum_cons, ih]
      omega

/-- For any amount, the slips add up to the pays: nothing is lost between provinces. -/
theorem groups_total (f : Pay → Int) (pays : List Pay) :
    ((groups pays).map fun g => sum f g.pays).sum = sum f pays := by
  have h : ∀ (gs : List Group), ((pays.foldl (fun gs x => insert x gs) gs).map fun g => sum f g.pays).sum =
      (gs.map fun g => sum f g.pays).sum + sum f pays := by
    induction pays with
    | nil => intro gs; simp [sum]
    | cons x rest ih =>
      intro gs
      rw [List.foldl_cons, ih, sum_insert]
      simp only [sum, List.map_cons, List.sum_cons]
      omega
  have := h []
  simpa [groups] using this

/-- The maximums change nothing but the two kinds of earnings. -/
theorem limit_keeps (f : Pay → Int) (hf : ∀ x a b, f { x with IE := a, PI := b } = f x)
    (topE topP : Int) (pays : List Pay) (e p : Int) : sum f (limit topE topP e p pays) = sum f pays := by
  induction pays generalizing e p with
  | nil => rfl
  | cons x rest ih =>
    have := ih (e + room topE e x.IE) (p + room topP p x.PI)
    simp only [sum] at *
    simp only [limit, List.map_cons, List.sum_cons, hf, this]

theorem sum_nonneg (f : Pay → Int) (pays : List Pay) (h : ∀ x ∈ pays, 0 ≤ f x) : 0 ≤ sum f pays := by
  induction pays with
  | nil => simp [sum]
  | cons x rest ih =>
    have h1 := h x (by simp)
    have h2 := ih (fun y hy => h y (by simp [hy]))
    simp only [sum, List.map_cons, List.sum_cons] at *
    omega

/-- Box 24 on all the slips is the insurable earnings or the maximum, whichever is less. -/
theorem box24_total (topE topP : Int) (pays : List Pay) (h : ∀ x ∈ pays, 0 ≤ x.IE) (e p : Int) (he : e ≤ topE) :
    e + sum (·.IE) (limit topE topP e p pays) = min topE (e + sum (·.IE) pays) := by
  induction pays generalizing e p with
  | nil => simp only [limit, sum, List.map_nil, List.sum_nil]; omega
  | cons x rest ih =>
    have hx := h x (by simp)
    have hr : ∀ y ∈ rest, 0 ≤ y.IE := fun y hy => h y (by simp [hy])
    have h0 := sum_nonneg (·.IE) rest hr
    have := ih hr (e + room topE e x.IE) (p + room topP p x.PI) (by unfold room; omega)
    simp only [sum] at *
    simp only [limit, List.map_cons, List.sum_cons]
    unfold room at *
    omega

/-- The same for box 26 and the second CPP maximum. -/
theorem box26_total (topE topP : Int) (pays : List Pay) (h : ∀ x ∈ pays, 0 ≤ x.PI) (e p : Int) (hp : p ≤ topP) :
    p + sum (·.PI) (limit topE topP e p pays) = min topP (p + sum (·.PI) pays) := by
  induction pays generalizing e p with
  | nil => simp only [limit, sum, List.map_nil, List.sum_nil]; omega
  | cons x rest ih =>
    have hx := h x (by simp)
    have hr : ∀ y ∈ rest, 0 ≤ y.PI := fun y hy => h y (by simp [hy])
    have h0 := sum_nonneg (·.PI) rest hr
    have := ih hr (e + room topE e x.IE) (p + room topP p x.PI) (by unfold room; omega)
    simp only [sum] at *
    simp only [limit, List.map_cons, List.sum_cons]
    unfold room at *
    omega

/-- Both editions of a year have the same maximums. -/
theorem one_per_year : ∀ e ∈ editions, ∀ f ∈ editions, e.effective.year ≠ f.effective.year ∨
    [e.cpp.yampe, e.ei.maxInsurable, e.quebec.qpipMaxInsurable] =
    [f.cpp.yampe, f.ei.maxInsurable, f.quebec.qpipMaxInsurable] := by decide

end TaxLean.T4
