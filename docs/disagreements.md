# Where the calculators and the published formulas disagree

The rules follow the published text: T4127 for CRA, and TP-1015.F for Revenu Québec.
This page lists every place where a government calculator gives another answer. PDOC
is CRA's Payroll Deductions Online Calculator. WebRAS is Revenu Québec's calculator.

Each entry has the name of a switch in `Quirks` (`TaxLean/Params.lean`). All switches
are off by default. To see what one does, give its name to the oracle:

    echo '{"edition":"2027-01","province":"ON","P":52,"I":6730,"B":1000000,"rules":["noBonusCppUnderExemption"]}' | .lake/build/bin/oracle

`"rules": "pdoc"` and `"rules": "webras"` turn on everything that one calculator does.

## How often it matters

| | Recorded results | Same as the published rules | Same with the switches on |
|---|---:|---:|---:|
| PDOC | 3,868 | 2,839 | 3,868 |
| WebRAS | 89 | 47 | 89 |

Of the 1,029 PDOC results that are not the published ones, 227 differ by one cent and
452 by more than $10. These are not rates for real payrolls: most of the cases were
chosen to find disagreements, at annual maximums, with bonuses or after a move.

For regular pay with no bonus and no move, while contributions are well below the annual
maximum, only these matter: `oneCent`, `qppToZero`, `peiThreshold`, `wholePay`,
`bcReductionBeforeHD`, and in 2024 `creditByEarnings` for an employee whose pay went down.

In the tables, *Cases* is how many recorded results the switch changes and *Largest* is
its largest effect on one amount in them. A case can have more than one switch.
`vectors/disagreements.json` has the same numbers, with an input for each switch.

## Probably calculator errors

The published text is clear, and the calculator does something else. Nobody at CRA or
Revenu Québec has confirmed any of these. [calculator-errors.md](calculator-errors.md) has what is
needed to report them.

