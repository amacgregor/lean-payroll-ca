import TaxLean.Editions
import TaxLean.Rules.Quebec

/-!
# CRA's yearly check of CPP and EI (PIER)

The Pensionable and Insurable Earnings Review compares the CPP and EI on each T4 slip
with what the earnings on it require. The rules are from the verification steps on CRA's
payroll pages, which replaced its guide T4001:

* CPP: box 26 less the basic exemption for one pay times the number of pays with
  pensionable earnings, times the rate. For every pay of the year, or more, the exemption
  is the year's (T4001, chapter 4).
* CPP2: the part of box 26 above the maximum pensionable earnings, times its rate.
* EI: box 24 times the rate.

Each is at most the year's maximum. With fewer than 12 pensionable months, for example for
an employee who turned 18 or 70, the CPP maximums are multiplied by months / 12. Being
hired during the year does not change the months. CRA's page does not reduce the range of
CPP2 earnings in its verification steps. We do, as T4127 and the same page's other steps do.

The employer owes both shares of a shortfall. For EI its share is 1.4 times the
employee's, or less with a reduced rate.

Quebec's slips are checked for EI only here. QPP goes to Revenu Québec.
-/

namespace TaxLean.Pier

open Deduction

/-- The basic exemption for `n` pays, in a year of `P`. -/
def exemption (e : Edition) (P n : Int) : Int :=
  if P ≤ n then e.cpp.exemption else n * cppExemption e P

/-- CPP that the pensionable earnings in box 26 require. `pm` is pensionable months, and
`ex` the exemption. -/
def cpp (e : Edition) (pm ex box26 : Int) : Int :=
  min (prorate e.cpp.maxTotal pm)
    (max 0 (roundDiv (e.cpp.rate * (box26 - ex)) 10000))

/-- CPP2 that they require. -/
def cpp2 (e : Edition) (pm box26 : Int) : Int :=
  min (prorate e.cpp.max2 pm) (max 0 (roundDiv (e.cpp.rate2 * (box26 - prorate e.cpp.ympe pm)) 10000))

/-- EI that the insurable earnings in box 24 require. -/
def ei (e : Edition) (box24 : Int) : Int :=
  min e.ei.maxPremium (max 0 (roundDiv (e.ei.rate * box24) 10000))

/-! ## For an employee who worked in Quebec too

The Canada Pension Plan, s. 8(1) and (1.1), takes the rate on the lesser of two amounts: the
pay outside Quebec less the exemptions prescribed for its pay periods, and the year's maximum
less the pay that QPP was paid on. The Regulations, s. 6.1, find that pay by dividing the QPP by
its rate. The order of the moves does not matter.

For CPP2 we follow T4127 and the Regulations, s. 5.1 and 6(3), which count all the pay of the
year, in order. -/

/-- CPP required outside Quebec, with `dq` of QPP in the year. -/
def cppWith (e : Edition) (pm ex box26 dq : Int) : Int :=
  min (max 0 (lessOther e (prorate e.cpp.maxTotal pm) dq))
    (max 0 (roundDiv (e.cpp.rate * (box26 - ex)) 10000))

/-- CPP2 required outside Quebec. `above` is the pay there above the maximum pensionable
earnings, and `d2q` the QPP2 in the year. -/
def cpp2With (e : Edition) (pm above d2q : Int) : Int :=
  min (max 0 (prorate e.cpp.max2 pm - d2q)) (max 0 (roundDiv (e.cpp.rate2 * above) 10000))

/-- With nothing paid in Quebec, it is the usual check. -/
theorem with_nothing (e : Edition) (pm ex box26 : Int) (h1 : 0 ≤ prorate e.cpp.maxTotal pm)
    (h2 : 0 ≤ prorate e.cpp.max2 pm) :
    cppWith e pm ex box26 0 = cpp e pm ex box26 ∧
      cpp2With e pm (box26 - prorate e.cpp.ympe pm) 0 = cpp2 e pm box26 := by
  have hl : lessOther e (prorate e.cpp.maxTotal pm) 0 = prorate e.cpp.maxTotal pm := by simp [lessOther]
  simp only [cppWith, cpp2With, cpp, cpp2, hl, Int.sub_zero]
  omega

