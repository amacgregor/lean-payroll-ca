import Lean.Data.Json
import TaxLean.Clergy
import TaxLean.Pspa
import TaxLean.Editions
import TaxLean.Payroll
import TaxLean.PayrollTax
import TaxLean.Pier
import TaxLean.RL1
import TaxLean.T4

/-!
# Oracle

A command-line program that runs the rules. Libraries in other languages test
themselves against it. It only reads and writes JSON: what a request means is in
`TaxLean/Payroll.lean`.

It reads one JSON object per line on standard input and writes one JSON object per
line on standard output. Money is in integer cents. No number may be negative, and a
field that is not listed here is refused.

## Input, for every pay

* `edition`: `"2024-01"`, `"2025-01"`, `"2025-07"`, `"2026-01"`, `"2026-07"` or
  `"2027-01"`. Or `date`, `[year, month, day]`, for the edition in force on that pay
  date.
* `province`: a two-letter code.
* `rules`: `"published"` (default) for T4127 and TP-1015.F. `"pdoc"` and `"webras"`
  copy CRA's and Revenu Québec's calculators. A list of names from
  `docs/disagreements.md` copies only those departures.
* `P`, `I`: pay periods in the year, and the pay for the period.
* Claims: `TC`, `TCP` (default: the full basic amounts). With `formulaClaims`: `true`,
  one that is not given is set by the T4127 formula for an employee with no TD1
  (`BPAF`, `BPAMB`, `BPAYT`). Not with a bonus.
* Taken from this pay: `F` (RRSP, RPP), `U1` (union dues), `F2` (alimony), `L` (extra
  tax; add it to `tax`).
* For the year: `HD` (prescribed zone), `F1` (other deductions), `K3` and `K3P` (other
  credits, as amounts of tax), `FUND` and `FUNDP` (cost of labour-sponsored fund shares
  with a federal or a provincial credit), `DEPENDANTS` (a count, for Ontario).

Year-to-date amounts do not include this pay: `PIYTD`, `IEYTD` (pensionable and
insurable earnings), `D`, `D2` (CPP or QPP), `D1` (EI), `QPIPYTD`, and for lump sums
`B1`, `F4`, `F5BYTD`. `PM` is the number of pensionable months (default 12).

## Kinds of pay

* A bonus with the pay: `B`, and `F3`, deductions from it. If there is no regular pay, give
  `I` as 0 and `LASTI`, the most recent regular pay (0 if there was none).
* A retroactive increase: `RETRO`, and `F3`. By T4127 it is taxed like a bonus.
  `RETRON`, the pay periods it is for, is only needed for PDOC.
* Pay that varies, T4127 Option 2: `"option2": true`, `n` (the number of this pay
  period), `IYTD`, and optionally `FYTD`, `F2YTD`, `F5AYTD`, `U1YTD`, `M` and `M1` (tax
  withheld so far on pay and on bonuses) and `NTOTAL` (periods in `S1`). In Quebec
  `M` and `M1` are the federal tax only, and Quebec income tax is by section 2.2 of
  TP-1015.F.
* A commission with Form TD1X: `I1`, `E`, `G` and no `I`, and optionally `N` and `FA`.
  `F2` and `U1` are then for the year. In Quebec give `P` and `n` too, for Quebec
  income tax.

## Pay that is not all taxed, pensionable and insurable

`I` (or `G`) is the part that income tax is on. `PI`, `IE` and `IP` are the pensionable,
insurable and QPIP-eligible parts, without any bonus (default `I`; `IP` default `IE`).
`QI` is the part that Quebec income tax is on (default `I`). `CASH` is what is paid in
money (default `I`). `PEYTD`, `IEYTD` and `IPYTD` are the same for earlier pays in
Option 2, and `PI1`, `IE1` and `IP1` for `I1`. `GROSS` and `GROSS1` are the whole pay
and year; only PDOC uses them.

`CPPX`, `EIX`, `QPIPX`: `true` for an employee exempt from CPP or QPP, EI, or QPIP.
`PENSION`: `true` for pension income. Year-to-date amounts for those plans are ignored.

For an employee that this employer moved between Quebec and another province this
year give `DT` and `D2T`, contributions to the other plan, and `IEYTD`. `PIYTD`,
`IEYTD` and `D1` count both places.

## Quebec

* `QE` (variable `E`, default the basic amount), `QF` (variable `F`, default `F`),
  `QQ` (`Q + Q1`), `QL`, `QJ`, `QK1`.
* A bonus after the first pay period, by method 1: `PR`, pay periods left, and `G1`,
  `QF1`, `H1`, `CSA1`, the amounts accrued.
* Pay that varies: `QM`, Quebec tax withheld so far, and `QIYTD`, `QFYTD` and `CSAYTD`,
  if they are not `IYTD`, `FYTD` and `F5AYTD`.
* Form TP-1015.R.13.1-V: `COMPCT`, the percentage in hundredths of a percent, and
  `COM`, the commission in this pay (default all of `G`).

## Employer

`ER`: the EI multiple in parts per 10,000 (default 14000). `QPIPRYTD`: the employer's
QPIP so far. `HSFPAYROLL`, total payroll for the year, with `HSFSECTOR` `"general"`
(default), `"primary"` or `"public"`, and `HSFPAY`, the pay the fund is on. `HSFEXEMPT`,
`"half"` or `"full"`, is the exemption for agriculture, forestry and fishing.

`WCBRATE`: the workers' compensation rate in thousandths of a percent, so $1.30 for each
$100 is 1300. With it, `WCBYTD`, assessable earnings before this pay, `WCBPAY`, the
assessable part of it (default: all the pay), and `WCBMAX`, if the year's maximum is not
on file.

## Northwest Territories and Nunavut

`PTPAY`: the pay that the territory's 2% payroll tax is on (default there: all the pay,
with benefits and any lump sum, but not pension income). Give it in another province for
an employee who earned part of this pay in a territory, and 0 for one who owes no tax.

## Output

* `tax`, `fedTax`, `provTax`, and `bonusTax`, `fedBonus`, `provBonus` with a lump sum.
  Outside Quebec Option 2 has only `tax` and `bonusTax`. In Quebec `provTax` and
  `provBonus` are Quebec income tax; for pay that varies `provTax` has the tax on a
  bonus too.
* `C`, `C2` (CPP, or QPP in Quebec), `EI`, `QPIP`, and the employer's `employerC`,
  `employerC2`, `employerEI`, `employerQPIP`. `HSF` and `HSFRATE`, in hundredths of a
  percent.
* `WCB`, the workers' compensation premium, and `WCBBASE`, what it is on.
* `payrollTax`: the payroll tax of the Northwest Territories or Nunavut.
* `netPay`: what is paid in money less everything above.
* Every step between, by its symbol in T4127 or TP-1015.F.
* Or `{"error": "..."}`.

# Payroll taxes on employers

`oracle payroll-tax` reads one employer and one calendar year on each line, for Ontario,
British Columbia, Manitoba, and Newfoundland and Labrador.

* `year`, `province`, `payroll`: total remuneration in the province for the year.
* `charity`: `true` for a registered charity in Ontario, or a charity or non-profit
  employer in British Columbia. Give each qualifying location in British Columbia apart.
* `eligible`: `false` for an employer that Ontario gives no exemption.
* `groupPayroll`, `exemptionShare`: for associated employers, the payroll of all of them
  and this one's share of the exemption. Not in Manitoba: give their payroll together.
* `days`: days in the year with a permanent establishment in the province, if not all.
* `groupDays`: with `groupPayroll`, the group's days, if not all. In Ontario the most days of
  any member. In British Columbia the days on which at least one member was there.

The result has `exemption`, `taxable`, `rate` in thousandths of a percent, and `tax`.

# CRA's check of T4 slips (PIER)

`oracle pier` reads one T4 slip on each line.

* `year`, `province`.
* `box24` and `box18`: insurable earnings and EI premiums.
* `box26`, `box16` and `box16A`: pensionable earnings, CPP and CPP2. Not in Quebec.
* `P` and `n`: pay periods in the year, and how many had pensionable earnings. Give both for
  an employee who was not paid for the whole year, or had an extra pay. Don't count a bonus
  paid on its own.
