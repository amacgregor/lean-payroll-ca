import TaxLean.Rules.Claims
import TaxLean.Rules.Cumulative
import TaxLean.Rules.Exempt
import TaxLean.Rules.Territorial
import TaxLean.Rules.Transfer
import TaxLean.Rules.WorkersComp

/-!
# One pay: one request and one result

`calculate` takes everything an employer knows about one pay, of any kind and in
any province, and gives everything to withhold and to remit. The files in
`Rules/` have the formulas. This file decides which of them apply and what each
missing amount means. The oracle only reads and writes JSON.

A request is one of:

* a regular pay;
* a regular pay with a `lump`: a bonus, or a retroactive increase;
* pay that varies (`varies`): T4127 Option 2, and section 2.2 of TP-1015.F;
* a commission with Form TD1X (`commission`).

Year-to-date amounts never include this pay.

## Which rules

The default is the published text: T4127 and, for Quebec income tax, QPP and QPIP,
TP-1015.F. `Rules.pdoc` and `Rules.webras` copy the two calculators instead, to
compare with them.
-/

namespace TaxLean.Payroll

/-- Whose rules to use. -/
inductive Source where
  /-- The published formulas. -/
  | published
  /-- CRA's Payroll Deductions Online Calculator. It has no Quebec income tax, so
  that part stays as published. -/
  | pdoc
  /-- Revenu Québec's calculator. It has no federal tax, so that part stays as
  published. -/
  | webras
  /-- The published formulas with these departures only, to see what each one does. -/
  | only (q : Quirks)
  deriving DecidableEq, Repr

/-- The edition with the departures of one calculator, or none. -/
def Source.edition (s : Source) (e : Edition) : Edition :=
  match s with
  | .published => e
  | .pdoc => e.asPdoc
  | .webras => e.asWebras
  | .only q => e.withQuirks q

/-- Where the employee works. -/
inductive Place where
  | quebec
  | other (p : Province)
  deriving DecidableEq

/-- A payment on top of the regular pay. -/
structure Lump where
  /-- `B`: the bonus or the retroactive increase. -/
  amount : Int
  /-- `F3`: deductions taken from it. -/
  F3 : Int := 0
  /-- For a retroactive increase, the pay periods that it is for. Only PDOC uses
  the number. -/
  periods : Option Int := none

/-- Pay that varies: what Option 2 needs. -/
structure Varies where
  IYTD : Int
  /-- Pay periods in `S1`, if not `P`. -/
  total : Option Int := none
  FYTD : Int := 0
  F2YTD : Int := 0
  F5AYTD : Int := 0
  U1YTD : Int := 0
  M : Int := 0
  M1 : Int := 0
  /-- Pensionable, insurable and QPIP-eligible earnings so far, if not `IYTD`. -/
  PEYTD : Option Int := none
  IEYTD : Option Int := none
  IPYTD : Option Int := none

/-- Form TD1X: the year's estimates. -/
structure Commission where
  I1 : Int
  E : Int := 0
  N : Option Int := none
  FA : Int := 0
  /-- The pensionable, insurable and QPIP-eligible parts of the year, if not `I1`,
  and the whole of it. -/
  PI1 : Option Int := none
  IE1 : Option Int := none
  IP1 : Option Int := none
  gross1 : Option Int := none

/-- What only Quebec's calculation uses. -/
structure QuebecOnly where
  /-- `E`: credits from form TP-1015.3-V, if not the basic amount. -/
  E : Option Int := none
  Q : Int := 0
  L : Int := 0
  J : Int := 0
  K1 : Int := 0
  /-- Deductions from this pay for Quebec tax, if not `F`. -/
  F : Option Int := none
  /-- The part of the pay that Quebec income tax is on, if not `I`. -/
  QI : Option Int := none
  /-- A bonus by method 1: periods left, and amounts accrued. -/
  PR : Option Int := none
  G1 : Int := 0
  F1 : Int := 0
  H1 : Int := 0
  CSA1 : Int := 0
  /-- Pay that varies: pay, deductions and additional QPP so far, if they are not
  the federal ones, and the Quebec tax withheld so far. -/
  IYTD : Option Int := none
  FYTD : Option Int := none
  CSAYTD : Option Int := none
  M : Int := 0
  /-- The commission in this pay, and the percentage of it that counts, in
  hundredths of a percent, from form TP-1015.R.13.1-V. -/
  COM : Option Int := none
  COMPCT : Int := 10000

/-- What the employer's share needs. -/
structure EmployerOnly where
  /-- The employer's EI multiple in parts per 10,000. -/
  ER : Int := Employer.eiMultiple
  /-- The employer's QPIP so far, if known. -/
  qpipYTD : Option Int := none
  /-- Total payroll for the year and the sector, for the health services fund. -/
  fund : Option (Int × Employer.Sector) := none
  /-- The pay that the fund is on, if not all of it. -/
  fundPay : Option Int := none
  /-- The fund's exemption for agriculture, forestry and fishing. -/
  relief : Employer.Relief := .none
  /-- The workers' compensation rate, in thousandths of a percent. -/
  wcbRate : Option Int := none
  /-- The assessable part of this pay, if not all of it, and assessable earnings so far
  this year. -/
  wcbPay : Option Int := none
  wcbYTD : Int := 0
  /-- The maximum, if not the one on file. -/
  wcbMax : Option Int := none

/-- One pay. Money is in cents. -/
structure Request where
  place : Place
  source : Source := .published
  /-- `P`: pay periods in the year. A commission needs it only for Quebec income
  tax. -/
  P : Option Int := none
  /-- The number of this pay period, for pay that varies. -/
  n : Option Int := none
  /-- The pay that income tax is on: `I`, or `G` for a commission. -/
  pay : Int
  /-- The pensionable, insurable and QPIP-eligible parts, without any lump sum,
  if not `pay`. -/
  PI : Option Int := none
  IE : Option Int := none
  IP : Option Int := none
  /-- The whole pay, if more than `PI`. Only PDOC uses it. -/
  gross : Option Int := none
  /-- The part that is paid in money, if not all. -/
  cash : Option Int := none
  TC : Option Int := none
  TCP : Option Int := none
  /-- Work out claim amounts that are not given by T4127's formulas. -/
  formulaClaims : Bool := false
  F : Int := 0
  F2 : Int := 0
  U1 : Int := 0
  L : Int := 0
  extras : Extras := {}
  PM : Int := 12
  PIYTD : Int := 0
  D : Int := 0
  D2 : Int := 0
  D1 : Int := 0
  IEYTD : Option Int := none
  QPIPYTD : Int := 0
  /-- A move between Quebec and another province this year, and the contributions
  to the other plan. -/
  moved : Bool := false
  DT : Int := 0
  D2T : Int := 0
  /-- Exempt from CPP or QPP, EI, QPIP; or pension income. -/
  noCpp : Bool := false
  noEi : Bool := false
  noQpip : Bool := false
  pension : Bool := false
  lump : Option Lump := none
  /-- The most recent regular pay, for a lump sum with no regular pay. -/
  last : Option Int := none
  /-- Earlier lump sums this year, deductions from them, and the additional CPP on
  them. -/
  B1 : Int := 0
  F4 : Int := 0
  F5BYTD : Int := 0
  varies : Option Varies := none
  commission : Option Commission := none
  quebec : QuebecOnly := {}
  employer : EmployerOnly := {}
  /-- The pay that the payroll tax of the Northwest Territories or Nunavut is on, if
  not all of it. Elsewhere, what an employee earned in either one. -/
  territorial : Option Int := none

