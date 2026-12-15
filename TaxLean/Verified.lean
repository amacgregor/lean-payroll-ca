import TaxLean.Rules.Federal
import TaxLean.Rules.Deduction

/-!
# What "verified" means for a year

`Verified y` collects every property a year's amounts must satisfy. Each
year proves it with one line:

    theorem verified : Verified y2027 := by verify_year y2027

If CRA publishes an amount that breaks a property, that line fails to build
and names the property.
-/

namespace TaxLean

open Deduction

/-- All per-year properties. -/
structure Verified (y : Year) : Prop where
  /-- Federal table: thresholds and rates rise. -/
  fedRising : y.fed.brackets.rising = true
  /-- Federal table: each `K` is the exact constant rounded to the dollar. -/
  fedKRounded : y.fed.brackets.kRounded = true
  fedClose : y.fed.brackets.Close
  fedStatutoryMono : y.fed.brackets.StatutoryMono
  fedStatutoryMarginal : y.fed.brackets.StatutoryMarginal
  fedDipBound : y.fed.brackets.DipBound
  /-- Ontario table: thresholds and rates rise. -/
  onRising : y.on.brackets.rising = true
  /-- Ontario table: each `KP` is the exact constant rounded to the dollar. -/
  onKRounded : y.on.brackets.kRounded = true
  onClose : y.on.brackets.Close
  onStatutoryMono : y.on.brackets.StatutoryMono
  onStatutoryMarginal : y.on.brackets.StatutoryMarginal
  onDipBound : y.on.brackets.DipBound
  bpaAntitone : y.fed.BpaAntitone
  bpaBounds : y.fed.BpaBounds
  netMono : y.fed.NetMono
  netMarginal : y.fed.NetMarginal
  maximumsConsistent : MaximumsConsistent y
  cppMono : CppMono y
  eiMono : EiMono y
  cpp2ZeroBelowYmpe : Cpp2ZeroBelowYmpe y

/-- Unfolds a year's amounts and every rule into plain integer arithmetic. -/
macro "unfold_year " y:ident : tactic =>
  `(tactic| simp only [$y:ident,
      Table.Close, Table.StatutoryMono, Table.StatutoryMarginal, Table.DipBound,
      Table.published, Table.publishedFrom, Table.statutory, Table.statutoryFrom,
      Table.rateTax, Table.rateTaxFrom, Table.topRate, Table.topRateFrom,
      FederalParams.BpaAntitone, FederalParams.BpaBounds, FederalParams.NetMono,
      FederalParams.NetMarginal, FederalParams.bpaScaled, FederalParams.bpaSpan,
      FederalParams.net, CppParams.addRate,
      MaximumsConsistent, CppMono, EiMono, Cpp2ZeroBelowYmpe, NetPayNonneg,
      basic, netPay, fedTax, onTax, fedAnnual, onAnnual, onBasic, k1, k2, k4, k1p, k2p,
      fedLow, onLow, cppCreditBase, eiCreditBase, annualIncome, taxablePeriod, f5,
      cpp, cpp2, ei, cppExemption,
      Ontario.surtax, Ontario.healthPremium, Ontario.reduction,
      over, lesser, roundDiv])

/-- Proves one per-year property. -/
macro "year_arith " y:ident : tactic =>
  `(tactic| first
      | decide
      | (unfold_year $y; intros; tax_arith))

/-- Proves `Verified y`. -/
macro "verify_year " y:ident : tactic =>
  `(tactic| (constructor <;> year_arith $y))

end TaxLean