* `PM`: months in the year for which CPP is required, if not 12. It stays 12 for an employee
  hired or let go during the year. If it is less, give `P` and `n` too.
* `ER`: the employer's EI multiple, if not 14000.

The result has what is required (`C`, `C2` and `EI`), how far the slip is below it
(`shortC`, `shortC2`, `shortEI`) or above it (`overC`, `overC2`, `overEI`), and `owed`,
the employee's and employer's shares of what is short.

# T4 and RL-1 slips

`oracle t4` reads one employee's year with one employer on each line.

* `year`, `P`: pay periods in the year, and `PM` and `ER` as above.
* `pays`: every pay, in order. Each has `province` and `I`, the employment income for box 14
  with taxable benefits and any bonus. The rest are 0 if left out, except the earnings:
  * `PI`, `IE` and `IP`: pensionable earnings, EI insurable earnings, and QPIP insurable
    earnings in Quebec, if not all of `I`. `IP` is `IE` if left out.
  * `fedTax` and `provTax`: income tax withheld, with the tax on any bonus.
  * `C`, `C2`, `EI`, `QPIP`: what was withheld. In Quebec `C` and `C2` are QPP.
  * `RPP`, `U1`, `DONATIONS`: pension plan contributions, union dues and donations.
  * `alone`: `true` for a bonus or retroactive increase paid with no regular pay.
  * `codes`: amounts for "Other information", such as `{"40": 5000}`. `I` has those that are
    in box 14 too. Codes 78 to 83 and 88 need `work`.
  * `days`: days worked in the week, for `work` 12 or 13 when the real earnings aren't known. It
    sets `IE`.
  * `catch`, for `work` 17: a fisher's part of a catch. `type` is 1 for a fisher who owns or
    leases the boat or gear, or employs others, and 2 for any other. `gross` is the value,
    `crew` what the other crew members get, `wages` what employees get, and `share` this
    fisher's share in hundredths of a percent (default 10000). `crew` and `wages` are for type 1.
    It sets codes 78 and 79, or 80, and `IE`. For type 2 give 78 in `codes` if it is needed.
  * In Quebec, for the RL-1 slip, `QI`: income for box A, if it is not `I`. `boxes`: amounts by
    box, such as `{"J": 5000}`, for boxes J to M, P to T, V and W. `O`: amounts for box O by
    kind, such as `{"RJ": 500000}`. `rl1Codes`: amounts for the blank boxes, such as
    `{"G-1": 5000}`.
* `plans`: the employer's pension plans, for box 52. Each has a `type`:
  * `MP`, a money purchase plan: `contributions` of employee and employer, `forfeitures` and
    `surplus` allocated to the employee.
  * `DPSP`, deferred profit sharing: `contributions`, `forfeitures` and `paidOut`.
  * `DB`, defined benefit: `benefit` earned in the year, and `offset`, this plan's share of
    the $600, if not all of it.
* `compensation`: the employee's earnings for the limit on the pension adjustment, if not the total
  of box 14.
* `died`: `true` if the employee died in the year, so that there is no box 52.
* `CPT30`: `true` for an employee with form CPT30, or work in types C to O of form CPT20, so
  that box 28 has no mark for CPP.
* `dental`: box 45, the dental benefits that the employee could have on December 31. 1 is none, 2
  the employee only, 3 with spouse and children, 4 with spouse, and 5 with children.
* `work`: box 29, the employment code, for every pay of the request. Make a separate request for other
  work.
  * A worker who is not an employee: 11 (placement agency), 12 (taxi or other passenger vehicle), 13
    (barber or hairdresser) or 17 (fisher). `I` is 0 on each pay, and the gross income is in `codes`.
  * An employee: 14 (a prescribed salary deferral plan), 15 (Seasonal Agricultural Workers Program) or
    16 (works abroad and stays in the CPP). With 14, `I` and `PI` are without the pay put aside, and
    `IE` is with it. On the leave `IE` is 0. With 16 `province` is `US`, or `ZZ` for another country,
    and `I` and `IE` are 0 if the slip has no other income.

The result has `slips`, one for each province, without the boxes to leave blank, and `check`,
the result of `oracle pier` for them all. In `slips`, `box28` lists the exemptions to mark and
`codes` has the amounts for "Other information".

With a pay in Quebec there is also `rl1`, the RL-1 slip. `codeO` is the code for box O, and
`codes` has what goes in the blank boxes. Four fit on one slip, and the rest go on another.
With `work` 12, 13 or 17 there is an `rl1` only for what is in `O`: fees that had Quebec tax withheld
(`RD`) and commissions (`RM`). There is none with 11.

# T4 Summary

`oracle t4-summary` reads the totals of one payroll account's T4 slips on each line.

* `year`, `box14`, `box16`, `box16A`, `box18`, `box20`, `box22` and `box52`.
* `ER`: the employer's EI multiple, as above. `paid`: what was sent to CRA for the year (line 82).

The result has the summary's lines by number. `line84` is an overpayment and `line86` a balance due.
CRA generally doesn't charge or refund a difference of $2 or less.

# RL-1 summary

`oracle rl1-summary` reads one employer's year in Quebec on each line, for 2024 to 2026.

* `year`.
* `A`, `BA`, `BB`, `H`, `I`, `E`: the totals of those boxes on all the RL-1 slips. `A` is required.
* `tax25` and `tax2`: Quebec income tax on RL-25 slips, and on RL-2 and RL-32 slips.
* `HSFPAYROLL`: total payroll for line 50.1, with that of associated employers. `HSFPAY`: pay for
  line 51 (default `A`). `HSFSECTOR` and `HSFEXEMPT`, as for a pay. `project`: pay for a large
  investment project, for line 52.
* `labour`: pay for the contribution related to labour standards. Either a list with the pay of
  each employee, which is cut at the year's maximum, or line 34 of form LE-39.0.2-V. 0 for an
  employer that owes no contribution. `labourType`: the code on line 60.1, from 1 to 4, for 2024.
* `trainingPay`: payroll for line 71 (default `A`). `training`: what was spent on eligible
  training this year, and `trainingCarried` what is left from earlier years. `certificate`:
  `true` with a training initiative quality certificate.
* `paidQPP`, `paidQPIP`, `paidTax`, `paidHSF`: what was reported for the year, for lines 44, 45, 46
  and 56. `paidLabour`: what was already paid for labour standards.

The result has the summary's lines by number. Line 54 is in hundredths of a percent. `trainingLeft`
is line 79.5, the training expenditures for later years. A negative line 80 is a refund.

# Payroll tax of the Northwest Territories and Nunavut, for a year

`oracle territorial` reads one employee's year with one employer on each line.

* `remuneration`: all of it from that employer in the year.
* `days` and `employed`: days worked in the territory, and days employed by that employer in
  the year. Give both or neither. With neither, the tax is on all the remuneration.
* `outside`: whether the employee normally works outside the territory, which is a position
  that requires it for more than half of the days. Default: `days` is less than half of `employed`.

The result has `share`, the remuneration that the tax is on, and `tax`. An employee who normally
works outside owes nothing on a share of $5,000 or less.

# Clergy residence deduction

`oracle clergy` reads one employee's year on each line, for form T1223.

* `income`: income from the employment, with any housing benefit or allowance. `months` in it.
* `cost`: for a home that the employee owns or rents, the rent or fair rental value, with utilities.
  `claimed`: other amounts claimed for the same home.
* `provided`: the benefit, if the employer provides the home.

The result has the form's lines, `deduction`, and `taxable`, the year's income that tax and CPP are on.

# Past service pension adjustment (PSPA)

`oracle pspa` reads one employee and one past service event on each line.

* `year` of the event. `years`: the past years, each with `year`, and the benefit earned in it `before`
  the event and `after`.
* `method`: `"basic"` (default), `"modified"`, or `"individual"` for an individual pension plan.
* `transfers`: qualifying transfers, for the first two. `excess`: excess money purchase transfers, for
  the basic method. `nonVested` and `paid`: B and the benefits in C, for the modified method.
* `assets`, `service` (years of past service), `age` and `liability`, for an individual plan.
* `room`: unused RRSP room at the end of the year before, which can be negative. With it,
  `accumulated`, `withdrawals` and `reversal`. Required for an individual plan.

