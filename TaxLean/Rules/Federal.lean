import TaxLean.Rules.Brackets

/-!
# Federal basic personal amount

T4127 reduces the basic personal amount `BPAF` from its full amount to its
minimum as net income goes from `bpaStart` to `bpaEnd`. The credit is the
lowest federal rate times `BPAF`. The reduction uses an unrounded ratio, so
the amounts below are scaled by the width of that income range to stay in the
integers.

Assumption: net income equals taxable income (the deduction `HD` is zero).
-/

namespace TaxLean.FederalParams

/-- Width of the income range over which `BPAF` is reduced. Cents. -/
def bpaSpan (f : FederalParams) : Int := f.bpaEnd - f.bpaStart

/-- `BPAF` in cents, times `bpaSpan`. -/
def bpaScaled (f : FederalParams) (ni : Int) : Int :=
  if ni ≤ f.bpaStart then f.bpaMax * f.bpaSpan
  else if ni < f.bpaEnd then f.bpaMax * f.bpaSpan - (f.bpaMax - f.bpaMin) * (ni - f.bpaStart)
  else f.bpaMin * f.bpaSpan

/-- Statutory tax less the basic personal credit. Micro-dollars times
`bpaSpan`. Not clamped at zero. -/
def net (f : FederalParams) (a : Int) : Int :=
  f.bpaSpan * f.brackets.statutory a - f.brackets.first.rate * f.bpaScaled a

/-- `BPAF` never rises with income. -/
def BpaAntitone (f : FederalParams) : Prop :=
  ∀ a b : Int, a ≤ b → f.bpaScaled b ≤ f.bpaScaled a

/-- `BPAF` stays between its minimum and its full amount. -/
def BpaBounds (f : FederalParams) : Prop :=
  ∀ a : Int, f.bpaMin * f.bpaSpan ≤ f.bpaScaled a ∧ f.bpaScaled a ≤ f.bpaMax * f.bpaSpan

/-- Tax net of the personal credit never goes down when income goes up. -/
def NetMono (f : FederalParams) : Prop :=
  ∀ a b : Int, a ≤ b → f.net a ≤ f.net b

/-- Even with the loss of the personal amount, no extra dollar is taxed at
more than the top rate. -/
def NetMarginal (f : FederalParams) : Prop :=
  ∀ a b : Int, a ≤ b → f.net b - f.net a ≤ f.brackets.topRate * f.bpaSpan * (b - a)

end TaxLean.FederalParams
