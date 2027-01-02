import TaxLean.Basic

/-!
# Parameters

Everything CRA changes between editions of T4127 lives in an `Edition`
record. CRA publishes an edition for January 1 and, in some years, another
for July 1, so an edition is keyed by the date it takes effect, not by year.

The rules in `Rules/` take an `Edition` and contain no dollar amounts of
their own, except where the statute fixes an amount that is not indexed (the
Ontario Health Premium tiers and the Ontario surtax rates).

To add an edition, add a file in `amounts/` and run `scripts/gen_amounts.py`.
-/

namespace TaxLean

/-- A calendar date. -/
structure Date where
  year : Nat
  month : Nat
  day : Nat
  deriving DecidableEq, Repr

/-- `a` is on or before `b`. -/
def Date.le (a b : Date) : Bool :=
  a.year < b.year || (a.year == b.year && (a.month < b.month || (a.month == b.month && a.day ≤ b.day)))

/-- The provinces and territories the rules cover: all except Quebec, which
has its own provincial tax formulas outside T4127. -/
inductive Province where
  | AB | BC | MB | NB | NL | NS | NT | NU | ON | PE | SK | YT
  deriving DecidableEq, Repr

/-- One row of T4127 Table 8.1. -/
structure Bracket where
  /-- Where the bracket starts. `Table.boundary` says whether income of exactly this amount is
  in this bracket or in the one below. Cents. -/
  threshold : Int
  /-- `R` or `V`. Basis points. -/
  rate : Int
  /-- `K` or `KP`, as published. Cents. -/
  k : Int

/-- Which bracket has the income that is exactly at a threshold. T4127 and TP-1015.F differ. -/
inductive Boundary where
  /-- The higher bracket, in T4127's federal and provincial tables. "What's new" in the 122nd edition
  (January 2026): "for income under $58,523, the tax rate is 14%" and "for income of $258,482 and
  over, the tax rate is 33%".

  T4127 says this of the first and last thresholds. Of the ones between it says "from $117,045 to
  $181,440" and "from $181,440 to $258,482", and the higher bracket is the reading that agrees with
  the other two. It has such lines only for the tables that an edition changes. Table 8.1 doesn't
  say, and the January 2027 edition has nothing else, so for other tables and for that edition this
  is inferred. `docs/sources.md` has the lines of each edition. -/
  | startsBracket
  /-- The lower bracket, in Quebec's table. TP-1015.F (2026): "Not more than $54,345" and "More than
  $54,345, but not more than $108,680". Every edition on file says so. -/
  | endsBracket
  deriving DecidableEq, Repr

/-- Whether income `a` is in a bracket below the threshold `t`. -/
def Boundary.below : Boundary → Int → Int → Bool
  | .startsBracket, t, a => decide (a < t)
  | .endsBracket, t, a => decide (a ≤ t)

/-- A rate table: the first bracket, then the rest in rising order. The
first bracket's threshold is not used. -/
structure Table where
  boundary : Boundary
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
  /-- Whether a positive contribution is at least one cent. TP-1015.F says so for
  QPP; T4127 does not for CPP. See `Quirks.oneCent` and `Quirks.qppToZero`. -/
  minCent : Bool := false

/-- Employment Insurance amounts. -/
structure EiParams where
  /-- Maximum insurable earnings. Cents. -/
  maxInsurable : Int
  /-- Employee rate. Basis points. -/
  rate : Int
  /-- Maximum employee premium. Cents. -/
  maxPremium : Int
  /-- Whether a positive premium is at least one cent. See `Quirks.oneCent`. -/
  minCent : Bool := false

/-- Quebec's health services fund, from TP-1015.F section 5. -/
structure HsfParams where
  /-- Total payroll from which the rate no longer rises. Cents. -/
  upper : Int
  /-- The constant and the factor of `S` in `W`, in ten-thousandths of a
  percent: `1.2662 + (0.3838 × S)` is 12662 and 3838. -/
  base : Int
  slope : Int
  /-- The same for the primary and manufacturing sectors. -/
  primaryBase : Int
  primarySlope : Int
  /-- Rate for public sector employers, in hundredths of a percent. -/
  publicRate : Int

