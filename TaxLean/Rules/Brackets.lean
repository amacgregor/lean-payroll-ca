import TaxLean.Params

/-!
# Rate tables

T4127 gives tax as `R × A − K`: the rate of the bracket that holds the income
`A`, less a constant `K` published in whole dollars. The statute defines the
same tax by marginal brackets. This file defines both for any table, and
states what should hold between them.
-/

namespace TaxLean.Table

/-- `R × A − K`, exact. Micro-dollars. A bracket includes its upper
threshold. -/
def publishedFrom : Bracket → List Bracket → Int → Int
  | b, [], a => b.rate * a - b.k * 10000
  | b, b' :: rest, a =>
    if a ≤ b'.threshold then b.rate * a - b.k * 10000 else publishedFrom b' rest a

/-- Tax as T4127 publishes it, with no rounding. Micro-dollars. -/
def published (t : Table) (a : Int) : Int := publishedFrom t.first t.rest a

/-- `R × A − K` with `R × A` rounded to the cent, as CRA's calculator does.
Cents. -/
def rateTaxFrom : Bracket → List Bracket → Int → Int
  | b, [], a => roundDiv (b.rate * a) 10000 - b.k
  | b, b' :: rest, a =>
    if a ≤ b'.threshold then roundDiv (b.rate * a) 10000 - b.k else rateTaxFrom b' rest a

/-- Tax from the table, in cents, as CRA's calculator computes it. -/
def rateTax (t : Table) (a : Int) : Int := rateTaxFrom t.first t.rest a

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

end TaxLean.Table
