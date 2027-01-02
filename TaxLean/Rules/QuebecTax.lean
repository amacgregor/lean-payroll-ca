import TaxLean.Rules.Quebec

/-!
# Quebec income tax and the QPIP premium

From Revenu Québec's guide TP-1015.F, "Formulas to Calculate Source
Deductions and Contributions". Names follow the guide: `I`, `Y`, `A`, `H`,
`CSA`, `CSB`.

* `regular`: section 2.1.1, fixed pay.
* `lumpSum1`, `lumpSum2`: section 2.1.2, methods 1 and 2, for a gratuity, a
  retroactive payment or a similar lump sum.
* `cumulative`, `cumulative2`: section 2.2, methods 1 and 2, for pay that
  varies, such as commission.
* `qpip`: section 4.1, the employee premium.

* `taxOnPay`, `taxOnLump`, `taxVaries`: what to withhold. By the guide, unless a
  switch in `Quirks` asks for what Revenu Québec's calculator, WebRAS, does.
* `Webras.regular`, `Webras.lumpSum`, `Webras.cumulative`: the same as
  `regular`, `lumpSum1` and `cumulative`, with WebRAS's rounding.

The guide has two methods for a lump sum and says that method 1 "is more
precise", so `taxOnLump` is method 1.

The guide states the rounding for QPIP. For income tax it gives worked
examples, which round each product and quotient to the cent;
`Editions/QuebecTax.lean` replays them. WebRAS rounds only the additional
QPP contributions, and then the tax, so it can differ from the guide by a
cent. `Editions/QuebecWebras.lean` replays the recorded WebRAS results.

In section 2.2 the 2024 guide has the maximum deduction for workers without
`÷ S1`. The 2025 guide added it "to be more precise": `workersByPeriod`. It also
took `CSB` off `I4` in method 2; `cumulative2` has the 2025 text for every year.
-/

namespace TaxLean.QuebecTax

open Deduction (F5)

/-- What Quebec's calculation needs besides the pay itself. Money is in
cents. -/
structure Claims where
  /-- `E`: personal tax credits from form TP-1015.3-V, a whole number of
  dollars. -/
  E : Int
  /-- `Q + Q1`: amounts withheld this period for labour-sponsored fund
  shares (Fonds de solidarité FTQ and Fondaction). -/
  Q : Int := 0
  /-- `L`: additional tax the employee asked for. -/
  L : Int := 0
  /-- `J + J1`: annual deductions. -/
  J : Int := 0
  /-- `K1`: annual non-refundable credits that Revenu Québec authorized. -/
  K1 : Int := 0

/-- `Y`: annual Quebec tax on taxable income `i`. `fund` is the year's
purchase of fund shares. -/
def annualTax (e : Edition) (c : Claims) (i fund : Int) : Int :=
  max 0 (e.quebec.brackets.rateTax i - c.K1 - roundDiv (14 * c.E) 100 - roundDiv (15 * fund) 100)

/-- QPP to withhold for the period, on regular pay and any lump sum: one
exemption and one rounding on the total, as the guide and WebRAS do. -/
def qpp (e : Edition) (y : Bonus.Input) : Int :=
  Deduction.C e.forQuebec { y.pay with I := y.pay.I + y.B }

/-- QPP2 to withhold for the period, on regular pay and any lump sum. -/
def qpp2 (e : Edition) (y : Bonus.Input) : Int :=
  Deduction.C2 e.forQuebec { y.pay with I := y.pay.I + y.B }

/-- `CS`: the QPP additional contributions for the period, deductible from
income. `s3` is pensionable pay including any lump sum. -/
def CS (e : Edition) (x : Deduction.Input) (s3 : Int) : Int := F5 e.forQuebec { x with I := s3 }

/-- `H`: the deduction for workers for the period: 6% of pay, at most the
annual maximum divided by `P`. -/
def H (e : Edition) (p pay : Int) : Int :=
  min (roundDiv (6 * pay) 100) (roundDiv e.quebec.workersMax p)

/-! ## Regular payments -/

/-- `I`: annual taxable income. `csa` is the part of `CS` on regular pay. -/
def taxable (e : Edition) (c : Claims) (x : Deduction.Input) (csa : Int) : Int :=
  max 0 (x.P * (x.I - x.F - H e x.P x.I - csa) - c.J)

