import Lean.Data.Json
import TaxLean.Editions
import TaxLean.Rules.Deduction
import TaxLean.Rules.Claims
import TaxLean.Rules.Bonus
import TaxLean.Rules.Commission
import TaxLean.Rules.Quebec
import TaxLean.Rules.QuebecTax
import TaxLean.Rules.Employer
import TaxLean.Rules.Retro
import TaxLean.Rules.Cumulative
import TaxLean.Rules.Exempt

/-!
# Oracle

A command-line program that runs the verified rules. Libraries in other
languages test themselves against it.

It reads one JSON object per line on standard input and writes one JSON
object per line on standard output. All money is in integer cents.

Input fields:

* `edition`: `"2024-01"`, `"2025-01"`, `"2025-07"`, `"2026-01"`, `"2026-07"` or `"2027-01"`. Or give `date` as
  `[year, month, day]` and the edition in force on that pay date is used.
* `province`: a two-letter code.
* `P`, `I`: pay periods in the year, and gross pay for the period.
* Optional: `TC`, `TCP` (default: the full basic amounts, as CRA's
  calculator shows them), `F`, `U1`, `PIYTD`, `D`, `D2`, `D1`, `IEYTD`
  (default 0).
* Optional: `PM`, pensionable months, 0 to 12 (default 12).
* Optional, for a bonus paid with this pay: `B`, and with it `F3`, `B1`,
  `F4`, `F5BYTD` (default 0). The output then has the bonus factors, with
  `fedBonus` and `provBonus` the tax on the bonus. `F3` cannot be more than
  the bonus less the CPP, EI and tax on it; CRA's calculator has the same limit.
* Optional, for a retroactive pay increase paid with this pay: `RETRO`, and
  `RETRON`, the pay periods it applies to; with it `F3` and `F5BYTD`. The
  output is as for a bonus. `G1` and the other Quebec inputs for a bonus apply.
* Optional, for the year: `HD` (prescribed zone), `F1` (other deductions), `K3`
  and `K3P` (other credits, as amounts of tax), `FUND` and `FUNDP` (cost of
  labour-sponsored fund shares with a federal or a provincial credit), and
  `DEPENDANTS`, a count, for Ontario's tax reduction.
* Optional: `F2`, alimony or maintenance taken from this pay (for a commission,
  for the year), and `L`, extra tax asked for. Add `L` to the tax
  withheld: only `T` and `netPay` include it. A commission also takes `U1` for
  the year. Quebec income tax uses none of these: give `QJ`, `QK1` and `QL`.
* For a commission payment, leave out `P` and `I` and give `I1`, `E`, `G`,
  and optionally `N` and `FA`.
* `province` may be `"QC"`. The output then has federal tax, QPP (`C`, `C2`),
  Quebec EI, `QPP` and `QPP2`, Quebec income tax (`qcTax`, and `qcBonus` with a bonus) and the
  QPIP premium (`QPIP`). Optional inputs, with TP-1015.F names: `QE` (variable
  `E`, default the basic personal amount), `QF` (variable `F`, default `F`),
  `QQ` (`Q + Q1`), `QL`, `QJ`, `QK1`, and `QPIPYTD`, premiums so far. All of
  the pay counts as eligible for QPIP.
* Withhold `QPP` and `QPP2`. `C` and `C2` are what CRA's calculator shows for
  QPP, and with a bonus they can differ: see `QuebecTax.qpp`.
* `qcTax` and `qcBonus` have the rounding of Revenu Québec's calculator,
  WebRAS, and `qcBonus` is by method 1 of section 2.1.2. For a bonus after the
  first pay period give `PR`, pay periods left, and `G1`, `QF1`, `H1` and
  `CSA1`, the amounts accrued. `qcTaxGuide` and `qcBonusGuide` have the rounding
  of the guide's examples, and `qcBonusGuide` is by method 2.
* For pay that varies in Quebec, give `n`, `P` and `GYTD`, and optionally
  `FYTD`, `CSAYTD`, `BYTD`, `CSBYTD` and `M`: section 2.2, method 1. The
  output has only `qcTax`, as WebRAS calculates it, and `qcTaxGuide`. They
  differ by more than rounding: see `QuebecTax.Webras`. Totals include this
  period. For a commission with form TP-1015.R.13.1-V, give `COM`, the whole
  commission for this period, and `COMPCT`, the form's percentage in hundredths
  of a percent, and leave that commission out of `GYTD`. Also give `PAY`, the
  other pay of this period (default 0; it is in `GYTD` too), and `PIYTD`, `D`, `D2` and
  `PM` as for a salary. `CSAYTD` is then for earlier periods only. The output
  has `CSA` for this period, and `GYTD` and `CSAYTD` with this period in them, to
  carry to the next. As in WebRAS, `CSA` is on the commission with the percentage;
  `qcTaxGuide` uses the QPP on the whole commission. Get the contributions from a
  separate call with the whole pay as `I`.
* For pay that varies by T4127 Option 2, give `"option2": true`, `n` (the number
  of this pay period), `IYTD` (pay before this one, without bonuses), and
  optionally `FYTD`, `F2YTD`, `F5AYTD`, `U1YTD`, `M` and `M1` (tax withheld on
  pay and on bonuses), and `NTOTAL` (periods in `S1`, default `P`). `B` and the
  inputs with it may be given. The output has `tax` and `bonusTax`, federal and
  provincial together; for Quebec they are federal only.