/-- Everything for one pay. -/
structure Result where
  /-- All income tax on the pay, without the extra tax `L`. `none` if Quebec
  income tax could not be worked out (a commission with no `P` and `n`). -/
  tax : Option Int
  /-- All income tax on the lump sum. -/
  bonusTax : Option Int
  /-- The federal and the provincial parts. Option 2 has only the total outside
  Quebec. In Quebec the provincial part is Quebec income tax. -/
  fedTax : Option Int
  provTax : Option Int
  fedBonus : Option Int
  provBonus : Option Int
  /-- CPP or QPP, the second contribution, EI and QPIP. -/
  C : Int
  C2 : Int
  EI : Int
  QPIP : Int
  employerC : Int
  employerC2 : Int
  employerEI : Int
  employerQPIP : Int
  /-- The health services fund: the rate in hundredths of a percent, and the
  contribution. -/
  fund : Option (Int × Int)
  /-- Workers' compensation: the assessable earnings in this pay, and the premium. -/
  wcb : Option (Int × Int)
  /-- The payroll tax of the Northwest Territories or Nunavut, which the employee
  pays. -/
  payrollTax : Option Int
  netPay : Option Int
  /-- The steps between, by the names in the guides. -/
  factors : List (String × Int)

namespace Request

/-- Whether the territory has a payroll tax on employees. -/
def hasPayrollTax (r : Request) : Bool := decide (r.place = .other .NT ∨ r.place = .other .NU)

/-- Whether this is for Quebec. -/
def qc (r : Request) : Bool := decide (r.place = .quebec)

/-- The province for the rules. Those for Quebec ignore it. -/
def province (r : Request) : Province :=
  match r.place with
  | .quebec => .ON
  | .other p => p

/-- The edition without the plans that the employee is exempt from, and with the
calculator's departures, if any. -/
def edition (r : Request) (e : Edition) : Edition :=
  let e := r.source.edition e
  let e := if r.noCpp then e.noCpp else e
  let e := if r.noEi then e.noEi else e
  let e := if r.noQpip then e.noQpip else e
  if r.pension then e.pension else e

/-- The edition with the employee's own pension plan and EI rate. -/
def plan (r : Request) (e : Edition) : Edition :=
  if r.qc then (r.edition e).forQuebec else r.edition e

/-- Year-to-date amounts of a plan that the employee is exempt from do not
count. -/
def dropExempt (r : Request) : Request :=
  let r := if r.noCpp || r.pension then { r with D := 0, D2 := 0, DT := 0, D2T := 0, PIYTD := 0 } else r
  let r := if r.noEi || r.pension then { r with D1 := 0, IEYTD := some 0 } else r
  if r.noQpip || r.pension then
    { r with QPIPYTD := 0, employer := { r.employer with qpipYTD := none } } else r

/-! ## The parts of the pay -/

def pensionable (r : Request) : Int := r.PI.getD r.pay
def insurable (r : Request) : Int := r.IE.getD r.pay
def eligible (r : Request) : Int := r.IP.getD r.insurable
def quebecPay (r : Request) : Int := r.quebec.QI.getD r.pay

/-- What CPP2 and some credits are on: pensionable pay, or the whole pay to copy
PDOC. -/
def counted (r : Request) (e : Edition) : Int :=
  if (r.edition e).quirks.wholePay then r.gross.getD r.pensionable else r.pensionable

def B (r : Request) : Int := (r.lump.map (·.amount)).getD 0
def F3 (r : Request) : Int := (r.lump.map (·.F3)).getD 0

/-! ## The request as input for each set of rules -/

/-- As a salaried pay, with the claim amounts not yet worked out. -/
def salary0 (r : Request) (e : Edition) : Deduction.Input :=
  { province := r.province, P := r.P.getD 1, I := r.pay
    TC := r.TC.getD e.fed.bpaMax, TCP := r.TCP.getD (e.prov r.province).basicAmount
    F := r.F, U1 := r.U1, F2 := r.F2, L := r.L, extras := r.extras
    PIYTD := r.PIYTD, D := r.D, D2 := r.D2, DT := r.DT, D2T := r.D2T, D1 := r.D1
    IEYTD := r.IEYTD.getD 0, PM := r.PM, moved := r.moved, QPIPYTD := r.QPIPYTD
    noExemption := decide (r.pensionable = 0 ∧ 0 < r.B)
    adjPI := r.pensionable - r.pay, adjIE := r.insurable - r.pay
    adjIP := r.eligible - r.pay, adjGross := r.counted e - r.pay }

def salary (r : Request) (e : Edition) : Deduction.Input :=
  let x := r.salary0 e
  if r.formulaClaims then
    { x with TC := r.TC.getD (Deduction.formulaTC (r.plan e) x)
             TCP := r.TCP.getD (Deduction.formulaTCP (r.plan e) x) }
  else x

/-- As a pay with a lump sum, which is zero if there is none. -/
def bonus (r : Request) (e : Edition) : Bonus.Input :=
  { pay := r.salary e, B := r.B, F3 := r.F3, B1 := r.B1, F4 := r.F4, F5BYTD := r.F5BYTD
    last := r.last.getD 0 }

/-- Whether there is a lump sum and no regular pay, of any kind, with it. -/
def lumpAlone (r : Request) : Bool :=
  r.lump.isSome && r.varies.isNone && decide (r.pay = 0 ∧ r.pensionable = 0 ∧ r.insurable = 0)

/-- The year's maximum for workers' compensation. -/
def wcbMaximum (e : Edition) (r : Request) : Option Int :=
  r.employer.wcbMax <|> WorkersComp.maximum e.effective.year
    (match r.place with | .quebec => none | .other p => some p)

/-- As a retroactive increase over `n` pay periods. -/
def retro (r : Request) (e : Edition) (n : Int) : Retro.Input :=
  { pay := r.salary e, R := r.B, N := n, F3 := r.F3, F5BYTD := r.F5BYTD, B1 := r.B1, F4 := r.F4 }

/-- As pay that varies. -/
def cumulative (r : Request) (e : Edition) (v : Varies) : Cumulative.Input :=
  { now := r.bonus e, n := r.n.getD 1, total := v.total.getD (r.P.getD 1), IYTD := v.IYTD
    FYTD := v.FYTD, F2YTD := v.F2YTD, F5AYTD := v.F5AYTD, U1YTD := v.U1YTD, M := v.M, M1 := v.M1
    adjPIYTD := v.PEYTD.getD v.IYTD - v.IYTD, adjIEYTD := v.IEYTD.getD v.IYTD - v.IYTD
    adjIPYTD := v.IPYTD.getD (v.IEYTD.getD v.IYTD) - v.IYTD }

