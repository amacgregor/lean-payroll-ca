# Calculator errors to report

Errors in the government calculators, with what is needed to report each one. **Nothing has
been filed, and no agency has confirmed any of them.**

This is the short list from [disagreements.md](disagreements.md): only where the published text is
clear and the calculator does something else. Where the calculator uses another method that
may be on purpose, such as for retroactive pay, it is not here.

* **PDOC** is CRA's Payroll Deductions Online Calculator. Results are from version 2026-12-03 or
  recorded on 2026-12-17.
* **WebRAS** is Revenu Québec's calculator. Its results were entered by hand.
* Quotes are from T4127, 124th edition (January 2027), and TP-1015.F (January 2027), unless noted.
* Every example has the basic claim amounts and 12 pensionable months. The pay date is January 15, 2027,
  unless noted.

| # | Agency | Error | Effect | Ready | Filed |
|---|---|---|---|---|---|
| 1 | CRA | No CPP on a bonus when regular pay is under the exemption | $575.00 too little CPP | Yes | |
| 2 | CRA | Wrong EI maximum after a move to or from Quebec | $105.00 too little EI | Yes | |
| 3 | CRA | CPP2 on income that is not pensionable | $40.00 too much CPP2 | Yes | |
| 4 | CRA | Tips in Quebec left out of the tax on a bonus | $268.69 too little tax | Yes | |
| 5 | CRA | British Columbia's tax reduction ignores `HD` | $5.48 a pay too much tax | Yes | |
| 6 | CRA | Yukon's employment credit on an increase uses one period | $7.76 too much tax | Yes | |
| 7 | CRA | Tax jumps when insurable earnings are exactly at the maximum | $2.61 too much tax | Yes | |
| 8 | CRA | CPP one cent over the maximum | 1 cent | Yes | |
| 9 | CRA | Prince Edward Island's fifth threshold, January 2026 | $0.15 a pay too much tax | Yes | |
| 10 | Revenu Québec | No tax on a small lump sum | $35.00 too little tax | Yes | |
| 11 | CRA | Quebec-only benefits left out of the QPP credit | Up to $8.21 too much tax | No | |

The effect is for the example, not the largest possible.

## For CRA (PDOC)

### 1. No CPP on a bonus when regular pay is under the exemption

| | |
|---|---|
| Enter | Ontario, weekly, salary $67.30, bonus $10,000.00 |
| PDOC gives | CPP $0.00 |
| Expected | CPP $575.00 |
| Recorded in | `pdoc/2027-01/`. A smaller one, $60.00 with a $1,000.00 bonus (expected $57.08), is in `filing1.json` |

In chapter 6, `C` is the lesser of the room under the maximum and
"0.0575 × [PI – ($3,500.00 / P)]". Chapter 3 defines `PI` as "pensionable earnings for the pay
period … including bonuses and retroactive pay increases where applicable". So CPP is
0.0575 × ($10,067.30 − $67.30) = $575.00.

With a salary of $67.31, one cent more, PDOC deducts $575.01. Revenu Québec's calculator also
deducts it. For a weekly salary of $50.00 and a bonus of $30,000.00 in Quebec, WebRAS gives
$1,888.91 of QPP and PDOC gives $0.00.

### 2. Wrong EI maximum after a move to or from Quebec

| | |
|---|---|
| Enter | Quebec, monthly, salary $50,000.00, employee transferred by the same employer from outside Quebec. Year to date, pensionable and insurable earnings $30,000.00, EI $492.00, CPP $1,550.00 |
| PDOC gives | EI $421.32 |
| Expected | EI $526.32 |
| Recorded in | `pdoc/2027-01/filing1.json`, first record |

This is T4127's own example. Chapter 7 says: "When an employee changes province or territory of
employment during the year but stays with the same employer, the maximum premium for the year is
based on the provinces or territories where the first $70,800.00 of insurable earnings is paid."
Its example then gives "$40,800.00 × 1.29% = $526.32" for Quebec.

PDOC stops at Quebec's own maximum, $913.32 − $492.00 = $421.32. The employer's premium is
too low as well.

### 3. CPP2 on income that is not pensionable

| | |
|---|---|
| Enter | Ontario, biweekly, salary $3,000.00, of which $1,000.00 is income on a reserve that is not pensionable. Year to date, pensionable earnings $79,000.00, CPP $4,209.00, CPP2 $100.00, insurable earnings $70,800.00, EI $1,161.12 |
| PDOC gives | CPP2 $120.00 |
| Expected | CPP2 $80.00 |
| Recorded in | `pdoc/2027-01/filing1.json`, last record |

In chapter 6, `C2` is on "(PIYTD + PI – W) × 0.04", and `PI` is *pensionable* earnings. The
pensionable pay is $2,000.00, and 0.04 × $2,000.00 = $80.00. PDOC's amount is 0.04 × $3,000.00.

PDOC does leave the same $1,000.00 out of the first CPP contribution.

### 4. Tips in Quebec left out of the tax on a bonus

| | |
|---|---|
| Enter | Quebec, biweekly, salary $2,000.00, tips $400.00, bonus $5,000.00 |
| PDOC gives | Federal tax on the bonus $537.74 |
| Expected | $806.43 |
| Recorded in | `pdoc/2027-01/filing1.json`, fifth and sixth records |

