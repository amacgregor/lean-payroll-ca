import TaxLean.Rules.Federal
import TaxLean.Rules.Deduction
import TaxLean.Rules.Commission

/-!
# Basic personal amounts that depend on income

When an employee has filed no TD1, T4127 sets the claim amounts `TC` and
`TCP` to the basic personal amount. Three of those amounts fall as net income
rises:

* `BPAF`, federal: from the full amount to the minimum, between the fourth
  and fifth federal thresholds.
* `BPAMB`, Manitoba: from the full amount to zero, between `$200,000` and
  `$400,000`.
* `BPAYT`, Yukon: equal to `BPAF`.

T4127 rounds the result to the cent, half up. Net income `NI` is `A + HD`.

CRA's calculator does not do this. It uses the claim amount that is typed in,
and shows the full amount by default. So nothing in this file is checked
against the calculator; it follows the T4127 text only.

`Rules/Federal.lean` has the exact, unrounded `BPAF`. `BpafRounded` ties the
two together.
-/

namespace TaxLean

/-- An amount that is `top` up to `start`, `floor` from `stop`, and falls in
a straight line between. Rounded to the cent, half up. -/
def slideAmount (top floor start stop ni : Int) : Int :=
  if ni ≤ start then top
  else if ni < stop then roundDiv (top * (stop - start) - (top - floor) * (ni - start)) (stop - start)
  else floor

namespace FederalParams

/-- `BPAF` at net income `ni`. Cents. -/
def BPAF (f : FederalParams) (ni : Int) : Int :=
  slideAmount f.bpaMax f.bpaMin f.bpaStart f.bpaEnd ni

/-- `BPAF` is the exact amount rounded to the cent: the two differ by at most
half a cent. -/
def BpafRounded (f : FederalParams) : Prop :=
  ∀ ni : Int, -f.bpaSpan ≤ 2 * (f.BPAF ni * f.bpaSpan - f.bpaScaled ni) ∧
    2 * (f.BPAF ni * f.bpaSpan - f.bpaScaled ni) ≤ f.bpaSpan

/-- `BPAF` stays between its minimum and its full amount. -/
def BpafBounds (f : FederalParams) : Prop :=
  ∀ ni : Int, f.bpaMin ≤ f.BPAF ni ∧ f.BPAF ni ≤ f.bpaMax

/-- `BPAF` never rises with income. -/
def BpafAntitone (f : FederalParams) : Prop :=
  ∀ a b : Int, a ≤ b → f.BPAF b ≤ f.BPAF a

end FederalParams

/-- A province's basic personal amount at net income `ni`, given the federal
`BPAF` at that income. Cents. -/
def ProvinceParams.claimAmount (p : ProvinceParams) (bpaf ni : Int) : Int :=
  match p.claim with
  | .fixed => p.basicAmount
  | .federal => bpaf
  | .slide floor start stop => slideAmount p.basicAmount floor start stop ni

/-- Every province's basic personal amount is between zero and its full
amount, at every income. -/
def ClaimBounds (e : Edition) : Prop :=
  ∀ (p : Province) (ni : Int),
    0 ≤ (e.prov p).claimAmount (e.fed.BPAF ni) ni ∧
    (e.prov p).claimAmount (e.fed.BPAF ni) ni ≤ (e.prov p).basicAmount

/-- No province's basic personal amount rises with income. -/
def ClaimAntitone (e : Edition) : Prop :=
  ∀ (p : Province) (a b : Int), a ≤ b →
    (e.prov p).claimAmount (e.fed.BPAF b) b ≤ (e.prov p).claimAmount (e.fed.BPAF a) a

namespace Deduction

/-- `NI`: net income for the year. -/
def NI (e : Edition) (x : Input) : Int := A e x + x.extras.HD

/-- `TC` when no federal TD1 is on file: `BPAF` at this employee's net
income. -/
def formulaTC (e : Edition) (x : Input) : Int := e.fed.BPAF (NI e x)

/-- `TCP` when no provincial TD1 is on file. -/
def formulaTCP (e : Edition) (x : Input) : Int :=
  (prov e x).claimAmount (formulaTC e x) (NI e x)

/-- The same employee with `TC` and `TCP` set by the T4127 formulas, as for
an employee who has filed no TD1. -/
def withFormulaClaims (e : Edition) (x : Input) : Input :=
  { x with TC := formulaTC e x, TCP := formulaTCP e x }

/-- The claim amounts do not feed back into taxable income, so applying the
formulas twice changes nothing. -/
theorem withFormulaClaims_idem (e : Edition) (x : Input) :
    withFormulaClaims e (withFormulaClaims e x) = withFormulaClaims e x := rfl

/-- Below the income where `BPAF` starts to fall, the formula gives the full
federal amount, which is what `basic` uses. -/
theorem formulaTC_full (e : Edition) (x : Input) (h : NI e x ≤ e.fed.bpaStart) :
    formulaTC e x = e.fed.bpaMax := by
  simp [formulaTC, FederalParams.BPAF, slideAmount, h]

end Deduction

namespace Commission

/-- `TC` for an employee paid by commission with no federal TD1: `BPAF` at
the net income from Form TD1X. -/
def formulaTC (e : Edition) (x : Input) : Int := e.fed.BPAF (A e x + x.extras.HD)

/-- `TCP` for an employee paid by commission with no provincial TD1. -/
def formulaTCP (e : Edition) (x : Input) : Int :=
  (e.prov x.province).claimAmount (formulaTC e x) (A e x + x.extras.HD)

end Commission

end TaxLean