/-- `A`: Quebec tax on a regular payment. -/
def regular (e : Edition) (c : Claims) (x : Deduction.Input) : Int :=
  max 0 (roundDiv (annualTax e c (taxable e c x (CS e x x.I)) (x.P * c.Q)) x.P + c.L)

/-! ## Lump sums -/

/-- `S3 − B2`: pensionable pay without the lump sum. It is the same as the pay
unless some of it is not pensionable or not taxed (`Deduction.Input.adjPI`). -/
def pensionable (y : Bonus.Input) : Int := y.pay.I + y.pay.adjPI

/-- `CSA`: the part of `CS` on the regular pay when a lump sum is paid. -/
def CSA (e : Edition) (y : Bonus.Input) : Int :=
  roundDiv (CS e y.pay (y.pay.I + y.B) * pensionable y) (pensionable y + y.B)

/-- `CSB`: the part of `CS` on the lump sum. -/
def CSB (e : Edition) (y : Bonus.Input) : Int :=
  roundDiv (CS e y.pay (y.pay.I + y.B) * y.B) (pensionable y + y.B)

/-- The rate for taxable income `i`, from Quebec's table: income exactly at a threshold is in the
lower bracket (`Boundary.endsBracket`). Basis points. -/
def rateAt (t : Table) (i : Int) : Int :=
  t.rest.foldl (fun r b => if i > b.threshold then b.rate else r) t.first.rate

/-- Tax on a small lump sum: 7%. -/
def flat (y : Bonus.Input) : Int := roundDiv (7 * y.B) 100

/-- Method 2: annual taxable income with the lump sums. -/
def lump2Income (e : Edition) (c : Claims) (y : Bonus.Input) : Int :=
  max 0 (y.pay.P * (y.pay.I - y.pay.F - H e y.pay.P y.pay.I - CSA e y)
    + (y.B1 - y.F4) + (y.B - y.F3) - y.F5BYTD - CSB e y - c.J)

/-- Method 2: the rate for the annual income times the lump sum, less its
share of `CS`. If annual pay and lump sums do not pass the basic personal
amount, 7%. -/
def lumpSum2 (e : Edition) (c : Claims) (y : Bonus.Input) : Int :=
  if y.pay.P * y.pay.I + y.B1 + y.B ≤ e.quebec.basicAmount then flat y
  else max 0 (roundDiv (rateAt e.quebec.brackets (lump2Income e c y) * (y.B - y.F3 - CSB e y)) 10000)

/-- Year-to-date figures that method 1 needs. -/
structure Accrued where
  /-- `PR`: pay periods left in the year, with this one. -/
  PR : Int
  /-- `G1`: pay accrued before this period. -/
  G1 : Int := 0
  /-- `F1`: deductions accrued. -/
  F1 : Int := 0
  /-- `H1`: deduction for workers accrued. -/
  H1 : Int := 0
  /-- `CSA1`: `CSA` accrued. -/
  CSA1 : Int := 0

/-- Method 1: `H2`, the deduction for workers for the period. -/
def H2 (e : Edition) (y : Bonus.Input) (g : Accrued) : Int :=
  min (roundDiv (6 * (y.B1 + y.B + g.G1 + y.pay.I + y.last)) 100) (roundDiv (e.quebec.workersMax - g.H1) g.PR)

/-- Method 1: `I1`, annual taxable income without lump sums. The guide says it has "the
estimated income for the rest of the year". With no regular pay now, the estimate is
from the most recent one (`Bonus.Input.last`), as T4127 says for federal tax. -/
def lump1Income (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) : Int :=
  max 0 ((g.G1 - g.F1 - g.H1 - g.CSA1)
    + g.PR * (y.pay.I + y.last - y.pay.F - H2 e y g - CSA e y) - c.J)

/-- Method 1: the annual tax with the lump sum less the tax without it. If
annual pay and lump sums do not pass the basic personal amount, 7%. -/
def lumpSum1 (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) : Int :=
  if e.quirks.noFlatLump = false ∧ g.G1 + g.PR * (y.pay.I + y.last) + y.B1 + y.B ≤ e.quebec.basicAmount then flat y
  else
    let before := lump1Income e c y g + (y.B1 - y.F4) - y.F5BYTD
    max 0 (annualTax e c (before + (y.B - y.F3) - CSB e y) (y.pay.P * c.Q)
      - annualTax e c before (y.pay.P * c.Q))