The result has `after` and `before`, the pension credits, and `pspa`. With `room` it has `most`, what CRA
can certify, `certified`, and `withdrawal`, the smallest one that would get it certified. An individual
plan has `transfer`, the qualifying transfer that it needs.
-/

open Lean TaxLean TaxLean.Payroll

/-- The version of the test vectors, the amounts and the request and result fields.
Raise the first number when a library must change its code to read them or to give the
same results, the second for a new edition or field, and the third for anything else. -/
def specVersion : String := "5.1.1"

def pad2 (n : Nat) : String := if n < 10 then s!"0{n}" else s!"{n}"

def editionName (e : Edition) : String := s!"{e.effective.year}-{pad2 e.effective.month}"

def editionByName (name : String) : Option Edition := editions.find? (editionName · == name)

def placeByName : String → Option Place
  | "QC" => some .quebec
  | "AB" => some (.other .AB) | "BC" => some (.other .BC) | "MB" => some (.other .MB)
  | "NB" => some (.other .NB) | "NL" => some (.other .NL) | "NS" => some (.other .NS)
  | "NT" => some (.other .NT) | "NU" => some (.other .NU) | "ON" => some (.other .ON)
  | "PE" => some (.other .PE) | "SK" => some (.other .SK) | "YT" => some (.other .YT)
  | _ => none

/-- Turns on one departure, by its name in `docs/disagreements.md`. -/
def departure (q : Quirks) : String → Except String Quirks
  | "oneCent" => pure { q with oneCent := true }
  | "qppToZero" => pure { q with qppToZero := true }
  | "bonusRoundedApart" => pure { q with bonusRoundedApart := true }
  | "noBonusCppUnderExemption" => pure { q with noBonusCppUnderExemption := true }
  | "creditByEarnings" => pure { q with creditByEarnings := true }
  | "bonusStepCredit" => pure { q with bonusStepCredit := true }
  | "commissionCredit" => pure { q with commissionCredit := true }
  | "moveCredit" => pure { q with moveCredit := true }
  | "moveEi" => pure { q with moveEi := true }
  | "retroSpread" => pure { q with retroSpread := true }
  | "retroYukon" => pure { q with retroYukon := true }
  | "bcReductionBeforeHD" => pure { q with bcReductionBeforeHD := true }
  | "wholePay" => pure { q with wholePay := true }
  | "peiThreshold" => pure { q with peiThreshold := true }
  | "webrasRounding" => pure { q with webrasRounding := true }
  | "noFlatLump" => pure { q with noFlatLump := true }
  | "fullWorkers" => pure { q with fullWorkers := true }
  | "commissionCsa" => pure { q with commissionCsa := true }
  | "employerQpip" => pure { q with employerQpip := true }
  | "hsfRounding" => pure { q with hsfRounding := true }
  | k => throw s!"unknown departure {k}"

/-! ## Reading a request -/

def counts : List String := ["P", "n", "N", "PM", "NTOTAL", "PR", "RETRON", "DEPENDANTS", "ER", "COMPCT", "WCBRATE"]

def moneyFields : List String :=
  ["I", "G", "I1", "E", "FA", "TC", "TCP", "F", "U1", "F2", "L", "HD", "F1", "K3", "K3P", "FUND", "FUNDP",
   "PIYTD", "IEYTD", "D", "D2", "D1", "QPIPYTD", "B1", "F4", "F5BYTD", "B", "RETRO", "F3", "DT", "D2T",
   "IYTD", "FYTD", "F2YTD", "F5AYTD", "U1YTD", "M", "M1", "PI", "IE", "IP", "QI", "CASH", "PEYTD", "IPYTD",
   "PI1", "IE1", "IP1", "GROSS", "GROSS1", "QE", "QF", "QQ", "QL", "QJ", "QK1", "G1", "QF1", "H1", "CSA1",
   "QM", "QIYTD", "QFYTD", "CSAYTD", "COM", "QPIPRYTD", "HSFPAYROLL", "HSFPAY", "PTPAY", "LASTI",
   "WCBPAY", "WCBYTD", "WCBMAX"]

def flags : List String := ["option2", "formulaClaims", "CPPX", "EIX", "QPIPX", "PENSION"]

def others : List String := ["edition", "date", "province", "rules", "HSFSECTOR", "HSFEXEMPT"]

def has (j : Json) (k : String) : Bool := (j.getObjVal? k).isOk

def opt (j : Json) (k : String) : Option Int :=
  match j.getObjVal? k with
  | .ok v => v.getInt?.toOption
  | .error _ => none

def int (j : Json) (k : String) (dflt : Int := 0) : Int := (opt j k).getD dflt

def need (j : Json) (k : String) : Except String Int :=
  match opt j k with
  | some v => pure v
  | none => throw s!"missing field {k}"

def flag (j : Json) (k : String) : Bool :=
  match j.getObjVal? k with
  | .ok (.bool b) => b
  | _ => false

/-- Refuses unknown fields and values of the wrong type. -/
def checkFields (j : Json) : Except String Unit := do
  for (k, v) in (← j.getObj?).toList do
    if counts.contains k || moneyFields.contains k then
      if let .error _ := v.getInt? then throw s!"{k} must be a whole number"
      if int j k < 0 then throw s!"{k} must not be negative"
    else if flags.contains k then
      if let .bool _ := v then pure () else throw s!"{k} must be true or false"
    else if !others.contains k then throw s!"unknown field {k}"

/-- Refuses fields that are given without what they belong to. -/
def checkTogether (j : Json) : Except String Unit := do
  let only (ok : Bool) (ks : List String) (why : String) : Except String Unit := do
    for k in ks do if has j k && !ok then throw s!"{k} needs {why}"
  let varies := flag j "option2"
  if has j "G" && has j "I" then throw "G cannot be given with I"
  if has j "B" && has j "RETRO" then throw "RETRO cannot be given with B"
  only (has j "I1") ["G", "E", "N", "FA", "PI1", "IE1", "IP1", "GROSS1"] "I1"
  only (has j "G") ["I1"] "G"
  only varies ["IYTD", "FYTD", "F2YTD", "F5AYTD", "U1YTD", "M", "M1", "NTOTAL", "PEYTD", "IPYTD"] "option2"
  only (varies || has j "G") ["n", "QM", "QIYTD", "QFYTD", "CSAYTD", "COM", "COMPCT"] "option2 or G"
  only (has j "B" || has j "RETRO") ["F3"] "B or RETRO"
  only (has j "B" || has j "RETRO") ["PR", "G1", "QF1", "H1", "CSA1"] "B or RETRO"
  only (has j "B" || has j "RETRO" || varies) ["B1", "F4", "F5BYTD"] "B, RETRO or option2"
  only (has j "RETRO") ["RETRON"] "RETRO"
  only (has j "HSFPAYROLL") ["HSFSECTOR", "HSFPAY", "HSFEXEMPT"] "HSFPAYROLL"
  only (has j "WCBRATE") ["WCBPAY", "WCBYTD", "WCBMAX"] "WCBRATE"
  only (opt j "COM" != none || has j "G") ["COMPCT"] "COM or G"

def daysIn (y m : Nat) : Nat :=
  if m == 2 then (if y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) then 29 else 28)
  else if m == 4 || m == 6 || m == 9 || m == 11 then 30 else 31

def pickEdition (j : Json) : Except String Edition := do
  match j.getObjVal? "edition" with
  | .ok v =>
    let .ok name := v.getStr? | throw "edition must be a string"
    match editionByName name with
    | some e => pure e
    | none => throw s!"unknown edition {name}"
  | .error _ =>
    let .ok d := j.getObjVal? "date" | throw "missing field edition or date"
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

def pickSource (j : Json) : Except String Source :=
  match j.getObjVal? "rules" with
  | .error _ => pure .published
  | .ok (.str "published") => pure .published
  | .ok (.str "pdoc") => pure .pdoc
  | .ok (.str "webras") => pure .webras
  | .ok (.arr ks) => do
    let mut q : Quirks := {}
    for k in ks do q ← departure q (← k.getStr?)
    pure (.only q)
  | .ok _ => throw "rules must be published, pdoc, webras or a list of departures"

