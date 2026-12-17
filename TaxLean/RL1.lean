import TaxLean.T4
import TaxLean.Rules.Employer
import TaxLean.Rules.WorkersComp

/-!
# The RL-1 slip and the employer's RL-1 summary

From Revenu Québec's guides for 2024 to 2026, RL-1.G-V (the slip) and RLZ-1.S.G-V (the summary), and its
forms RLZ-1.S-V and LE-39.0.2-V.

The slip has the pays in Quebec of one employee:

* Box A is employment income for Quebec, and boxes J, K, L, P, V and W the taxable benefits in
  it. Commissions (M) and tips (S and T) are in it too.
* Box G is pensionable earnings, up to the first QPP maximum, or the second if box B.B has an
  amount. What was paid outside Quebec before a pay uses the maximum first.
* Box I is QPIP insurable earnings, up to the maximum.
* Box O is other income. With more than one kind its code is RZ, and each has a code RZ-.
* For an employee who worked outside Quebec too, codes B-1, B-2 and G-2 have the CPP, the CPP2
  and the pensionable earnings on those T4 slips.

The guide says to leave box B.B blank if the employee did not reach the maximum in box B.A. We
show what was withheld.
-/

namespace TaxLean.RL1

open T4 (sum filled)

/-- One pay, with what Quebec needs. The lists have amounts by box, kind or code. -/
structure Pay extends T4.Pay where
  /-- Income for box A. -/
  income' : Int := income
  /-- Quebec income tax. -/
  quebecTax : Int := 0
  boxes : List (String × Int) := []
  otherIncome : List (String × Int) := []
  quebecCodes : List (String × Int) := []

/-- Boxes that have their own amount in a pay. -/
def boxNames : List String := ["J", "K", "L", "M", "P", "Q", "R", "S", "T", "V", "W"]

/-- Taxable benefits, which are part of box A. -/
def benefits : List String := ["J", "K", "L", "P", "V", "W"]

/-- Kinds of income in box O. CE is for payments to a corporation. -/
def kinds : List String :=
  ["CA", "CB", "CC", "CD", "RA", "RB", "RC", "RD", "RG", "RH", "RI", "RJ", "RK", "RL", "RM", "RN",
   "RO", "RP", "RQ", "RR", "RS", "RT", "RU", "RV", "RX"]

/-- Codes with an amount. B-1, B-2, G-2 and the RZ- codes are worked out here. -/
def codeNames : List String :=
  ["A-1", "A-2", "A-3", "A-4", "A-5", "A-7", "A-9", "A-10", "A-11", "A-12", "A-13", "D-1", "D-2", "D-3",
   "G-1", "G-3", "K-1", "L-2", "L-3", "L-4", "L-7", "L-8", "L-9", "L-10", "O-2", "O-3", "O-4", "R-1", "V-1",
   "201", "211", "235"]

def amount (xs : List (String × Int)) (k : String) : Int := ((xs.filter (·.1 == k)).map (·.2)).sum

/-- The total of each name over the pays, without those that are 0. -/
def totals (names : List String) (f : Pay → List (String × Int)) (pays : List Pay) : List (String × Int) :=
  names.filterMap fun k => (filled (pays.map fun x => amount (f x) k).sum).map (k, ·)

structure Slip where
  A : Option Int
  BA : Option Int
  BB : Option Int
  C : Option Int
  D : Option Int
  E : Option Int
  F : Option Int
  G : Int
  H : Option Int
  I : Int
  N : Option Int
  O : Option Int
  codeO : Option String
  /-- Boxes J to W. -/
  boxes : List (String × Int)
  codes : List (String × Int)

/-- Box G: the part of pensionable earnings that is under `top`, for the pays in Quebec. -/
def boxG (e : Edition) (top : Int) (pays : List Pay) : Int :=
  sum (·.PI) ((T4.limit e.ei.maxInsurable top 0 0 (pays.map (·.toPay))).filter (decide <| ·.place = .quebec))

