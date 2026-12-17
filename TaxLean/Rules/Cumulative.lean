import TaxLean.Rules.Quebec

/-!
# Pay that varies: T4127 Option 2

T4127 Chapter 5, "Tax formulas based on cumulative averaging". The pay so far
this year is projected over the whole year, the annual tax on that is worked
out, and the part for the periods so far, less the tax already withheld, is
the tax on this pay.

CRA's calculator does not have this option, so nothing here is checked
against it. The rules follow the T4127 text, and Chapter 5's own example is
replayed below. Where the text does not say how to round, the rounding is the
one found for Option 1: each product of a rate and an amount to the cent. The
annual tax formulas are the same definitions as for Option 1.

CPP, CPP2 and EI are the usual ones for the pay. `PE` and `IE`, pensionable and
insurable earnings so far, are `I + IYTD` unless the pay has amounts that are
not both (`Deduction.Input.adjPI` and the fields after it).

T4127 gives one amount `T` for federal and provincial tax together. It
compares it with all the tax withheld so far, so there is no separate federal
and provincial amount here.

In Quebec this is the federal tax only. For Quebec income tax see
`QuebecTax.cumulative`.
-/

namespace TaxLean.Cumulative

/-- `S1 × amount`, where `S1` is total periods over periods so far. -/
def project (total n amount : Int) : Int := roundDiv (total * amount) n

/-- A pay, and what came before it this year. Money is in cents. The
year-to-date amounts do not include this pay. -/
structure Input where
  /-- This pay, with any bonus paid now and the bonuses before it. -/
  now : Bonus.Input
  /-- The number of this pay period: 1 for the first. -/
  n : Int
  /-- Pay periods in `S1`: usually `P`, or fewer for an employee who does not
  work all of them. To start again after a change of tax rates or of
  employer, T4127 resets `S1`: count `n` from 1 and give year-to-date amounts
  from that point. -/
  total : Int
  /-- Pay so far, without bonuses. -/
  IYTD : Int := 0
  FYTD : Int := 0
  F2YTD : Int := 0
  /-- `F5A` so far: CPP additional contributions on pay other than bonuses. -/
  F5AYTD : Int := 0
  U1YTD : Int := 0
  /-- `M`: tax withheld so far on pay other than bonuses, without `L`. -/
  M : Int := 0
  /-- `M1`: tax withheld so far on bonuses. -/
  M1 : Int := 0
  /-- What pensionable, insurable and QPIP-eligible earnings before this pay
  have more than `IYTD`. -/
  adjPIYTD : Int := 0
  adjIEYTD : Int := 0
  adjIPYTD : Int := 0

/-- Pay so far with this pay: `I` of Chapter 5. -/
def pay (z : Input) : Int := z.now.pay.I + z.IYTD

/-- Taxable pay so far: `I − F − F2 − F5A − U1`, with the year-to-date
amounts. -/
def taxable (e : Edition) (z : Input) : Int :=
  pay z - (z.now.pay.F + z.FYTD) - (z.now.pay.F2 + z.F2YTD)
    - (Bonus.F5A e z.now + z.F5AYTD) - (z.now.pay.U1 + z.U1YTD)

/-- `A`, projected annual taxable income, without the bonus payable now. -/
def A (e : Edition) (z : Input) : Int :=
  max 0 (project z.total z.n (taxable e z) + (z.now.B1 - z.now.F4 - z.now.F5BYTD)
    - z.now.pay.extras.deductions)

/-- `A` with the bonus payable now. -/
def AB (e : Edition) (z : Input) : Int :=
  max 0 (project z.total z.n (taxable e z) + (z.now.B1 - z.now.F4 - z.now.F5BYTD)
    - z.now.pay.extras.deductions + (z.now.B - z.now.F3 - Bonus.F5B e z.now))

/-- Projected annual pay, with `bonus` on top. `adj` is what the earnings that
are wanted have more than the pay: zero for the pay itself. -/
def annualPay (z : Input) (bonus : Int) (adj : Int := 0) : Int :=
  project z.total z.n (pay z + adj) + bonus

/-- CPP credit base on projected annual pay. -/
def cppBase (e : Edition) (z : Input) (bonus : Int) : Int :=
  min (Deduction.cppMaxBase e z.now.pay)
    (max 0 (roundDiv (e.cpp.baseRate * (annualPay z bonus (z.now.pay.adjPI + z.adjPIYTD) - e.cpp.exemption)) 10000))