/-- As a commission. TP-1015.F has the exemption over `P`. PDOC follows T4127, with
the days since the last payment. -/
def toCommission (r : Request) (e : Edition) (c : Commission) : TaxLean.Commission.Input :=
  let whole := if (r.edition e).quirks.wholePay then c.gross1 else none
  let IE1 := whole.getD (c.IE1.getD c.I1)
  let x : TaxLean.Commission.Input :=
    { province := r.province, I1 := c.I1, E := c.E, G := r.pay, N := c.N
      P := if r.qc && r.source != .pdoc then r.P else none
      FA := c.FA, TC := r.TC.getD e.fed.bpaMax, TCP := r.TCP.getD (e.prov r.province).basicAmount
      PIYTD := r.PIYTD, D := r.D, D2 := r.D2, DT := r.DT, D2T := r.D2T, D1 := r.D1
      moved := r.moved, IEYTD := r.IEYTD.getD 0, PM := r.PM
      F2 := r.F2, U1 := r.U1, L := r.L, extras := r.extras
      adjPI := r.pensionable - r.pay, adjIE := r.insurable - r.pay, adjGross := r.counted e - r.pay
      adjPI1 := whole.getD (c.PI1.getD c.I1) - c.I1, adjIE1 := IE1 - c.I1
      adjIP1 := c.IP1.getD IE1 - c.I1 }
  if r.formulaClaims then
    { x with TC := r.TC.getD (TaxLean.Commission.formulaTC (r.plan e) x)
             TCP := r.TCP.getD (TaxLean.Commission.formulaTCP (r.plan e) x) }
  else x

/-! ## Contributions -/

def C (r : Request) (e : Edition) : Int :=
  match r.commission with
  | some c => TaxLean.Commission.C (r.plan e) (r.toCommission e c)
  | none => Bonus.C (r.plan e) (r.bonus e)

def C2 (r : Request) (e : Edition) : Int :=
  match r.commission with
  | some c => TaxLean.Commission.C2 (r.plan e) (r.toCommission e c)
  | none => Bonus.C2 (r.plan e) (r.bonus e)

def EI (r : Request) (e : Edition) : Int :=
  match r.commission with
  | some c => TaxLean.Commission.EI (r.plan e) (r.toCommission e c)
  | none => Bonus.EI (r.plan e) (r.bonus e)

def QPIP (r : Request) (e : Edition) : Int :=
  if r.qc then QuebecTax.qpip (r.edition e) (r.eligible + r.B) r.QPIPYTD else 0

/-! ## Quebec income tax -/

def claims (r : Request) (e : Edition) : QuebecTax.Claims :=
  { E := r.quebec.E.getD e.quebec.basicAmount, Q := r.quebec.Q, L := r.quebec.L
    J := r.quebec.J, K1 := r.quebec.K1 }

/-- The pay as Quebec's calculation sees it: `I` is what Quebec tax is on. -/
def forQuebecTax (r : Request) (e : Edition) : Bonus.Input :=
  let y := r.bonus e
  { y with pay := { y.pay with
      F := r.quebec.F.getD r.F, I := r.quebecPay
      adjPI := r.pensionable - r.quebecPay, adjGross := r.pensionable - r.quebecPay } }

/-- The commission in this pay: all of it for Form TD1X, unless it is given. -/
def commissionPart (r : Request) : Int := r.quebec.COM.getD (if r.commission.isSome then r.pay else 0)

/-- What this pay adds to `G` in section 2.2. -/
def variablePay (r : Request) : Int :=
  r.quebecPay - r.commissionPart + QuebecTax.commissionPay r.commissionPart r.quebec.COMPCT

/-- The pay that the additional QPP taken off income is on. -/
def forCSA (r : Request) (e : Edition) : Bonus.Input :=
  let y := r.forQuebecTax e
  if (r.edition e).quirks.commissionCsa then { y with pay := { y.pay with I := r.variablePay } } else y

/-- The year's totals for section 2.2, with this pay. -/
def totals (r : Request) (e : Edition) (P n : Int) : QuebecTax.Cumulative :=
  let q := r.edition e
  let iytd := r.quebec.IYTD.getD ((r.varies.map (·.IYTD)).getD 0)
  let fytd := r.quebec.FYTD.getD ((r.varies.map (·.FYTD)).getD 0)
  let csa := r.quebec.CSAYTD.getD ((r.varies.map (·.F5AYTD)).getD 0)
  { P := P, n := n, G := iytd + r.variablePay
    F := fytd + r.quebec.F.getD r.F + r.F4 + r.F3
    CSA := csa + QuebecTax.CSA q (r.forCSA e)
    B := r.B1 + r.B, CSB := r.F5BYTD + QuebecTax.CSB q (r.forCSA e), M := r.quebec.M }

end Request

/-- Tax on the pay and on the lump sum, and the steps. -/
structure Tax where
  pay : Int
  lump : Int := 0
  factors : List (String × Int) := []

open Request

/-- Quebec tax by section 2.2. With a lump sum, method 1 gives one amount for the
two together, unless the year's total is under the basic amount: then the lump
sum has 7%. -/
def quebecVaries (e : Edition) (r : Request) (P n : Int) : Tax :=
  let q := r.edition e
  let u := r.totals e P n
  let steps := [("G", u.G), ("CSA", QuebecTax.CSA q (r.forCSA e)), ("CSB", QuebecTax.CSB q (r.forCSA e))]
  if q.quirks.noFlatLump = false ∧ 0 < r.B ∧ roundDiv (P * u.G) n + u.B ≤ q.quebec.basicAmount then
    { pay := QuebecTax.taxVaries q (r.claims e) { u.without r.B (QuebecTax.CSB q (r.forCSA e)) with F := u.F - r.F3 }
      lump := QuebecTax.flat (r.forQuebecTax e), factors := steps }
  else { pay := QuebecTax.taxVaries q (r.claims e) u, factors := steps }

/-- Quebec tax by section 2.1. -/
def quebecFixed (e : Edition) (r : Request) : Tax :=
  let q := r.edition e
  let y := r.forQuebecTax e
  let g : QuebecTax.Accrued :=
    { PR := r.quebec.PR.getD y.pay.P, G1 := r.quebec.G1, F1 := r.quebec.F1, H1 := r.quebec.H1, CSA1 := r.quebec.CSA1 }
  { pay := QuebecTax.taxOnPay q (r.claims e) y
    lump := if r.lump.isSome then QuebecTax.taxOnLump q (r.claims e) y g else 0
    factors := [("H", QuebecTax.H q y.pay.P y.pay.I), ("CSA", QuebecTax.CSA q y), ("CSB", QuebecTax.CSB q y)] }

/-- Quebec income tax. `none` for a commission with no `P` and `n`. -/
def quebecTax (e : Edition) (r : Request) : Option Tax :=
  if r.commission.isSome || r.varies.isSome then
    match r.P, r.n with
    | some P, some n => some (quebecVaries e r P n)
    | _, _ => none
  else some (quebecFixed e r)

/-- Federal tax, and the tax of a province other than Quebec. -/
structure Taxes where
  fed : Tax
  prov : Tax := { pay := 0 }

/-- A regular pay, or one with a lump sum. -/
def fixedTaxes (e : Edition) (r : Request) : Taxes :=
  let q := r.edition e
  let p := r.plan e
  match r.lump with
  | none =>
    let x := r.salary e
    if r.qc then
      { fed := { pay := (Quebec.deductions q x).fed
                 factors := [("F5", Deduction.F5 p x), ("A", Deduction.A p x), ("T1", Quebec.salaryT1 q x)] } }
    else
      let b := Deduction.breakdown q x
      { fed := { pay := b.fedTax, factors := [("F5", b.F5), ("A", b.A), ("K1", b.K1), ("K2", b.K2), ("K4", b.K4), ("T3", b.T3), ("T1", b.T1)] }
        prov := { pay := b.provTax, factors := [("K1P", b.K1P), ("K2P", b.K2P), ("K4P", b.K4P), ("K5P", b.K5P), ("T4", b.T4),
          ("V1", b.V1), ("V2", b.V2), ("S", b.S), ("T2", b.T2)] } }
  | some l =>
    let y := r.bonus e
    -- Only PDOC works out a retroactive increase in its own way.
    let spread := if p.quirks.retroSpread then l.periods else none
    let steps := match spread with
      | some n => [("F5", Bonus.F5 p y), ("F5A", Retro.F5A p (r.retro e n)), ("F5B", Retro.F5B p (r.retro e n)),
          ("A", Retro.A0 p (r.retro e n)), ("A1", Retro.A1 p (r.retro e n))]
      | none => [("F5", Bonus.F5 p y), ("F5A", Bonus.F5A p y), ("F5B", Bonus.F5B p y),
          ("A", Bonus.Areg p y), ("A1", Bonus.A1 p y), ("A2", Bonus.A2 p y)]
    if r.qc then
      let d := match spread with
        | some n => Retro.quebec q (r.retro e n)
        | none => Quebec.bonus q y
      { fed := { pay := d.fed, lump := d.fedB, factors := steps } }
    else
      let d := match spread with
        | some n => Retro.deductions q (r.retro e n)
        | none => Bonus.deductions q y
      { fed := { pay := d.fed, lump := d.fedB, factors := steps }, prov := { pay := d.prov, lump := d.provB } }

