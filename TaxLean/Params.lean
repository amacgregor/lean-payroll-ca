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
  /-- Whether a positive contribution on regular pay is at least one cent.
  CRA's calculator does this for CPP and not for QPP, in every edition.
  T4127 does not say it. -/
  minCent : Bool := true

/-- Employment Insurance amounts. -/
structure EiParams where
  /-- Maximum insurable earnings. Cents. -/
  maxInsurable : Int
  /-- Employee rate. Basis points. -/
  rate : Int
  /-- Maximum employee premium. Cents. -/
  maxPremium : Int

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

/-- Details of CRA's calculator that T4127 does not give and that differ
between editions. All are inferred from calculator results. -/
structure CalculatorRules where
  /-- The lower limit on the CPP credit base in the two bonus steps. -/
  bonusCppFloor : BonusCppFloor
  /-- Whether the bonus counts in the CPP ceiling test for the tax on the
  regular pay. No effect when `ceilingCredit` is off. -/
  bonusInCppCeiling : Bool
  /-- Whether the bonus steps round the EI premium for the period and then
  multiply by `P`. If not, they round once, on annual pay. -/
  bonusEiPerPeriod : Bool
  /-- Whether the CPP credit on commission pay is at least the year-to-date
  contributions. The EI credit always is. -/
  commissionCppFloor : Bool

/-- Everything in one edition of T4127. -/
structure Edition where
  /-- The date the edition takes effect. -/
  effective : Date
  /-- Whether CRA's calculator, for this edition, switches the CPP and EI
  tax credits to the annual maximum when year-to-date earnings reach the
  ceiling. T4127 only recommends this. The calculator does it from 2025 on
  and does not for 2024. See `Rules/Deduction.lean`. -/
  ceilingCredit : Bool
  /-- How the calculator treats bonuses and commission for this edition. -/
  pdoc : CalculatorRules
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

/-- First additional CPP rate: total less base. Basis points. -/
def CppParams.addRate (c : CppParams) : Int := c.rate - c.baseRate

end TaxLean