* For an employee that this employer moved between Quebec and another province
  this year, give `DT` and `D2T`: contributions to the other plan (QPP and QPP2
  outside Quebec, CPP and CPP2 in Quebec). `D` and `D2` are then those to the
  present plan; `PIYTD`, `IEYTD` and `D1` count both places. The output gains
  `EIMoved`, the premium by T4127's rule for a move. `EI` is what CRA's
  calculator gives, which does not follow that rule. `EIMoved` needs `IEYTD`.
* For pay where not everything is taxed, pensionable and insurable, such as
  benefits, an employer's RRSP contribution or income on a reserve, `I` (`G`
  for a commission) is the part that income tax is on. Optional: `PI`,
  pensionable earnings, and `IE`, insurable earnings, for the pay without any
  bonus (default `I`); `IP`, earnings eligible for QPIP (default `IE`, as CRA's
  calculator does; Revenu Québec leaves out benefits that are not in cash);
  `QI`, the part that Quebec income tax is on (default `I`); `GROSS`, only to copy CRA's
  calculator, which uses the whole pay and not `PI` for CPP2, and in two steps
  when there is a bonus (default `PI`, as in T4127); `HSFPAY`, the pay that the health services fund is on
  (default the most of these, and any bonus); and `CASH`, what `netPay` starts from (default `I`).
  `PEYTD`, `IEYTD` and `IPYTD` are the same for earlier pays in Option 2, and
  `PI1`, `IE1` and `IP1` for the year's remuneration `I1` of a commission.
* `CPPX`, `EIX`, `QPIPX`: `true` for an employee exempt from CPP or QPP, EI, or
  QPIP. Year-to-date amounts for that plan are then ignored, and there is no
  credit for it. `PENSION`: `true` for pension income, which has none of the
  three and is not employment income.
* Employer amounts: `employerC`, `employerC2` and `employerEI`; for Quebec also
  `employerQPP`, `employerQPP2`, `employerQPIP` (as WebRAS) and
  `employerQPIPGuide`. Optional input `ER`: the employer's EI multiple in parts
  per 10,000, for a reduced rate (default 14000). `QPIPRYTD`: the employer's
  QPIP so far (default: from `QPIPYTD`).
* For Quebec's health services fund give `HSFPAYROLL`, the employer's total
  payroll for the year, and optionally `HSFSECTOR`: `"general"` (default),
  `"primary"` or `"public"`. The output then has `HSF`, and `HSFRATE` in
  hundredths of a percent, as WebRAS gives them, and `HSFRATEGuide`, the rate
  by the guide's formula. Exemptions are not applied.
* Optional: `formulaClaims`. When `true`, a `TC` or `TCP` that is not given
  is set by the T4127 formula for an employee with no TD1 (`BPAF`, `BPAMB`,
  `BPAYT`), which depends on income. Not with a bonus: T4127 does not say which
  income to use, so give `TC` and `TCP`.

No number may be negative. Input that mixes kinds of payment is refused.

Output: every T4127 factor of the calculation, or `{"error": "..."}`.
-/

open Lean TaxLean TaxLean.Deduction

def editionByName : String → Option Edition
  | "2024-01" => some jan2024
  | "2026-01" => some jan2026
  | "2025-01" => some jan2025
  | "2025-07" => some jul2025
  | "2026-07" => some jul2026
  | "2027-01" => some jan2027
  | _ => none

def provinceByName : String → Option Province
  | "AB" => some .AB | "BC" => some .BC | "MB" => some .MB | "NB" => some .NB
  | "NL" => some .NL | "NS" => some .NS | "NT" => some .NT | "NU" => some .NU
  | "ON" => some .ON | "PE" => some .PE | "SK" => some .SK | "YT" => some .YT
  | _ => none

def field (j : Json) (k : String) : Except String Int :=
  match j.getObjVal? k with
  | .ok v => v.getInt?
  | .error _ => throw s!"missing field {k}"

def fieldOr (j : Json) (k : String) (dflt : Int) : Except String Int :=
  match j.getObjVal? k with
  | .ok v => v.getInt?
  | .error _ => pure dflt

def has (j : Json) (k : String) : Bool := (j.getObjVal? k).isOk

def flag (j : Json) (k : String) : Bool :=
  match j.getObjVal? k with
  | .ok (.bool b) => b
  | _ => false

def withFields (a b : Json) : Json := a.mergeObj b

def daysIn (y m : Nat) : Nat :=
  if m == 2 then (if y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) then 29 else 28)
  else if m == 4 || m == 6 || m == 9 || m == 11 then 30 else 31

/-- Checks that hold for every kind of payment. -/
def checkInput (j : Json) (qc : Bool) : Except String Unit := do
  for (k, v) in (← j.getObj?).toList do
    if let .ok i := v.getInt? then
      if i < 0 then throw s!"{k} must not be negative"
  if 12 < (← fieldOr j "PM" 12) then throw "PM must be from 0 to 12"
  if 366 < (← fieldOr j "P" 1) then throw "P must be at most 366"
  for k in ["CPPX", "EIX", "QPIPX", "PENSION", "option2", "formulaClaims"] do
    if has j k then
      match j.getObjVal? k with
      | .ok (.bool _) => pure ()
      | _ => throw s!"{k} must be true or false"
  if !qc then
    for k in ["IP", "QI", "QPIPX"] do
      if has j k then throw s!"{k} is for Quebec only"
  if has j "COM" != has j "COMPCT" || (has j "COM" && !has j "GYTD") then
    throw "COM, COMPCT and GYTD go together"
  for k in ["PI1", "IE1", "IP1"] do
    if has j k && !has j "G" then throw s!"{k} needs G"
  if has j "PAY" && !has j "COM" then throw "PAY needs COM"
  if has j "COM" && (← fieldOr j "GYTD" 0) < (← fieldOr j "PAY" 0) then throw "PAY must not be more than GYTD"
  if 10000 < (← fieldOr j "COMPCT" 0) then throw "COMPCT must be at most 10000"
  if has j "GYTD" then
    if !qc then throw "GYTD is for Quebec only"
    for k in ["I", "B", "G", "I1", "RETRO", "DT", "D2T", "PI", "IE", "IP", "QI"] do
      if has j k then throw s!"GYTD cannot be given with {k}"
  if has j "G" then
    for k in ["P", "I", "B", "RETRO"] do
      if has j k then throw s!"G cannot be given with {k}"

