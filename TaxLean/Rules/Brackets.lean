import TaxLean.Params

/-!
# Rate tables

T4127 gives tax as `R × A − K`: the rate of the bracket that holds the income
`A`, less a constant `K` published in whole dollars. The statute defines the
same tax by marginal brackets. This file defines both for any table, and
states what should hold between them.
-/

namespace TaxLean.Table

/-- `R × A − K`, exact. Micro-dollars. The `Boundary` says which bracket has the income that is
exactly at a threshold. -/
def publishedFrom (bd : Boundary) : Bracket → List Bracket → Int → Int
  | b, [], a => b.rate * a - b.k * 10000
  | b, b' :: rest, a =>
    if bd.below b'.threshold a then b.rate * a - b.k * 10000 else publishedFrom bd b' rest a

/-- Tax as T4127 publishes it, with no rounding. Micro-dollars. -/
def published (t : Table) (a : Int) : Int := publishedFrom t.boundary t.first t.rest a

/-- `R × A − K` with `R × A` rounded to the cent, as CRA's calculator does.
Cents. -/
def rateTaxFrom (bd : Boundary) : Bracket → List Bracket → Int → Int
  | b, [], a => roundDiv (b.rate * a) 10000 - b.k
  | b, b' :: rest, a =>
    if bd.below b'.threshold a then roundDiv (b.rate * a) 10000 - b.k else rateTaxFrom bd b' rest a

/-- Tax from the table, in cents, as CRA's calculator computes it. -/
def rateTax (t : Table) (a : Int) : Int := rateTaxFrom t.boundary t.first t.rest a

/-- Extra tax from each higher bracket: the rate increase times the income
above the threshold. -/
def statutoryFrom : Int → List Bracket → Int → Int
  | _, [], _ => 0
  | prev, b :: rest, a => (b.rate - prev) * over a b.threshold + statutoryFrom b.rate rest a

/-- Tax by marginal brackets, with no rounding. Micro-dollars. -/
def statutory (t : Table) (a : Int) : Int :=
  t.first.rate * a + statutoryFrom t.first.rate t.rest a

def topRateFrom : Int → List Bracket → Int
  | r, [] => r
  | _, b :: rest => topRateFrom b.rate rest

/-- The rate of the highest bracket. -/
def topRate (t : Table) : Int := topRateFrom t.first.rate t.rest

def kRoundedFrom (prev exact : Int) : List Bracket → Bool
  | [] => true
  | b :: rest =>
    let e := exact + (b.rate - prev) * b.threshold
    decide (-500000 ≤ b.k * 10000 - e) && decide (b.k * 10000 - e ≤ 500000)
      && kRoundedFrom b.rate e rest

/-- Every published `K` is the exact constant rounded to the nearest dollar.
The exact constant is what makes `R × A − K` equal the marginal tax. -/
def kRounded (t : Table) : Bool := t.first.k == 0 && kRoundedFrom t.first.rate 0 t.rest

def risingFrom (t r : Int) : List Bracket → Bool
  | [] => true
  | b :: rest => decide (t < b.threshold) && decide (r < b.rate) && risingFrom b.threshold b.rate rest

/-- Thresholds and rates both rise from one bracket to the next, and no rate
is negative. -/
def rising (t : Table) : Bool := decide (0 ≤ t.first.rate) && risingFrom 0 t.first.rate t.rest

/-! ## What should hold for a table -/

/-- The published formula is within 50 cents of the statutory tax. -/
def Close (t : Table) : Prop :=
  ∀ a : Int, t.statutory a - 500000 ≤ t.published a ∧ t.published a ≤ t.statutory a + 500000

/-- Statutory tax never goes down when income goes up. -/
def StatutoryMono (t : Table) : Prop :=
  ∀ a b : Int, a ≤ b → t.statutory a ≤ t.statutory b

/-- No extra dollar is taxed at more than the top rate. -/
def StatutoryMarginal (t : Table) : Prop :=
  ∀ a b : Int, a ≤ b → t.statutory b - t.statutory a ≤ t.topRate * (b - a)

/-- The published formula can go down when income goes up, because each `K`
is rounded. It never goes down by more than one dollar. -/
def DipBound (t : Table) : Prop :=
  ∀ a b : Int, a ≤ b → t.published a - t.published b ≤ 1000000


/-- Rounding `R × A` to the cent, as the code does, moves the published formula by at most half
a cent. -/
theorem rateTaxFrom_near (bd : Boundary) : ∀ (rest : List Bracket) (b : Bracket) (a : Int),
    publishedFrom bd b rest a - 5000 ≤ 10000 * rateTaxFrom bd b rest a ∧
      10000 * rateTaxFrom bd b rest a ≤ publishedFrom bd b rest a + 5000
  | [], b, a => by simp only [rateTaxFrom, publishedFrom, roundDiv]; omega
  | b' :: rest, b, a => by
    simp only [rateTaxFrom, publishedFrom]
    split
    · simp only [roundDiv]; omega
    · exact rateTaxFrom_near bd rest b' a

