import TaxLean.Rules.Deduction

/-!
# Annual tax from its inputs

`Rules/Deduction.lean` computes annual tax for a salaried pay period. Bonuses
and commission pay use the same tax formulas on a different annual income
and different CPP and EI credit bases. This file states the formulas once,
as functions of those inputs:

* `a`: annual taxable income, factor `A`
* `cb`, `eb`: the annual base CPP contribution and EI premium that the
  credits `K2` and `K2P` are computed on
* `inc`: annual employment income, for the Canada employment credit
* `tc`, `tcp`: the claim amounts
* `x`: deductions and credits that most employees do not have. `a` is already
  less `HD` and `F1`.

`fedTax_salary` and `provTax_salary` show that the salaried rules are these
functions at the salaried inputs.
-/

namespace TaxLean.Annual

/-- `T1`: annual federal tax. -/
def fedTax (e : Edition) (tc a cb eb inc : Int) (x : Extras := {}) : Int :=
  max 0 (max 0 (e.fed.brackets.rateTax a
    - roundDiv (e.fed.brackets.first.rate * tc) 10000
    - (roundDiv (e.fed.brackets.first.rate * cb) 10000 + roundDiv (e.fed.brackets.first.rate * eb) 10000)
    - x.K3
    - roundDiv (e.fed.brackets.first.rate * min inc e.fed.cea) 10000) - x.LCF)

/-- `K1P`: the credit for the provincial claim amount. -/
def K1P (e : Edition) (province : Province) (tcp : Int) : Int :=
  roundDiv ((e.prov province).brackets.first.rate * tcp) 10000

/-- `K2P`: the provincial credit for CPP and EI. -/
def K2P (e : Edition) (province : Province) (cb eb : Int) : Int :=
  roundDiv ((e.prov province).brackets.first.rate * cb) 10000
    + roundDiv ((e.prov province).brackets.first.rate * eb) 10000

/-- `T4`: basic provincial tax. -/
def T4 (e : Edition) (province : Province) (tcp a cb eb inc : Int) (x : Extras := {}) : Int :=
  max 0 ((e.prov province).brackets.rateTax a - K1P e province tcp - K2P e province cb eb - x.K3P
    - (e.prov province).rule.K4P (e.prov province).brackets.first.rate inc e.fed.cea
    - (e.prov province).rule.K5P (K1P e province tcp + K2P e province cb eb))

/-- `T2`: annual provincial tax. -/
def provTax (e : Edition) (province : Province) (tcp a cb eb inc : Int) (x : Extras := {}) : Int :=
  max 0 (T4 e province tcp a cb eb inc x
    + (e.prov province).rule.V1 (T4 e province tcp a cb eb inc x)
    + (e.prov province).rule.V2 a
    - ((e.prov province).rule.withDependants x.dependants).S
        (T4 e province tcp a cb eb inc x + (e.prov province).rule.V1 (T4 e province tcp a cb eb inc x))
        (a + (if e.quirks.bcReductionBeforeHD then x.HD else 0))
    - x.LCP province)

open Deduction in
/-- The salaried `T1` is `fedTax` at the salaried inputs. -/
theorem fedTax_salary (e : Edition) (x : Deduction.Input) :
    T1 e x = fedTax e x.TC (A e x) (cppCreditBase e x) (eiCreditBase e x) (x.P * x.I) x.extras := rfl

open Deduction in
/-- The salaried `T2` is `provTax` at the salaried inputs. -/
theorem provTax_salary (e : Edition) (x : Deduction.Input) :
    T2 e x = provTax e x.province x.TCP (A e x) (cppCreditBase e x) (eiCreditBase e x) (x.P * x.I) x.extras := rfl

/-- Annual federal tax is never negative. -/
theorem fedTax_nonneg (e : Edition) (tc a cb eb inc : Int) (x : Extras) :
    0 ≤ fedTax e tc a cb eb inc x := by
  unfold fedTax
  omega

/-- Annual provincial tax is never negative. -/
theorem provTax_nonneg (e : Edition) (province : Province) (tcp a cb eb inc : Int) (x : Extras) :
    0 ≤ provTax e province tcp a cb eb inc x := by
  unfold provTax
  omega

end TaxLean.Annual