def retroJson (e : Edition) (y : Retro.Input) (qc : Bool) : Json :=
  let r := if qc then e.forQuebec else e
  let common (d : Bonus.Output) : List (String × Json) := [
    ("TC", toJson y.pay.TC), ("C", toJson d.cpp), ("C2", toJson d.cpp2), ("EI", toJson d.ei),
    ("F5", toJson (Bonus.F5 r (Retro.asBonus y))), ("F5A", toJson (Retro.F5A r y)), ("F5B", toJson (Retro.F5B r y)),
    ("A", toJson (Retro.A0 r y)), ("A1", toJson (Retro.A1 r y)),
    ("fedTax", toJson d.fed), ("fedBonus", toJson d.fedB)]
  if qc then
    let d := Retro.quebec e y
    Json.mkObj (common { fed := d.fed, fedB := d.fedB, cpp := d.cpp, cpp2 := d.cpp2, ei := d.ei, prov := 0, provB := 0 })
  else
    let d := Retro.deductions e y
    Json.mkObj (common d ++ [("TCP", toJson y.pay.TCP), ("provTax", toJson d.prov), ("provBonus", toJson d.provB)])

def option2Json (j : Json) (e : Edition) (y : Bonus.Input) (qc : Bool) : Except String Json := do
  for k in ["RETRO", "RETRON", "formulaClaims"] do
    if has j k then throw s!"option2 cannot be given with {k}"
  let r := if qc then e.forQuebec else e
  let z : Cumulative.Input := {
    now := y
    n := ← field j "n"
    total := ← fieldOr j "NTOTAL" y.pay.P
    IYTD := ← field j "IYTD"
    FYTD := ← fieldOr j "FYTD" 0
    F2YTD := ← fieldOr j "F2YTD" 0
    F5AYTD := ← fieldOr j "F5AYTD" 0
    U1YTD := ← fieldOr j "U1YTD" 0
    M := ← fieldOr j "M" 0
    M1 := ← fieldOr j "M1" 0 }
  let z := { z with
    adjPIYTD := (← fieldOr j "PEYTD" z.IYTD) - z.IYTD
    adjIEYTD := (← fieldOr j "IEYTD" z.IYTD) - z.IYTD
    adjIPYTD := (← fieldOr j "IPYTD" (← fieldOr j "IEYTD" z.IYTD)) - z.IYTD }
  if z.n ≤ 0 ∨ z.total < z.n then throw "n must be from 1 to the number of pay periods"
  if y.B1 < y.F4 then throw "F4 must not be more than B1"
  if y.B < y.F3 then throw "F3 must not be more than the bonus"
  let a := Cumulative.A r z
  pure <| Json.mkObj [("TC", toJson y.pay.TC), ("TCP", toJson y.pay.TCP),
    ("C", toJson (Bonus.C r y)), ("C2", toJson (Bonus.C2 r y)), ("EI", toJson (Bonus.EI r y)),
    ("F5A", toJson (Bonus.F5A r y)), ("F5B", toJson (Bonus.F5B r y)), ("A", toJson a), ("AB", toJson (Cumulative.AB r z)),
    ("annualTax", toJson (if qc then Cumulative.quebecAnnualTax e z a y.B1 else Cumulative.annualTax e z a y.B1)),
    ("tax", toJson (if qc then Cumulative.quebecTax e z else Cumulative.tax e z)),
    ("bonusTax", toJson (if qc then Cumulative.quebecBonusTax e z else Cumulative.bonusTax e z))]

def pickEdition (j : Json) : Except String Edition := do
  match j.getObjVal? "edition" with
  | .ok v =>
    let name ← v.getStr?
    match editionByName name with
    | some e => pure e
    | none => throw s!"unknown edition {name}"
  | .error _ =>
    let d ← j.getObjVal? "date"
    let parts ← d.getArr?
    if h : parts.size = 3 then
      let y ← parts[0].getNat?
      let m ← parts[1].getNat?
      let dd ← parts[2].getNat?
      if m < 1 ∨ 12 < m ∨ dd < 1 ∨ daysIn y m < dd then throw "no such date"
      match editionFor ⟨y, m, dd⟩ with
      | some e => pure e
      | none => throw "no edition on file for that date"
    else throw "date must be [year, month, day]"

/-- The employer's CPP and EI. -/
def employerJson (j : Json) (c c2 ei : Int) : Except String Json := do
  let m ← fieldOr j "ER" Employer.eiMultiple
  if Employer.eiMultiple < m then throw "ER must be at most 14000"
  pure <| Json.mkObj [("employerC", toJson c), ("employerC2", toJson c2),
    ("employerEI", toJson (Employer.ei m ei))]

