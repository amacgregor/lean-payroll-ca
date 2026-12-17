import TaxLean.Payroll
import TaxLean.Pension
import TaxLean.Pier
import TaxLean.SelfEmployed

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

* Box 28 marks CPP or QPP, EI and QPIP exempt if no pay was subject to it.
* Box 29 is the employment code (`SelfEmployed.lean`), and box 45 the dental
  benefits offered on December 31. They are given, and are on every slip.
* Box 52 is the pension adjustment (`Pension.lean`), divided between the slips by income.
* The codes under "Other information" have their own limits: see `codeProblem`.

Then it makes CRA's yearly check (`Pier.lean`). The check for Quebec is for EI only.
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
  /-- Whether there were pensionable, EI insurable and QPIP insurable earnings. The maximums
  do not change these. -/
  pensionable : Bool := decide (0 < PI)
  insurable : Bool := decide (0 < IE)
  eligible : Bool := decide (0 < IP)
  /-- Amounts for "Other information", by code. -/
  codes : List (Nat × Int) := []

/-- The amount for one code. -/
def Pay.code (x : Pay) (c : Nat) : Int := ((x.codes.filter (·.1 == c)).map (·.2)).sum

/-! ## Codes under "Other information" -/

/-- Amounts that are in box 14 too. -/
def inBox14 : List Nat := [30, 32, 34, 36, 38, 40, 42, 43, 90]

/-- Amounts that are not in box 14, or in box 20 (74, 75, 94) or 44 (95). -/
def apart : List Nat := [31, 33, 39, 41, 66, 67, 69, 71, 74, 75, 77, 85, 86, 87, 91, 92, 94, 95]

/-- Every code that a slip can have here. 96 is in box 14, in code 71, or in both. -/
def codes : List Nat := inBox14 ++ apart ++ [96] ++ SelfEmployed.all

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
  /-- The marks in box 28: CPP or QPP, EI, and QPIP. -/
  exempt : List String := []
  box52 : Option Int := none
  other : List (Nat × Int) := []
  box29 : Option Nat := none
  /-- Box 10 for code 16: US or ZZ. -/
  abroad : Option String := none
  box45 : Option Nat := none

def filled (x : Int) : Option Int := if x = 0 then none else some x

/-- What is wrong with the codes on a slip, if anything. `box14`, `box20` are its amounts. -/
def codeProblem (year : Nat) (place : Place) (box14 box20 : Int) (c : Nat → Int) : Option String :=
  if let some k := inBox14.find? (fun k => decide (box14 < c k)) then
    some s!"code {k} is part of box 14, so I must include it"
  else if box14 + c 71 < c 96 then some "code 96 is part of box 14 or code 71"
  else if c 32 < c 33 then some "code 33 is part of code 32"
  else if c 38 < c 39 + c 41 then some "codes 39 and 41 are part of code 38"
  else if c 90 < c 91 + c 92 then some "codes 91 and 92 are part of code 90"
  else if box20 < c 74 + c 75 then some "codes 74 and 75 are part of box 20, so RPP must include them"
  else if 100000 < c 87 then some "code 87 is at most $1,000"
  else if c 90 ≠ 0 ∧ year ≠ 2024 ∧ year ≠ 2025 then some "codes 90 to 92 are for 2024 and 2025 only"
  else if c 96 ≠ 0 ∧ (year < 2026 ∨ 2030 < year) then some "code 96 is for 2026 to 2030 only"
  else if c 96 ≠ 0 ∧ (place = .other .BC ∨ place = .other .NL ∨ place = .other .NT) then
    some "code 96 is not for British Columbia, Newfoundland and Labrador or the Northwest Territories"
  else none

