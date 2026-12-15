import Lean.Data.Json
import TaxLean.Editions
import TaxLean.Rules.Deduction
import TaxLean.Rules.Claims
import TaxLean.Rules.Bonus
import TaxLean.Rules.Commission

/-!
# Oracle

A command-line program that runs the verified rules. Libraries in other
languages test themselves against it.

It reads one JSON object per line on standard input and writes one JSON
object per line on standard output. All money is in integer cents.

Input fields:

* `edition`: `"2024-01"`, `"2025-01"`, `"2025-07"`, `"2026-01"`, `"2026-07"` or `"2027-01"`. Or give `date` as
  `[year, month, day]` and the edition in force on that pay date is used.
* `province`: a two-letter code, any province or territory except `"QC"`.
* `P`, `I`: pay periods in the year, and gross pay for the period.
* Optional: `TC`, `TCP` (default: the full basic amounts, as CRA's
  calculator shows them), `F`, `U1`, `PIYTD`, `D`, `D2`, `D1`, `IEYTD`
  (default 0).
* Optional: `PM`, pensionable months (default 12).
* Optional, for a bonus paid with this pay: `B`, and with it `F3`, `B1`,
  `F4`, `F5BYTD` (default 0). The output then has the bonus factors, with
  `fedBonus` and `provBonus` the tax on the bonus.
* For a commission payment, leave out `P` and `I` and give `I1`, `E`, `G`,
  and optionally `N` and `FA`.
* Optional: `formulaClaims`. When `true`, a `TC` or `TCP` that is not given
  is set by the T4127 formula for an employee with no TD1 (`BPAF`, `BPAMB`,
  `BPAYT`), which depends on income.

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
      match editionFor ⟨y, m, dd⟩ with
      | some e => pure e
      | none => throw "no edition on file for that date"
    else throw "date must be [year, month, day]"

def runCommission (j : Json) (e : Edition) (province : Province) : Except String Json := do
  let I1 ← field j "I1"
  if I1 ≤ 0 then throw "I1 must be positive"
  let n : Option Int ← if has j "N" then (do pure (some (← field j "N"))) else pure none
  let x : Commission.Input := {
    province := province
    I1 := I1
    E := ← fieldOr j "E" 0
    G := ← field j "G"
    N := n
    FA := ← fieldOr j "FA" 0
    TC := ← fieldOr j "TC" e.fed.bpaMax
    TCP := ← fieldOr j "TCP" (e.prov province).basicAmount
    PIYTD := ← fieldOr j "PIYTD" 0
    D := ← fieldOr j "D" 0
    D2 := ← fieldOr j "D2" 0
    D1 := ← fieldOr j "D1" 0
    PM := ← fieldOr j "PM" 12 }
  pure <| Json.mkObj [
    ("TC", toJson x.TC), ("TCP", toJson x.TCP),
    ("C", toJson (Commission.C e x)), ("C2", toJson (Commission.C2 e x)),
    ("EI", toJson (Commission.EI e x)), ("F5", toJson (Commission.F5 e x)),
    ("A", toJson (Commission.A e x)), ("T1", toJson (Commission.T1 e x)),
    ("T2", toJson (Commission.T2 e x)), ("fedTax", toJson (Commission.fedTax e x)),
    ("provTax", toJson (Commission.provTax e x))]

def bonusJson (e : Edition) (y : Bonus.Input) : Json :=
  let d := Bonus.deductions e y
  Json.mkObj [
    ("TC", toJson y.pay.TC), ("TCP", toJson y.pay.TCP),
    ("C", toJson d.cpp), ("C2", toJson d.cpp2), ("EI", toJson d.ei),
    ("F5", toJson (Bonus.F5 e y)), ("F5A", toJson (Bonus.F5A e y)), ("F5B", toJson (Bonus.F5B e y)),
    ("A", toJson (Bonus.Areg e y)), ("A1", toJson (Bonus.A1 e y)), ("A2", toJson (Bonus.A2 e y)),
    ("fedTax", toJson d.fed), ("provTax", toJson d.prov),
    ("fedBonus", toJson d.fedB), ("provBonus", toJson d.provB)]

def run (line : String) : Except String Json := do
  let j ← Json.parse line
  let e ← pickEdition j
  let pname ← (← j.getObjVal? "province").getStr?
  let some province := provinceByName pname | throw s!"unknown province {pname}"
  if has j "G" then return ← runCommission j e province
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
    D1 := ← fieldOr j "D1" 0
    IEYTD := ← fieldOr j "IEYTD" 0
    PM := ← fieldOr j "PM" 12 }
  let x : Input :=
    if flag j "formulaClaims" then
      { x with TC := if has j "TC" then x.TC else formulaTC e x,
               TCP := if has j "TCP" then x.TCP else formulaTCP e x }
    else x
  if has j "B" then
    return bonusJson e {
      pay := x
      B := ← field j "B"
      F3 := ← fieldOr j "F3" 0
      B1 := ← fieldOr j "B1" 0
      F4 := ← fieldOr j "F4" 0
      F5BYTD := ← fieldOr j "F5BYTD" 0 }
  let b := breakdown e x
  pure <| Json.mkObj [
    ("TC", toJson x.TC), ("TCP", toJson x.TCP),
    ("C", toJson b.C), ("C2", toJson b.C2), ("EI", toJson b.EI), ("F5", toJson b.F5),
    ("A", toJson b.A), ("K1", toJson b.K1), ("K2", toJson b.K2), ("K4", toJson b.K4),
    ("T3", toJson b.T3), ("T1", toJson b.T1), ("K1P", toJson b.K1P), ("K2P", toJson b.K2P), ("K4P", toJson b.K4P), ("K5P", toJson b.K5P),
    ("T4", toJson b.T4), ("V1", toJson b.V1), ("V2", toJson b.V2), ("S", toJson b.S),
    ("T2", toJson b.T2), ("fedTax", toJson b.fedTax), ("provTax", toJson b.provTax),
    ("T", toJson b.T), ("netPay", toJson b.netPay)]

partial def loop (stdin stdout : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  if !line.trimAscii.isEmpty then
    let out := match run line with
      | .ok j => j
      | .error msg => Json.mkObj [("error", toJson msg)]
    stdout.putStrLn out.compress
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
  | .ontario s1 s2 rb => Json.mkObj [("kind", "ontario"), ("surtax1", toJson s1),
      ("surtax2", toJson s2), ("reductionBase", toJson rb)]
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
      ("yampe", toJson e.cpp.yampe), ("rate2", toJson e.cpp.rate2), ("max2", toJson e.cpp.max2)]),
    ("ei", Json.mkObj [("maxInsurable", toJson e.ei.maxInsurable), ("rate", toJson e.ei.rate),
      ("maxPremium", toJson e.ei.maxPremium)]),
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
