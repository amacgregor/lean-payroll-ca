import TaxLean.Rules.Quebec

/-!
# A retroactive pay increase

T4127 treats a retroactive increase like a bonus, and so do these rules. CRA's
calculator does not (`Quirks.retroSpread`, `pdoc/*/retro*.json`). The rest of this
file is how the calculator does it.

It spreads the increase over the `N` pay periods it applies to, works out the
tax on one period's share, and multiplies by `N`.

CPP, CPP2 and EI are the same as for a bonus of the same amount. For the tax:

* `F5` is split by one period's share of the increase, not by the whole
  increase.
* With the increase, one period's pay goes up by the increase less `F5B` and
  `F3`, divided by `N`. Additional contributions on earlier bonuses come off
  the annual income.
* Each annual tax is divided by `P` and rounded to a hundredth of a cent before
  the difference is multiplied by `N`.
* If annual taxable income with one period's share is `$5,000` or less, the tax
  is a flat 10% federal and 5% provincial of the increase less `F3`.

One more thing the calculator does looks like a mistake (`Quirks.retroYukon`): for Yukon, the employment credit `K4P` with the increase
uses one period's income where T4127 uses annual income. An employee who earns
less than the Canada employment amount in a pay period is charged too much
Yukon tax.

Known difference, not modelled: a few results differ by one or two cents of
tax on the increase. The cause is not known. Those records have a
`knownDifference` note in `pdoc/`.
-/

namespace TaxLean.Retro

/-- A pay with a retroactive increase. Money is in cents. -/
structure Input where
  pay : Deduction.Input
  /-- The whole increase payable now. -/
  R : Int
  /-- `N`: the number of pay periods it applies to. -/
  N : Int
  /-- `F3`: deductions from the increase, such as RRSP contributions. -/
  F3 : Int := 0
  /-- `F5BYTD`: CPP additional contributions deducted from earlier bonuses and
  increases. -/
  F5BYTD : Int := 0
  /-- `B1` and `F4`: earlier bonuses and increases, and the deductions from them.
  PDOC does not ask for them with an increase. -/
  B1 : Int := 0
  F4 : Int := 0

/-- The same payment as a bonus. CPP, CPP2, EI and the credit bases come from
the bonus rules. -/
def asBonus (y : Input) : Bonus.Input :=
  { pay := y.pay, B := y.R, F3 := y.F3, B1 := y.B1, F4 := y.F4, F5BYTD := y.F5BYTD }

/-- `F5B`: the part of `F5` on the increase. -/
def F5B (e : Edition) (y : Input) : Int :=
  roundDiv (Bonus.F5 e (asBonus y) * y.R) (y.N * (y.pay.I + y.pay.adjGross) + y.R)

/-- `F5A`: the part of `F5` on the regular pay. -/
def F5A (e : Edition) (y : Input) : Int := Bonus.F5 e (asBonus y) - F5B e y

/-- One period's share of the increase, over a year. -/
def annualShare (y : Input) : Int := y.pay.P * roundDiv y.R y.N

/-- Annual taxable income without the increase. -/
def A0 (e : Edition) (y : Input) : Int := 
  y.pay.P * (y.pay.I - y.pay.F - y.pay.F2 - y.pay.U1 - F5A e y) - y.pay.extras.deductions

/-- Annual taxable income with one period's share of the increase. -/
def A1 (e : Edition) (y : Input) : Int :=
  max 0 (A0 e y + y.pay.P * roundDiv (y.R - F5B e y - y.F3) y.N - y.F5BYTD)

/-- CPP credit base with the increase. -/
def cppBase1 (e : Edition) (y : Input) : Int :=
  Bonus.stepCppBase e (asBonus y) (Bonus.bonusCppBase e (annualShare y))

/-- EI credit base with the increase. -/
def eiBase1 (e : Edition) (y : Input) : Int :=
  Bonus.stepEiBase e (asBonus y) (Bonus.eiOn e (annualShare y))

/-- Tax on the increase from the annual tax with it (`t1`) and without it
(`t0`). -/
def onIncrease (y : Input) (t1 t0 : Int) : Int :=
  max 0 (roundDiv (y.N * (roundDiv (100 * t1) y.pay.P - roundDiv (100 * t0) y.pay.P)) 100)

def fedT0 (e : Edition) (y : Input) : Int :=
  Annual.fedTax e y.pay.TC (A0 e y) (Bonus.regCppBase e (asBonus y)) (Bonus.regEiBase e (asBonus y))
    (y.pay.P * y.pay.I) y.pay.extras

def fedT1 (e : Edition) (y : Input) : Int :=
  Annual.fedTax e y.pay.TC (A1 e y) (cppBase1 e y) (eiBase1 e y) (y.pay.P * y.pay.I + annualShare y) y.pay.extras

def provT0 (e : Edition) (y : Input) : Int :=
  Annual.provTax e y.pay.province y.pay.TCP (A0 e y) (Bonus.regCppBase e (asBonus y))
    (Bonus.regEiBase e (asBonus y)) (y.pay.P * y.pay.I) y.pay.extras