/-- A commission with Form TD1X. -/
def commissionTaxes (e : Edition) (r : Request) (c : Commission) : Taxes :=
  let q := r.edition e
  let p := r.plan e
  let x := r.toCommission e c
  let steps := [("F5", TaxLean.Commission.F5 p x), ("A", TaxLean.Commission.A p x)]
  if r.qc then
    { fed := { pay := (Quebec.commission q x).fed, factors := steps ++ [("T1", Quebec.commissionT1 q x)] } }
  else
    { fed := { pay := TaxLean.Commission.fedTax q x, factors := steps ++ [("T1", TaxLean.Commission.T1 q x)] }
      prov := { pay := TaxLean.Commission.provTax q x, factors := [("T2", TaxLean.Commission.T2 q x)] } }

/-- Option 2: federal and provincial tax together, or federal tax in Quebec. -/
def variesTax (e : Edition) (r : Request) (v : Varies) : Tax :=
  let q := r.edition e
  let p := r.plan e
  let z := r.cumulative e v
  let a := Cumulative.A p z
  { pay := if r.qc then Cumulative.quebecTax q z else Cumulative.tax q z
    lump := if r.qc then Cumulative.quebecBonusTax q z else Cumulative.bonusTax q z
    factors := [("F5A", Bonus.F5A p z.now), ("F5B", Bonus.F5B p z.now), ("A", a), ("AB", Cumulative.AB p z),
      ("annualTax", if r.qc then Cumulative.quebecAnnualTax q z a z.now.B1 else Cumulative.annualTax q z a z.now.B1)] }

/-- The claim amounts that were used. -/
def claimFactors (e : Edition) (r : Request) : List (String × Int) :=
  let (tc, tcp) := match r.commission with
    | some c => ((r.toCommission e c).TC, (r.toCommission e c).TCP)
    | none => ((r.salary e).TC, (r.salary e).TCP)
  if r.qc then [("TC", tc), ("QE", (r.claims e).E)] else [("TC", tc), ("TCP", tcp)]

/-- The tax parts: federal, provincial, and whether there are two parts. -/
def taxes (e : Edition) (r : Request) : Taxes × Bool :=
  match r.commission, r.varies with
  | some c, _ => (commissionTaxes e r c, true)
  | none, some v => ({ fed := variesTax e r v }, r.qc)
  | none, none => (fixedTaxes e r, true)

/-- The whole calculation, for a request that `check` accepts. -/
def compute (e : Edition) (r : Request) : Result :=
  let q := r.edition e
  let (t, split) := taxes e r
  let prov := if r.qc then quebecTax e r else some t.prov
  let lump := r.lump.isSome
  let tax := prov.map (t.fed.pay + ·.pay)
  let bonusTax := prov.map (t.fed.lump + ·.lump)
  let ein := r.employer
  let qpip := r.QPIP e
  let due := r.eligible + r.B
  let all := max r.pay (max r.pensionable (max r.insurable r.quebecPay)) + r.B
  let fund := if r.qc then ein.fund.map fun (total, sector) =>
      (Employer.hsfRate q sector total,
        Employer.hsfAfter ein.relief q sector total (ein.fundPay.getD (if r.pension then 0 else all)))
    else none
  let wcb := ein.wcbRate.bind fun rate => (wcbMaximum e r).map fun top =>
    let a := WorkersComp.assessable top (ein.wcbPay.getD (if r.pension then 0 else all)) ein.wcbYTD
    (a, WorkersComp.premium rate a)
  -- PDOC leaves this tax out.
  let payrollTax := match r.territorial with
    | some pay => some (Territorial.tax pay)
    | none => if r.hasPayrollTax && r.source != .pdoc then
        some (Territorial.tax (if r.pension then 0 else all)) else none
  -- On Form TD1X these deductions are for the year, not from this payment.
  let taken := if r.commission.isSome then 0 else r.F + r.F2 + r.U1 + r.F3
  { tax, bonusTax := if lump then bonusTax else none
    fedTax := if split then some t.fed.pay else none
    provTax := if split then prov.map (·.pay) else none
    fedBonus := if split && lump then some t.fed.lump else none
    provBonus := if split && lump then prov.map (·.lump) else none
    C := r.C e, C2 := r.C2 e, EI := r.EI e, QPIP := qpip
    employerC := r.C e, employerC2 := r.C2 e, employerEI := Employer.ei ein.ER (r.EI e)
    employerQPIP := if r.qc then
      Employer.qpip q qpip due (ein.qpipYTD.getD (Employer.qpipYtd q r.QPIPYTD)) else 0
    fund, wcb, payrollTax
    netPay := prov.map fun p => r.cash.getD r.pay + r.B - taken - r.L
      - (t.fed.pay + p.pay) - (t.fed.lump + p.lump) - r.C e - r.C2 e - r.EI e - qpip
      - payrollTax.getD 0
    factors := claimFactors e r ++ t.fed.factors ++ (prov.map (·.factors)).getD [] }

/-! ## What is refused -/

