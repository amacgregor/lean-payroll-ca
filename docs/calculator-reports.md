# Text for the error reports

For the errors in [calculator-errors.md](calculator-errors.md). On December 17, 2026, we sent the nine PDOC comments
to CRA and reported error 10 to Revenu Québec. The service feedback to CRA is not sent.

## Comments on the PDOC page (CRA)

CRA asks for PDOC problems in the form at the bottom of
[the calculator's page](https://www.canada.ca/en/revenue-agency/services/e-services/digital-services-businesses/payroll-deductions-online-calculator.html).
Choose *No* under "Did you find what you were looking for?". A comment can have 300 characters and gets no reply, so send
one for each error. Leave out your contact details. The form also rejects
"CPP" and "ch. 6", because its privacy filter reads them as parts of an address. Change "Chrome" if you checked the example in another browser.

### 1. Bonus, no CPP

```text
Salary, Ontario, weekly, paid 2027-01-15. Salary $67.30, bonus $10,000: PDOC deducts no Canada Pension Plan. T4127 chapter 6 gives $575.00, as PI includes bonuses. With salary $67.31, PDOC deducts $575.01. It skips the whole bonus when salary is under the exemption. Chrome.
```

### 2. EI after a move

```text
Salary, Quebec, monthly, 2027-01-15, moved from outside Quebec, same employer. Salary $50,000. Year to date: insurable $30,000, EI $492, pension $1,550. PDOC gives EI $421.32. T4127 chapter 7 example gives $526.32. PDOC uses Quebec's maximum, not the one for the first $70,800. Chrome.
```

### 3. CPP2 on reserve income

```text
Salary, Ontario, biweekly, 2027-01-15. Salary $3,000, of which $1,000 is non-pensionable reserve income. Year to date: pensionable $79,000, C $4,209, C2 $100, EI at maximum. PDOC gives C2 (second pension contribution) $120. T4127 chapter 6 gives $80, 4% of $2,000. Chrome.
```

### 4. Tips in Quebec

```text
Salary, Quebec, biweekly, 2027-01-15. Salary $2,000, tips $400, bonus $5,000: federal tax on bonus is $537.74. Salary $2,400, no tips: $806.43, and all other amounts match. PDOC leaves tips out of annual income for the bonus tax (T4127 chapter 4). Chrome.
```

### 5. BC tax reduction

```text
Salary, British Columbia, biweekly, 2027-01-15. Salary $1,500, annual prescribed zone deduction $4,000. PDOC gives BC tax $32.51. T4127 chapter 4 step 5 gives $27.03. PDOC tests the BC tax reduction (S) on income before the zone deduction, not on A. Chrome.
```

### 6. Yukon employment credit

```text
Salary, Yukon, weekly, 2027-01-15. Salary $800, retroactive increase $360 for 9 periods. PDOC gives Yukon tax $29.29 on the increase. T4127 gives $21.34. The K4P credit seems to use one week's income, not annual income A (chapter 4 step 5). Chrome.
```

### 7. Tax at the EI maximum

```text
Salary, Ontario, monthly, 2027-01-15. Year to date: pensionable and insurable $61,305.78, pension $3,323.83, EI $1,005.41. Salary $9,494.22 gives federal tax $1,335.02. One cent lower or higher gives $1,333.20. Insurable earnings are then exactly $70,800. Chrome.
```

### 8. CPP over the maximum

```text
Salary, Ontario, monthly, paid 2026-01-15. Salary $6,760.49, bonus $71,152.52. PDOC deducts $4,230.46 of Canada Pension Plan contributions. The 2026 maximum is $4,230.45. Chrome.
```

### 9. PEI threshold

```text
Salary, PEI, biweekly, paid 2026-01-15. Salary $6,715.37: PDOC gives PEI tax $943.18. Paid 2026-07-15 it gives $943.03. PDOC seems to use a $142,250 threshold for January. T4127 (122nd edition, updated May 2026) has $142,520. Chrome.
```

## Service feedback, to get a reply (CRA)

The [service feedback form](https://www.canada.ca/en/revenue-agency/services/make-a-service-complaint.html) needs your name,
address, phone number and a Social Insurance Number or other CRA account number, and CRA aims to answer within 30 business days. The form is for problems with service, so CRA may redirect
this.

```text
Subject: Payroll Deductions Online Calculator (PDOC) does not follow guide T4127

PDOC gives different amounts from CRA's own guide T4127, Payroll Deductions Formulas, in nine cases. Employers rely on it, so
some employees have the wrong CPP, EI or income tax withheld. The four largest, for a pay date of January 15, 2027:

1. No CPP on a bonus when the regular pay is under the basic exemption. Ontario, weekly, salary $67.30, bonus $10,000.00:
   PDOC deducts $0.00 and T4127 gives $575.00.
2. The wrong EI maximum after a move to Quebec with the same employer. T4127's own example in chapter 7 gives $526.32.
   PDOC gives $421.32.
3. CPP2 on income that is not pensionable. Ontario, biweekly, salary $3,000.00 with $1,000.00 of income on a reserve that is
   not pensionable, above the CPP maximum: PDOC deducts $120.00 and T4127 gives $80.00.
4. Tips in Quebec left out of the tax on a bonus. Biweekly, salary $2,000.00, tips $400.00, bonus $5,000.00: federal tax on
   the bonus is $537.74. With the same pay entered as salary it is $806.43.

All nine, with the full entries and the passages in T4127, are at:
https://github.com/amacgregor/lean-payroll-ca/blob/main/docs/calculator-errors.md

Please send this to the team that maintains PDOC. Can you tell me whether CRA agrees with each one, and when it will be
corrected? If PDOC is right in any of them, please tell me which rule in T4127 I misread.
```

## Letter about WebRAS (Revenu Québec)

TP-1015.F gives no address for calculator errors, only the business line, 1 800 567-4692, and the mailing addresses. Call
first and ask where to send it. Otherwise mail it to Revenu Québec, 3800, rue de Marly, Québec (Québec) G1X 4A5.

Enter the example in WebRAS again before you send this. It was last entered by hand and can't be checked by a script.

```text
Objet : WebRAS ne retient aucun impôt sur un petit paiement forfaitaire

Bonjour,

WebRAS ne suit pas la section 2.1.2 du guide TP-1015.F (2027-01). Selon cette section, si le total du salaire annuel et du
paiement forfaitaire ne dépasse pas 19 549 $ pour l'année, l'employeur retient 7 % d'impôt sur le paiement forfaitaire.

Exemple : paie hebdomadaire, salaire de 250,00 $, gratification de 500,00 $, première période de paie de 2027, montant
personnel de base. Le total est de 52 × 250,00 $ + 500,00 $ = 13 500,00 $. L'impôt à retenir sur la gratification est donc de
35,00 $. WebRAS donne 0,00 $. Le résultat est le même pour 2026.

Pouvez-vous me dire si WebRAS sera corrigé ou, si son résultat est exact, quelle règle s'applique?
```

In English:

```text
Subject: WebRAS withholds no income tax on a small lump-sum payment

WebRAS does not follow section 2.1.2 of guide TP-1015.F (2027-01). If the annual salary and the lump-sum payment together are
not more than $19,549 for the year, the employer must withhold 7% income tax from the lump-sum payment.

Example: weekly pay, salary of $250.00, bonus of $500.00, first pay period of 2027, basic personal amount. The total is
52 × $250.00 + $500.00 = $13,500.00, so the income tax on the bonus is $35.00. WebRAS gives $0.00. The same happens for 2026.

Can you tell me if WebRAS will be corrected or, if its result is right, which rule applies?
```