def pickSector (j : Json) : Except String Employer.Sector :=
  match j.getObjVal? "HSFSECTOR" with
  | .error _ => pure .general
  | .ok (.str "general") => pure .general
  | .ok (.str "primary") => pure .primary
  | .ok (.str "public") => pure .publicSector
  | .ok _ => throw "HSFSECTOR must be general, primary or public"

def pickRelief (j : Json) : Except String Employer.Relief :=
  match j.getObjVal? "HSFEXEMPT" with
  | .error _ => pure .none
  | .ok (.str "none") => pure .none
  | .ok (.str "half") => pure .half
  | .ok (.str "full") => pure .full
  | .ok _ => throw "HSFEXEMPT must be none, half or full"

def readRequest (j : Json) : Except String Request := do
  checkFields j
  checkTogether j
  let .ok p := j.getObjVal? "province" | throw "missing field province"
  let .ok pname := p.getStr? | throw "province must be a string"
  let some place := placeByName pname | throw s!"unknown province {pname}"
  let source ← pickSource j
  let sector ← pickSector j
  let relief ← pickRelief j
  let form := has j "G"
  let lump : Option Lump ←
    if let some b := opt j "B" then pure (some { amount := b, F3 := int j "F3" })
    else if let some b := opt j "RETRO" then do
      if b ≤ 0 then throw "RETRO must be positive"
      let periods := opt j "RETRON"
      if source == .pdoc && periods.isNone then throw "RETRO needs RETRON to copy PDOC"
      pure (some { amount := b, F3 := int j "F3", periods })
    else pure none
  let varies : Option Varies ← if flag j "option2" then do
      pure (some { IYTD := ← need j "IYTD", total := opt j "NTOTAL", FYTD := int j "FYTD", F2YTD := int j "F2YTD"
                   F5AYTD := int j "F5AYTD", U1YTD := int j "U1YTD", M := int j "M", M1 := int j "M1"
                   PEYTD := opt j "PEYTD", IEYTD := opt j "IEYTD", IPYTD := opt j "IPYTD" })
    else pure none
  let commission : Option Commission := if form then
      some { I1 := int j "I1", E := int j "E", N := opt j "N", FA := int j "FA", PI1 := opt j "PI1"
             IE1 := opt j "IE1", IP1 := opt j "IP1", gross1 := opt j "GROSS1" }
    else none
  pure {
    place, source, lump, varies, commission
    P := opt j "P", n := opt j "n"
    pay := ← need j (if form then "G" else "I")
    PI := opt j "PI", IE := opt j "IE", IP := opt j "IP", gross := opt j "GROSS", cash := opt j "CASH"
    TC := opt j "TC", TCP := opt j "TCP", formulaClaims := flag j "formulaClaims"
    F := int j "F", F2 := int j "F2", U1 := int j "U1", L := int j "L"
    extras := { HD := int j "HD", F1 := int j "F1", K3 := int j "K3", K3P := int j "K3P", fund := int j "FUND"
                fundP := int j "FUNDP", dependants := int j "DEPENDANTS" }
    PM := int j "PM" 12, PIYTD := int j "PIYTD", D := int j "D", D2 := int j "D2", D1 := int j "D1"
    IEYTD := opt j "IEYTD", QPIPYTD := int j "QPIPYTD"
    moved := has j "DT" || has j "D2T", DT := int j "DT", D2T := int j "D2T"
    noCpp := flag j "CPPX", noEi := flag j "EIX", noQpip := flag j "QPIPX", pension := flag j "PENSION"
    B1 := int j "B1", F4 := int j "F4", F5BYTD := int j "F5BYTD"
    quebec := { E := opt j "QE", Q := int j "QQ", L := int j "QL", J := int j "QJ", K1 := int j "QK1", F := opt j "QF"
                QI := opt j "QI", PR := opt j "PR", G1 := int j "G1", F1 := int j "QF1", H1 := int j "H1"
                CSA1 := int j "CSA1", IYTD := opt j "QIYTD", FYTD := opt j "QFYTD", CSAYTD := opt j "CSAYTD"
                M := int j "QM", COM := opt j "COM", COMPCT := int j "COMPCT" 10000 }
    employer := { ER := int j "ER" Employer.eiMultiple, qpipYTD := opt j "QPIPRYTD"
                  fund := (opt j "HSFPAYROLL").map (·, sector), fundPay := opt j "HSFPAY", relief
                  wcbRate := opt j "WCBRATE", wcbPay := opt j "WCBPAY", wcbYTD := int j "WCBYTD", wcbMax := opt j "WCBMAX" }
    territorial := opt j "PTPAY", last := opt j "LASTI" }

/-! ## Writing the result -/

def resultJson (r : Request) (x : Result) : Json :=
  let maybe (k : String) (v : Option Int) : List (String × Json) := (v.map fun v => [(k, toJson v)]).getD []
  Json.mkObj <|
    x.factors.map (fun (k, v) => (k, toJson v))
    ++ maybe "tax" x.tax ++ maybe "fedTax" x.fedTax ++ maybe "provTax" x.provTax
    ++ maybe "bonusTax" x.bonusTax ++ maybe "fedBonus" x.fedBonus ++ maybe "provBonus" x.provBonus
    ++ [("C", toJson x.C), ("C2", toJson x.C2), ("EI", toJson x.EI), ("employerC", toJson x.employerC),
        ("employerC2", toJson x.employerC2), ("employerEI", toJson x.employerEI)]
    ++ (if r.qc then [("QPIP", toJson x.QPIP), ("employerQPIP", toJson x.employerQPIP)] else [])
    ++ maybe "HSFRATE" (x.fund.map (·.1)) ++ maybe "HSF" (x.fund.map (·.2)) ++ maybe "WCBBASE" (x.wcb.map (·.1)) ++ maybe "WCB" (x.wcb.map (·.2)) ++ maybe "payrollTax" x.payrollTax
    ++ maybe "netPay" x.netPay

def run (line : String) : Except String Json := do
  let j ← Json.parse line
  let r ← readRequest j
  let x ← calculate (← pickEdition j) r
  pure (resultJson r x)

/-! ## Payroll taxes on employers -/

def payrollTaxMoney : List String := ["year", "payroll", "groupPayroll", "exemptionShare", "days", "groupDays"]

def payrollTaxFlags : List String := ["charity", "eligible"]

def runPayrollTax (line : String) : Except String Json := do
  let j ← Json.parse line
  for (k, v) in (← j.getObj?).toList do
    if payrollTaxMoney.contains k then
      if let .error _ := v.getInt? then throw s!"{k} must be a whole number"
      if int j k < 0 then throw s!"{k} must not be negative"
    else if payrollTaxFlags.contains k then
      if let .bool _ := v then pure () else throw s!"{k} must be true or false"
    else if k != "province" then throw s!"unknown field {k}"
  let .ok p := j.getObjVal? "province" | throw "missing field province"
  let .ok pname := p.getStr? | throw "province must be a string"
  let some place := placeByName pname | throw s!"unknown province {pname}"
  let .other province := place | throw "Quebec's health services fund is with each pay: give HSFPAYROLL"
  let group ← match opt j "groupPayroll", opt j "exemptionShare" with
    | some g, some s => pure (some (g, s))
    | none, none => pure none
    | _, _ => throw "groupPayroll and exemptionShare are given together"
  let x ← PayrollTax.calculate {
    year := (← need j "year").toNat, province, payroll := ← need j "payroll"
    charity := flag j "charity", eligible := !(has j "eligible") || flag j "eligible"
    group, days := opt j "days", groupDays := opt j "groupDays" }
  pure (Json.mkObj [("exemption", toJson x.exemption), ("taxable", toJson x.taxable),
    ("rate", toJson x.rate), ("tax", toJson x.tax)])

/-! ## CRA's check of T4 slips -/

def pierCpp : List String := ["PM", "P", "n", "box16", "box16A", "box26"]

def pierNumbers : List String := ["year", "box18", "box24", "ER"] ++ pierCpp

def pierJson (x : Pier.Output) : Json :=
  let part (name : String) (l : Pier.Line) : List (String × Json) :=
    [(name, toJson l.required), ("short" ++ name, toJson l.short), ("over" ++ name, toJson l.over)]
  Json.mkObj ((x.cpp.map fun (c, c2) => part "C" c ++ part "C2" c2).getD []
    ++ part "EI" x.ei ++ [("owed", toJson x.owed)])