/-- A T4 slip. Money is in cents. -/
structure Slip where
  year : Nat
  /-- Whether the slip is for Quebec. -/
  quebec : Bool := false
  /-- Pensionable months. -/
  PM : Int := 12
  /-- Pay periods in the year, and the pays with pensionable earnings. 1 and 1 is the whole
  year. -/
  P : Int := 1
  n : Int := 1
  box16 : Int := 0
  box16A : Int := 0
  box18 : Int := 0
  box24 : Int := 0
  box26 : Int := 0
  /-- The employer's EI multiple, in parts per 10,000. -/
  ER : Int := 14000

/-- One contribution: what is required, and how far the slip is below or above it. -/
structure Line where
  required : Int
  short : Int
  over : Int
  deriving DecidableEq, Repr

def line (required reported : Int) : Line :=
  { required, short := max 0 (required - reported), over := max 0 (reported - required) }

structure Output where
  /-- CPP and CPP2, outside Quebec. -/
  cpp : Option (Line × Line)
  ei : Line
  /-- What the employer owes: both shares of every shortfall. -/
  owed : Int
  deriving DecidableEq, Repr

def check (s : Slip) : Except String Output := do
  let some e := editions.find? (·.effective.year == s.year) | throw s!"no edition for {s.year}"
  if s.PM < 0 ∨ 12 < s.PM then throw "PM must be from 0 to 12"
  if s.PM = 0 ∧ s.box26 ≠ 0 then throw "with PM of 0, box26 must be 0"
  if s.P ≤ 0 then throw "P must be positive"
  let e := if s.quebec then e.forQuebec else e
  let c := line (cpp e s.PM (exemption e s.P s.n) s.box26) s.box16
  let c2 := line (cpp2 e s.PM s.box26) s.box16A
  let i := line (ei e s.box24) s.box18
  let pension := if s.quebec then 0 else 2 * (c.short + c2.short)
  pure { cpp := if s.quebec then none else some (c, c2), ei := i
         owed := pension + i.short + roundDiv (s.ER * i.short) 10000 }

/-- Both editions of a year give the same result. -/
theorem one_per_year : ∀ e ∈ editions, ∀ f ∈ editions, e.effective.year ≠ f.effective.year ∨
    [e.cpp.ympe, e.cpp.exemption, e.cpp.rate, e.cpp.maxTotal, e.cpp.rate2, e.cpp.max2,
      e.ei.rate, e.ei.maxPremium, e.quebec.eiRate, e.quebec.eiMaxPremium] =
    [f.cpp.ympe, f.cpp.exemption, f.cpp.rate, f.cpp.maxTotal, f.cpp.rate2, f.cpp.max2,
      f.ei.rate, f.ei.maxPremium, f.quebec.eiRate, f.quebec.eiMaxPremium] := by decide

/-! ## T4001's examples for 2025

The guide deducts pay by pay, so its box 16 can differ from the yearly amount. The first
and third are one cent short. -/

/-- Turned 18 in June: 6 months, 13 pays. -/
example : (check { year := 2025, PM := 6, P := 26, n := 13, box16 := 66937, box26 := 1300000 }).toOption.bind (·.cpp) =
    some (⟨66938, 1, 0⟩, ⟨0, 0, 0⟩) := by decide

/-- Turned 70 in February: at the maximum for 2 months, with CPP2. -/
example : (check { year := 2025, PM := 2, P := 52, n := 9, box16 := 67235, box16A := 3005, box26 := 1263465 }).toOption.bind (·.cpp) =
    some (⟨67235, 0, 0⟩, ⟨3005, 0, 0⟩) := by decide

/-- Stopped paying CPP in July: 7 months, 15 pays. -/
example : (check { year := 2025, PM := 7, P := 26, n := 15, box16 := 77235, box26 := 1500000 }).toOption.bind (·.cpp) =
    some (⟨77236, 1, 0⟩, ⟨0, 0, 0⟩) := by decide

/-! ## The examples on CRA's pages for 2026 -/