/-- QPIP on `pay`, and the employer's amounts that only Quebec has. `gross` is
the whole pay. -/
def quebecPremiumsJson (j : Json) (e : Edition) (pay gross : Int) : Except String Json := do
  let fundPay ← fieldOr j "HSFPAY" (if flag j "PENSION" then 0 else gross)
  let ytd ← fieldOr j "QPIPYTD" 0
  let employer ← fieldOr j "QPIPRYTD" (Employer.qpipYtd e ytd)
  let premium := QuebecTax.qpip e pay ytd
  let sector ← match j.getObjVal? "HSFSECTOR" with
    | .error _ => pure Employer.Sector.general
    | .ok (.str "general") => pure .general
    | .ok (.str "primary") => pure .primary
    | .ok (.str "public") => pure .publicSector
    | .ok _ => throw "HSFSECTOR must be general, primary or public"
  let fund ← if has j "HSFPAYROLL" then do
      let total ← field j "HSFPAYROLL"
      pure [("HSFRATE", toJson (Employer.hsfRate e sector total)),
        ("HSFRATEGuide", toJson (Employer.hsfRateGuide e sector total)), ("HSF", toJson (Employer.hsf e sector total fundPay))]
    else if has j "HSFSECTOR" then throw "HSFSECTOR needs HSFPAYROLL" else pure []
  pure <| Json.mkObj <| [("QPIP", toJson premium), ("employerQPIP", toJson (Employer.qpip e premium pay employer)),
    ("employerQPIPGuide", toJson (Employer.qpipGuide e pay employer))] ++ fund

/-- The parts of a pay that each deduction is on, without a bonus. -/
structure Earnings where
  PI : Int
  IE : Int
  IP : Int
  QI : Int
  gross : Int
  /-- The pay for the health services fund, unless it is given. -/
  most : Int

def earnings (j : Json) (pay : Int) : Except String Earnings := do
  let PI ← fieldOr j "PI" pay
  let IE ← fieldOr j "IE" pay
  let IP ← fieldOr j "IP" IE
  let QI ← fieldOr j "QI" pay
  let gross ← fieldOr j "GROSS" PI
  if gross < PI then throw "GROSS must not be less than PI"
  pure { PI, IE, IP, QI, gross, most := max pay (max PI (max IE QI)) }

def extras (j : Json) : Except String Extras := do
  pure {
    HD := ← fieldOr j "HD" 0
    F1 := ← fieldOr j "F1" 0
    K3 := ← fieldOr j "K3" 0
    K3P := ← fieldOr j "K3P" 0
    fund := ← fieldOr j "FUND" 0
    fundP := ← fieldOr j "FUNDP" 0
    dependants := ← fieldOr j "DEPENDANTS" 0 }

def runCommission (j : Json) (e : Edition) (province : Province) (qc : Bool) : Except String Json := do
  let I1 ← field j "I1"
  if I1 ≤ 0 then throw "I1 must be positive"
  let n : Option Int ← if has j "N" then (do pure (some (← field j "N"))) else pure none
  if 366 < n.getD 0 then throw "N must be at most 366"
  let x : Commission.Input := {
    province := province
    I1 := I1
    E := ← fieldOr j "E" 0
    G := ← field j "G"
    N := n
    FA := ← fieldOr j "FA" 0
    U1 := ← fieldOr j "U1" 0
    TC := ← fieldOr j "TC" e.fed.bpaMax
    TCP := ← fieldOr j "TCP" (e.prov province).basicAmount
    PIYTD := ← fieldOr j "PIYTD" 0
    D := ← fieldOr j "D" 0
    D2 := ← fieldOr j "D2" 0
    DT := ← fieldOr j "DT" 0
    D2T := ← fieldOr j "D2T" 0
    D1 := ← fieldOr j "D1" 0
    PM := ← fieldOr j "PM" 12
    F2 := ← fieldOr j "F2" 0
    L := ← fieldOr j "L" 0
    extras := ← extras j }
  let w ← earnings j x.G
  let IE1 ← fieldOr j "IE1" x.I1
  let x := { x with
    adjPI := w.PI - x.G, adjIE := w.IE - x.G, adjGross := w.gross - x.G
    adjPI1 := (← fieldOr j "PI1" x.I1) - x.I1, adjIE1 := IE1 - x.I1, adjIP1 := (← fieldOr j "IP1" IE1) - x.I1 }
  let r := if qc then e.forQuebec else e
  let x : Commission.Input :=
    if flag j "formulaClaims" then
      { x with TC := if has j "TC" then x.TC else Commission.formulaTC r x,
               TCP := if has j "TCP" then x.TCP else Commission.formulaTCP r x }
    else x
  if qc then
    let d := Quebec.commission e x
    let out := Json.mkObj [("TC", toJson x.TC), ("C", toJson d.cpp), ("C2", toJson d.cpp2),
      ("EI", toJson d.ei), ("F5", toJson (Commission.F5 e.forQuebec x)),
      ("A", toJson (Commission.A e.forQuebec x)), ("T1", toJson (Quebec.commissionT1 e x)),
      ("fedTax", toJson d.fed), ("QPP", toJson d.cpp), ("QPP2", toJson d.cpp2),
      ("employerQPP", toJson d.cpp), ("employerQPP2", toJson d.cpp2)]
    let out := withFields out (← employerJson j d.cpp d.cpp2 d.ei)
    return withFields out (← quebecPremiumsJson j e w.IP w.most)
  let out := Json.mkObj [
    ("TC", toJson x.TC), ("TCP", toJson x.TCP),
    ("C", toJson (Commission.C e x)), ("C2", toJson (Commission.C2 e x)),
    ("EI", toJson (Commission.EI e x)), ("F5", toJson (Commission.F5 e x)),
    ("A", toJson (Commission.A e x)), ("T1", toJson (Commission.T1 e x)),
    ("T2", toJson (Commission.T2 e x)), ("fedTax", toJson (Commission.fedTax e x)),
    ("provTax", toJson (Commission.provTax e x))]
  return withFields out (← employerJson j (Commission.C e x) (Commission.C2 e x) (Commission.EI e x))