/-- Every amount in the request, by name. -/
def amounts (r : Request) : List (String × Int) :=
  let o := fun (k : String) (v : Option Int) => (v.map fun x => [(k, x)]).getD []
  let x := r.extras
  let q := r.quebec
  let m := r.employer
  [("pay", r.pay), ("F", r.F), ("F2", r.F2), ("U1", r.U1), ("L", r.L), ("PM", r.PM), ("PIYTD", r.PIYTD),
   ("D", r.D), ("D2", r.D2), ("D1", r.D1), ("DT", r.DT), ("D2T", r.D2T), ("QPIPYTD", r.QPIPYTD), ("B1", r.B1),
   ("F4", r.F4), ("F5BYTD", r.F5BYTD), ("HD", x.HD), ("F1", x.F1), ("K3", x.K3), ("K3P", x.K3P), ("FUND", x.fund),
   ("FUNDP", x.fundP), ("DEPENDANTS", x.dependants), ("QQ", q.Q), ("QL", q.L), ("QJ", q.J), ("QK1", q.K1),
   ("G1", q.G1), ("QF1", q.F1), ("H1", q.H1), ("CSA1", q.CSA1), ("QM", q.M), ("COMPCT", q.COMPCT), ("ER", m.ER)]
  ++ o "P" r.P ++ o "n" r.n ++ o "PI" r.PI ++ o "IE" r.IE ++ o "IP" r.IP ++ o "GROSS" r.gross ++ o "CASH" r.cash
  ++ o "TC" r.TC ++ o "TCP" r.TCP ++ o "IEYTD" r.IEYTD ++ o "QE" q.E ++ o "QF" q.F ++ o "QI" q.QI ++ o "PR" q.PR
  ++ o "QIYTD" q.IYTD ++ o "QFYTD" q.FYTD ++ o "CSAYTD" q.CSAYTD ++ o "COM" q.COM ++ o "QPIPRYTD" m.qpipYTD
  ++ o "HSFPAYROLL" (m.fund.map (·.1)) ++ o "HSFPAY" m.fundPay ++ o "PTPAY" r.territorial ++ o "LASTI" r.last
  ++ o "WCBRATE" m.wcbRate ++ o "WCBPAY" m.wcbPay ++ [("WCBYTD", m.wcbYTD)] ++ o "WCBMAX" m.wcbMax
  ++ (match r.lump with
    | some l => [("B", l.amount), ("F3", l.F3)] ++ o "RETRON" l.periods
    | none => [])
  ++ (match r.varies with
    | some v => [("IYTD", v.IYTD), ("FYTD", v.FYTD), ("F2YTD", v.F2YTD), ("F5AYTD", v.F5AYTD), ("U1YTD", v.U1YTD),
        ("M", v.M), ("M1", v.M1)] ++ o "NTOTAL" v.total ++ o "PEYTD" v.PEYTD ++ o "IEYTD" v.IEYTD ++ o "IPYTD" v.IPYTD
    | none => [])
  ++ (match r.commission with
    | some c => [("I1", c.I1), ("E", c.E), ("FA", c.FA)] ++ o "N" c.N ++ o "PI1" c.PI1 ++ o "IE1" c.IE1
        ++ o "IP1" c.IP1 ++ o "GROSS1" c.gross1
    | none => [])

/-- Stops with `why` if `bad`. -/
def refuse (bad : Bool) (why : String) : Except String Unit := if bad then throw why else pure ()

/-- Refuses a request that the rules have no meaning for. -/
def check (e : Edition) (r : Request) : Except String Unit := do
  for (k, v) in amounts r do refuse (v < 0) s!"{k} must not be negative"
  refuse (12 < r.PM) "PM must be from 0 to 12"
  refuse (Employer.eiMultiple < r.employer.ER) "ER must be at most 14000"
  refuse (10000 < r.quebec.COMPCT) "COMPCT must be at most 10000"
  refuse (decide (r.gross.getD r.pensionable < r.pensionable)) "GROSS must not be less than PI"
  refuse (r.B1 < r.F4) "F4 must not be more than B1"
  refuse (r.quebecPay < r.quebec.COM.getD 0) "COM must not be more than the pay"
  if let some P := r.P then
    refuse (P ≤ 0) "P must be positive"
    refuse (366 < P) "P must be at most 366"
    if let some n := r.n then refuse (n ≤ 0 || P < n) "n must be from 1 to P"
  let copies := r.source == .pdoc || r.source == .webras
  refuse (r.last.isSome && !r.lumpAlone) "LASTI needs I of 0, with B or RETRO"
  refuse (r.last.isSome && copies) "LASTI is not in either calculator"
  refuse (r.last.isNone && r.lumpAlone && !copies)
    "with I of 0 give LASTI, the most recent regular pay, or 0 if there was none"
  refuse (r.employer.relief != .none && !Employer.reliefYears.contains e.effective.year)
    "HSFEXEMPT is for 2026 and 2027 only"
  refuse (r.employer.wcbRate.isSome && (wcbMaximum e r).isNone)
    "no maximum on file for workers' compensation there in that year: give WCBMAX"
  if !r.qc then
    refuse (r.IP.isSome || r.quebec.QI.isSome || r.noQpip) "IP, QI and QPIPX are for Quebec only"
    refuse r.quebec.COM.isSome "COM is for Quebec only"
  refuse (r.moved && r.source != .pdoc && r.IEYTD.isNone)
    "after a move between Quebec and another province IEYTD is needed, 0 if there is none"
  if let some c := r.commission then
    refuse (r.lump.isSome || r.varies.isSome) "a commission with I1 cannot have a bonus, RETRO or option2"
    refuse (c.I1 ≤ 0) "I1 must be positive"
    refuse (366 < c.N.getD 0) "N must be at most 366"
    refuse (decide (c.gross1.getD (c.PI1.getD c.I1) < c.PI1.getD c.I1)) "GROSS1 must not be less than PI1"
    refuse (r.n.isSome != r.P.isSome) "a commission needs both P and n for Quebec income tax"
    refuse (r.P.isSome && !r.qc) "P and n with a commission are for Quebec only"
  else
    refuse r.P.isNone "missing field P"
    if let some v := r.varies then
      refuse r.n.isNone "missing field n"
      refuse (decide (v.total.getD (r.n.getD 1) < r.n.getD 1)) "n must not be more than NTOTAL"
      refuse r.formulaClaims "option2 cannot be given with formulaClaims"
      refuse (r.lump.any (·.periods.isSome)) "option2 cannot be given with RETRO: give B"
      refuse (r.B < r.F3) "F3 must not be more than the bonus"
    else
      refuse r.quebec.COM.isSome "COM needs option2 or a commission with I1"
    if let some l := r.lump then
      refuse (r.formulaClaims) "formulaClaims does not cover a bonus: give TC and TCP"
      if let some n := l.periods then
        refuse (n ≤ 0) "RETRON must be positive"
        refuse (l.amount ≤ 0) "RETRO must be positive"
      refuse (r.pay + l.amount ≤ 0) "I and B must not both be zero"
      let PR := r.quebec.PR.getD 1
      refuse (PR ≤ 0 || r.P.getD 1 < PR) "PR must be from 1 to P"
      if r.varies.isNone then
        let t := (taxes e r).1
        let alone := { r with lump := none }
        let rest := l.amount - (r.C e - alone.C e) - (r.EI e - alone.EI e) - t.fed.lump - t.prov.lump
        refuse (0 < l.F3 && rest < l.F3) "F3 must not be more than the bonus less the CPP, EI and tax on it"

/-- One pay: everything to withhold and to remit, or why not. `e` is the published
edition for the pay date. -/
def calculate (e : Edition) (r : Request) : Except String Result := do
  let r := r.dropExempt
  check e r
  pure (compute e r)

/-! ## Theorems

For every request, edition, province, kind of pay and source of rules. -/

/-- CPP or QPP never passes the annual maximum. If the year-to-date amount is already past it,
nothing is added. -/
theorem C_cap (e : Edition) (r : Request) :
    0 ≤ (compute e r).C ∧ r.D + (compute e r).C ≤
      max r.D (Deduction.lessOther (r.plan e) (Deduction.prorate (r.plan e).cpp.maxTotal r.PM) r.DT) := by
  have hs : (r.salary e).D = r.D ∧ (r.salary e).PM = r.PM ∧ (r.salary e).DT = r.DT := by
    unfold Request.salary; simp only; split <;> exact ⟨rfl, rfl, rfl⟩
  have hc : ∀ c, (r.toCommission e c).D = r.D ∧ (r.toCommission e c).PM = r.PM ∧
      (r.toCommission e c).DT = r.DT := by
    intro c; unfold Request.toCommission; simp only; split <;> exact ⟨rfl, rfl, rfl⟩
  change 0 ≤ r.C e ∧ r.D + r.C e ≤ _
  unfold Request.C
  split
  · next c _ => unfold TaxLean.Commission.C; rw [(hc c).1, (hc c).2.1, (hc c).2.2]; omega
  · have hb : (r.bonus e).pay = r.salary e := rfl
    unfold Bonus.C Deduction.cppMaxTotal; rw [hb, hs.1, hs.2.1, hs.2.2]
    split <;> omega