def runPier (line : String) : Except String Json := do
  let j ← Json.parse line
  for (k, v) in (← j.getObj?).toList do
    if pierNumbers.contains k then
      if let .error _ := v.getInt? then throw s!"{k} must be a whole number"
      if int j k < 0 then throw s!"{k} must not be negative"
    else if k != "province" then throw s!"unknown field {k}"
  let year ← need j "year"
  let .ok p := j.getObjVal? "province" | throw "missing field province"
  let .ok pname := p.getStr? | throw "province must be a string"
  let some place := placeByName pname | throw s!"unknown province {pname}"
  let quebec := match place with | .quebec => true | .other _ => false
  if quebec then
    for k in pierCpp do
      if has j k then throw s!"{k} is for CPP, which Quebec does not have"
  if has j "P" != has j "n" then throw "P and n are given together"
  if has j "PM" && int j "PM" < 12 && int j "box26" != 0 && !has j "n" then throw "with PM below 12 give P and n"
  if has j "n" && int j "n" == 0 && int j "P" != 0 && int j "box26" != 0 then throw "with n of 0, box26 must be 0"
  let x ← Pier.check {
    year := year.toNat, quebec, PM := (opt j "PM").getD 12, P := (opt j "P").getD 1, n := (opt j "n").getD 1, box16 := int j "box16", box16A := int j "box16A"
    box18 := int j "box18", box24 := int j "box24", box26 := int j "box26", ER := (opt j "ER").getD 14000 }
  pure (pierJson x)

/-! ## T4 slips -/

def t4Fields : List String := ["year", "P", "PM", "ER", "compensation"]

def t4Others : List String := ["pays", "plans", "died", "CPT30", "dental", "work"]

/-- The fields of a pay in Quebec, for the RL-1 slip. -/
def rl1Objects : List String := ["boxes", "O", "rl1Codes"]

def t4PayOthers : List String := ["province", "alone", "codes", "days", "catch"] ++ rl1Objects

def t4PayFields : List String :=
  ["I", "PI", "IE", "IP", "fedTax", "provTax", "C", "C2", "EI", "QPIP", "RPP", "U1", "DONATIONS", "QI"]

/-- Checks that the numbers in an object are whole and not negative. -/
def checkNumbers (j : Json) (numbers others : List String) (what : String) : Except String Unit := do
  let .ok o := j.getObj? | throw s!"{what} must be an object"
  for (k, v) in o.toList do
    if numbers.contains k then
      if let .error _ := v.getInt? then throw s!"{k} must be a whole number"
      if int j k < 0 then throw s!"{k} must not be negative"
    else if !others.contains k then throw s!"unknown field {k}"

def readFlag (j : Json) (k : String) : Except String Bool :=
  match j.getObjVal? k with
  | .error _ => pure false
  | .ok (.bool b) => pure b
  | .ok _ => throw s!"{k} must be true or false"

def readCodes (j : Json) : Except String (List (Nat × Int)) := do
  let .ok v := j.getObjVal? "codes" | return []
  let .ok o := v.getObj? | throw "codes must be an object"
  o.toList.mapM fun (k, v) => do
    let some c := k.toNat? | throw s!"unknown code {k}"
    if !T4.codes.contains c || toString c != k then throw s!"unknown code {k}"
    let .ok x := v.getInt? | throw s!"code {k} must be a whole number"
    if x < 0 then throw s!"code {k} must not be negative"
    pure (c, x)

def readPlan (j : Json) : Except String Pension.Plan := do
  let .ok _ := j.getObj? | throw "a plan must be an object"
  let .ok t := j.getObjVal? "type" | throw "missing field type"
  match t with
  | .str "MP" =>
    checkNumbers j ["contributions", "forfeitures", "surplus"] ["type"] "a plan"
    pure (.moneyPurchase (int j "contributions") (int j "forfeitures") (int j "surplus"))
  | .str "DPSP" =>
    checkNumbers j ["contributions", "forfeitures", "paidOut"] ["type"] "a plan"
    pure (.profitSharing (int j "contributions") (int j "forfeitures") (int j "paidOut"))
  | .str "DB" =>
    checkNumbers j ["benefit", "offset"] ["type"] "a plan"
    pure (.definedBenefit (← need j "benefit") ((opt j "offset").getD 60000))
  | _ => throw "type must be MP, DPSP or DB"

/-- An object of amounts, with only these names. -/
def readAmounts (j : Json) (field : String) (names : List String) : Except String (List (String × Int)) := do
  let .ok v := j.getObjVal? field | return []
  let .ok o := v.getObj? | throw s!"{field} must be an object"
  o.toList.mapM fun (k, v) => do
    if !names.contains k then throw s!"unknown name {k} in {field}"
    let .ok x := v.getInt? | throw s!"{k} must be a whole number"
    if x < 0 then throw s!"{k} must not be negative"
    pure (k, x)

/-- A fisher's part of a catch: the codes that it sets. -/
def readCatch (j : Json) : Except String (List (Nat × Int)) := do
  let .ok v := j.getObjVal? "catch" | return []
  checkNumbers v ["type", "gross", "crew", "wages", "share"] [] "catch"
  let gross ← need v "gross"
  let share := (opt v "share").getD 10000
  if 10000 < share then throw "share is at most 10000"
  match ← need v "type" with
  | 1 => pure [(78, gross), (79, SelfEmployed.fisher true gross (int v "crew") (int v "wages") share)]
  | 2 =>
    if has v "crew" || has v "wages" then throw "crew and wages are for type 1"
    pure [(80, SelfEmployed.fisher false gross 0 0 share)]
  | _ => throw "type must be 1 or 2"

def readPay (year : Int) (work : Option Nat) (j : Json) : Except String RL1.Pay := do
  checkNumbers j t4PayFields t4PayOthers "a pay"
  let .ok p := j.getObjVal? "province" | throw "missing field province"
  let .ok pname := p.getStr? | throw "province must be a string"
  -- The rules for work abroad under code 16 are those outside Quebec.
  if work == some 16 && pname != "US" && pname != "ZZ" then throw "with work 16, province is US or ZZ"
  let some place := if work == some 16 then some (.other .ON) else placeByName pname | throw s!"unknown province {pname}"
  let alone ← readFlag j "alone"
  let fish ← readCatch j
  if has j "catch" && work != some 17 then throw "catch is for work 17"
  let codes := (← readCodes j) ++ fish
  let week ← match j.getObjVal? "days" with
    | .error _ => pure none
    | .ok v => do
      let .ok d := v.getInt? | throw "days must be a whole number"
      if d < 0 || 7 < d then throw "days must be from 0 to 7"
      if work != some 12 && work != some 13 then throw "days is for work 12 or 13"
      if has j "IE" then throw "give days or IE, not both"
      let some e := editions.find? (·.effective.year == year.toNat) | throw s!"no edition for {year}"
      pure (some (SelfEmployed.week e.ei.maxInsurable d))
  -- A fisher's insurable earnings are the amounts in codes 79 and 80.
  let net := ((codes.filter fun c => c.1 == 79 || c.1 == 80).map (·.2)).sum
  let quebec := match place with | .quebec => true | .other _ => false
  if !quebec then
    for k in ["IP", "QPIP", "QI"] ++ rl1Objects do
      if has j k then throw s!"{k} is for Quebec only"
  let income ← need j "I"
  let IE := (opt j "IE").getD (week.getD (if work == some 17 then net else income))
  pure { place, income, PI := (opt j "PI").getD income, IE
         IP := if quebec then (opt j "IP").getD IE else 0
         tax := int j "fedTax" + (if quebec then 0 else int j "provTax")
         C := int j "C", C2 := int j "C2", EI := int j "EI", QPIP := int j "QPIP"
         RPP := int j "RPP", dues := int j "U1", donations := int j "DONATIONS", alone, codes
         income' := (opt j "QI").getD income, quebecTax := if quebec then int j "provTax" else 0
         boxes := ← readAmounts j "boxes" RL1.boxNames, otherIncome := ← readAmounts j "O" RL1.kinds
         quebecCodes := ← readAmounts j "rl1Codes" RL1.codeNames }