def bonusJson (e : Edition) (y : Bonus.Input) : Json :=
  let d := Bonus.deductions e y
  Json.mkObj [
    ("TC", toJson y.pay.TC), ("TCP", toJson y.pay.TCP),
    ("C", toJson d.cpp), ("C2", toJson d.cpp2), ("EI", toJson d.ei),
    ("F5", toJson (Bonus.F5 e y)), ("F5A", toJson (Bonus.F5A e y)), ("F5B", toJson (Bonus.F5B e y)),
    ("A", toJson (Bonus.Areg e y)), ("A1", toJson (Bonus.A1 e y)), ("A2", toJson (Bonus.A2 e y)),
    ("fedTax", toJson d.fed), ("provTax", toJson d.prov),
    ("fedBonus", toJson d.fedB), ("provBonus", toJson d.provB)]

def quebecClaims (j : Json) (e : Edition) : Except String QuebecTax.Claims := do
  pure {
    E := ← fieldOr j "QE" e.quebec.basicAmount
    Q := ← fieldOr j "QQ" 0
    L := ← fieldOr j "QL" 0
    J := ← fieldOr j "QJ" 0
    K1 := ← fieldOr j "QK1" 0 }

def runCumulative (j : Json) (e : Edition) : Except String Json := do
  let P ← field j "P"
  let n ← field j "n"
  if n ≤ 0 ∨ P < n then throw "n must be from 1 to P"
  let com ← fieldOr j "COM" 0
  let pct ← fieldOr j "COMPCT" 0
  let other ← fieldOr j "PAY" 0
  let x : Deduction.Input := {
    province := .ON, P := P, I := 0, TC := 0, TCP := 0
    PIYTD := ← fieldOr j "PIYTD" 0
    D := ← fieldOr j "D" 0
    D2 := ← fieldOr j "D2" 0
    PM := ← fieldOr j "PM" 12 }
  let csa := if has j "COM" then QuebecTax.commissionCSA e x other com pct else 0
  let csaGuide := if has j "COM" then QuebecTax.commissionCSAGuide e x other com else 0
  let before ← fieldOr j "CSAYTD" 0
  let G := (← field j "GYTD") + QuebecTax.commissionPay com pct
  let u : QuebecTax.Cumulative := {
    P := P
    n := n
    G := G
    F := ← fieldOr j "FYTD" 0
    CSA := before + csa
    B := ← fieldOr j "BYTD" 0
    CSB := ← fieldOr j "CSBYTD" 0
    M := ← fieldOr j "M" 0 }
  let c ← quebecClaims j e
  pure <| Json.mkObj [("qcTax", toJson (QuebecTax.Webras.cumulative e c u)),
    ("qcTaxGuide", toJson (QuebecTax.cumulative e c { u with CSA := before + csaGuide }))]
    |> (if has j "COM" then (withFields · (Json.mkObj [("GYTD", toJson G), ("CSA", toJson csa), ("CSAYTD", toJson (before + csa))])) else id)

def quebecTaxJson (j : Json) (e : Edition) (x : Deduction.Input) : Except String Json := do
  let c ← quebecClaims j e
  let w ← earnings j x.I
  let x := { x with F := ← fieldOr j "QF" x.F, I := w.QI, adjPI := w.PI - w.QI, adjGross := w.PI - w.QI }
  let none : Bonus.Input := { pay := x, B := 0 }
  let out := Json.mkObj [("QE", toJson c.E), ("H", toJson (QuebecTax.H e x.P x.I)),
    ("QPP", toJson (QuebecTax.qpp e none)), ("QPP2", toJson (QuebecTax.qpp2 e none)),
    ("qcTax", toJson (QuebecTax.Webras.regular e c none)),
    ("qcTaxGuide", toJson (QuebecTax.regular e c x)),
    ("employerQPP", toJson (QuebecTax.qpp e none)), ("employerQPP2", toJson (QuebecTax.qpp2 e none))]
  return withFields out (← quebecPremiumsJson j e w.IP w.most)

def quebecBonusTaxJson (j : Json) (e : Edition) (y : Bonus.Input) : Except String Json := do
  let c ← quebecClaims j e
  let w ← earnings j y.pay.I
  let y := { y with pay := { y.pay with F := ← fieldOr j "QF" y.pay.F, I := w.QI, adjPI := w.PI - w.QI, adjGross := w.PI - w.QI } }
  let g : QuebecTax.Accrued := {
    PR := ← fieldOr j "PR" y.pay.P
    G1 := ← fieldOr j "G1" 0
    F1 := ← fieldOr j "QF1" 0
    H1 := ← fieldOr j "H1" 0
    CSA1 := ← fieldOr j "CSA1" 0 }
  if g.PR ≤ 0 ∨ y.pay.P < g.PR then throw "PR must be from 1 to P"
  -- Tax on the regular pay: `CSA` is its share of the period's QPP.
  let reg := max 0 (roundDiv (QuebecTax.annualTax e c
    (QuebecTax.taxable e c y.pay (QuebecTax.CSA e y)) (y.pay.P * c.Q)) y.pay.P + c.L)
  let out := Json.mkObj [("QE", toJson c.E), ("H", toJson (QuebecTax.H e y.pay.P y.pay.I)),
    ("QPP", toJson (QuebecTax.qpp e y)), ("QPP2", toJson (QuebecTax.qpp2 e y)),
    ("CSA", toJson (QuebecTax.CSA e y)), ("CSB", toJson (QuebecTax.CSB e y)),
    ("qcTax", toJson (QuebecTax.Webras.regular e c y)),
    ("qcBonus", toJson (QuebecTax.Webras.lumpSum e c y g)),
    ("qcTaxGuide", toJson reg), ("qcBonusGuide", toJson (QuebecTax.lumpSum2 e c y)),
    ("employerQPP", toJson (QuebecTax.qpp e y)), ("employerQPP2", toJson (QuebecTax.qpp2 e y))]
  return withFields out (← quebecPremiumsJson j e (w.IP + y.B) (w.most + y.B))