/-- EI credit base on projected annual pay. -/
def eiBase (e : Edition) (z : Input) (bonus : Int) : Int :=
  min e.ei.maxPremium (roundDiv (e.ei.rate * annualPay z bonus (z.now.pay.adjIE + z.adjIEYTD)) 10000)

/-- `T1 + T2` on annual taxable income `a`, with `bonus` in the year's pay. -/
def annualTax (e : Edition) (z : Input) (a bonus : Int) : Int :=
  Annual.fedTax e z.now.pay.TC a (cppBase e z bonus) (eiBase e z bonus) (annualPay z bonus) z.now.pay.extras
  + Annual.provTax e z.now.pay.province z.now.pay.TCP a (cppBase e z bonus) (eiBase e z bonus)
      (annualPay z bonus) z.now.pay.extras

/-- `T1` for an employee in Quebec, federal tax only. -/
def quebecAnnualTax (e : Edition) (z : Input) (a bonus : Int) : Int :=
  Quebec.T1 e z.now.pay.TC a (cppBase e.forQuebec z bonus) (eiBase e.forQuebec z bonus)
    (Quebec.qpipBase e (Quebec.qpipOn e (annualPay z bonus (z.now.pay.adjIP + z.adjIPYTD)))) (annualPay z bonus) z.now.pay.extras

/-- `T` without `L`: `(annual tax − M1) / S1 − M`, never negative. -/
def periodTax (total n annual M M1 : Int) : Int :=
  max 0 (roundDiv ((annual - M1) * n) total - M)

/-- Tax on this pay, without the extra tax `L`. -/
def tax (e : Edition) (z : Input) : Int :=
  periodTax z.total z.n (annualTax e z (A e z) z.now.B1) z.M z.M1

/-- `TB`: tax on the bonus payable now, never negative. -/
def bonusTax (e : Edition) (z : Input) : Int :=
  max 0 (annualTax e z (AB e z) (z.now.B1 + z.now.B) - annualTax e z (A e z) z.now.B1)

/-- Federal tax on this pay in Quebec, without `L`. -/
def quebecTax (e : Edition) (z : Input) : Int :=
  periodTax z.total z.n (quebecAnnualTax e z (A e.forQuebec z) z.now.B1) z.M z.M1

/-- Federal tax on the bonus payable now, in Quebec. -/
def quebecBonusTax (e : Edition) (z : Input) : Int :=
  max 0 (quebecAnnualTax e z (AB e.forQuebec z) (z.now.B1 + z.now.B)
    - quebecAnnualTax e z (A e.forQuebec z) z.now.B1)

/-! ## The example in Chapter 5

`$20,000` in 20 pays, then `$500`, with 26 pays in the year. The tax amounts
are made up, as T4127 says. -/

example : project 26 21 2050000 = 2538095 := by decide
example : periodTax 26 21 356017 273640 0 = 13912 := by decide

/-! ## Theorems for every edition -/

/-- Tax is never negative. -/
theorem tax_nonneg (e : Edition) (z : Input) :
    0 ≤ tax e z ∧ 0 ≤ bonusTax e z ∧ 0 ≤ quebecTax e z ∧ 0 ≤ quebecBonusTax e z := by
  unfold tax bonusTax quebecTax quebecBonusTax periodTax
  omega

/-- In the last pay period the year settles: the tax withheld over the year
is the annual tax, to the cent, unless more than that was already withheld. -/
theorem settles (total annual M M1 : Int) (h : 0 < total) (hM : M + M1 ≤ annual) :
    M + M1 + periodTax total total annual M M1 = annual := by
  have hr : roundDiv ((annual - M1) * total) total = annual - M1 := by
    unfold roundDiv
    have h2 : 2 * ((annual - M1) * total) + total = total + (2 * total) * (annual - M1) := by
      rw [Int.mul_comm (annual - M1) total, Int.mul_assoc]; omega
    rw [h2, Int.add_mul_ediv_left _ _ (by omega), Int.ediv_eq_zero_of_lt (by omega) (by omega)]
    omega
  unfold periodTax
  rw [hr]
  omega

end TaxLean.Cumulative