/-! ## Pay that varies -/

/-- Section 2.2. Totals run from the start of the year and include
this period. The annualization factor `S1` is `P / n`. -/
structure Cumulative where
  /-- Pay periods in the year. -/
  P : Int
  /-- The number of this pay period, from 1. -/
  n : Int
  /-- `G`: total pay, without lump sums. -/
  G : Int
  /-- `F`: total deductions. -/
  F : Int := 0
  /-- `CSA1 + CSA`: total additional QPP on regular pay. -/
  CSA : Int := 0
  /-- `B`: total lump sums. -/
  B : Int := 0
  /-- `CSB1 + CSB`: total additional QPP on lump sums. -/
  CSB : Int := 0
  /-- `M`: Quebec tax already withheld, without `L`. -/
  M : Int := 0

/-- What a commission adds to `G` for an employee with form
TP-1015.R.13.1-V: the commission times the percentage on that form, in
hundredths of a percent, which leaves out the employee's expenses. QPP, QPIP
and the health services fund are on the whole commission. The guide does not
say how to round; this is to the cent, and WebRAS's results agree. -/
def commissionPay (commission percentage : Int) : Int := roundDiv (commission * percentage) 10000

/-- `CSA` for a period with such a commission, as WebRAS works it out
(`Quirks.commissionCsa`). Its help
has two runs, one for contributions on the whole commission and one for tax,
and in the second the commission with the percentage is all the pay there is. So
the additional QPP taken off income is on that smaller pay, and is less than
the additional QPP that is withheld (`webras/gaps-1.csv`, cases 10 and 11).
`other` is the rest of the period's pay. -/
def commissionCSA (e : Edition) (x : Deduction.Input) (other commission percentage : Int) : Int :=
  CS e x (other + commissionPay commission percentage)

/-- The same by the guide's text, where `CS` comes from the QPP withheld. -/
def commissionCSAGuide (e : Edition) (x : Deduction.Input) (other commission : Int) : Int :=
  CS e x (other + commission)

/-- Whether the deduction for workers is limited to the year's share so far. The
2024 guide has no such limit, and WebRAS never applies it. -/
def workersShared (e : Edition) : Bool := e.quebec.workersByPeriod && !e.quirks.fullWorkers

/-- `H` on a cumulative average, for total pay `pay`. -/
def cumulativeH (e : Edition) (u : Cumulative) (pay : Int) : Int :=
  min (roundDiv (6 * pay) 100)
    (if workersShared e then roundDiv (e.quebec.workersMax * u.n) u.P else e.quebec.workersMax)

/-- `I` on a cumulative average. -/
def cumulativeIncome (e : Edition) (c : Claims) (u : Cumulative) : Int :=
  max 0 (roundDiv (u.P * (u.G - u.F - cumulativeH e u (u.G + u.B) - u.CSA)) u.n
    + u.B - u.CSB - c.J)

/-- `Y` on a cumulative average. -/
def cumulativeYear (e : Edition) (c : Claims) (u : Cumulative) : Int :=
  annualTax e c (cumulativeIncome e c u) (roundDiv (u.P * c.Q) u.n)

/-- `A` on a cumulative average, for the regular pay and any lump sum
together. -/
def cumulative (e : Edition) (c : Claims) (u : Cumulative) : Int :=
  max 0 (roundDiv (cumulativeYear e c u * u.n) u.P - u.M + c.L)

/-- The same totals without this period's lump sum `b` and its share `csb`
of the additional QPP. -/
def Cumulative.without (u : Cumulative) (b csb : Int) : Cumulative :=
  { u with B := u.B - b, CSB := u.CSB - csb }

/-- Method 2, `A3`: tax on this period's lump sum `b`. -/
def cumulative2Lump (e : Edition) (c : Claims) (u : Cumulative) (b csb : Int) : Int :=
  cumulativeYear e c u - cumulativeYear e c (u.without b csb)