def quebecJson (e : Edition) (x : Deduction.Input) : Json :=
  let d := Quebec.deductions e x
  Json.mkObj [("TC", toJson x.TC), ("C", toJson d.cpp), ("C2", toJson d.cpp2), ("EI", toJson d.ei),
    ("F5", toJson (Deduction.F5 e.forQuebec x)), ("A", toJson (Deduction.A e.forQuebec x)),
    ("T1", toJson (Quebec.salaryT1 e x)), ("fedTax", toJson d.fed)]

def quebecBonusJson (e : Edition) (y : Bonus.Input) : Json :=
  let d := Quebec.bonus e y
  let q := e.forQuebec
  Json.mkObj [("TC", toJson y.pay.TC), ("C", toJson d.cpp), ("C2", toJson d.cpp2), ("EI", toJson d.ei),
    ("F5", toJson (Bonus.F5 q y)), ("F5A", toJson (Bonus.F5A q y)), ("F5B", toJson (Bonus.F5B q y)),
    ("A", toJson (Bonus.Areg q y)), ("A1", toJson (Bonus.A1 q y)), ("A2", toJson (Bonus.A2 q y)),
    ("fedTax", toJson d.fed), ("fedBonus", toJson d.fedB)]

/-- CRA's calculator refuses deductions from the bonus that are more than the
bonus less the CPP, EI and tax on it. -/
def checkBonusDeduction (e : Edition) (y : Bonus.Input) (qc : Bool) : Except String Unit := do
  let r := if qc then e.forQuebec else e
  let d := Bonus.deductions e y
  let tax := if qc then (Quebec.bonus e y).fedB else d.fedB + d.provB
  let cpp := Bonus.C r y - Deduction.C r y.pay
  let ei := Bonus.EI r y - Deduction.EI r y.pay
  if 0 < y.F3 ∧ y.B - cpp - ei - tax < y.F3 then
    throw "F3 must not be more than the bonus less the CPP, EI and tax on it"

/-- The edition without the plans that the employee is exempt from. -/
def exempt (j : Json) (e : Edition) : Edition :=
  let e := if flag j "CPPX" then e.noCpp else e
  let e := if flag j "EIX" then e.noEi else e
  let e := if flag j "QPIPX" then e.noQpip else e
  if flag j "PENSION" then e.pension else e

/-- The input without year-to-date amounts of those plans. -/
def dropExempt (j : Json) : Except String Json := do
  let all := flag j "PENSION"
  let drop := (if all || flag j "CPPX" then ["D", "D2", "DT", "D2T", "PIYTD"] else [])
    ++ (if all || flag j "EIX" then ["D1"] ++ (if flag j "option2" then [] else ["IEYTD"]) else [])
    ++ (if all || flag j "QPIPX" then ["QPIPYTD", "QPIPRYTD"] else [])
  pure (Json.mkObj ((← j.getObj?).toList.filter fun (k, _) => !drop.contains k))