/-- $35,000 in 15 pays, with the exemption for 27 pays a year. -/
example : cpp jan2026 12 (exemption jan2026 27 15) 3500000 = 196681 := by decide

/-- $35,000 over the whole year. -/
example : cpp jan2026 12 (exemption jan2026 12 12) 3500000 = 187425 := by decide

/-- $90,000: the maximum CPP2. -/
example : cpp2 jan2026 12 9000000 = 41600 := by decide

/-! ## How short can correct deductions be? -/

/-- Rounding takes off at most half a cent. -/
theorem roundDiv_ge (n : Int) : n - 5000 ≤ 10000 * roundDiv n 10000 := by unfold roundDiv; omega

theorem roundDiv_le (n : Int) : 10000 * roundDiv n 10000 ≤ n + 5000 := by unfold roundDiv; omega

/-- CPP after a list of pays is at the maximum, or within half a cent a pay of the
unrounded amount. -/
theorem cppYear_ge (e : Edition) (x : Input) (hq : e.cpp.minCent = false) (ha : x.adjPI = 0)
    (pays : List Int) (d : Int) (hd : d ≤ cppMaxTotal e x) :
    cppYear e x d pays = cppMaxTotal e x ∨
    10000 * d + (e.cpp.rate * pays.sum - pays.length * (e.cpp.rate * exemptionFor e x)) - 5000 * pays.length
      ≤ 10000 * cppYear e x d pays := by
  induction pays generalizing d with
  | nil => right; simp [cppYear]
  | cons i rest ih =>
    have hc : C e { x with I := i, D := d } =
        max 0 (min (cppMaxTotal e x - d) (roundDiv (e.cpp.rate * (i - exemptionFor e x)) 10000)) := by
      simp only [C, cppRegular, hq, ha, Int.add_zero]
      rfl
    have hr := roundDiv_ge (e.cpp.rate * (i - exemptionFor e x))
    unfold cppYear
    rw [hc]
    generalize roundDiv (e.cpp.rate * (i - exemptionFor e x)) 10000 = r at *
    by_cases hfull : cppMaxTotal e x - d ≤ r
    · left
      have : d + max 0 (min (cppMaxTotal e x - d) r) = cppMaxTotal e x := by omega
      rw [this]
      exact cppYear_fixed e x rest
    · rcases ih (d + max 0 (min (cppMaxTotal e x - d) r)) (by omega) with h | h
      · exact Or.inl h
      · right
        simp only [List.sum_cons, List.length_cons, Int.mul_add, Int.mul_sub, Int.natCast_add,
          Int.add_mul, Int.one_mul, Int.natCast_one, Int.mul_one] at *
        omega
where
  cppYear_fixed (e : Edition) (x : Input) (pays : List Int) :
      cppYear e x (cppMaxTotal e x) pays = cppMaxTotal e x := by
    induction pays with
    | nil => rfl
    | cons i rest ih =>
      have : cppMaxTotal e x + C e { x with I := i, D := cppMaxTotal e x } = cppMaxTotal e x := by
        have : C e { x with I := i, D := cppMaxTotal e x } =
          max 0 (min (cppMaxTotal e x - cppMaxTotal e x) (cppRegular e (i + x.adjPI - exemptionFor e x))) := rfl
        omega
      unfold cppYear
      rw [this, ih]

/-- The exemptions on up to `P` pays are not more than the one that the review uses. -/
theorem exemptions_fit (e : Edition) (x : Input) (hP : 0 < x.P) (hE : 0 ≤ e.cpp.exemption)
    (n : Nat) (hn : (n : Int) ≤ x.P) : n * exemptionFor e x ≤ exemption e x.P n := by
  have h0 : 0 ≤ e.cpp.exemption / x.P := Int.ediv_nonneg hE (by omega)
  have h1 : (n : Int) * (e.cpp.exemption / x.P) ≤ x.P * (e.cpp.exemption / x.P) :=
    Int.mul_le_mul_of_nonneg_right hn h0
  have h2 := Int.mul_ediv_self_le (x := e.cpp.exemption) (k := x.P) (by omega)
  have h3 : 0 ≤ (n : Int) * (e.cpp.exemption / x.P) := Int.mul_nonneg (by omega) h0
  unfold exemptionFor exemption cppExemption
  split <;> split <;> omega