def placeName : Place → String
  | .quebec => "QC"
  | .other .AB => "AB" | .other .BC => "BC" | .other .MB => "MB" | .other .NB => "NB"
  | .other .NL => "NL" | .other .NS => "NS" | .other .NT => "NT" | .other .NU => "NU"
  | .other .ON => "ON" | .other .PE => "PE" | .other .SK => "SK" | .other .YT => "YT"

def slipJson (s : T4.Slip) : Json :=
  let box (k : String) (v : Option Int) : List (String × Json) := (v.map fun v => [(k, toJson v)]).getD []
  Json.mkObj ([("box10", toJson (s.abroad.getD (placeName s.box10))), ("box24", toJson s.box24), ("box26", toJson s.box26)]
    ++ box "box14" s.box14 ++ box "box16" s.box16 ++ box "box16A" s.box16A ++ box "box17" s.box17
    ++ box "box17A" s.box17A ++ box "box18" s.box18 ++ box "box20" s.box20 ++ box "box22" s.box22
    ++ box "box44" s.box44 ++ box "box46" s.box46 ++ box "box52" s.box52 ++ box "box55" s.box55 ++ box "box56" s.box56
    ++ box "box29" (s.box29.map Int.ofNat) ++ box "box45" (s.box45.map Int.ofNat)
    ++ (if s.exempt.isEmpty then [] else [("box28", toJson s.exempt)])
    ++ (if s.other.isEmpty then [] else [("codes", Json.mkObj (s.other.map fun (c, x) => (toString c, toJson x)))]))

def rl1Json (s : RL1.Slip) : Json :=
  let box (k : String) (v : Option Int) : List (String × Json) := (v.map fun v => [("box" ++ k, toJson v)]).getD []
  Json.mkObj ([("boxG", toJson s.G), ("boxI", toJson s.I)]
    ++ box "A" s.A ++ box "BA" s.BA ++ box "BB" s.BB ++ box "C" s.C ++ box "D" s.D ++ box "E" s.E ++ box "F" s.F
    ++ box "H" s.H ++ box "N" s.N ++ box "O" s.O ++ (s.codeO.map fun c => [("codeO", toJson c)]).getD []
    ++ s.boxes.map (fun (k, x) => ("box" ++ k, toJson x))
    ++ (if s.codes.isEmpty then [] else [("codes", Json.mkObj (s.codes.map fun (k, x) => (k, toJson x)))]))