def slip (e : Edition) (pays : List Pay) : Slip :=
  let here := pays.filter (decide <| ·.place = .quebec)
  let s (f : Pay → Int) := (here.map f).sum
  let away := (T4.limit e.ei.maxInsurable e.cpp.yampe 0 0 (pays.map (·.toPay))).filter (decide <| ·.place ≠ .quebec)
  let kinds := totals kinds (·.otherIncome) here
  let one (k : String) (x : Int) : List (String × Int) := if x = 0 then [] else [(k, x)]
  { A := filled (s (·.income')), BA := filled (s (·.C)), BB := filled (s (·.C2)), C := filled (s (·.EI))
    D := filled (s (·.RPP)), E := filled (s (·.quebecTax)), F := filled (s (·.dues))
    G := boxG e (if s (·.C2) = 0 then e.cpp.ympe else e.cpp.yampe) pays
    H := filled (s (·.QPIP)), I := min e.quebec.qpipMaxInsurable (s (·.IP)), N := filled (s (·.donations))
    O := filled (kinds.map (·.2)).sum
    codeO := match kinds with | [] => none | [(k, _)] => some k | _ => some "RZ"
    boxes := totals boxNames (·.boxes) here
    codes := totals codeNames (·.quebecCodes) here
      ++ one "B-1" (sum (·.C) away) ++ one "B-2" (sum (·.C2) away) ++ one "G-2" (sum (·.PI) away)
      ++ (if kinds.length ≤ 1 then [] else kinds.map fun (k, x) => ("RZ-" ++ k, x)) }

/-- What is wrong with the amounts given for a slip, if anything. -/
def problem (s : Slip) : Option String :=
  let box := amount s.boxes
  let code := amount s.codes
  let kind k := if s.codeO = some k then s.O.getD 0 else code ("RZ-" ++ k)
  let a := s.A.getD 0
  let inA := (benefits.map box).sum
  if box "R" < code "R-1" ∨ code "R-1" + kind "RJ" + kind "RN" < box "R" then
    some "box R is code R-1 with any retiring allowance (RJ) and wage loss benefits (RN) on a reserve"
  else if a + code "R-1" < inA + box "M" + box "S" + box "T" then
    some "boxes J, K, L, M, P, S, T, V and W are part of box A, so QI must include them"
  else if a < code "A-1" + code "A-2" then some "codes A-1 and A-2 are part of box A"
  else if s.D.getD 0 < code "D-1" + code "D-2" + code "D-3" then
    some "codes D-1 to D-3 are part of box D, so RPP must include them"
  else if code "211" ≠ 0 ∧ (code "211" ≠ a ∨ a ≠ inA) then
    some "code 211 is for a slip with only benefits in box A, and is the same amount"
  else none

/-- The slip for a year of pays, or nothing if none was in Quebec. -/
def calculate (year : Nat) (pays : List Pay) : Except String (Option Slip) := do
  let some e := editions.find? (·.effective.year == year) | throw s!"no edition for {year}"
  if pays.all (decide <| ·.place ≠ .quebec) then return none
  let s := slip e pays
  if let some m := problem s then throw m
  return some s

/-- What is wrong with a pay in Quebec to a worker who is not an employee, if anything. -/
def workProblem (work : Nat) (x : Pay) : Option String :=
  if x.quebecTax = 0 ∧ x.otherIncome.isEmpty then none
  else if work = 11 then some "the RL-1 guide doesn't say how to report work 11"
  else if x.otherIncome.any (fun o => o.1 != "RD" && o.1 != "RM") then some "with work 12, 13 or 17, O has only RD and RM"
  else if (x.otherIncome.map (·.2)).sum = 0 then some "with Quebec tax, give the income in O"
  else none

/-- The slip for a worker who is not an employee. There is one if fees had Quebec tax withheld (RD)
or there were commissions (RM). QPIP earnings are on it only if there was a premium. -/
def worker (year work : Nat) (pays : List Pay) : Except String (Option Slip) := do
  let here := pays.filter (decide <| ·.place = .quebec)
  if let some m := here.findSome? (workProblem work) then throw m
  if here.all (·.otherIncome.isEmpty) then return none
  calculate year (pays.map fun x => if x.QPIP = 0 then { x with IP := 0 } else x)

/-! ## The summary -/

/-- One employer's year. Amounts are in cents. -/
structure Employer where
  year : Nat
  /-- Totals of boxes A, B.A, B.B, H, I and E of the RL-1 slips. -/
  A : Int
  BA : Int := 0
  BB : Int := 0
  H : Int := 0
  I : Int := 0
  E : Int := 0
  /-- Quebec tax on RL-25 slips, and on RL-2 and RL-32 slips. -/
  tax25 : Int := 0
  tax2 : Int := 0
  /-- Amounts reported during the year: lines 44, 45, 46 and 56. -/
  paidQPP : Int := 0
  paidQPIP : Int := 0
  paidTax : Int := 0
  paidHSF : Int := 0
  /-- Line 50.1, and lines 51 and 71 if they are not the total of box A. -/
  payroll : Int
  fundPay : Int := A
  trainingPay : Int := A
  sector : TaxLean.Employer.Sector := .general
  relief : TaxLean.Employer.Relief := .none
  /-- Line 52 with code 06: pay for a large investment project. -/
  project : Int := 0
  /-- Line 61, and what was already paid on it. -/
  labour : Int
  /-- Whether line 60.1 has a code. -/
  lower : Bool := false
  paidLabour : Int := 0
  /-- Eligible training expenditures this year, and carried from earlier years. -/
  training : Int := 0
  carried : Int := 0
  /-- Whether the employer has a training initiative quality certificate. -/
  certificate : Bool := false

/-- The lines of the summary. -/
structure Summary where
  line21 : Int
  line22 : Int
  line23 : Int
  line24 : Int
  line25 : Int
  line28 : Int
  line29 : Int
  line30 : Int
  line35 : Int
  line36 : Int
  line37 : Int
  line38 : Int
  line47 : Int
  line48 : Int
  line51 : Int
  line52 : Int
  code52 : Option String
  line53 : Int
  /-- In hundredths of a percent. -/
  line54 : Int
  /-- The contribution to the health services fund. -/
  line55 : Int
  line57 : Int
  line63 : Int
  line65 : Int
  line71 : Option Int
  line73 : Option Int
  line74 : Option Int
  line75 : Int
  /-- Training expenditures for later years: line 79.5 of the work chart. -/
  carry : Option Int
  line80 : Int

/-- The years whose guides we have. -/
def summaryYears : List Nat := [2024, 2025, 2026]

/-- The most that counts for one employee for labour standards (line 29 of form LE-39.0.2-V).
We don't have the form for 2024. Its maximum is the one for workers' compensation, as in every other year. -/
def labourMax : Nat → Option Int
  | 2024 => some 9400000
  | 2025 => some 9800000
  | 2026 => some 10300000
  | 2027 => some 10600000
  | _ => none

/-- Line 33 of the form: each employee's pay, up to the maximum. -/
def labourPay (top : Int) (pays : List Int) : Int := (pays.map (min · top)).sum

/-- The form's own steps: the total, less what the employees over the maximum have above it. -/
def labourForm (top : Int) (pays : List Int) : Int :=
  let over := pays.filter (top < ·)
  pays.sum - (over.sum - top * over.length)

/-- The contribution related to labour standards: 0.06%, or 0.05% in 2024 for public employers and
daycare centres (line 60.1). -/
def labourStandards (lower : Bool) (x : Int) : Int := roundDiv ((if lower then 5 else 6) * x) 10000

/-- The payroll above which an employer must spend on training or pay. -/
def trainingThreshold : Int := 200000000

/-- Lines 71, 73 and 74, and what is left for later years. -/
structure Training where
  payroll : Int
  required : Int
  used : Int
  left : Int

def training (payroll spent carried : Int) : Training :=
  let required := roundDiv payroll 100
  let used := min required (spent + carried)
  { payroll, required, used, left := spent + carried - used }

/-- Line 52: pay that has no contribution. -/
def exemptPay (x : TaxLean.Employer.Relief) (project pay : Int) : Int :=
  match x with
  | .none => project
  | .half => roundDiv pay 2
  | .full => pay

def summary (x : Employer) : Except String Summary := do
  if !summaryYears.contains x.year then throw "the RL-1 summary is for 2024 to 2026 only"
  if x.lower ∧ x.year ≠ 2024 then throw "labourType is for 2024 only"
  let some e := editions.find? (·.effective.year == x.year) | throw s!"no edition for {x.year}"
  if x.relief ≠ .none ∧ !TaxLean.Employer.reliefYears.contains x.year then
    throw "HSFEXEMPT is for 2026 and 2027 only"
  if x.relief ≠ .none ∧ x.project ≠ 0 then
    throw "for both HSFEXEMPT and project, the guide says to contact Revenu Québec"
  if x.fundPay < x.project then throw "project is part of HSFPAY"
  let line29 := roundDiv (e.quebec.qpipEmployerRate * x.I) 100000
  let line25 := 2 * x.BA + 2 * x.BB
  let line30 := x.H + line29
  let line35 := x.E + x.tax25
  let line37 := line35 + x.tax2
  let line38 := line25 + line30 + line37
  let line47 := x.paidQPP + x.paidQPIP + x.paidTax
  let line52 := exemptPay x.relief x.project x.fundPay
  let rate := TaxLean.Employer.hsfRateGuide e x.sector x.payroll
  let line55 := roundDiv (rate * (x.fundPay - line52)) 10000
  let line63 := labourStandards x.lower x.labour
  let t := if x.certificate ∨ x.trainingPay ≤ trainingThreshold then none
    else some (training x.trainingPay x.training x.carried)
  let line75 := (t.map fun t => t.required - t.used).getD 0
  -- An employer under the threshold can use this year's expenditures next year, but not older ones.
  let carry := if x.certificate then none else some ((t.map (·.left)).getD x.training)
  return {
    line21 := x.BA, line22 := x.BA, line23 := x.BB, line24 := x.BB, line25, line28 := x.H, line29, line30
    line35, line36 := x.tax2, line37, line38, line47, line48 := line38 - line47, line51 := x.fundPay, line52
    code52 := match x.relief with
      | .full => some "01" | .half => some "02" | .none => if x.project = 0 then none else some "06"
    line53 := x.fundPay - line52, line54 := rate, line55, line57 := line55 - x.paidHSF, line63
    line65 := line63 - x.paidLabour
    line71 := t.map (·.payroll), line73 := t.map (·.required), line74 := t.map (·.used), line75, carry
    line80 := line38 - line47 + (line55 - x.paidHSF) + (line63 - x.paidLabour) + line75 }

/-! ## Theorems -/

theorem limit_pensionable (topE topP : Int) (q : T4.Pay → Bool) (pays : List T4.Pay) (e p : Int) :
    0 ≤ sum (·.PI) ((T4.limit topE topP e p pays).filter q) ∧
      sum (·.PI) ((T4.limit topE topP e p pays).filter q) ≤ max 0 (topP - p) := by
  induction pays generalizing e p with
  | nil => simp [T4.limit, sum]; omega
  | cons x rest ih =>
    have h := ih (e + T4.room topE e x.IE) (p + T4.room topP p x.PI)
    have hr : 0 ≤ T4.room topP p x.PI ∧ T4.room topP p x.PI ≤ max 0 (topP - p) := by unfold T4.room; omega
    simp only [T4.limit, List.filter_cons]
    split
    · simp only [sum, List.map_cons, List.sum_cons] at h ⊢
      omega
    · omega

/-- Box G is never over its maximum. -/
theorem boxG_max (e : Edition) (top : Int) (h : 0 ≤ top) (pays : List Pay) :
    0 ≤ boxG e top pays ∧ boxG e top pays ≤ top := by
  have := limit_pensionable e.ei.maxInsurable top (decide <| ·.place = .quebec) (pays.map (·.toPay)) 0 0
  unfold boxG
  omega

/-- Training expenditures are used or left for later, and none is used twice. The employer pays the rest
of the 1%. -/
theorem training_total (payroll spent carried : Int) (h : 0 ≤ spent + carried) (hp : 0 ≤ payroll) :
    let t := training payroll spent carried
    t.used + t.left = spent + carried ∧ 0 ≤ t.left ∧ 0 ≤ t.used ∧ t.used ≤ t.required := by
  simp only [training]
  have : 0 ≤ roundDiv payroll 100 := by unfold roundDiv; omega
  omega

/-- Line 33 is the same by the form's steps. -/
theorem labour_form (top : Int) (pays : List Int) : labourForm top pays = labourPay top pays := by
  induction pays with
  | nil => simp [labourForm, labourPay]
  | cons x rest ih =>
    simp only [labourForm, labourPay, List.map_cons, List.sum_cons, List.filter_cons] at ih ⊢
    by_cases h : top < x
    · simp only [h, decide_true, ite_true, List.sum_cons, List.length_cons, Int.natCast_add, Int.mul_add]
      omega
    · simp only [h, decide_false, Bool.false_eq_true, ite_false]
      omega

/-- The labour standards maximum is the one for workers' compensation. -/
example : [2024, 2025, 2026, 2027].all (fun y => labourMax y == WorkersComp.maximum y none) = true := by decide

/-- The guides' example of the training contribution: $2,000. -/
example : let t := training 250000000 2000000 300000
    (t.required - t.used, t.left) = (200000, 0) := by decide

/-- The slip and the summary don't depend on which edition of a year is used. -/
theorem one_per_year : ∀ e ∈ editions, ∀ f ∈ editions, e.effective.year ≠ f.effective.year ∨
    ([e.cpp.ympe, e.cpp.yampe, e.quebec.qpipMaxInsurable, e.quebec.qpipEmployerRate, e.quebec.hsf.upper,
      e.quebec.hsf.base, e.quebec.hsf.slope, e.quebec.hsf.primaryBase, e.quebec.hsf.primarySlope, e.quebec.hsf.publicRate] =
     [f.cpp.ympe, f.cpp.yampe, f.quebec.qpipMaxInsurable, f.quebec.qpipEmployerRate, f.quebec.hsf.upper,
      f.quebec.hsf.base, f.quebec.hsf.slope, f.quebec.hsf.primaryBase, f.quebec.hsf.primarySlope, f.quebec.hsf.publicRate]) := by
  decide

end TaxLean.RL1