/-- If CPP was right on every pay, and there were no more pays than `P`, the review finds a
shortfall of at most half a cent a pay and half a cent. This is so for an employee hired
during the year too. -/
theorem cpp_short (e : Edition) (x : Input) (hq : e.cpp.minCent = false) (ha : x.adjPI = 0) (ht : x.DT = 0)
    (hr : 0 ≤ e.cpp.rate) (hm : 0 ≤ prorate e.cpp.maxTotal x.PM) (pays : List Int)
    (hP : 0 < x.P) (hE : 0 ≤ e.cpp.exemption) (hn : (pays.length : Int) ≤ x.P) :
    2 * cpp e x.PM (exemption e x.P pays.length) pays.sum ≤ 2 * cppYear e x 0 pays + pays.length + 1 := by
  have hx := exemptions_fit e x hP hE pays.length hn
  have hmax : cppMaxTotal e x = prorate e.cpp.maxTotal x.PM := by simp [cppMaxTotal, lessOther, ht]
  have h0 := cppYear_bounded e x pays 0 (by omega) (by omega)
  have hy := cppYear_ge e x hq ha pays 0 (by omega)
  have hp := Int.mul_le_mul_of_nonneg_left hx hr
  have hl := roundDiv_le (e.cpp.rate * (pays.sum - exemption e x.P pays.length))
  rw [Int.mul_left_comm] at hp
  rw [Int.mul_sub] at hl
  unfold cpp
  rw [Int.mul_sub]
  omega

/-- EI after a list of pays is at the maximum, or within half a cent a pay. -/
theorem eiYear_ge (e : Edition) (x : Input) (hq : e.ei.minCent = false) (ha : x.adjIE = 0) (hv : x.moved = false)
    (pays : List Int) (d : Int) (hd : d ≤ e.ei.maxPremium) :
    eiYear e x d pays = e.ei.maxPremium ∨
    10000 * d + e.ei.rate * pays.sum - 5000 * pays.length ≤ 10000 * eiYear e x d pays := by
  induction pays generalizing d with
  | nil => right; simp [eiYear]
  | cons i rest ih =>
    have hc : EI e { x with I := i, D1 := d } =
        max 0 (min (e.ei.maxPremium - d) (roundDiv (e.ei.rate * i) 10000)) := by
      simp [EI, eiMoved, eiRegular, hq, ha, hv]
    have hr := roundDiv_ge (e.ei.rate * i)
    unfold eiYear
    rw [hc]
    generalize roundDiv (e.ei.rate * i) 10000 = r at *
    by_cases hfull : e.ei.maxPremium - d ≤ r
    · left
      have : d + max 0 (min (e.ei.maxPremium - d) r) = e.ei.maxPremium := by omega
      rw [this]
      exact eiYear_fixed e x hv rest
    · rcases ih (d + max 0 (min (e.ei.maxPremium - d) r)) (by omega) with h | h
      · exact Or.inl h
      · right
        simp only [List.sum_cons, List.length_cons, Int.mul_add, Int.natCast_add, Int.natCast_one] at *
        omega
where
  eiYear_fixed (e : Edition) (x : Input) (hv : x.moved = false) (pays : List Int) :
      eiYear e x e.ei.maxPremium pays = e.ei.maxPremium := by
    induction pays with
    | nil => rfl
    | cons i rest ih =>
      have : e.ei.maxPremium + EI e { x with I := i, D1 := e.ei.maxPremium } = e.ei.maxPremium := by
        simp only [EI, eiMoved, hv, Bool.false_and, Bool.false_eq_true, ite_false]
        omega
      unfold eiYear
      rw [this, ih]