/-- Employment income for `K4P` with the increase. Only Yukon uses it. The
calculator takes one period's income, not a year's. -/
def provIncome1 (e : Edition) (y : Input) : Int :=
  if e.quirks.retroYukon then y.pay.I + roundDiv y.R y.N else y.pay.P * y.pay.I + annualShare y

def provT1 (e : Edition) (y : Input) : Int :=
  Annual.provTax e y.pay.province y.pay.TCP (A1 e y) (cppBase1 e y) (eiBase1 e y)
    (provIncome1 e y) y.pay.extras

/-- Annual taxable income at or below `$5,000` with the increase. -/
def isFlat (e : Edition) (y : Input) : Bool := decide (A1 e y ≤ Bonus.flatLimit)

/-- The flat tax, `pct` percent of the increase less `F3`. -/
def flat (pct : Int) (y : Input) : Int := max 0 (roundDiv (pct * (y.R - y.F3)) 100)

/-- A pay with a retroactive increase. `fedB` and `provB`
are the tax on the increase. -/
def deductions (e : Edition) (y : Input) : Bonus.Output :=
  if e.quirks.retroSpread = false then Bonus.deductions e (asBonus y) else
  { fed := roundDiv (fedT0 e y) y.pay.P, prov := roundDiv (provT0 e y) y.pay.P
    fedB := if isFlat e y then flat 10 y else onIncrease y (fedT1 e y) (fedT0 e y)
    provB := if isFlat e y then flat 5 y else onIncrease y (provT1 e y) (provT0 e y)
    cpp := Bonus.C e (asBonus y), cpp2 := Bonus.C2 e (asBonus y), ei := Bonus.EI e (asBonus y) }

/-! ## Quebec -/

def quebecT0 (e : Edition) (y : Input) : Int :=
  Quebec.T1 e y.pay.TC (A0 e.forQuebec y) (Bonus.regCppBase e.forQuebec (asBonus y))
    (Bonus.regEiBase e.forQuebec (asBonus y)) (Quebec.qpipBase e (y.pay.P * Quebec.qpipOn e (y.pay.I + y.pay.adjIP)))
    (y.pay.P * y.pay.I) y.pay.extras

def quebecT1 (e : Edition) (y : Input) : Int :=
  Quebec.T1 e y.pay.TC (A1 e.forQuebec y) (cppBase1 e.forQuebec y) (eiBase1 e.forQuebec y)
    (Quebec.qpipBase e (y.pay.P * Quebec.qpipOn e (y.pay.I + y.pay.adjIP) + Quebec.qpipOn e (annualShare y)))
    (y.pay.P * y.pay.I + annualShare y) y.pay.extras

/-- A Quebec pay with a retroactive increase. Quebec
income tax is the same as for a bonus: WebRAS takes both in one field. -/
def quebec (e : Edition) (y : Input) : Quebec.BonusOutput :=
  if e.quirks.retroSpread = false then Quebec.bonus e (asBonus y) else
  { fed := roundDiv (quebecT0 e y) y.pay.P
    fedB := if isFlat e.forQuebec y then flat 10 y else onIncrease y (quebecT1 e y) (quebecT0 e y)
    cpp := Bonus.C e.forQuebec (asBonus y), cpp2 := Bonus.C2 e.forQuebec (asBonus y)
    ei := Bonus.EI e.forQuebec (asBonus y) }

/-! ## Theorems for every edition -/

/-- `F5A` and `F5B` add up to `F5`. -/
theorem F5_split (e : Edition) (y : Input) : F5A e y + F5B e y = Bonus.F5 e (asBonus y) := by
  unfold F5A
  omega

/-- Tax on an increase is never negative. -/
theorem tax_nonneg (e : Edition) (y : Input) :
    0 ≤ (deductions e y).fedB ∧ 0 ≤ (deductions e y).provB ∧ 0 ≤ (quebec e y).fedB := by
  have hb := Bonus.bonusTax_nonneg e (asBonus y)
  have hq := Quebec.fedB_nonneg e (asBonus y)
  simp only [deductions, quebec]
  refine ⟨?_, ?_, ?_⟩ <;> split
  · exact hb.1
  · simp only [onIncrease, flat]; split <;> omega
  · exact hb.2
  · simp only [onIncrease, flat]; split <;> omega
  · exact hq
  · simp only [onIncrease, flat]; split <;> omega

/-- An increase cannot push CPP past the annual maximum. -/
theorem C_cap (e : Edition) (y : Input) (h : y.pay.D ≤ Deduction.cppMaxTotal e y.pay) :
    0 ≤ (deductions e y).cpp ∧ y.pay.D + (deductions e y).cpp ≤ Deduction.cppMaxTotal e y.pay := by
  unfold deductions; split <;> exact Bonus.C_cap e (asBonus y) h

end TaxLean.Retro