/-- `rateTax` is within half a cent of `published`. -/
theorem rateTax_near (t : Table) (a : Int) :
    t.published a - 5000 ≤ 10000 * t.rateTax a ∧ 10000 * t.rateTax a ≤ t.published a + 5000 :=
  rateTaxFrom_near t.boundary t.rest t.first a

/-- So in a table that is `Close`, the tax the code works out is within 50 and a half cents of
the statutory tax. -/
theorem rateTax_close (t : Table) (h : t.Close) (a : Int) :
    t.statutory a - 505000 ≤ 10000 * t.rateTax a ∧ 10000 * t.rateTax a ≤ t.statutory a + 505000 := by
  have := h a
  have := rateTax_near t a
  omega

/-! ## Income exactly at a threshold -/

/-- `R × A − K` of one bracket, in cents, whatever bracket the income is in. -/
def _root_.TaxLean.Bracket.tax (b : Bracket) (a : Int) : Int := roundDiv (b.rate * a) 10000 - b.k

theorem rateTaxFrom_starts : ∀ (rest : List Bracket) (p : Bracket) (r : Int),
    risingFrom p.threshold r rest = true → ∀ a, p.threshold = a →
      rateTaxFrom .startsBracket p rest a = p.tax a
  | [], _, _, _, _, _ => rfl
  | b' :: rest, p, r, h, a, ha => by
    simp only [risingFrom, Bool.and_eq_true, decide_eq_true_eq] at h
    simp only [rateTaxFrom, Boundary.below, decide_eq_true_eq, Bracket.tax]
    rw [ite_eq_left (by omega)]

theorem risingFrom_lt : ∀ (rest : List Bracket) (t r : Int), risingFrom t r rest = true →
    ∀ b ∈ rest, t < b.threshold
  | b' :: rest, t, r, h, b, hb => by
    simp only [risingFrom, Bool.and_eq_true, decide_eq_true_eq] at h
    rcases List.mem_cons.mp hb with rfl | hb
    · exact h.1.1
    · have := risingFrom_lt rest _ _ h.2 b hb
      omega

theorem rateTaxFrom_at_start : ∀ (rest : List Bracket) (p : Bracket) (t r : Int),
    risingFrom t r rest = true → ∀ b ∈ rest,
      rateTaxFrom .startsBracket p rest b.threshold = b.tax b.threshold
  | b' :: rest, p, t, r, h, b, hb => by
    simp only [risingFrom, Bool.and_eq_true, decide_eq_true_eq] at h
    simp only [rateTaxFrom, Boundary.below, decide_eq_true_eq]
    rcases List.mem_cons.mp hb with rfl | hb
    · rw [ite_eq_right (by omega)]
      exact rateTaxFrom_starts rest b _ h.2 _ rfl
    · have := risingFrom_lt rest _ _ h.2 b hb
      rw [ite_eq_right (by omega)]
      exact rateTaxFrom_at_start rest b' _ _ h.2 b hb

theorem rateTaxFrom_at_end : ∀ (rest : List Bracket) (p : Bracket) (t r : Int),
    risingFrom t r rest = true → ∀ x ∈ (p :: rest).zip rest,
      rateTaxFrom .endsBracket p rest x.2.threshold = x.1.tax x.2.threshold
  | b' :: rest, p, t, r, h, x, hx => by
    simp only [risingFrom, Bool.and_eq_true, decide_eq_true_eq] at h
    simp only [rateTaxFrom, Boundary.below, decide_eq_true_eq]
    rw [List.zip_cons_cons] at hx
    rcases List.mem_cons.mp hx with rfl | hx
    · rw [ite_eq_left (by simp)]; rfl
    · have := risingFrom_lt rest _ _ h.2 x.2 (List.of_mem_zip hx).2
      rw [ite_eq_right (by omega)]
      exact rateTaxFrom_at_end rest b' _ _ h.2 x hx

/-- In a T4127 table, income exactly at a threshold has the rate and constant of the bracket that
starts there. -/
theorem rateTax_at_start (t : Table) (hb : t.boundary = .startsBracket) (h : t.rising = true) :
    ∀ b ∈ t.rest, t.rateTax b.threshold = b.tax b.threshold := by
  simp only [rising, Bool.and_eq_true] at h
  intro b hm
  rw [rateTax, hb]
  exact rateTaxFrom_at_start t.rest t.first _ _ h.2 b hm

/-- In Quebec's table, income exactly at a threshold has the rate and constant of the bracket that
ends there. `x` is each bracket with the next one. -/
theorem rateTax_at_end (t : Table) (hb : t.boundary = .endsBracket) (h : t.rising = true) :
    ∀ x ∈ (t.first :: t.rest).zip t.rest, t.rateTax x.2.threshold = x.1.tax x.2.threshold := by
  simp only [rising, Bool.and_eq_true] at h
  intro x hm
  rw [rateTax, hb]
  exact rateTaxFrom_at_end t.rest t.first _ _ h.2 x hm

end TaxLean.Table