| Switch | Calculator | Cases | Largest |
|---|---|---:|---:|
| [`noBonusCppUnderExemption`](#nobonuscppunderexemption) | PDOC | 67 | $3,185.74 |
| [`moveEi`](#moveei) | PDOC | 171 | $288.43 |
| [`wholePay`](#wholepay) | PDOC | 36 | $89.76 |
| [`retroYukon`](#retroyukon) | PDOC | 18 | $81.50 |
| [`bcReductionBeforeHD`](#bcreductionbeforehd) | PDOC | 11 | $69.62 |
| [`noFlatLump`](#noflatlump) | WebRAS | 3 | $210.00 |

### noBonusCppUnderExemption

T4127 calculates CPP on all pensionable earnings for the period, including the bonus,
less one basic exemption. When the regular pay alone is not more than the exemption, PDOC
deducts no CPP at all, on the pay or on the bonus. It does the same for QPP. WebRAS does not.

For weekly pay of $67.30 in Ontario with a $10,000 bonus in 2027, T4127 gives $575.00 of
CPP and PDOC gives $0.00.

### moveEi

When an employer moves an employee between Quebec and another province, T4127 says that
the EI maximum for the year depends on where the first insurable earnings were paid. PDOC
always uses the full maximum of the present province.

T4127's own 2027 example has $30,000 earned outside Quebec and then $50,000 in Quebec. It
gives $526.32 of EI on the second amount. PDOC gives $421.32.

### wholePay

T4127 puts CPP2 and the CPP credits on pensionable earnings. PDOC also counts income that is
not pensionable, such as income on a reserve, in these places:

* CPP2, so it can deduct CPP2 that is not due
* the room left under the CPP maximum for a bonus
* the CPP credit for a bonus
* the division of `F5` between the pay and the bonus
* the year's CPP for a commission

For example, take biweekly pay near the 2024 ceiling in Quebec, with $2,607.32 of ordinary pay and
$2,482.35 that is not pensionable. T4127 gives a second contribution of $104.29 and PDOC
gives $188.00.

To copy PDOC here, give `GROSS` (and `GROSS1` for a commission).

### retroYukon

Yukon's employment credit `K4P` is on annual income. For a retroactive increase, PDOC uses one
pay period's income. If that is under the Canada employment amount, Yukon tax is too
high. This switch only matters together with `retroSpread`.

### bcReductionBeforeHD

T4127 tests British Columbia's tax reduction on `A`, the annual taxable income after the deduction
for a prescribed zone (`HD`). PDOC tests income before `HD`.

For biweekly pay of $1,200 with a $1,000 bonus and `HD` of $5,000 in 2027, T4127 gives
$17.53 of provincial tax on the bonus and PDOC gives $87.15.

### noFlatLump

TP-1015.F says to withhold 7% of a lump sum when annual pay and the lump sum together are not
more than the basic amount ($19,549 in 2027). WebRAS withholds nothing.

For biweekly pay of $600 and a $3,000 bonus in 2027, the guide gives $210.00 and WebRAS
gives $0.00.

## A different method

The text describes one method and the calculator uses another. It may be on purpose.

| Switch | Calculator | Cases | Largest |
|---|---|---:|---:|
| [`retroSpread`](#retrospread) | PDOC | 290 | $4,073.21 |
| [`bonusStepCredit`](#bonusstepcredit) | PDOC | 279 | $343.91 |
| [`commissionCredit`](#commissioncredit) | PDOC | 51 | $201.74 |
| [`fullWorkers`](#fullworkers) | WebRAS | 5 | $136.57 |
| [`creditByEarnings`](#creditbyearnings) | PDOC | 317 | $20.77 |
| [`moveCredit`](#movecredit) | PDOC | 148 | $8.69 |
| [`commissionCsa`](#commissioncsa) | WebRAS | 2 | $1.10 |

### retroSpread

T4127 taxes a retroactive increase like a bonus, and has a worked example of it. PDOC divides
the increase by the pay periods that it is for, finds the tax on one period's share, and
multiplies by the number of periods.

Take pay of $2,951.49 twice a month in Yukon, and an increase of $28,124.19 for 3
periods, in 2027. T4127 gives $5,669.09 of federal tax on the increase. PDOC gives $7,427.77.

### bonusStepCredit

In T4127 the CPP and EI credits for the tax on a bonus are at the annual maximum when the
contributions reach it. From 2025 they are also never based on less than the contributions
so far. PDOC has other rules in the two steps for a bonus, and they change from edition to
edition (`CalculatorRules`).

Take pay of $435.26 twice a month in Alberta in January 2025, with a $14,926.27 bonus and
$3,245.09 of CPP so far. T4127 gives $546.36 of federal tax on the bonus. PDOC gives $887.36.

### commissionCredit

T4127 bases the credits for a commission on the year's estimated pay (`I1`). PDOC uses the
contributions so far if they are more, for EI in every edition and for CPP from July 2025.
It matters only when the employee has already paid more than `I1` gives.

### fullWorkers

For pay that varies, TP-1015.F has limited the deduction for workers to the year's share so far
since 2025. WebRAS allows the full annual maximum from the first pay. It withholds less early
in the year, by up to about $385 in all for 2027, and the two agree in the last period.

### creditByEarnings

In T4127 the credits go to the annual maximum from the pay in which the *contributions* reach
their maximum. From 2025 it also recommends using at least the contributions so far, which the
2024 edition does not.

In PDOC, from 2025, the credits go to the maximum when the year's *earnings* reach the ceiling.
For 2024 PDOC does not have that rule, but it already uses at least the contributions so far.

One part of this looks like an error. In January 2027, when insurable earnings land on exactly the
ceiling, PDOC leaves this pay's premium out of the credit. One cent more or less of pay
changes the tax by $2.61. `ei_ceiling_anomaly` in `TaxLean/Editions/Jan2027/Findings.lean`
proves it, and `no_ei_ceiling_anomaly` proves that the published rules do not do it.

### moveCredit

After a move, T4127's limit on the CPP credit counts both plans (`K2R`, `K2RQ`). PDOC uses the
present plan's own maximum in two cases, which are the tax on a bonus or an increase, and any
pay after earnings had reached the ceiling.

### commissionCsa

TP-1015.F takes the additional QPP off income as a share of the QPP withheld. For a commission
with form TP-1015.R.13.1-V, WebRAS works it out on the commission after the form's percentage.

## Rounding

| Switch | Calculator | Cases | Usual size | What the calculator does |
|---|---|---:|---|---|
| `bonusRoundedApart` | PDOC | 286 | 1 cent | Rounds CPP and EI on a bonus apart from those on the pay. T4127 rounds them once, on the two together. Near the annual maximum the cent can decide which credit applies, up to $24.98 |
| `oneCent` | PDOC | 47 | 1 cent | Deducts at least one cent of CPP or EI when the amount is above zero. T4127 does not mention it |
| `webrasRounding` | WebRAS | 23 | 1 cent | Rounds only the tax. The guide's worked examples round every step |
| `qppToZero` | Both | 12 | 1 cent | Rounds QPP under half a cent to zero. TP-1015.F says an amount above zero and under one cent is one cent |
| `hsfRounding` | WebRAS | 8 | 0.01% | Rounds total payroll, in millions, to two decimals before the health services fund rate |
| `employerQpip` | WebRAS | 3 | 1 cent | Employer QPIP is 1.4 times the employee's rounded premium. The guide multiplies the pay by the employer's rate |

`oneCent` and `qppToZero` also decide whether PDOC sees the regular pay as under the exemption. So with
`noBonusCppUnderExemption` one cent can decide all the CPP on a bonus.

## An amount

### peiThreshold

T4127 for January 2026 prints $142,520 as Prince Edward Island's fifth threshold, with
a constant of $6,464. PDOC's results fit $142,250 and $6,460. For a July 2026 pay date PDOC uses T4127's
numbers. The page was marked as updated in May 2026, so PDOC's January table was probably not
corrected with it. It changed 7 results, by up to $0.47.

## Not copied

23 PDOC results match neither the published rules nor `"rules": "pdoc"`. They have a
`knownDifference` note in `pdoc/` and are in no test.

* **Tips in Quebec (5 results, up to $292.31).** PDOC leaves tips out of the year's income when
  it works out the tax on a bonus or an increase. This looks like an error.
* **Benefits that only Quebec taxes (3 results, up to $8.21).** PDOC leaves them out of the QPP credit
  for the tax on a bonus or an increase. This looks like an error.
* **One cent over the CPP maximum (3 results).** In January 2026, when a bonus reaches the
  maximum, PDOC sometimes deducts one cent more than it.
* **A cent or two of tax on a bonus or an increase (12 results).** The cause is not known.

## Where the text needed a decision

* T4127 recommends a credit on the greater of `P × C × (base rate ÷ total rate)` and `D`. `D` is all
  the CPP, and the first amount is only the base part. The rules use the base part
  of `D`, as T4127's formula for pay that varies does.
* T4127 says results "are rounded as each parenthesis is resolved". The rules round each product
  of a rate and an amount to the cent. PDOC's results fit that.
* TP-1015.F has two methods for a lump sum and says that method 1 is more precise. The rules use it.