Chapter 4 finds the tax on a bonus from "the total of regular annual income plus any previous
bonuses plus the current bonus", and `I` is gross remuneration for the period.

With the $400.00 entered as salary ($2,400.00 and no tips), PDOC gives $806.43. Every other amount
is the same in the two runs, including the tax on the regular pay.

The error shows only when the tips move the bonus into another tax bracket.

### 5. British Columbia's tax reduction ignores the prescribed zone deduction

| | |
|---|---|
| Enter | British Columbia, biweekly, salary $1,500.00, annual deduction for living in a prescribed zone (`HD`) $4,000.00 |
| PDOC gives | Provincial tax $32.51 |
| Expected | $27.03 |
| Recorded in | `pdoc/2027-01/filing1.json`. Every edition from January 2024 has results with the same error |

In chapter 4, step 5, `S` for $25,570 < `A` ≤ $44,952 is at most
"$690 – [(A – $25,570) × 3.56%]". `A` is annual taxable income, after `HD`.

`A` is $34,645.10, so `S` is $366.93. PDOC's result fits `S` on $38,645.10, the income before
`HD`, which is $224.53. The difference is $142.40 a year, or $5.48 a pay.

### 6. Yukon's employment credit on an increase uses one period's income

| | |
|---|---|
| Enter | Yukon, weekly, salary $800.00, retroactive increase $360.00 for 9 pay periods |
| PDOC gives | Yukon tax on the increase $29.29 |
| Expected | $21.53 by PDOC's own method for increases, or $21.34 by T4127's |
| Recorded in | `pdoc/2027-01/`, with `P` 52, `I` 80000 and `RETRO` 36000 |

In chapter 4, step 5, `K4P` is the lesser of "0.064 × A" and "0.064 × CEA", and `A` is annual
taxable income.

PDOC's result fits a credit on one week's pay with its share of the increase, $840.00. That is under
the Canada employment amount, so the credit is too small. There is no difference when one period's
pay is over that amount.

### 7. Tax jumps when insurable earnings are exactly at the maximum

| | |
|---|---|
| Enter | Ontario, monthly, salary $9,494.22. Year to date, pensionable and insurable earnings $61,305.78, CPP $3,323.83, EI $1,005.41 |
| PDOC gives | Federal tax $1,335.02 and provincial tax $686.24 |
| Expected | $1,333.20 and $685.45 |
| Recorded in | `pdoc/2027-01/`. The two neighbours are in `filing1.json` |

The year's insurable earnings are then exactly $70,800.00. With a salary one cent less, or one
cent more, PDOC gives the expected amounts.

A note under `K2` in chapter 4 says that from the period in which premiums reach the annual maximum,
the credit is on the maximum annual premium. PDOC's result fits a credit on only the premiums
before this pay.

### 8. CPP one cent over the maximum

| | |
|---|---|
| Enter | Pay date January 15, 2026. Ontario, monthly, salary $6,760.49, bonus $71,152.52 |
| PDOC gives | CPP $4,230.46 |
| Expected | $4,230.45, the maximum for 2026 |
| Recorded in | `pdoc/2026-01/kinds1.json`, three results |

The error was not seen in other editions.

### 9. Prince Edward Island's fifth threshold, January 2026

| | |
|---|---|
| Enter | Pay date January 15, 2026. Prince Edward Island, biweekly, salary $6,715.37 |
| PDOC gives | Provincial tax $943.18 |
| Expected | $943.03 |
| Recorded in | `pdoc/2026-01/filing1.json` and `pdoc/2026-07/filing1.json` |

The rates table in chapter 8 of T4127 for January 2026 has a threshold of $142,520 and a constant
of $6,464, marked "Updated May 2026". PDOC's results fit $142,250 and $6,460.

For a pay date of July 15, 2026 the same entry gives $943.03. It looks as if the page was corrected in
May and PDOC's January table was not.

## For Revenu Québec (WebRAS)

### 10. No tax on a small lump sum

| | |
|---|---|
| Enter | Weekly, salary $250.00, bonus $500.00, first pay period of 2027, basic personal amount |
| WebRAS gives | Income tax on the bonus $0.00 |
| Expected | $35.00 |
| Recorded in | `webras/cases-2027-01.csv`, case 20, and the same for 2026. `webras/more-1.csv` has one later in the year |

Section 2.1.2 of TP-1015.F says: "If the total of the annual salary or wages and the lump-sum payment is
not more than $19,549 for the year, simply withhold 7% income tax from the lump-sum payment."

The total here is 52 × $250.00 + $500.00 = $13,500.00, and 7% of $500.00 is $35.00.

## Not ready

### 11. Quebec-only benefits left out of the QPP credit

PDOC's federal tax on a bonus or an increase is higher than the rules give in three results with a benefit that is taxable
in Quebec but not federally: by $1.51, $3.55 and $8.21. The cause was inferred. A
simple entry ($2,000.00 biweekly, $500.00 benefit, $5,000.00 bonus) differs by one cent only. Before it is
reported, it needs an entry that shows the cause as clearly as the others.

## Before filing

1. Enter the example again. The calculators change, usually in January and July.
2. Write the version that the calculator shows, and the date.
3. Put the date and any reference number in the *Filed* column. Add the agency's answer under the entry.
4. If the agency says that the calculator is right, move the entry to `disagreements.md` with the reason,
   and correct the rule if the text was misread.