/-- Method 2, `A`: tax on the rest of the pay. `m1` is the tax withheld on
earlier lump sums this year, and `u.M` the tax withheld on other pay. -/
def cumulative2 (e : Edition) (c : Claims) (u : Cumulative) (b csb m1 : Int) : Int :=
  max 0 (roundDiv ((cumulativeYear e c u - (m1 + cumulative2Lump e c u b csb)) * u.n) u.P - u.M + c.L)

/-! ## As WebRAS calculates

WebRAS keeps fractions of a cent in the deduction for workers, the annual
income and the annual tax. It rounds `CS`, `CSA` and `CSB` to the cent, and
the tax with `roundTwice`. On a lump sum it uses method 1, and it does not use
the flat 7% on small totals (`Quirks.noFlatLump`). The tax on a lump sum is never below zero. It calculates the accrued `CSA1` and `CSB1` from
the QPP totals for the year, not by adding the rounded amounts of each pay.

For pay that varies it differs from the guide by more than rounding
(`Quirks.fullWorkers`). The
guide, from 2025, limits the deduction for workers to the maximum `÷ S1`, the
year's share so far. WebRAS allows the full annual maximum from the first pay,
as the 2024 guide reads, so it withholds less early in the year. The two agree
in the last period.

This was inferred from results for 2026 and 2027. -/

namespace Webras

/-- Annual tax with no rounding. `i` is income and `fund` the year's fund
shares, in parts of a cent: `s` parts to the cent. The result has
`10000 * s` parts to the cent. -/
def annualScaled (e : Edition) (c : Claims) (s i fund : Int) : Int :=
  let i := max 0 i
  let b := e.quebec.brackets.rest.foldl (fun r b => if i > s * b.threshold then b else r)
    e.quebec.brackets.first
  max 0 (b.rate * i - 10000 * s * (b.k + c.K1) - 100 * (14 * c.E * s + 15 * fund))

/-- Annual tax in millionths of a cent, on `i` hundredths of a cent. -/
def annualTax (e : Edition) (c : Claims) (i fund : Int) : Int :=
  annualScaled e c 100 i (100 * fund)

/-- Annual taxable income from regular pay, in hundredths of a cent. -/
def taxable (e : Edition) (c : Claims) (y : Bonus.Input) : Int :=
  let x := y.pay
  100 * (x.P * (x.I - x.F - CSA e y) - c.J) - min (6 * x.P * x.I) (100 * e.quebec.workersMax)

/-- Quebec tax on the regular pay. With no lump sum, `y.B` is 0. -/
def regular (e : Edition) (c : Claims) (y : Bonus.Input) : Int :=
  max 0 (roundTwice (annualTax e c (taxable e c y) (y.pay.P * c.Q)) (1000000 * y.pay.P) + c.L)

/-- Method 1: annual income without lump sums, in hundredths of a cent. -/
def lumpIncome (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) : Int :=
  max 0 (100 * ((g.G1 - g.F1 - g.H1 - g.CSA1) + g.PR * (y.pay.I + y.last - y.pay.F - CSA e y) - c.J)
    - min (6 * g.PR * (y.B1 + y.B + g.G1 + y.pay.I + y.last)) (100 * (e.quebec.workersMax - g.H1)))

/-- Quebec tax on the lump sum, by method 1. -/
def lumpSum (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) : Int :=
  if e.quirks.noFlatLump = false ∧ g.G1 + g.PR * (y.pay.I + y.last) + y.B1 + y.B ≤ e.quebec.basicAmount then flat y else
  let before := lumpIncome e c y g + 100 * ((y.B1 - y.F4) - y.F5BYTD)
  let fund := y.pay.P * c.Q
  max 0 (roundTwice (annualTax e c (before + 100 * ((y.B - y.F3) - CSB e y)) fund
    - annualTax e c before fund) 1000000)

/-- Section 2.2, method 1. -/
def cumulative (e : Edition) (c : Claims) (u : Cumulative) : Int :=
  let h := min (6 * u.P * (u.G + u.B)) (100 * e.quebec.workersMax * (if workersShared e then u.n else u.P))
  let i := 100 * u.P * (u.G - u.F - u.CSA) - h
    + 100 * u.n * (u.B - u.CSB - c.J)
  max 0 (roundTwice (annualScaled e c (100 * u.n) i (100 * u.P * c.Q)) (1000000 * u.P) - u.M + c.L)