/-- What differs for an employee in Quebec: the federal side from T4127, and
Quebec income tax from Revenu Québec's TP-1015.F. The other QPP and EI
amounts are the CPP and EI ones. -/
structure QuebecParams where
  /-- QPP total employee rate (base plus first additional). Basis points. -/
  qppRate : Int
  /-- QPP base rate. Basis points. -/
  qppBaseRate : Int
  /-- Maximum total QPP contribution. Cents. -/
  qppMaxTotal : Int
  /-- Maximum base QPP contribution. Cents. -/
  qppMaxBase : Int
  /-- EI employee rate in Quebec. Basis points. -/
  eiRate : Int
  /-- Maximum EI premium in Quebec. Cents. -/
  eiMaxPremium : Int
  /-- QPIP maximum insurable earnings. Cents. -/
  qpipMaxInsurable : Int
  /-- QPIP employee rate, in parts per 100,000: `0.00430` is 430. -/
  qpipRate : Int
  /-- Maximum QPIP employee premium. Cents. -/
  qpipMaxPremium : Int
  /-- QPIP employer rate, in parts per 100,000. -/
  qpipEmployerRate : Int
  /-- Maximum QPIP employer premium. Cents. -/
  qpipEmployerMax : Int
  /-- The employer's contribution to the health services fund. -/
  hsf : HsfParams
  /-- Federal tax abatement for Quebec, in parts per 1,000. -/
  abatement : Int
  /-- Quebec income tax: thresholds, rates `T` and constants `K`. -/
  brackets : Table
  /-- Basic personal amount, for an employee with no TP-1015.3-V. Cents. -/
  basicAmount : Int
  /-- Maximum deduction for workers for the year. Cents. -/
  workersMax : Int
  /-- Whether section 2.2 (pay that varies) limits the deduction for workers to
  the year's share so far, `÷ S1`. The guide does from 2025. -/
  workersByPeriod : Bool

/-- What a province adds on top of the shared `T4` formula. Each case holds
that province's own amounts. A new province with its own surtax, premium or
reduction gets a new case here and in `Rules/Provinces.lean`. -/
inductive ProvRule where
  /-- No surtax, premium, reduction or extra credit. -/
  | plain
  /-- Alberta: the supplemental tax credit `K5P`. The amount that `K1P + K2P`
  must pass before the credit starts (cents), and the rate as a fraction:
  T4127 prints it as one, `0.02/0.08` or, prorated for July 2025,
  `0.04/0.06`. -/
  | alberta (creditFloor rateNum rateDen : Int)
  /-- Yukon: the Canada employment credit `K4P`, at the lowest territorial
  rate on the federal `CEA`. -/
  | yukon
  /-- Ontario: surtax thresholds on `T4`, the tax reduction base `S2`, and
  what each dependant adds to the reduction.
  The health premium has no yearly amounts. Cents. -/
  | ontario (surtax1 surtax2 reductionBase dependant : Int)
  /-- British Columbia: tax reduction `S2`, the income where it starts to
  shrink, the income where it reaches zero (cents), and the rate at which it
  shrinks (basis points). -/
  | bc (reductionBase reductionStart reductionEnd reductionRate : Int)