/-- The same limit for EI, with no condition on the number of pays. -/
theorem ei_short (e : Edition) (x : Input) (hq : e.ei.minCent = false) (ha : x.adjIE = 0) (hv : x.moved = false)
    (hm : 0 ≤ e.ei.maxPremium) (pays : List Int) :
    2 * ei e pays.sum ≤ 2 * eiYear e x 0 pays + pays.length + 1 := by
  have h0 := eiYear_bounded e x pays 0 hv (by omega) hm
  have hy := eiYear_ge e x hq ha hv pays 0 hm
  have hl := roundDiv_le (e.ei.rate * pays.sum)
  unfold ei
  omega

/-- CPP2 after a list of pays, from `d` of CPP2 and `p` of pensionable pay so far in the year. -/
def cpp2Year (e : Edition) (x : Input) : Int → Int → List Int → Int
  | d, _, [] => d
  | d, p, i :: rest => cpp2Year e x (d + C2 e { x with I := i, D2 := d, PIYTD := p }) (p + i) rest

/-- CPP2 only goes up over the year. -/
theorem cpp2Year_ge_start (e : Edition) (x : Input) :
    ∀ (pays : List Int) (d p : Int), d ≤ cpp2Year e x d p pays
  | [], _, _ => by simp [cpp2Year]
  | i :: rest, d, p => by
    have h0 : 0 ≤ C2 e { x with I := i, D2 := d, PIYTD := p } := by unfold C2; omega
    have := cpp2Year_ge_start e x rest (d + C2 e { x with I := i, D2 := d, PIYTD := p }) (p + i)
    unfold cpp2Year
    omega

/-- Once CPP2 is at the maximum, no pay adds to it. -/
theorem cpp2Year_fixed (e : Edition) (x : Input) :
    ∀ (pays : List Int) (p : Int), cpp2Year e x (cppMax2 e x) p pays = cppMax2 e x
  | [], _ => rfl
  | i :: rest, p => by
    have : cppMax2 e x + C2 e { x with I := i, D2 := cppMax2 e x, PIYTD := p } = cppMax2 e x := by
      have : C2 e { x with I := i, D2 := cppMax2 e x, PIYTD := p } =
        max 0 (min (cppMax2 e x - cppMax2 e x)
          (roundDiv (e.cpp.rate2 * (p + (i + x.adjGross) - max p (cppYmpe e x))) 10000)) := rfl
      omega
    unfold cpp2Year
    rw [this, cpp2Year_fixed e x rest]

/-- One pay's CPP2, before the maximum, is at least the rate on what the pay adds above the
YMPE, less half a cent. -/
theorem cpp2_step (r Y p i : Int) (hr : 0 ≤ r) :
    r * max 0 (p + i - Y) - r * max 0 (p - Y) - 5000 ≤
      10000 * max 0 (roundDiv (r * (p + i - max p Y)) 10000) := by
  by_cases hA : p + i ≤ Y
  · have h1 : max 0 (p + i - Y) = 0 := by omega
    have h2 : 0 ≤ r * max 0 (p - Y) := Int.mul_nonneg hr (by omega)
    rw [h1, Int.mul_zero]
    omega
  · by_cases hB : Y ≤ p
    · have h1 : max 0 (p + i - Y) = (p - Y) + i := by omega
      have h2 : max 0 (p - Y) = p - Y := by omega
      have h3 : p + i - max p Y = i := by omega
      have h4 := roundDiv_ge (r * i)
      rw [h1, h2, h3, Int.mul_add]
      omega
    · have h1 : max 0 (p + i - Y) = p + i - Y := by omega
      have h2 : max 0 (p - Y) = 0 := by omega
      have h3 : p + i - max p Y = p + i - Y := by omega
      have h4 := roundDiv_ge (r * (p + i - Y))
      rw [h1, h2, h3, Int.mul_zero]
      omega