/-- EI never passes the annual maximum. If the year-to-date amount is already past it, nothing is
added. After a move see `Transfer.ei_stops`. -/
theorem EI_cap (e : Edition) (r : Request) (hm : r.moved = false) :
    0 ≤ (compute e r).EI ∧ r.D1 + (compute e r).EI ≤ max r.D1 (r.plan e).ei.maxPremium := by
  have hs : (r.salary e).D1 = r.D1 ∧ (r.salary e).moved = r.moved := by
    unfold Request.salary; simp only; split <;> exact ⟨rfl, rfl⟩
  have hc : ∀ c, (r.toCommission e c).D1 = r.D1 ∧ (r.toCommission e c).moved = r.moved := by
    intro c; unfold Request.toCommission; simp only; split <;> exact ⟨rfl, rfl⟩
  change 0 ≤ r.EI e ∧ r.D1 + r.EI e ≤ _
  unfold Request.EI
  split
  · next c _ =>
    simp only [TaxLean.Commission.EI, (hc c).1, (hc c).2, hm, Bool.false_and, Bool.false_eq_true, ite_false]
    omega
  · have hb : (r.bonus e).pay = r.salary e := rfl
    simp only [Bonus.EI, Deduction.eiMoved, hb, hs.1, hs.2, hm, Bool.false_and, Bool.false_eq_true, ite_false]
    omega

/-- CPP2 or QPP2 never passes the annual maximum. If the year-to-date amount is already past it,
nothing is added. -/
theorem C2_cap (e : Edition) (r : Request) :
    0 ≤ (compute e r).C2 ∧
      r.D2 + (compute e r).C2 ≤ max r.D2 (Deduction.prorate (r.plan e).cpp.max2 r.PM - r.D2T) := by
  have hs : (r.salary e).D2 = r.D2 ∧ (r.salary e).PM = r.PM ∧ (r.salary e).D2T = r.D2T := by
    unfold Request.salary; simp only; split <;> exact ⟨rfl, rfl, rfl⟩
  have hc : ∀ c, (r.toCommission e c).D2 = r.D2 ∧ (r.toCommission e c).PM = r.PM ∧
      (r.toCommission e c).D2T = r.D2T := by
    intro c; unfold Request.toCommission; simp only; split <;> exact ⟨rfl, rfl, rfl⟩
  change 0 ≤ r.C2 e ∧ r.D2 + r.C2 e ≤ _
  unfold Request.C2
  split
  · next c _ => unfold TaxLean.Commission.C2; rw [(hc c).1, (hc c).2.1, (hc c).2.2]; omega
  · have hb : (r.bonus e).pay = r.salary e := rfl
    unfold Bonus.C2 Deduction.cppMax2; rw [hb, hs.1, hs.2.1, hs.2.2]; omega

/-- QPIP never passes the annual maximum. If the year-to-date amount is already past it, nothing
is added. Outside Quebec it is zero. -/
theorem QPIP_cap (e : Edition) (r : Request) :
    0 ≤ (compute e r).QPIP ∧
      r.QPIPYTD + (compute e r).QPIP ≤ max r.QPIPYTD (r.edition e).quebec.qpipMaxPremium := by
  change 0 ≤ r.QPIP e ∧ r.QPIPYTD + r.QPIP e ≤ _
  unfold Request.QPIP QuebecTax.qpip
  split <;> omega

/-! ## A year of pays

Each pay's year-to-date amount counts what the pays before it took. If every pay has the same
maximum, the year never passes it, whatever the pays are: regular pay, bonuses or commissions. -/

/-- The year-to-date amount after `rs`, from `d`, where `add r d` is what pay `r` takes when
the year-to-date amount is `d`. -/
def yearTo (add : Request → Int → Int) : Int → List Request → Int
  | d, [] => d
  | d, r :: rs => yearTo add (d + add r d) rs

theorem yearTo_le (add : Request → Int → Int) (M : Int) :
    ∀ rs : List Request, (∀ r ∈ rs, ∀ d, d + add r d ≤ max d M) → ∀ d, d ≤ M → yearTo add d rs ≤ M
  | [], _, _, hd => hd
  | r :: rs, h, d, hd => by
    have hr := h r (by simp) d
    exact yearTo_le add M rs (fun r' hr' => h r' (by simp [hr'])) _ (by omega)

/-- CPP or QPP over a year of pays never passes the maximum. -/
theorem C_year (e : Edition) (rs : List Request) (M : Int)
    (hM : ∀ r ∈ rs, Deduction.lessOther (r.plan e) (Deduction.prorate (r.plan e).cpp.maxTotal r.PM) r.DT = M)
    (d : Int) (hd : d ≤ M) : yearTo (fun r d => (compute e { r with D := d }).C) d rs ≤ M :=
  yearTo_le _ M rs (fun r hr d => by rw [← hM r hr]; exact (C_cap e { r with D := d }).2) d hd

/-- CPP2 or QPP2 over a year of pays never passes the maximum. -/
theorem C2_year (e : Edition) (rs : List Request) (M : Int)
    (hM : ∀ r ∈ rs, Deduction.prorate (r.plan e).cpp.max2 r.PM - r.D2T = M)
    (d : Int) (hd : d ≤ M) : yearTo (fun r d => (compute e { r with D2 := d }).C2) d rs ≤ M :=
  yearTo_le _ M rs (fun r hr d => by rw [← hM r hr]; exact (C2_cap e { r with D2 := d }).2) d hd

/-- EI over a year of pays never passes the maximum, for an employee who didn't move to or from
Quebec. -/
theorem EI_year (e : Edition) (rs : List Request) (M : Int) (hm : ∀ r ∈ rs, r.moved = false)
    (hM : ∀ r ∈ rs, (r.plan e).ei.maxPremium = M)
    (d : Int) (hd : d ≤ M) : yearTo (fun r d => (compute e { r with D1 := d }).EI) d rs ≤ M :=
  yearTo_le _ M rs (fun r hr d => by
    rw [← hM r hr]; exact (EI_cap e { r with D1 := d } (hm r hr)).2) d hd

/-- QPIP over a year of pays never passes the maximum. -/
theorem QPIP_year (e : Edition) (rs : List Request) (M : Int)
    (hM : ∀ r ∈ rs, (r.edition e).quebec.qpipMaxPremium = M)
    (d : Int) (hd : d ≤ M) : yearTo (fun r d => (compute e { r with QPIPYTD := d }).QPIP) d rs ≤ M :=
  yearTo_le _ M rs (fun r hr d => by rw [← hM r hr]; exact (QPIP_cap e { r with QPIPYTD := d }).2) d hd