def calculate (j : Json) : Except String Json := do
  let e := exempt j (← pickEdition j)
  let pname ← (← j.getObjVal? "province").getStr?
  let qc := pname == "QC"
  -- The Quebec rules ignore `province` and `TCP`.
  let some province := if qc then some .ON else provinceByName pname
    | throw s!"unknown province {pname}"
  checkInput j qc
  if has j "GYTD" then return ← runCumulative j e
  if has j "G" then return ← runCommission j e province qc
  let P ← field j "P"
  if P ≤ 0 then throw "P must be positive"
  let x : Input := {
    province := province
    P := P
    I := ← field j "I"
    TC := ← fieldOr j "TC" e.fed.bpaMax
    TCP := ← fieldOr j "TCP" (e.prov province).basicAmount
    F := ← fieldOr j "F" 0
    U1 := ← fieldOr j "U1" 0
    PIYTD := ← fieldOr j "PIYTD" 0
    D := ← fieldOr j "D" 0
    D2 := ← fieldOr j "D2" 0
    DT := ← fieldOr j "DT" 0
    D2T := ← fieldOr j "D2T" 0
    D1 := ← fieldOr j "D1" 0
    IEYTD := ← fieldOr j "IEYTD" 0
    PM := ← fieldOr j "PM" 12
    F2 := ← fieldOr j "F2" 0
    L := ← fieldOr j "L" 0
    extras := ← extras j }
  let w ← earnings j x.I
  let x := { x with adjPI := w.PI - x.I, adjIE := w.IE - x.I, adjIP := w.IP - x.I, adjGross := w.gross - x.I }
  if flag j "option2" then
    let y : Bonus.Input := {
      pay := x
      B := ← fieldOr j "B" 0
      F3 := ← fieldOr j "F3" 0
      B1 := ← fieldOr j "B1" 0
      F4 := ← fieldOr j "F4" 0
      F5BYTD := ← fieldOr j "F5BYTD" 0 }
    let r := if qc then e.forQuebec else e
    return withFields (← option2Json j e y qc) (← employerJson j (Bonus.C r y) (Bonus.C2 r y) (Bonus.EI r y))
  for k in ["IYTD", "M1", "NTOTAL", "PEYTD", "IPYTD"] do
    if has j k then throw s!"{k} needs option2"
  if flag j "formulaClaims" && (has j "B" || has j "RETRO") then
    throw "formulaClaims does not cover a bonus: give TC and TCP"
  let r := if qc then e.forQuebec else e
  let x : Input :=
    if flag j "formulaClaims" then
      { x with TC := if has j "TC" then x.TC else formulaTC r x,
               TCP := if has j "TCP" then x.TCP else formulaTCP r x }
    else x
  if has j "RETRO" then
    for k in ["B", "B1", "F4"] do
      if has j k then throw s!"RETRO cannot be given with {k}"
    let y : Retro.Input := {
      pay := x
      R := ← field j "RETRO"
      N := ← field j "RETRON"
      F3 := ← fieldOr j "F3" 0
      F5BYTD := ← fieldOr j "F5BYTD" 0 }
    if y.R ≤ 0 then throw "RETRO must be positive"
    if y.N ≤ 0 then throw "RETRON must be positive"
    let b := Retro.asBonus y
    let employer ← employerJson j (Bonus.C r b) (Bonus.C2 r b) (Bonus.EI r b)
    let out := withFields (retroJson e y qc) employer
    if qc then return withFields out (← quebecBonusTaxJson j e b)
    return out
  if has j "RETRON" then throw "RETRON needs RETRO"
  if has j "B" then
    let y : Bonus.Input := {
      pay := x
      B := ← field j "B"
      F3 := ← fieldOr j "F3" 0
      B1 := ← fieldOr j "B1" 0
      F4 := ← fieldOr j "F4" 0
      F5BYTD := ← fieldOr j "F5BYTD" 0 }
    if y.pay.I + y.B ≤ 0 then throw "I and B must not both be zero"
    if y.B1 < y.F4 then throw "F4 must not be more than B1"
    checkBonusDeduction e y qc
    let r := if qc then e.forQuebec else e
    let employer ← employerJson j (Bonus.C r y) (Bonus.C2 r y) (Bonus.EI r y)
    if qc then return withFields (withFields (quebecBonusJson e y) employer) (← quebecBonusTaxJson j e y)
    return withFields (bonusJson e y) employer
  let employer ← employerJson j (C r x) (C2 r x) (EI r x)
  if qc then return withFields (withFields (quebecJson e x) employer) (← quebecTaxJson j e x)
  let b := breakdown e x
  return withFields (Json.mkObj [
    ("TC", toJson x.TC), ("TCP", toJson x.TCP),
    ("C", toJson b.C), ("C2", toJson b.C2), ("EI", toJson b.EI), ("F5", toJson b.F5),
    ("A", toJson b.A), ("K1", toJson b.K1), ("K2", toJson b.K2), ("K4", toJson b.K4),
    ("T3", toJson b.T3), ("T1", toJson b.T1), ("K1P", toJson b.K1P), ("K2P", toJson b.K2P), ("K4P", toJson b.K4P), ("K5P", toJson b.K5P),
    ("T4", toJson b.T4), ("V1", toJson b.V1), ("V2", toJson b.V2), ("S", toJson b.S),
    ("T2", toJson b.T2), ("fedTax", toJson b.fedTax), ("provTax", toJson b.provTax),
    ("T", toJson b.T), ("netPay", toJson (b.netPay + (← fieldOr j "CASH" x.I) - x.I))]) employer

def run (line : String) : Except String Json := do
  let j ← dropExempt (← Json.parse line)
  let out ← calculate j
  if !(has j "DT" || has j "D2T") then return out
  if !has j "IEYTD" || flag j "EIX" || flag j "PENSION" then return out
  let e ← pickEdition j
  let r := if (← (← j.getObjVal? "province").getStr?) == "QC" then e.forQuebec else e
  let ie := (← fieldOr j "IE" ((← fieldOr j "I" 0) + (← fieldOr j "G" 0))) + (← fieldOr j "B" 0) + (← fieldOr j "RETRO" 0)
  return withFields out (Json.mkObj [("EIMoved", toJson (Deduction.EIMoved r ie (← field j "IEYTD")))])

