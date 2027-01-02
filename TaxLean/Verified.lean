import TaxLean.Rules.Federal
import TaxLean.Rules.Deduction
import TaxLean.Rules.Claims

/-!
# What "verified" means for an edition

`Verified e` collects every property an edition's amounts must satisfy. Each
edition proves it with one line:

    theorem verified : Verified jan2027 := by verify_edition jan2027

If CRA publishes an amount that breaks a property, that line fails to build
and names the property.
-/

namespace TaxLean

open Deduction

/-- All per-edition properties. The provincial ones hold for every covered
province. -/
structure Verified (e : Edition) : Prop where
  /-- Federal table: thresholds and rates rise. -/
  fedRising : e.fed.brackets.rising = true
  /-- Federal table: each `K` is the exact constant rounded to the dollar. -/
  fedKRounded : e.fed.brackets.kRounded = true
  fedClose : e.fed.brackets.Close
  fedStatutoryMono : e.fed.brackets.StatutoryMono
  fedStatutoryMarginal : e.fed.brackets.StatutoryMarginal
  fedDipBound : e.fed.brackets.DipBound
  /-- Provincial tables: thresholds and rates rise. -/
  provRising : ∀ p, (e.prov p).brackets.rising = true
  /-- Provincial tables: each `KP` is the exact constant rounded to the dollar. -/
  provKRounded : ∀ p, (e.prov p).brackets.kRounded = true
  provClose : ∀ p, (e.prov p).brackets.Close
  provStatutoryMono : ∀ p, (e.prov p).brackets.StatutoryMono
  provStatutoryMarginal : ∀ p, (e.prov p).brackets.StatutoryMarginal
  provDipBound : ∀ p, (e.prov p).brackets.DipBound
  bpaAntitone : e.fed.BpaAntitone
  bpaBounds : e.fed.BpaBounds
  netMono : e.fed.NetMono
  netMarginal : e.fed.NetMarginal
  /-- `BPAF`, rounded to the cent, is within half a cent of the exact amount. -/
  bpafRounded : e.fed.BpafRounded
  bpafBounds : e.fed.BpafBounds
  bpafAntitone : e.fed.BpafAntitone
  /-- Each province's basic personal amount stays between zero and its full
  amount, at every income. -/
  claimBounds : ClaimBounds e
  /-- No province's basic personal amount rises with income. -/
  claimAntitone : ClaimAntitone e
  maximumsConsistent : MaximumsConsistent e
  cMono : CMono e
  eiMono : EIMono e
  c2ZeroBelowYmpe : C2ZeroBelowYmpe e

/-- Unfolds an edition's amounts and every rule into plain integer
arithmetic. -/
macro "unfold_edition " e:ident : tactic =>
  `(tactic| simp only [$e:ident, Edition.prov,
      Table.Close, Table.StatutoryMono, Table.StatutoryMarginal, Table.DipBound,
      Table.published, Table.publishedFrom, Boundary.below, decide_eq_true_eq, Table.statutory, Table.statutoryFrom,
      Table.rateTax, Table.rateTaxFrom, Table.topRate, Table.topRateFrom,
      FederalParams.BpaAntitone, FederalParams.BpaBounds, FederalParams.NetMono,
      FederalParams.NetMarginal, FederalParams.bpaScaled, FederalParams.bpaSpan,
      FederalParams.net, CppParams.addRate,
      FederalParams.BpafRounded, FederalParams.BpafBounds, FederalParams.BpafAntitone,
      FederalParams.BPAF, ClaimBounds, ClaimAntitone, ProvinceParams.claimAmount, slideAmount,
      MaximumsConsistent, CMono, EIMono, C2ZeroBelowYmpe, NetPayNonneg,
      basic, netPay, fedTax, provTax, T1, T3, T2, T4, V1, V2, S, K1, K2, K4, K1P, K2P, K4P, K5P,
      fedLow, provLow, Extras.LCF, Extras.LCP, Extras.deductions, ProvRule.withDependants, Deduction.prov, cppCreditBase, eiCreditBase, cppBaseText, eiBaseText, eiReached, eiMoved, EIMoved, eiRegular, cppRunning, eiRunning, EIuncapped, A, taxablePeriod, F5,
      C, C2, W, EI, exemptionFor, cppExemption, cppMaxTotal, lessOther, cppMaxBase, baseAfterMove, cppCeilingBase, cppMax2, cppYmpe, prorate,
      ProvRule.V1, ProvRule.V2, ProvRule.S, ProvRule.K4P, ProvRule.K5P, ProvRule.healthPremium,
      over, lesser, cppRegular, ↓reduceIte, roundDiv])

/-- Proves one per-edition property. -/
macro "edition_arith " e:ident : tactic =>
  `(tactic| first
      | decide
      | exact cMono_of _ (by decide)
      | exact eiMono_of _ (by decide)
      | (unfold_edition $e; (try simp only [centUp_eq, roundDiv]); intros; tax_arith)
      | (intro p; cases p <;> first | decide | (unfold_edition $e; (try simp only [centUp_eq, roundDiv]); intros; tax_arith)))

/-- Proves `Verified e`. -/
macro "verify_edition " e:ident : tactic =>
  `(tactic| (constructor <;> edition_arith $e))

end TaxLean