/-- Federal tax, and the tax of a province other than Quebec, on the pay and on the lump sum. -/
theorem taxes_nonneg (e : Edition) (r : Request) (hP : ∀ P, r.P = some P → 0 < P)
    (hpay : 0 ≤ r.pay) (hI : ∀ c, r.commission = some c → 0 < c.I1) :
    0 ≤ (taxes e r).1.fed.pay ∧ 0 ≤ (taxes e r).1.fed.lump ∧
      0 ≤ (taxes e r).1.prov.pay ∧ 0 ≤ (taxes e r).1.prov.lump := by
  have hp : 0 < (r.salary e).P := by
    have : (r.salary e).P = r.P.getD 1 := by unfold Request.salary; simp only; split <;> rfl
    rw [this]
    cases h : r.P with
    | none => simp
    | some P => simpa using hP P h
  unfold taxes
  split
  · next _ _ c hc =>
    have hx : (r.toCommission e c).I1 = c.I1 ∧ (r.toCommission e c).G = r.pay := by
      unfold Request.toCommission; simp only; split <;> exact ⟨rfl, rfl⟩
    have hG : 0 ≤ (r.toCommission e c).G := by rw [hx.2]; exact hpay
    have hI1 : 0 < (r.toCommission e c).I1 := by rw [hx.1]; exact hI c hc
    unfold commissionTaxes; simp only
    split
    · exact ⟨Quebec.commission_fed_nonneg _ _ hG hI1, Int.le_refl 0, Int.le_refl 0, Int.le_refl 0⟩
    · exact ⟨TaxLean.Commission.fedTax_nonneg _ _ hG hI1, Int.le_refl 0,
        TaxLean.Commission.provTax_nonneg _ _ hG hI1, Int.le_refl 0⟩
  · next _ _ v _ _ =>
    have t := fun q => Cumulative.tax_nonneg q (r.cumulative e v)
    unfold variesTax; simp only
    refine ⟨?_, ?_, Int.le_refl 0, Int.le_refl 0⟩ <;> split
    · exact (t _).2.2.1
    · exact (t _).1
    · exact (t _).2.2.2
    · exact (t _).2.1
  · have ht := fun q n => Retro.tax_nonneg q (r.retro e n)
    have fed := fun {q tc a cb eb ip inc x} =>
      roundDiv_nonneg _ _ (Quebec.T1_nonneg q tc a cb eb ip inc x) hp
    unfold fixedTaxes; simp only
    split
    · split
      · exact ⟨fed, Int.le_refl 0, Int.le_refl 0, Int.le_refl 0⟩
      · exact ⟨Deduction.fedTax_nonneg _ _ hp, Int.le_refl 0, Deduction.provTax_nonneg _ _ hp, Int.le_refl 0⟩
    · split
      · refine ⟨?_, ?_, Int.le_refl 0, Int.le_refl 0⟩ <;> split
        · unfold Retro.quebec; split <;> exact fed
        · exact fed
        · exact (ht _ _).2.2
        · exact Quebec.fedB_nonneg _ _
      · refine ⟨?_, ?_, ?_, ?_⟩ <;> split
        · unfold Retro.deductions; split <;> exact roundDiv_nonneg _ _ (Annual.fedTax_nonneg ..) hp
        · exact roundDiv_nonneg _ _ (Annual.fedTax_nonneg ..) hp
        · exact (ht _ _).1
        · exact (Bonus.bonusTax_nonneg _ _).1
        · unfold Retro.deductions; split <;> exact roundDiv_nonneg _ _ (Annual.provTax_nonneg ..) hp
        · exact roundDiv_nonneg _ _ (Annual.provTax_nonneg ..) hp
        · exact (ht _ _).2.1
        · exact (Bonus.bonusTax_nonneg _ _).2

/-- Quebec income tax, on the pay and on the lump sum. -/
theorem quebecTax_nonneg (e : Edition) (r : Request) (hB : 0 ≤ r.B) (t : Tax)
    (h : quebecTax e r = some t) : 0 ≤ t.pay ∧ 0 ≤ t.lump := by
  have hy : (r.forQuebecTax e).B = r.B := rfl
  have flat : 0 ≤ QuebecTax.flat (r.forQuebecTax e) := by
    unfold QuebecTax.flat roundDiv; rw [hy]; omega
  have varies : ∀ q c u, 0 ≤ QuebecTax.taxVaries q c u := by
    intro q c u; unfold QuebecTax.taxVaries; split
    · exact QuebecTax.webras_cumulative_nonneg q c u
    · exact QuebecTax.cumulative_nonneg q c u
  unfold quebecTax at h
  split at h
  · split at h <;> cases h
    unfold quebecVaries; simp only; split
    · exact ⟨varies _ _ _, flat⟩
    · exact ⟨varies _ _ _, Int.le_refl 0⟩
  · cases h
    have w := fun g => QuebecTax.withheld_nonneg (r.edition e) (r.claims e) (r.forQuebecTax e) g
      { P := 1, n := 1, G := 0 } (by rw [hy]; exact hB)
    unfold quebecFixed; simp only
    refine ⟨(w ⟨0, 0, 0, 0, 0⟩).1, ?_⟩
    split
    · exact (w _).2.1
    · exact Int.le_refl 0

/-- The provincial part, or Quebec income tax, on the pay and on the lump sum. -/
theorem provTax_nonneg (e : Edition) (r : Request) (hP : ∀ P, r.P = some P → 0 < P)
    (hpay : 0 ≤ r.pay) (hB : 0 ≤ r.B) (hI : ∀ c, r.commission = some c → 0 < c.I1) (p : Tax)
    (h : (if r.qc then quebecTax e r else some (taxes e r).1.prov) = some p) :
    0 ≤ p.pay ∧ 0 ≤ p.lump := by
  split at h
  · exact quebecTax_nonneg e r hB p h
  · cases h
    have ⟨_, _, p1, p2⟩ := taxes_nonneg e r hP hpay hI
    exact ⟨p1, p2⟩

/-- Income tax is never negative: the total on the pay and on the lump sum, and the federal
and provincial parts of each. -/
theorem tax_nonneg (e : Edition) (r : Request) (hP : ∀ P, r.P = some P → 0 < P)
    (hpay : 0 ≤ r.pay) (hB : 0 ≤ r.B) (hI : ∀ c, r.commission = some c → 0 < c.I1) :
    (∀ t, (compute e r).tax = some t → 0 ≤ t) ∧ (∀ t, (compute e r).bonusTax = some t → 0 ≤ t) ∧
      (∀ t, (compute e r).fedTax = some t → 0 ≤ t) ∧ (∀ t, (compute e r).provTax = some t → 0 ≤ t) ∧
      (∀ t, (compute e r).fedBonus = some t → 0 ≤ t) ∧
      (∀ t, (compute e r).provBonus = some t → 0 ≤ t) := by
  have ⟨f1, f2, _, _⟩ := taxes_nonneg e r hP hpay hI
  have hprov := provTax_nonneg e r hP hpay hB hI
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro t h
    change Option.map _ (if r.qc then quebecTax e r else some (taxes e r).1.prov) = some t at h
    obtain ⟨p, hp, rfl⟩ := Option.map_eq_some_iff.mp h
    exact Int.add_nonneg f1 (hprov p hp).1
  · intro t h
    change (if r.lump.isSome then Option.map _ (if r.qc then quebecTax e r else some (taxes e r).1.prov)
      else none) = some t at h
    split at h
    · obtain ⟨p, hp, rfl⟩ := Option.map_eq_some_iff.mp h
      exact Int.add_nonneg f2 (hprov p hp).2
    · cases h
  · intro t h
    change (if (taxes e r).2 then some (taxes e r).1.fed.pay else none) = some t at h
    split at h
    · cases h; exact f1
    · cases h
  · intro t h
    change (if (taxes e r).2 then Option.map (·.pay)
      (if r.qc then quebecTax e r else some (taxes e r).1.prov) else none) = some t at h
    split at h
    · obtain ⟨p, hp, rfl⟩ := Option.map_eq_some_iff.mp h
      exact (hprov p hp).1
    · cases h
  · intro t h
    change (if (taxes e r).2 && r.lump.isSome then some (taxes e r).1.fed.lump else none) = some t at h
    split at h
    · cases h; exact f2
    · cases h
  · intro t h
    change (if (taxes e r).2 && r.lump.isSome then Option.map (·.lump)
      (if r.qc then quebecTax e r else some (taxes e r).1.prov) else none) = some t at h
    split at h
    · obtain ⟨p, hp, rfl⟩ := Option.map_eq_some_iff.mp h
      exact (hprov p hp).2
    · cases h