end Webras

/-! ## What to withhold -/

/-- Quebec tax on the pay, without any lump sum paid with it. -/
def taxOnPay (e : Edition) (c : Claims) (y : Bonus.Input) : Int :=
  if e.quirks.webrasRounding then Webras.regular e c y
  else max 0 (roundDiv (annualTax e c (taxable e c y.pay (CSA e y)) (y.pay.P * c.Q)) y.pay.P + c.L)

/-- Quebec tax on the lump sum. -/
def taxOnLump (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) : Int :=
  if e.quirks.webrasRounding then Webras.lumpSum e c y g else lumpSum1 e c y g

/-- Quebec tax on pay that varies, with any lump sum in it. -/
def taxVaries (e : Edition) (c : Claims) (u : Cumulative) : Int :=
  if e.quirks.webrasRounding then Webras.cumulative e c u else cumulative e c u

/-! ## QPIP -/

/-- `Ap`: the employee's QPIP premium. The guide says a positive premium under
one cent is one cent. `eligible` is the period's eligible
pay and `ytd` the premiums already withheld this year. -/
def qpip (e : Edition) (eligible ytd : Int) : Int :=
  max 0 (min (e.quebec.qpipMaxPremium - ytd) (centUp (e.quebec.qpipRate * eligible) 100000))

/-! ## Theorems for every edition -/

/-- One pay cannot push QPIP premiums past the annual maximum. -/
theorem qpip_cap (e : Edition) (eligible ytd : Int) (h : ytd ≤ e.quebec.qpipMaxPremium) :
    0 ≤ qpip e eligible ytd ∧ ytd + qpip e eligible ytd ≤ e.quebec.qpipMaxPremium := by
  unfold qpip
  omega

/-- QPIP year-to-date after a list of pays. -/
def qpipYear (e : Edition) : Int → List Int → Int
  | d, [] => d
  | d, s :: rest => qpipYear e (d + qpip e s d) rest

/-- Over any sequence of pays, total QPIP stays between zero and the annual
maximum. -/
theorem qpipYear_bounded (e : Edition) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ e.quebec.qpipMaxPremium) :
    0 ≤ qpipYear e d pays ∧ qpipYear e d pays ≤ e.quebec.qpipMaxPremium := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons s rest ih =>
    have h := qpip_cap e s d h1
    exact ih _ (by omega) (by omega)

/-- The additional QPP deducted from income is worked out on the QPP that is
withheld, not on another amount. -/
theorem CS_eq (e : Edition) (y : Bonus.Input) :
    CS e y.pay (y.pay.I + y.B)
      = roundDiv (e.forQuebec.cpp.addRate * qpp e y) e.forQuebec.cpp.rate + qpp2 e y := rfl

/-- If no QPP is withheld, none is deducted from income. -/
theorem no_qpp_no_deduction (e : Edition) (y : Bonus.Input) (h : qpp e y = 0) (h2 : qpp2 e y = 0)
    (hr : 0 < e.forQuebec.cpp.rate) (hi : 0 < pensionable y + y.B) : CSA e y = 0 ∧ CSB e y = 0 := by
  have z : ∀ d : Int, 0 < d → roundDiv 0 d = 0 := by
    intro d hd
    unfold roundDiv
    exact Int.ediv_eq_zero_of_lt (by omega) (by omega)
  unfold CSA CSB
  rw [CS_eq, h, h2]
  simp [z _ hr, z _ hi]

/-- One pay cannot push QPP past the annual maximum. -/
theorem qpp_cap (e : Edition) (y : Bonus.Input)
    (h : y.pay.D ≤ Deduction.cppMaxTotal e.forQuebec y.pay) :
    0 ≤ qpp e y ∧ y.pay.D + qpp e y ≤ Deduction.cppMaxTotal e.forQuebec y.pay :=
  Deduction.C_cap e.forQuebec { y.pay with I := y.pay.I + y.B } h

