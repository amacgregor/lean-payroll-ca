import TaxLean.Rules.Provinces

/-!
# Deductions and credits that most employees do not have

T4127 factors that come from Form TD1 or from a letter of a tax services
office. All are for the whole year, and zero when they are not given:

* `HD`, the deduction for living in a prescribed zone, and `F1`, other
  approved deductions. Both come off annual taxable income `A`.
* `K3` and `K3P`, other approved credits. They are amounts of tax, so no rate
  is applied to them. CRA's calculator does the same with the amounts typed
  in (`pdoc/2027-01/extras1.json`).
* `LCF` and `LCP`, the credits for buying shares of a labour-sponsored fund.
  CRA's calculator does not have them, so they follow the T4127 text only,
  on an annual basis.
* `Y`, what dependants add to the Ontario tax reduction.

Two more factors are for the pay period and are fields of the pay: `F2`,
alimony or maintenance, and `L`, the extra tax an employee asks for. `L` is
withheld on top of the calculated tax and changes nothing else. CRA's
calculator shows it on its own line.
-/

namespace TaxLean

/-- Annual amounts. Money is in cents. -/
structure Extras where
  /-- `HD`: deduction for living in a prescribed zone, from Form TD1. -/
  HD : Int := 0
  /-- `F1`: other annual deductions, such as child care and support. -/
  F1 : Int := 0
  /-- `K3`: other federal credits, as amounts of tax. -/
  K3 : Int := 0
  /-- `K3P`: other provincial credits, as amounts of tax. -/
  K3P : Int := 0
  /-- Cost of labour-sponsored fund shares with a federal credit. -/
  fund : Int := 0
  /-- Cost of labour-sponsored fund shares with a provincial credit. -/
  fundP : Int := 0
  /-- Dependants under 19 plus dependants with a disability, for Ontario. -/
  dependants : Int := 0
  deriving DecidableEq, Repr

namespace Extras

/-- `LCF` for the year: 15% of the cost, up to `$750`. -/
def LCF (x : Extras) : Int := min 75000 (roundDiv (15 * x.fund) 100)

/-- `LCP` for the year. Four provinces have the credit. The rates and limits
are the same in every edition on file. -/
def LCP (x : Extras) : Province → Int
  | .MB => min 180000 (roundDiv (15 * x.fundP) 100)
  | .NB => min 200000 (roundDiv (20 * x.fundP) 100)
  | .NS => min 200000 (roundDiv (20 * x.fundP) 100)
  | .SK => min 87500 (roundDiv (175 * x.fundP) 1000)
  | _ => 0

/-- Annual deductions from income. -/
def deductions (x : Extras) : Int := x.HD + x.F1

/-- The fund credits are never more than the published limits. -/
theorem fund_limits (x : Extras) (p : Province) : x.LCF ≤ 75000 ∧ x.LCP p ≤ 200000 := by
  unfold LCF LCP
  constructor
  · omega
  · cases p <;> simp only <;> omega

end Extras
end TaxLean