partial def loop (stdin stdout : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  if !line.trimAscii.isEmpty then
    let out := match run line with
      | .ok j => j
      | .error msg => Json.mkObj [("error", toJson msg)]
    stdout.putStrLn out.compress
    -- A client may wait for this answer before it sends the next line.
    stdout.flush
  loop stdin stdout

/-! ## Amounts as JSON, for libraries in other languages -/

def bracketsJson (t : Table) : Json :=
  Json.arr ((t.first :: t.rest).map fun b =>
    Json.mkObj [("threshold", toJson b.threshold), ("rate", toJson b.rate), ("k", toJson b.k)]).toArray

def ruleJson : ProvRule → Json
  | .plain => Json.mkObj [("kind", "plain")]
  | .yukon => Json.mkObj [("kind", "yukon")]
  | .alberta floor num den => Json.mkObj [("kind", "alberta"), ("creditFloor", toJson floor),
      ("creditRateNum", toJson num), ("creditRateDen", toJson den)]
  | .ontario s1 s2 rb d => Json.mkObj [("kind", "ontario"), ("surtax1", toJson s1),
      ("surtax2", toJson s2), ("reductionBase", toJson rb), ("dependant", toJson d)]
  | .bc rb lo hi rate => Json.mkObj [("kind", "bc"), ("reductionBase", toJson rb),
      ("reductionStart", toJson lo), ("reductionEnd", toJson hi), ("reductionRate", toJson rate)]

def claimJson : ClaimRule → Json
  | .fixed => Json.mkObj [("kind", "fixed")]
  | .federal => Json.mkObj [("kind", "federal")]
  | .slide floor start stop => Json.mkObj [("kind", "slide"), ("floor", toJson floor),
      ("start", toJson start), ("stop", toJson stop)]

def provJson (p : ProvinceParams) : Json :=
  Json.mkObj [("brackets", bracketsJson p.brackets), ("basicAmount", toJson p.basicAmount),
    ("rule", ruleJson p.rule), ("claim", claimJson p.claim)]

def pad2 (n : Nat) : String := if n < 10 then s!"0{n}" else s!"{n}"

def bonusCppFloorName : BonusCppFloor → String
  | .ignored => "ignored"
  | .whole => "whole"
  | .baseShare => "baseShare"

def editionJson (e : Edition) : Json :=
  Json.mkObj [
    ("effective", toJson s!"{e.effective.year}-{pad2 e.effective.month}-{pad2 e.effective.day}"),
    ("calculator", Json.mkObj [("ceilingCredit", toJson e.ceilingCredit),
      ("bonusCppFloor", toJson (bonusCppFloorName e.pdoc.bonusCppFloor)),
      ("bonusInCppCeiling", toJson e.pdoc.bonusInCppCeiling),
      ("bonusEiPerPeriod", toJson e.pdoc.bonusEiPerPeriod),
      ("commissionCppFloor", toJson e.pdoc.commissionCppFloor)]),
    ("fed", Json.mkObj [("brackets", bracketsJson e.fed.brackets), ("bpaMax", toJson e.fed.bpaMax),
      ("bpaMin", toJson e.fed.bpaMin), ("bpaStart", toJson e.fed.bpaStart),
      ("bpaEnd", toJson e.fed.bpaEnd), ("cea", toJson e.fed.cea)]),
    ("cpp", Json.mkObj [("ympe", toJson e.cpp.ympe), ("exemption", toJson e.cpp.exemption),
      ("rate", toJson e.cpp.rate), ("baseRate", toJson e.cpp.baseRate),
      ("maxTotal", toJson e.cpp.maxTotal), ("maxBase", toJson e.cpp.maxBase),
      ("minCent", toJson e.cpp.minCent),
      ("yampe", toJson e.cpp.yampe), ("rate2", toJson e.cpp.rate2), ("max2", toJson e.cpp.max2)]),
    ("ei", Json.mkObj [("maxInsurable", toJson e.ei.maxInsurable), ("rate", toJson e.ei.rate),
      ("maxPremium", toJson e.ei.maxPremium)]),
    ("quebec", Json.mkObj [("qppRate", toJson e.quebec.qppRate), ("qppBaseRate", toJson e.quebec.qppBaseRate),
      ("qppMinCent", toJson e.forQuebec.cpp.minCent), ("qppMaxTotal", toJson e.quebec.qppMaxTotal), ("qppMaxBase", toJson e.quebec.qppMaxBase),
      ("eiRate", toJson e.quebec.eiRate), ("eiMaxPremium", toJson e.quebec.eiMaxPremium),
      ("qpipMaxInsurable", toJson e.quebec.qpipMaxInsurable),
      ("qpipRatePer100000", toJson e.quebec.qpipRate), ("qpipMaxPremium", toJson e.quebec.qpipMaxPremium),
      ("qpipEmployerRatePer100000", toJson e.quebec.qpipEmployerRate), ("qpipEmployerMax", toJson e.quebec.qpipEmployerMax),
      ("hsf", Json.mkObj [("upper", toJson e.quebec.hsf.upper), ("base", toJson e.quebec.hsf.base), ("slope", toJson e.quebec.hsf.slope),
        ("primaryBase", toJson e.quebec.hsf.primaryBase), ("primarySlope", toJson e.quebec.hsf.primarySlope),
        ("publicRate", toJson e.quebec.hsf.publicRate)]),
      ("abatementPer1000", toJson e.quebec.abatement),
      ("brackets", bracketsJson e.quebec.brackets), ("basicAmount", toJson e.quebec.basicAmount),
      ("workersMax", toJson e.quebec.workersMax)]),
    ("provinces", Json.mkObj [
      ("AB", provJson e.ab), ("BC", provJson e.bc), ("MB", provJson e.mb), ("NB", provJson e.nb),
      ("NL", provJson e.nl), ("NS", provJson e.ns), ("NT", provJson e.nt), ("NU", provJson e.nu),
      ("ON", provJson e.on), ("PE", provJson e.pe), ("SK", provJson e.sk), ("YT", provJson e.yt)])]

/-- `oracle` reads cases on standard input. `oracle amounts` prints every
edition's amounts: cents, and rates in basis points. -/
def main (args : List String) : IO Unit := do
  match args with
  | ["amounts"] => IO.println (Json.arr (editions.map editionJson).toArray).pretty
  | [] => loop (← IO.getStdin) (← IO.getStdout)
  | _ => IO.eprintln "usage: oracle [amounts]"