/-- CPP2 after a list of pays is at the maximum, or within half a cent a pay of the rate on the
pay above the YMPE. -/
theorem cpp2Year_ge (e : Edition) (x : Input) (hg : x.adjGross = 0) (hr : 0 ≤ e.cpp.rate2) :
    ∀ (pays : List Int) (d p : Int), d ≤ cppMax2 e x →
      cpp2Year e x d p pays = cppMax2 e x ∨
        10000 * d + e.cpp.rate2 * max 0 (p + pays.sum - cppYmpe e x) - e.cpp.rate2 * max 0 (p - cppYmpe e x)
          - 5000 * pays.length ≤ 10000 * cpp2Year e x d p pays
  | [], d, p, _ => by right; simp [cpp2Year]
  | i :: rest, d, p, hd => by
    have hc : C2 e { x with I := i, D2 := d, PIYTD := p } =
        max 0 (min (cppMax2 e x - d)
          (roundDiv (e.cpp.rate2 * (p + i - max p (cppYmpe e x))) 10000)) := by
      simp only [C2, W, hg, Int.add_zero]
      rfl
    have hs := cpp2_step e.cpp.rate2 (cppYmpe e x) p i hr
    unfold cpp2Year
    rw [hc]
    generalize roundDiv (e.cpp.rate2 * (p + i - max p (cppYmpe e x))) 10000 = q at *
    by_cases hfull : cppMax2 e x - d ≤ q
    · left
      have : d + max 0 (min (cppMax2 e x - d) q) = cppMax2 e x := by omega
      rw [this]
      exact cpp2Year_fixed e x rest (p + i)
    · rcases cpp2Year_ge e x hg hr rest (d + max 0 (min (cppMax2 e x - d) q)) (p + i) (by omega) with h | h
      · exact Or.inl h
      · right
        have hsum : p + (i :: rest).sum = p + i + rest.sum := by simp [List.sum_cons]; omega
        rw [hsum, List.length_cons]
        have hm : max 0 (min (cppMax2 e x - d) q) = max 0 q := by omega
        push_cast
        omega

/-- If CPP2 was right on every pay, the review finds a shortfall of at most half a cent a pay
and half a cent. This is for an employee with no QPP2 in the year. -/
theorem cpp2_short (e : Edition) (x : Input) (hg : x.adjGross = 0) (ht : x.D2T = 0)
    (hr : 0 ≤ e.cpp.rate2) (hm : 0 ≤ prorate e.cpp.max2 x.PM) (hY : 0 ≤ prorate e.cpp.ympe x.PM)
    (pays : List Int) :
    2 * cpp2 e x.PM pays.sum ≤ 2 * cpp2Year e x 0 0 pays + pays.length + 1 := by
  have hmax : cppMax2 e x = prorate e.cpp.max2 x.PM := by simp [cppMax2, ht]
  have hy : cppYmpe e x = prorate e.cpp.ympe x.PM := rfl
  have h0 := cpp2Year_ge_start e x pays 0 0
  have hl := roundDiv_le (e.cpp.rate2 * (pays.sum - prorate e.cpp.ympe x.PM))
  unfold cpp2
  rcases cpp2Year_ge e x hg hr pays 0 0 (by omega) with h | h
  · rw [h, hmax]; omega
  · rw [hy] at h
    have hz : max 0 (0 - prorate e.cpp.ympe x.PM) = 0 := by omega
    simp only [hz, Int.mul_zero, Int.zero_add, Int.sub_zero] at h
    by_cases hp : pays.sum ≤ prorate e.cpp.ympe x.PM
    · have : e.cpp.rate2 * (pays.sum - prorate e.cpp.ympe x.PM) ≤ 0 :=
        Int.mul_nonpos_of_nonneg_of_nonpos hr (by omega)
      have : roundDiv (e.cpp.rate2 * (pays.sum - prorate e.cpp.ympe x.PM)) 10000 ≤ 0 := by
        unfold roundDiv; omega
      omega
    · have : max 0 (pays.sum - prorate e.cpp.ympe x.PM) = pays.sum - prorate e.cpp.ympe x.PM := by omega
      rw [this] at h
      omega

/-- The amounts of every edition meet the conditions. -/
theorem conditions : ∀ e ∈ editions, e.cpp.minCent = false ∧ e.ei.minCent = false ∧ 0 ≤ e.cpp.rate ∧
    0 ≤ e.cpp.exemption ∧ 0 ≤ e.cpp.maxTotal ∧ 0 ≤ e.ei.maxPremium ∧ 0 ≤ e.cpp.rate2 := by decide

end TaxLean.Pier