/-- Box 28. `kept` is whether the employee filed form CPT30, or has work in types C to O of
form CPT20: then CPP is not marked. Nor is it for a slip with only retiring allowances. With a code in
box 29 it is marked unless there is CPP. -/
def marks (kept : Bool) (work : Option Nat) (g : Group) : List String :=
  let none' (f : Pay → Bool) := g.pays.all (fun x => !f x)
  let onlyRetiring := g.pays.all fun x => decide (x.income = 0) && x.codes.all fun k => [66, 67, 69].contains k.1
  (if none' (·.pensionable) ∧ sum (·.C) g.pays = 0 ∧ sum (·.C2) g.pays = 0 ∧ (work.isSome ∨ (!kept ∧ !onlyRetiring)) then ["CPP"] else [])
  ++ (if none' (·.insurable) ∧ sum (·.EI) g.pays = 0 then ["EI"] else [])
  ++ (if g.place = .quebec ∧ none' (·.eligible) ∧ sum (·.QPIP) g.pays = 0 then ["QPIP"] else [])

def slip (e : Edition) (kept : Bool) (work dental : Option Nat) (g : Group) : Slip :=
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
    box56 := inQuebec (if ip ≠ 0 ∧ (ip = s (·.income) ∨ e.quebec.qpipMaxInsurable < ip) then none else some ip)
    exempt := marks kept work g, box29 := work, box45 := dental
    other := (codes.mergeSort).filterMap fun c => (filled (s (·.code c))).map (c, ·) }

structure Year where
  year : Nat
  /-- Pay periods in the year, and pensionable months. -/
  P : Int
  PM : Int := 12
  /-- The employer's EI multiple, in parts per 10,000. -/
  ER : Int := 14000
  pays : List Pay
  kept : Bool := false
  /-- Pension plans, and whether the employee died in the year: then there is no pension
  adjustment. -/
  plans : List Pension.Plan := []
  died : Bool := false
  /-- Boxes 29 and 45. -/
  work : Option Nat := none
  dental : Option Nat := none
  abroad : Option String := none

/-- What is wrong with a pay for the code in box 29, if anything. -/
def workProblem (work : Option Nat) (x : Pay) : Option String :=
  match work with
  | none => (x.codes.find? fun c => SelfEmployed.all.contains c.1).map fun c => s!"code {c.1} is for self-employed workers"
  | some w =>
    if let some c := x.codes.find? fun c => SelfEmployed.all.contains c.1 && !(SelfEmployed.codesFor w).contains c.1 then
      some s!"code {c.1} is not for work {w}"
    else if SelfEmployed.notEmployees.contains w ∧ x.income ≠ 0 then some "with work, box 14 is blank: give the income in codes, and I as 0"
    else if [12, 13, 17].contains w ∧ (x.PI ≠ 0 ∨ x.C ≠ 0 ∨ x.C2 ≠ 0) then some "CPP is not withheld for work 12, 13 or 17"
    else none

/-- The part of the pays outside Quebec that is above `top`, when `p` was paid before them. -/
def above (top : Int) : Int → List Pay → Int
  | _, [] => 0
  | p, x :: rest =>
    (if x.place = .quebec then 0 else p + x.PI - min (p + x.PI) (max p top)) + above top (p + x.PI) rest

/-- The check of CPP outside Quebec, for an employee who worked in Quebec too. -/
def bothCpp (e : Edition) (y : Year) (pays inside outside : List Pay) (n : Int) : Pier.Line × Pier.Line :=
  (Pier.line (Pier.cppWith e y.PM (Pier.exemption e y.P n) (sum (·.PI) outside) (sum (·.C) inside)) (sum (·.C) outside),
    Pier.line (Pier.cpp2With e y.PM (above (Deduction.prorate e.cpp.ympe y.PM) 0 pays) (sum (·.C2) inside)) (sum (·.C2) outside))

/-- The slips, and CRA's check of them. -/
def calculate (y : Year) : Except String (List Slip × Pier.Output) := do
  let some e := editions.find? (·.effective.year == y.year) | throw s!"no edition for {y.year}"
  if y.pays.isEmpty then throw "pays must not be empty"
  if let some m := y.pays.findSome? (workProblem y.work) then throw m
  let pays := limit e.ei.maxInsurable e.cpp.yampe 0 0 y.pays
  let (inside, outside) := pays.partition (fun x => decide (x.place = .quebec))
  let count (xs : List Pay) : Int := (xs.filter fun x => decide (0 < x.PI) && !x.alone).length
  let check (quebec : Bool) (xs : List Pay) := Pier.check {
    year := y.year, quebec, PM := y.PM, P := y.P, ER := y.ER
    n := count xs
    box16 := sum (·.C) xs, box16A := sum (·.C2) xs, box18 := sum (·.EI) xs
    box24 := sum (·.IE) xs, box26 := sum (·.PI) xs }
  let a ← check false outside
  -- The check for Quebec is for EI only.
  let b ← check true (inside.map ({ · with PI := 0 }))
  let ei : Pier.Line := { required := a.ei.required + b.ei.required
                          short := a.ei.short + b.ei.short, over := a.ei.over + b.ei.over }
  let eiOwed (l : Pier.Line) := l.short + roundDiv (y.ER * l.short) 10000
  let cpp := if inside.isEmpty then a.cpp else if outside.isEmpty then none
    else some (bothCpp e y pays inside outside (count outside))
  let cppOwed := (cpp.map fun (c, c2) => 2 * (c.short + c2.short)).getD 0
  let out : Pier.Output := { cpp, ei, owed := cppOwed + eiOwed a.ei + eiOwed b.ei }
  let slips := (groups pays).map (slip e y.kept y.work y.dental)
  for s in slips do
    let c k := ((s.other.filter (·.1 == k)).map (·.2)).sum
    if let some m := codeProblem y.year s.box10 (s.box14.getD 0) (s.box20.getD 0) c then throw m
  let some limit := Pension.benefitLimit y.year | throw s!"no pension limit for {y.year}"
  let offsets : Int := (y.plans.map fun | .definedBenefit _ o => o | _ => (0 : Int)).sum
  if 60000 < offsets then throw "the offsets of the plans add up to more than $600"
  let pa := if y.died then 0 else Pension.adjustment limit y.plans
  let weights := slips.map fun s => s.box14.getD 0
  let parts := if weights.sum = 0 then pa :: weights.tail else Pension.shares pa weights.sum 0 weights
  pure ((slips.zip parts).map (fun (s, p) => { s with box52 := filled p, abroad := y.abroad }), out)

/-! ## The T4 Summary -/

/-- The totals of one payroll account's slips, and what was sent to CRA for the year. -/
structure Account where
  box16 : Int := 0
  box16A : Int := 0
  box18 : Int := 0
  box22 : Int := 0
  paid : Int := 0
  ER : Int := 14000

/-- The lines that are worked out. QPP is not in them. -/
structure Summary where
  line27 : Int
  line27A : Int
  line19 : Int
  line80 : Int
  /-- The overpayment, or the balance due. -/
  line84 : Option Int
  line86 : Option Int

def summary (x : Account) : Summary :=
  let line19 := roundDiv (x.ER * x.box18) 10000
  let line80 := 2 * x.box16 + 2 * x.box16A + x.box18 + line19 + x.box22
  { line27 := x.box16, line27A := x.box16A, line19, line80
    line84 := if line80 < x.paid then some (x.paid - line80) else none
    line86 := if x.paid < line80 then some (line80 - x.paid) else none }

/-! ## Theorems -/

/-- What was paid, with the balance or less the overpayment, is line 80. There is never both. -/
theorem summary_balance (x : Account) :
    x.paid + (summary x).line86.getD 0 - (summary x).line84.getD 0 = (summary x).line80 ∧
      ((summary x).line84 = none ∨ (summary x).line86 = none) := by
  simp only [summary]
  split <;> split <;> simp <;> omega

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

/-- With no pay in Quebec, what is above the maximum doesn't depend on how the pays are split. -/
theorem above_total (top : Int) (pays : List Pay) (hq : ∀ x ∈ pays, x.place ≠ .quebec)
    (h0 : ∀ x ∈ pays, 0 ≤ x.PI) (p : Int) : above top p pays = max 0 (p + sum (·.PI) pays - max p top) := by
  induction pays generalizing p with
  | nil => simp [above, sum]; omega
  | cons x rest ih =>
    have hx := h0 x (by simp)
    have hs : 0 ≤ sum (·.PI) rest := by
      have : ∀ l : List Pay, (∀ x ∈ l, 0 ≤ x.PI) → 0 ≤ sum (·.PI) l := by
        intro l
        induction l with
        | nil => intro _; simp [sum]
        | cons a t iht =>
          intro h
          have h1 := h a (by simp)
          have h2 := iht (fun x hx => h x (by simp [hx]))
          simp only [sum, List.map_cons, List.sum_cons] at h2 ⊢
          omega
      exact this rest (fun x hx => h0 x (by simp [hx]))
    have hi := ih (fun x hx => hq x (by simp [hx])) (fun x hx => h0 x (by simp [hx])) (p + x.PI)
    simp only [above, hi, hq x (by simp), ite_false]
    simp only [sum, List.map_cons, List.sum_cons] at hs ⊢
    omega

/-- Both editions of a year have the same maximums. -/
theorem one_per_year : ∀ e ∈ editions, ∀ f ∈ editions, e.effective.year ≠ f.effective.year ∨
    [e.cpp.yampe, e.ei.maxInsurable, e.quebec.qpipMaxInsurable] =
    [f.cpp.yampe, f.ei.maxInsurable, f.quebec.qpipMaxInsurable] := by decide

end TaxLean.T4
