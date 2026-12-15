import TaxLean.Basic

/-!
# Parameters

Everything CRA changes from year to year lives in a `Year` record. The rules
in `Rules/` take a `Year` and contain no dollar amounts of their own, except
where the statute fixes an amount that is not indexed (the Ontario Health
Premium tiers and the Ontario surtax rates).

To add a year, add one file in `Years/` with a `Year` value. See
`Years/Y2027.lean`.
-/

namespace TaxLean

/-- One row of T4127 Table 8.1. -/
structure Bracket where
  /-- Income above this amount is in the bracket. Cents. -/
  threshold : Int
  /-- `R` or `V`. Basis points. -/
  rate : Int
  /-- `K` or `KP`, as published. Cents. -/
  k : Int

/-- A rate table: the first bracket, then the rest in rising order. The
first bracket's threshold is not used. -/
structure Table where
  first : Bracket
  rest : List Bracket

/-- Federal amounts. -/
structure FederalParams where
  brackets : Table
  /-- Basic personal amount `BPAF`: full amount. Cents. -/
  bpaMax : Int
  /-- `BPAF` after the full reduction. Cents. -/
  bpaMin : Int
  /-- Net income where the `BPAF` reduction starts. Cents. -/
  bpaStart : Int
  /-- Net income where the `BPAF` reduction ends. Cents. -/
  bpaEnd : Int
  /-- Canada employment amount `CEA`. Cents. -/
  cea : Int

/-- Canada Pension Plan amounts. -/
structure CppParams where
  /-- Year's maximum pensionable earnings `YMPE`. Cents. -/
  ympe : Int
  /-- Annual basic exemption. Cents. -/
  exemption : Int
  /-- Total employee rate (base plus first additional). Basis points. -/
  rate : Int
  /-- Base rate. Basis points. -/
  baseRate : Int
  /-- Maximum total contribution. Cents. -/
  maxTotal : Int
  /-- Maximum base contribution. Cents. -/
  maxBase : Int
  /-- Year's additional maximum pensionable earnings `YAMPE`. Cents. -/
  yampe : Int
  /-- CPP2 rate. Basis points. -/
  rate2 : Int
  /-- Maximum CPP2 contribution. Cents. -/
  max2 : Int

/-- Employment Insurance amounts. -/
structure EiParams where
  /-- Maximum insurable earnings. Cents. -/
  maxInsurable : Int
  /-- Employee rate. Basis points. -/
  rate : Int
  /-- Maximum employee premium. Cents. -/
  maxPremium : Int

/-- Ontario amounts. -/
structure OntarioParams where
  brackets : Table
  /-- Basic personal amount. Cents. -/
  basicAmount : Int
  /-- `T4` above which the 20% surtax applies. Cents. -/
  surtax1 : Int
  /-- `T4` above which the further 36% surtax applies. Cents. -/
  surtax2 : Int
  /-- Tax reduction base `S2`. Cents. -/
  reductionBase : Int

/-- Everything for one calendar year. -/
structure Year where
  fed : FederalParams
  cpp : CppParams
  ei : EiParams
  on : OntarioParams

/-- First additional CPP rate: total less base. Basis points. -/
def CppParams.addRate (c : CppParams) : Int := c.rate - c.baseRate

end TaxLean