def runT4 (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j t4Fields t4Others "a request"
  let year ← need j "year"
  let P ← need j "P"
  let .ok ps := j.getObjVal? "pays" | throw "missing field pays"
  let .ok ps := ps.getArr? | throw "pays must be a list"
  let pick (k : String) (allowed : List Nat) (what : String) : Except String (Option Nat) :=
    match j.getObjVal? k with
    | .error _ => pure none
    | .ok v => match v.getNat? with
      | .ok n => if allowed.contains n then pure (some n) else throw what
      | .error _ => throw what
  let dental ← pick "dental" [1, 2, 3, 4, 5] "dental must be from 1 to 5"
  let work ← pick "work" [11, 12, 13, 14, 15, 16, 17] "work must be from 11 to 17"
  let pays ← ps.toList.mapM (readPay year work)
  let names := (ps.toList.filterMap fun x => ((x.getObjVal? "province").toOption.bind (·.getStr?.toOption))).eraseDups
  if work == some 16 && names.length > 1 then throw "with work 16, make a request for US and another for ZZ"
  let abroad := if work == some 16 then names.head? else none
  let plans ← match j.getObjVal? "plans" with
    | .error _ => pure []
    | .ok v => do
      let .ok a := v.getArr? | throw "plans must be a list"
      a.toList.mapM readPlan
  let died ← readFlag j "died"
  let kept ← readFlag j "CPT30"
  let (slips, check) ← T4.calculate {
    year := year.toNat, P, PM := (opt j "PM").getD 12, ER := (opt j "ER").getD 14000, pays := pays.map (·.toPay), plans, died, kept, work, dental, abroad }
  let rl1 ← match work with
    | some w => if SelfEmployed.notEmployees.contains w then RL1.worker year.toNat w pays else RL1.calculate year.toNat pays
    | none => RL1.calculate year.toNat pays
  if plans.isEmpty && (opt j "compensation").isSome then throw "compensation is for plans"
  let pension : List (String × Json) := match plans.isEmpty || died, Pension.moneyPurchaseLimit year.toNat, Pension.benefitLimit year.toNat with
    | false, some mp, some limit =>
      let earnings := (opt j "compensation").getD ((slips.map fun s => s.box14.getD 0).sum)
      let l := Pension.limits mp limit earnings plans
      [("pension", Json.mkObj [("most", toJson l.most), ("over", toJson l.over),
        ("profitSharingMost", toJson l.profitSharingMost), ("profitSharingOver", toJson l.profitSharingOver)])]
    | _, _, _ => []
  pure (Json.mkObj ([("slips", Json.arr (slips.map slipJson).toArray), ("check", pierJson check)]
    ++ pension ++ (rl1.map fun s => [("rl1", rl1Json s)]).getD []))

/-! ## The T4 Summary -/

def t4SummaryFields : List String :=
  ["year", "box14", "box16", "box16A", "box18", "box20", "box22", "box52", "ER", "paid"]

def runT4Summary (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j t4SummaryFields [] "a request"
  let year ← need j "year"
  if (editions.find? (·.effective.year == year.toNat)).isNone then throw s!"no edition for {year}"
  if int j "box52" % 100 != 0 then throw "box52 is in whole dollars"
  let x : T4.Account := {
    box16 := int j "box16", box16A := int j "box16A", box18 := int j "box18", box22 := int j "box22"
    paid := int j "paid", ER := (opt j "ER").getD 14000 }
  let s := T4.summary x
  let opt (k : String) (v : Option Int) : List (String × Json) := (v.map fun v => [(k, toJson v)]).getD []
  pure (Json.mkObj ([("line14", toJson (int j "box14")), ("line16", toJson x.box16), ("line16A", toJson x.box16A),
    ("line18", toJson x.box18), ("line19", toJson s.line19), ("line20", toJson (int j "box20")),
    ("line22", toJson x.box22), ("line27", toJson s.line27), ("line27A", toJson s.line27A),
    ("line52", toJson (int j "box52")), ("line80", toJson s.line80), ("line82", toJson x.paid)]
    ++ opt "line84" s.line84 ++ opt "line86" s.line86))

/-! ## The RL-1 summary -/

def rl1Fields : List String :=
  ["year", "A", "BA", "BB", "H", "I", "E", "tax25", "tax2", "paidQPP", "paidQPIP", "paidTax", "paidHSF", "paidLabour",
   "HSFPAYROLL", "HSFPAY", "project", "trainingPay", "training", "trainingCarried", "labourType"]

def rl1Others : List String := ["HSFSECTOR", "HSFEXEMPT", "certificate", "labour"]

def runRl1 (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j rl1Fields rl1Others "a request"
  let A ← need j "A"
  let year := (← need j "year").toNat
  let .ok v := j.getObjVal? "labour" | throw "missing field labour"
  let wrong := "labour must be a whole number or a list of them, and not negative"
  let labour ← match v.getArr? with
    | .ok xs =>
      let xs ← xs.toList.mapM fun x => match x.getInt? with
        | .ok x => if x < 0 then throw wrong else pure x
        | .error _ => throw wrong
      pure (RL1.labourPay ((RL1.labourMax year).getD 0) xs)
    | .error _ => match v.getInt? with
      | .ok x => if x < 0 then throw wrong else pure x
      | .error _ => throw wrong
  if has j "labourType" && !([1, 2, 3, 4] : List Int).contains (int j "labourType") then throw "labourType must be from 1 to 4"
  let s ← RL1.summary {
    year, A, BA := int j "BA", BB := int j "BB", H := int j "H", I := int j "I", E := int j "E"
    tax25 := int j "tax25", tax2 := int j "tax2", paidQPP := int j "paidQPP", paidQPIP := int j "paidQPIP"
    paidTax := int j "paidTax", paidHSF := int j "paidHSF", paidLabour := int j "paidLabour"
    payroll := ← need j "HSFPAYROLL", fundPay := (opt j "HSFPAY").getD A, trainingPay := (opt j "trainingPay").getD A
    sector := ← pickSector j, relief := ← pickRelief j, project := int j "project", labour, lower := has j "labourType"
    training := int j "training", carried := int j "trainingCarried", certificate := ← readFlag j "certificate" }
  let opt (k : String) (v : Option Int) : List (String × Json) := (v.map fun v => [(k, toJson v)]).getD []
  pure (Json.mkObj ([("line21", toJson s.line21), ("line22", toJson s.line22), ("line23", toJson s.line23),
    ("line24", toJson s.line24), ("line25", toJson s.line25), ("line28", toJson s.line28), ("line29", toJson s.line29),
    ("line30", toJson s.line30), ("line35", toJson s.line35), ("line37", toJson s.line37), ("line53", toJson s.line53),
    ("line65", toJson s.line65),
    ("line36", toJson s.line36), ("line38", toJson s.line38), ("line47", toJson s.line47), ("line48", toJson s.line48),
    ("line51", toJson s.line51), ("line52", toJson s.line52), ("line54", toJson s.line54), ("line55", toJson s.line55),
    ("line57", toJson s.line57), ("line63", toJson s.line63), ("line75", toJson s.line75), ("line80", toJson s.line80)]
    ++ (s.code52.map fun c => [("code52", toJson c)]).getD []
    ++ opt "line71" s.line71 ++ opt "line73" s.line73 ++ opt "line74" s.line74 ++ opt "trainingLeft" s.carry))

/-! ## The territories' payroll tax for a year -/

def territorialFields : List String := ["remuneration", "days", "employed"]

def runTerritorial (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j territorialFields ["outside"] "a request"
  let remuneration ← need j "remuneration"
  if remuneration < 0 then throw "remuneration must not be negative"
  let given ← readFlag j "outside"
  let y : Territorial.Year ← match opt j "days", opt j "employed" with
    | some days, some employed => do
      if employed < 1 then throw "employed must be at least 1"
      if days < 0 || employed < days then throw "days must be from 0 to employed"
      let outside := if has j "outside" then given else decide (2 * days < employed)
      pure { remuneration, days, employed, outside }
    | none, none =>
      if given then throw "outside needs days and employed"
      pure { remuneration, days := 1, employed := 1, outside := false }
    | _, _ => throw "give days and employed together"
  let o := Territorial.year y
  pure (Json.mkObj [("share", toJson o.share), ("tax", toJson o.tax)])

/-! ## The clergy residence deduction -/

def clergyFields : List String := ["income", "months", "cost", "claimed", "provided"]

def runClergy (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j clergyFields [] "a request"
  let income ← need j "income"
  let months ← need j "months"
  if 12 < months then throw "months is at most 12"
  if income < int j "provided" then throw "provided is part of income"
  let o := Clergy.calculate { income, months, cost := int j "cost", claimed := int j "claimed", provided := int j "provided" }
  pure (Json.mkObj [("line2", toJson o.line2), ("line4", toJson o.line4), ("line5", toJson o.line5), ("line8", toJson o.line8),
    ("line10", toJson o.line10), ("deduction", toJson o.deduction), ("taxable", toJson o.taxable)])

/-! ## The past service pension adjustment -/

def pspaOnly : List (String × List String) :=
  [("basic", ["transfers", "excess"]), ("modified", ["transfers", "nonVested", "paid"]),
   ("individual", ["assets", "service", "age", "liability"])]

def pspaFields : List String :=
  ["year", "accumulated", "withdrawals", "reversal"] ++ (pspaOnly.flatMap (·.2)).eraseDups

def pspaOthers : List String := ["years", "method", "room"]

def runPspa (line : String) : Except String Json := do
  let j ← Json.parse line
  checkNumbers j pspaFields pspaOthers "a request"
  let year ← need j "year"
  let some limit := Pension.benefitLimit year.toNat | throw s!"no pension limit for {year}"
  let .ok ys := j.getObjVal? "years" | throw "missing field years"
  let .ok ys := ys.getArr? | throw "years must be a list"
  if ys.isEmpty then throw "years must not be empty"
  let years ← ys.toList.mapM fun y => do
    checkNumbers y ["year", "before", "after"] [] "a past year"
    let n ← need y "year"
    if n < 1995 then throw "years before 1995 aren't covered"
    if year < n then throw "a past year is after the event"
    pure ({ year := n.toNat, before := int y "before", after := int y "after" } : Pspa.Past)
  if (years.map (·.year)).eraseDups.length != years.length then throw "a past year is given twice"
  let method ← match j.getObjVal? "method" with
    | .error _ => pure "basic"
    | .ok v => match v.getStr? with
      | .ok m => if pspaOnly.any (·.1 == m) then pure m else throw "method must be basic, modified or individual"
      | .error _ => throw "method must be basic, modified or individual"
  let mine := ((pspaOnly.find? (·.1 == method)).map (·.2)).getD []
  for (_, ks) in pspaOnly do
    for k in ks do if has j k && !mine.contains k then throw s!"{k} isn't for the {method} method"
  let room ← match j.getObjVal? "room" with
    | .error _ => do
      for k in ["accumulated", "withdrawals", "reversal"] do if has j k then throw s!"{k} needs room"
      pure none
    | .ok v => match v.getInt? with
      | .ok unused => pure (some ({ unused, accumulated := int j "accumulated", withdrawals := int j "withdrawals", reversal := int j "reversal" } : Pspa.Room))
      | .error _ => throw "room must be a whole number"
  let after := Pspa.credits limit (·.after) years
  let before := Pspa.credits limit (·.before) years
  let (pspa, extra) ← if method == "individual" then do
      let some r := room | throw "missing field room"
      let age ← need j "age"
      if age < 19 then throw "age must be 19 or more"
      let (t, p) := Pspa.individual (Pspa.basic after before 0 0)
        { assets := ← need j "assets", years := ← need j "service", age, liability := ← need j "liability" } r
      pure (p, [("transfer", toJson t)])
    else if method == "modified" then
      pure (Pspa.modified after before (int j "nonVested") (int j "paid") (int j "transfers"), [])
    else pure (Pspa.basic after before (int j "transfers") (int j "excess"), [])
  let test := (room.map fun r => [("most", toJson r.most), ("certified", toJson (decide (pspa = 0 ∨ pspa ≤ r.most))),
    ("withdrawal", toJson (if pspa = 0 then 0 else max 0 (pspa - r.most)))]).getD []
  pure (Json.mkObj ([("after", toJson after), ("before", toJson before), ("pspa", toJson pspa)] ++ extra ++ test))

partial def loop (run : String → Except String Json) (stdin stdout : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  if !line.trimAscii.isEmpty then
    let out := match run line with
      | .ok j => j
      | .error msg => Json.mkObj [("error", toJson msg)]
    stdout.putStrLn out.compress
    -- A client may wait for this answer before it sends the next line.
    stdout.flush
  loop run stdin stdout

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

def bonusCppFloorName : BonusCppFloor → String
  | .ignored => "ignored"
  | .whole => "whole"
  | .baseShare => "baseShare"

def editionJson (e : Edition) : Json :=
  Json.mkObj [
    ("edition", toJson (editionName e)),
    ("effective", toJson s!"{e.effective.year}-{pad2 e.effective.month}-{pad2 e.effective.day}"),
    ("creditFloor", toJson e.creditFloor),
    ("pdoc", Json.mkObj [("ceilingCredit", toJson e.pdoc.ceilingCredit),
      ("bonusCppFloor", toJson (bonusCppFloorName e.pdoc.bonusCppFloor)),
      ("bonusInCppCeiling", toJson e.pdoc.bonusInCppCeiling),
      ("bonusEiPerPeriod", toJson e.pdoc.bonusEiPerPeriod),
      ("commissionCppFloor", toJson e.pdoc.commissionCppFloor),
      ("PE", (e.pdocPe.map provJson).getD Json.null)]),
    ("fed", Json.mkObj [("brackets", bracketsJson e.fed.brackets), ("bpaMax", toJson e.fed.bpaMax),
      ("bpaMin", toJson e.fed.bpaMin), ("bpaStart", toJson e.fed.bpaStart),
      ("bpaEnd", toJson e.fed.bpaEnd), ("cea", toJson e.fed.cea)]),
    ("cpp", Json.mkObj [("ympe", toJson e.cpp.ympe), ("exemption", toJson e.cpp.exemption),
      ("rate", toJson e.cpp.rate), ("baseRate", toJson e.cpp.baseRate),
      ("maxTotal", toJson e.cpp.maxTotal), ("maxBase", toJson e.cpp.maxBase),
      ("yampe", toJson e.cpp.yampe), ("rate2", toJson e.cpp.rate2), ("max2", toJson e.cpp.max2)]),
    ("ei", Json.mkObj [("maxInsurable", toJson e.ei.maxInsurable), ("rate", toJson e.ei.rate),
      ("maxPremium", toJson e.ei.maxPremium)]),
    ("quebec", Json.mkObj [("qppRate", toJson e.quebec.qppRate), ("qppBaseRate", toJson e.quebec.qppBaseRate),
      ("qppMaxTotal", toJson e.quebec.qppMaxTotal), ("qppMaxBase", toJson e.quebec.qppMaxBase),
      ("eiRate", toJson e.quebec.eiRate), ("eiMaxPremium", toJson e.quebec.eiMaxPremium),
      ("qpipMaxInsurable", toJson e.quebec.qpipMaxInsurable),
      ("qpipRatePer100000", toJson e.quebec.qpipRate), ("qpipMaxPremium", toJson e.quebec.qpipMaxPremium),
      ("qpipEmployerRatePer100000", toJson e.quebec.qpipEmployerRate), ("qpipEmployerMax", toJson e.quebec.qpipEmployerMax),
      ("hsf", Json.mkObj [("upper", toJson e.quebec.hsf.upper), ("base", toJson e.quebec.hsf.base), ("slope", toJson e.quebec.hsf.slope),
        ("primaryBase", toJson e.quebec.hsf.primaryBase), ("primarySlope", toJson e.quebec.hsf.primarySlope),
        ("publicRate", toJson e.quebec.hsf.publicRate)]),
      ("abatementPer1000", toJson e.quebec.abatement),
      ("brackets", bracketsJson e.quebec.brackets), ("basicAmount", toJson e.quebec.basicAmount),
      ("workersMax", toJson e.quebec.workersMax),
      ("workersByPeriod", toJson e.quebec.workersByPeriod)]),
    ("provinces", Json.mkObj [
      ("AB", provJson e.ab), ("BC", provJson e.bc), ("MB", provJson e.mb), ("NB", provJson e.nb),
      ("NL", provJson e.nl), ("NS", provJson e.ns), ("NT", provJson e.nt), ("NU", provJson e.nu),
      ("ON", provJson e.on), ("PE", provJson e.pe), ("SK", provJson e.sk), ("YT", provJson e.yt)])]

def payrollTaxesJson : Json :=
  let notch (x : PayrollTax.Notch) := Json.mkObj [("exemption", toJson x.exemption), ("top", toJson x.top),
    ("notchRate", toJson x.notchRate), ("rate", toJson x.rate)]
  Json.arr (PayrollTax.years.map fun (y, a) => Json.mkObj [("year", toJson y),
    ("ON", Json.mkObj [("exemption", toJson a.on.exemption), ("limit", toJson a.on.limit), ("rate", toJson a.on.rate),
      ("tiers", Json.arr (a.on.tiers.map fun (t, r) => Json.mkObj [("upTo", toJson t), ("rate", toJson r)]).toArray)]),
    ("BC", notch a.bc), ("BCcharity", notch a.bcCharity), ("MB", notch a.mb),
    ("NL", Json.mkObj [("exemption", toJson a.nl.exemption), ("rate", toJson a.nl.rate)])]).toArray

def workersCompJson : Json :=
  Json.arr ([2024, 2025, 2026, 2027].map fun y => Json.mkObj (("year", toJson y) ::
    ["AB", "BC", "MB", "NB", "NL", "NS", "NT", "NU", "ON", "PE", "QC", "SK", "YT"].map fun p =>
      let place := match placeByName p with | some (.other q) => some q | _ => none
      (p, ((WorkersComp.maximum y place).map toJson).getD Json.null))).toArray

/-- Pay dates on both sides of every change of edition, and the edition for each. -/
def boundaryDates : List Date :=
  let years := (editions.map (·.effective.year)).eraseDups
  (years.head?.map fun y => [⟨y - 1, 12, 31⟩]).getD []
  ++ years.flatMap (fun y => [⟨y, 1, 1⟩, ⟨y, 6, 30⟩, ⟨y, 7, 1⟩, ⟨y, 12, 31⟩])
  ++ (years.getLast?.map fun y => [⟨y + 1, 1, 1⟩]).getD []
  ++ [⟨2024, 2, 29⟩]

def datesJson : Json :=
  Json.arr (boundaryDates.map fun d => Json.mkObj [
    ("date", toJson [d.year, d.month, d.day]),
    ("edition", ((editionFor d).map (toJson ∘ editionName)).getD Json.null)]).toArray

/-- Each kind of field that a request can have. The schema is tested against it. -/
def fieldsJson : Json :=
  Json.mkObj [("counts", toJson counts), ("money", toJson moneyFields), ("flags", toJson flags), ("others", toJson others),
    ("payrollTax", toJson ("province" :: payrollTaxMoney ++ payrollTaxFlags)),
    ("pier", toJson ("province" :: pierNumbers)),
    ("t4", toJson (t4Others ++ t4Fields)), ("t4Pay", toJson (t4PayOthers ++ t4PayFields)), ("t4Summary", toJson t4SummaryFields), ("clergy", toJson clergyFields), ("territorial", toJson ("outside" :: territorialFields)), ("pspa", toJson (pspaOthers ++ pspaFields)), ("rl1Summary", toJson (rl1Others ++ rl1Fields)),
    ("rl1Names", Json.mkObj [("boxes", toJson RL1.boxNames), ("O", toJson RL1.kinds), ("rl1Codes", toJson RL1.codeNames)])]

/-- `oracle` reads cases on standard input. `oracle amounts` prints every
edition's amounts in cents, with rates in basis points. `oracle editions` prints the
edition for a list of dates, and `oracle fields` the names of the request fields.
`oracle payroll-tax` reads employers and not pays, `oracle pier` reads T4 slips, `oracle t4`
a year of pays, `oracle t4-summary` the totals of T4 slips, and
`oracle rl1-summary` employers in Quebec. `oracle clergy`, `oracle pspa` and `oracle territorial`
read employees. -/
def main (args : List String) : IO Unit := do
  match args with
  | ["amounts"] => IO.println (Json.mkObj [("specVersion", toJson specVersion),
      ("editions", Json.arr (editions.map editionJson).toArray),
      ("territorialRate", toJson Territorial.rate), ("payrollTaxes", payrollTaxesJson),
      ("workersComp", workersCompJson),
      ("benefitLimits", Json.arr (([2024, 2025, 2026, 2027] : List Nat).map fun y =>
        Json.mkObj [("year", toJson y), ("limit", toJson ((Pension.benefitLimit y).getD 0)),
          ("moneyPurchase", toJson ((Pension.moneyPurchaseLimit y).getD 0))]).toArray)]).pretty
  | ["editions"] => IO.println (Json.mkObj [("specVersion", toJson specVersion), ("dates", datesJson)]).pretty
  | ["fields"] => IO.println fieldsJson.pretty
  | ["payroll-tax"] => loop runPayrollTax (← IO.getStdin) (← IO.getStdout)
  | ["t4"] => loop runT4 (← IO.getStdin) (← IO.getStdout)
  | ["t4-summary"] => loop runT4Summary (← IO.getStdin) (← IO.getStdout)
  | ["clergy"] => loop runClergy (← IO.getStdin) (← IO.getStdout)
  | ["territorial"] => loop runTerritorial (← IO.getStdin) (← IO.getStdout)
  | ["pspa"] => loop runPspa (← IO.getStdin) (← IO.getStdout)
  | ["rl1-summary"] => loop runRl1 (← IO.getStdin) (← IO.getStdout)
  | ["pier"] => loop runPier (← IO.getStdin) (← IO.getStdout)
  | [] => loop run (← IO.getStdin) (← IO.getStdout)
  | _ => IO.eprintln "usage: oracle [payroll-tax | pier | t4 | t4-summary | rl1-summary | clergy | pspa | territorial | amounts | editions | fields]"