/-- Quebec tax on a lump sum is never negative, by any of the methods. -/
theorem lumpSum_nonneg (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) (h : 0 ≤ y.B) :
    0 ≤ Webras.lumpSum e c y g ∧ 0 ≤ lumpSum1 e c y g ∧ 0 ≤ lumpSum2 e c y := by
  refine ⟨?_, ?_, ?_⟩
  · unfold Webras.lumpSum flat roundDiv; simp only; split <;> omega
  · unfold lumpSum1 flat roundDiv; simp only; split <;> omega
  · unfold lumpSum2 flat; split
    · unfold roundDiv; omega
    · omega

/-- Quebec tax for a period is never negative. -/
theorem regular_nonneg (e : Edition) (c : Claims) (x : Deduction.Input) : 0 ≤ regular e c x := by
  unfold regular
  omega

/-- Nor is it with WebRAS's rounding. -/
theorem webras_regular_nonneg (e : Edition) (c : Claims) (y : Bonus.Input) :
    0 ≤ Webras.regular e c y := by
  unfold Webras.regular
  omega

/-- The percentage never adds more than the commission itself. -/
theorem commissionPay_le (c p : Int) (hc : 0 ≤ c) (h : p ≤ 10000) : commissionPay c p ≤ c := by
  have : c * p ≤ c * 10000 := Int.mul_le_mul_of_nonneg_left h hc
  unfold commissionPay roundDiv
  omega

/-- Quebec tax on a cumulative average is never negative. -/
theorem cumulative_nonneg (e : Edition) (c : Claims) (u : Cumulative) : 0 ≤ cumulative e c u := by
  unfold cumulative
  omega

/-- Nor is it with WebRAS's limit and rounding. -/
theorem webras_cumulative_nonneg (e : Edition) (c : Claims) (u : Cumulative) :
    0 ≤ Webras.cumulative e c u := by
  unfold Webras.cumulative
  simp only
  omega

/-- What is withheld is never negative, by the guide or as WebRAS does it. -/
theorem withheld_nonneg (e : Edition) (c : Claims) (y : Bonus.Input) (g : Accrued) (u : Cumulative) (h : 0 ≤ y.B) :
    0 ≤ taxOnPay e c y ∧ 0 ≤ taxOnLump e c y g ∧ 0 ≤ taxVaries e c u := by
  have hl := lumpSum_nonneg e c y g h
  refine ⟨?_, ?_, ?_⟩
  · unfold taxOnPay; split
    · exact webras_regular_nonneg e c y
    · omega
  · unfold taxOnLump; split
    · exact hl.1
    · exact hl.2.1
  · unfold taxVaries; split
    · exact webras_cumulative_nonneg e c u
    · exact cumulative_nonneg e c u

/-- With no lump sums, methods 1 and 2 for pay that varies agree. -/
theorem cumulative_methods_agree (e : Edition) (c : Claims) (u : Cumulative) :
    cumulative2 e c u 0 0 0 = cumulative e c u := by
  have h : u.without 0 0 = u := by
    cases u; simp [Cumulative.without]
  simp [cumulative2, cumulative2Lump, cumulative, h]

/-! ## What should hold for each edition's table -/

/-- Each published constant `K` is the exact one with the cents dropped.
T4127 rounds to the nearest dollar instead, so `Table.kRounded` does not
apply. -/
def ConstantsExact (t : Table) : Prop :=
  (t.rest.foldl (fun (s : Int × Int × Bool) b =>
      -- exact constant, previous rate, all equal so far
      let k := s.1 + (b.rate - s.2.1) * b.threshold
      (k, b.rate, s.2.2 && decide (k / 1000000 * 100 = b.k)))
    (0, t.first.rate, true)).2.2 = true

/-- The properties of a Quebec tax table. -/
structure TableVerified (t : Table) : Prop where
  rising : t.rising = true
  constants : ConstantsExact t
  /-- Dropping the cents of `K` never lowers the tax, and adds less than a
  dollar. -/
  close : ∀ a : Int, t.statutory a ≤ t.published a ∧ t.published a < t.statutory a + 1000000
  statutoryMono : t.StatutoryMono
  statutoryMarginal : t.StatutoryMarginal
  /-- Higher income never lowers the computed tax by more than a dollar. -/
  dipBound : t.DipBound

end TaxLean.QuebecTax