/-- How a province's basic personal amount depends on net income. T4127 uses
it for `TCP` when the employee has filed no provincial TD1. -/
inductive ClaimRule where
  /-- The same amount at every income. -/
  | fixed
  /-- Yukon: `BPAYT` is the federal `BPAF`. -/
  | federal
  /-- The amount falls in a straight line from `basicAmount` to `floor` as
  net income goes from `start` to `stop` (Manitoba's `BPAMB`). Cents. -/
  | slide (floor start stop : Int)

/-- One province's amounts. -/
structure ProvinceParams where
  brackets : Table
  /-- Basic personal amount: the full amount, before any reduction for
  income. Cents. -/
  basicAmount : Int
  rule : ProvRule
  claim : ClaimRule

/-- What the CPP credit on a bonus uses as its lower limit. -/
inductive BonusCppFloor where
  /-- No limit: year-to-date contributions are ignored. -/
  | ignored
  /-- Year-to-date contributions as they are, base and additional together. -/
  | whole
  /-- The base share of year-to-date contributions. -/
  | baseShare

/-- How CRA's calculator departs from T4127 in ways that differ between
editions. All are inferred from its results, and none has an effect unless the
matching switch in `Quirks` is on. -/
structure CalculatorRules where
  /-- The lower limit on the CPP credit base in the two bonus steps. -/
  bonusCppFloor : BonusCppFloor
  /-- Whether the CPP and EI credits go to the annual maximum when year-to-date
  earnings reach the ceiling. -/
  ceilingCredit : Bool
  /-- Whether the bonus counts in the CPP ceiling test for the tax on the
  regular pay. No effect when `ceilingCredit` is off. -/
  bonusInCppCeiling : Bool
  /-- Whether the bonus steps round the EI premium for the period and then
  multiply by `P`. If not, they round once, on annual pay. -/
  bonusEiPerPeriod : Bool
  /-- Whether the CPP credit on commission pay is at least the year-to-date
  contributions. The EI credit always is. -/
  commissionCppFloor : Bool

/-- Where the calculators do something that the published formulas do not say.
Each switch is one disagreement, and `docs/disagreements.md` describes each one
under the same name. All are off in the published rules. `Edition.asPdoc` and
`Edition.asWebras` turn on what one calculator does. -/
structure Quirks where
  /-- PDOC: a positive CPP contribution or EI premium is at least one cent. -/
  oneCent : Bool := false
  /-- PDOC and WebRAS: QPP of less than half a cent is zero. -/
  qppToZero : Bool := false
  /-- PDOC: CPP and EI on a bonus are rounded apart from those on the pay. -/
  bonusRoundedApart : Bool := false
  /-- PDOC: no CPP on a bonus when the regular pay is not over the exemption. -/
  noBonusCppUnderExemption : Bool := false
  /-- PDOC: when the CPP and EI credits become the annual maximum depends on
  earnings and not on contributions. -/
  creditByEarnings : Bool := false
  /-- PDOC: the two steps for a bonus have their own credit rules. -/
  bonusStepCredit : Bool := false
  /-- PDOC: the commission credits have the year-to-date contributions as a
  lower limit. -/
  commissionCredit : Bool := false
  /-- PDOC: `K2R` is not used, or only in part, after a move. -/
  moveCredit : Bool := false
  /-- PDOC: after a move the EI maximum is the present province's. -/
  moveEi : Bool := false
  /-- PDOC: a retroactive increase is taxed by the pay periods it is for. -/
  retroSpread : Bool := false
  /-- PDOC: Yukon's `K4P` on an increase uses one period's income. -/
  retroYukon : Bool := false
  /-- PDOC: British Columbia's reduction is on income before `HD`. -/
  bcReductionBeforeHD : Bool := false
  /-- PDOC: income that is not pensionable counts for CPP2 and for some
  credits. -/
  wholePay : Bool := false
  /-- PDOC: Prince Edward Island's fifth threshold in January 2026. -/
  peiThreshold : Bool := false
  /-- WebRAS: income tax is not rounded between steps. -/
  webrasRounding : Bool := false
  /-- WebRAS: no flat 7% on a small lump sum. -/
  noFlatLump : Bool := false
  /-- WebRAS: pay that varies gets the whole deduction for workers at once. -/
  fullWorkers : Bool := false
  /-- WebRAS: the additional QPP taken off income is on the commission after
  expenses. -/
  commissionCsa : Bool := false
  /-- WebRAS: the employer's QPIP comes from the employee's rounded premium. -/
  employerQpip : Bool := false
  /-- WebRAS: total payroll is rounded before the health fund rate. -/
  hsfRounding : Bool := false
  deriving DecidableEq, Repr

/-- What CRA's calculator does. -/
def Quirks.pdoc : Quirks :=
  { oneCent := true, qppToZero := true, bonusRoundedApart := true, noBonusCppUnderExemption := true,
    creditByEarnings := true, bonusStepCredit := true, commissionCredit := true, moveCredit := true,
    moveEi := true, retroSpread := true, retroYukon := true, bcReductionBeforeHD := true,
    wholePay := true, peiThreshold := true }

/-- What Revenu Québec's calculator does. -/
def Quirks.webras : Quirks :=
  { qppToZero := true, webrasRounding := true, noFlatLump := true, fullWorkers := true,
    commissionCsa := true, employerQpip := true, hsfRounding := true }

/-- Everything in one edition of T4127. -/
structure Edition where
  /-- The date the edition takes effect. -/
  effective : Date
  /-- Whether T4127 recommends that the CPP and EI credits are on at least the
  year-to-date contributions. It does from 2025. -/
  creditFloor : Bool
  /-- How CRA's calculator treats this edition. -/
  pdoc : CalculatorRules
  /-- Prince Edward Island's amounts in CRA's calculator, when they are not
  those that T4127 prints. -/
  pdocPe : Option ProvinceParams := none
  /-- Which calculator departures to copy. None, for the published rules. -/
  quirks : Quirks := {}
  fed : FederalParams
  cpp : CppParams
  ei : EiParams
  quebec : QuebecParams
  ab : ProvinceParams
  bc : ProvinceParams
  mb : ProvinceParams
  nb : ProvinceParams
  nl : ProvinceParams
  ns : ProvinceParams
  nt : ProvinceParams
  nu : ProvinceParams
  on : ProvinceParams
  pe : ProvinceParams
  sk : ProvinceParams
  yt : ProvinceParams

/-- A province's amounts in an edition. -/
def Edition.prov (e : Edition) : Province → ProvinceParams
  | .AB => e.ab | .BC => e.bc | .MB => e.mb | .NB => e.nb
  | .NL => e.nl | .NS => e.ns | .NT => e.nt | .NU => e.nu
  | .ON => e.on | .PE => e.pe | .SK => e.sk | .YT => e.yt

/-- The edition with some calculator departures turned on. -/
def Edition.withQuirks (e : Edition) (q : Quirks) : Edition :=
  { e with
    quirks := q
    cpp := { e.cpp with minCent := q.oneCent }
    ei := { e.ei with minCent := q.oneCent }
    pe := if q.peiThreshold then e.pdocPe.getD e.pe else e.pe }

/-- The edition as CRA's calculator applies it. -/
def Edition.asPdoc (e : Edition) : Edition := e.withQuirks .pdoc

/-- The edition as Revenu Québec's calculator applies it. -/
def Edition.asWebras (e : Edition) : Edition := e.withQuirks .webras

/-- First additional CPP rate: total less base. Basis points. -/
def CppParams.addRate (c : CppParams) : Int := c.rate - c.baseRate

end TaxLean