/-! ## What `check` guarantees

`calculate` runs `check` before `compute`. These theorems carry the assumptions of `tax_nonneg`
from `check` to the result of `calculate`. -/

private theorem refuse_bind {α} (b : Bool) (w : String) (k : Unit → Except String α) :
    (refuse b w >>= k) = if b then .error w else k () := by
  cases b <;> rfl

private theorem bind_ok {ε α β} {m : Except ε α} {k : α → Except ε β} {b : β}
    (h : (m >>= k) = .ok b) : ∃ a, m = .ok a ∧ k a = .ok b := by
  cases m with
  | error x => cases h
  | ok a => exact ⟨a, rfl, h⟩

private theorem ite_error_ok {α} {c : Prop} [Decidable c] {w : String} {k : Except String α} {a : α}
    (h : (if c then .error w else k) = .ok a) : ¬c ∧ k = .ok a := by
  split at h
  · cases h
  · next hc => exact ⟨hc, h⟩

private theorem ite_error_peel {α} {c : Prop} [Decidable c] {w : String} {k : Except String α} {a : α}
    {goal : Prop} (hk : k = .ok a → goal) : (if c then .error w else k) = .ok a → goal :=
  fun h => hk (ite_error_ok h).2

/-- A loop whose every step succeeds and goes on holds for every element. -/
private theorem forIn_ok {α β ε} (p : α → Prop) (f : α → β → Except ε (ForInStep β))
    (hf : ∀ a b s, f a b = .ok s → p a ∧ ∃ b', s = .yield b') :
    ∀ (l : List α) (b u : β), forIn l b f = .ok u → ∀ a ∈ l, p a := by
  intro l
  induction l with
  | nil => intro _ _ _ a ha; cases ha
  | cons x xs ih =>
    intro b u h a ha
    simp only [List.forIn_cons] at h
    obtain ⟨s, hs, h⟩ := bind_ok h
    obtain ⟨px, b', rfl⟩ := hf x b s hs
    cases ha with
    | head => exact px
    | tail _ ha => exact ih b' u h a ha

/-- A request that `check` accepts has no negative amount. -/
theorem check_amounts (e : Edition) (r : Request) (h : check e r = .ok ()) :
    ∀ kv ∈ amounts r, 0 ≤ kv.2 := by
  unfold check at h
  obtain ⟨_, hl, _⟩ := bind_ok h
  refine forIn_ok (fun kv : String × Int => 0 ≤ kv.2) _ ?_ _ _ _ hl
  intro ⟨k, v⟩ b s hs
  simp only [refuse_bind] at hs
  split at hs
  · cases hs
  · next hc => cases hs; exact ⟨by simpa using hc, _, rfl⟩

/-- A request that `check` accepts has a positive number of pay periods. -/
theorem check_P (e : Edition) (r : Request) (h : check e r = .ok ()) : ∀ P, r.P = some P → 0 < P := by
  intro P hP
  unfold check at h
  obtain ⟨_, _, h⟩ := bind_ok h
  simp only [refuse_bind, hP] at h
  iterate 6 obtain ⟨_, h⟩ := ite_error_ok h
  obtain ⟨hc, _⟩ := ite_error_ok h
  simpa using hc

/-- A commission that `check` accepts has a positive `I1`. -/
theorem check_I1 (e : Edition) (r : Request) (h : check e r = .ok ()) :
    ∀ c, r.commission = some c → 0 < c.I1 := by
  intro c hc
  apply Int.not_le.mp
  intro hn
  have hd : decide (c.I1 ≤ 0) = true := by simpa using hn
  unfold check at h
  obtain ⟨_, _, h⟩ := bind_ok h
  simp only [refuse_bind, hc, hd, ite_true] at h
  iterate 6 obtain ⟨_, h⟩ := ite_error_ok h
  cases hP : r.P with
  | none =>
    simp only [hP] at h
    repeat' (first | (revert h; refine ite_error_peel ?_; intro h) | split at h)
    all_goals cases h
  | some P =>
    cases hN : r.n with
    | none =>
      simp only [hP, hN] at h
      repeat' (first | (revert h; refine ite_error_peel ?_; intro h) | split at h)
      all_goals cases h
    | some n =>
      simp only [hP, hN] at h
      repeat' (first | (revert h; refine ite_error_peel ?_; intro h) | split at h)
      all_goals cases h

/-- A request that `check` accepts meets the assumptions of `tax_nonneg`. -/
theorem check_ok (e : Edition) (r : Request) (h : check e r = .ok ()) :
    (∀ P, r.P = some P → 0 < P) ∧ 0 ≤ r.pay ∧ 0 ≤ r.B ∧ (∀ c, r.commission = some c → 0 < c.I1) := by
  have ha := check_amounts e r h
  have hpay : ("pay", r.pay) ∈ amounts r := by
    dsimp only [amounts]
    repeat apply List.mem_append_left
    exact List.mem_cons_self ..
  refine ⟨check_P e r h, ha _ hpay, ?_, check_I1 e r h⟩
  unfold Request.B
  cases hl : r.lump with
  | none => exact Int.le_refl 0
  | some l =>
    have hB : ("B", l.amount) ∈ amounts r := by
      dsimp only [amounts]
      apply List.mem_append_left
      apply List.mem_append_left
      apply List.mem_append_right
      rw [hl]
      apply List.mem_append_left
      exact List.mem_cons_self ..
    exact ha _ hB

/-- `calculate` gives the result of `compute`, on the request without the year-to-date amounts
of an exempt plan. So `C_cap`, `C2_cap`, `EI_cap` and `QPIP_cap` hold for every result. -/
theorem calculate_eq (e : Edition) (r : Request) (res : Result) (h : calculate e r = .ok res) :
    check e r.dropExempt = .ok () ∧ res = compute e r.dropExempt := by
  unfold calculate at h
  obtain ⟨u, hc, h⟩ := bind_ok h
  cases h
  exact ⟨hc, rfl⟩

/-- Income tax in every result of `calculate` is never negative: the total on the pay and on
the lump sum, and the federal and provincial parts of each. -/
theorem calculate_tax_nonneg (e : Edition) (r : Request) (res : Result) (h : calculate e r = .ok res) :
    (∀ t, res.tax = some t → 0 ≤ t) ∧ (∀ t, res.bonusTax = some t → 0 ≤ t) ∧
      (∀ t, res.fedTax = some t → 0 ≤ t) ∧ (∀ t, res.provTax = some t → 0 ≤ t) ∧
      (∀ t, res.fedBonus = some t → 0 ≤ t) ∧ (∀ t, res.provBonus = some t → 0 ≤ t) := by
  obtain ⟨hc, rfl⟩ := calculate_eq e r res h
  obtain ⟨hP, hpay, hB, hI⟩ := check_ok e _ hc
  exact tax_nonneg e _ hP hpay hB hI

end TaxLean.Payroll
