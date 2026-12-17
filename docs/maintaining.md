# Maintaining the rules

Where things are, how to add an edition or a province rule, and what the checks prove.

## Files

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Edition` record: every amount CRA changes, keyed by effective date. `Quirks`: each departure of a calculator from the published formulas |
| `TaxLean/Payroll.lean` | The interface, with one request and one result for any pay. Defaults, exemptions, moves and Quebec, and what is refused |
| `TaxLean/Rules/Deduction.lean` | The calculation. One definition per T4127 factor, named with CRA's symbol |
| `TaxLean/Rules/Bonus.lean` | A pay with a bonus |
| `TaxLean/Rules/Retro.lean` | A pay with a retroactive increase |
| `TaxLean/Rules/Commission.lean` | A commission payment (Form TD1X) |
| `TaxLean/Rules/Extras.lean` | Deductions and credits from Form TD1 or a tax services office: `HD`, `F1`, `K3`, `K3P`, `LCF`, `LCP`, and Ontario dependants |
| `TaxLean/Rules/Cumulative.lean` | Pay that varies: T4127 Option 2 |
| `TaxLean/Rules/Transfer.lean` | Moves between Quebec and another province |
| `TaxLean/Rules/Exempt.lean` | Employees exempt from CPP, EI or QPIP, and pension income |
| `TaxLean/Rules/Employer.lean` | What the employer pays: EI, QPIP and Quebec's health services fund |
| `TaxLean/Rules/Quebec.lean` | Federal tax, QPP and EI for an employee in Quebec |
| `TaxLean/Rules/QuebecTax.lean` | Quebec income tax and the QPIP premium, with TP-1015.F's symbols |
| `TaxLean/Rules/Annual.lean` | Annual tax as a function of its inputs, shared by the three calculations |
| `TaxLean/Rules/Claims.lean` | Basic personal amounts that fall as income rises, for employees with no TD1 |
| `TaxLean/Rules/Provinces.lean` | What each province adds: `V1`, `V2`, `S`, `K4P`, `K5P` |
| `TaxLean/Verified.lean` | The properties each edition must satisfy, and the tactic that proves them |
| `TaxLean/Editions.lean` | The editions on file, and which one applies on a pay date |
| `amounts/<yyyy-mm>.json` | Each edition's amounts as T4127 prints them: dollars and decimal rates |
| `TaxLean/Editions/Jan2027/` | `Amounts` (generated), `Verified`, `Findings`, `Pdoc` (generated), `Slow` |
| `Oracle.lean` | Command-line program: reads a request as JSON, and writes the result |
| `vectors/` | Conformance vectors and amounts as JSON, for other languages |
| `pdoc/<yyyy-mm>/` | Recorded PDOC results |
| `webras/` | Cases entered by hand in Revenu Québec's calculator, and its results. The `rules` columns are from the guide's rounding, before WebRAS's was known |
| `scripts/` | PDOC runner, case generator, test and vector generators |
| `schema/` | JSON Schemas for a request, a result and the amounts, with every unit |
| `docs/sources.md` | The T4127 editions and TP-1015.F guides that the amounts were taken from. The documents are not in the repository |
| `.github/workflows/ci.yml` | The checks that run on every push and pull request |

## Add an edition

1. Copy `amounts/2027-01.json` to a new file, for example
   `amounts/2027-07.json`. Set `name` and `effective`, and enter the amounts
   from T4127 Chapter 8.
2. Run `python3 scripts/gen_amounts.py`. It writes the edition's
   `Amounts.lean`.
3. Copy `Verified.lean` from another edition and change the names. Add the
   edition to `editions` in `TaxLean/Editions.lean`, and its files to
   `TaxLean.lean`.
4. Run `lake build`. If an amount breaks a property, the build fails and
   names the property. This catches most typing errors in a rate table,
   because each `K` must agree with the rates and thresholds.
5. Record PDOC results for it, with year-to-date amounts and for every
   province (see `scripts/README.md`). Then run
   `python3 scripts/gen_pdoc_tests.py` and build again. A failure here means
   the rules, not only the amounts, changed.
6. Raise the second number of `specVersion` in `Oracle.lean`, run `lake build oracle`, and then
   `python3 scripts/export_vectors.py`.
7. Add the document to `docs/sources.md`.

## When a calculator disagrees

The published text is the default. If a new PDOC or WebRAS result does not match:

1. Read the text again. If the rule is wrong, correct the rule.
2. If the calculator departs from the text, add a switch to `Quirks`, off by default, and to
   `Quirks.pdoc` or `Quirks.webras`. Put the calculator's behaviour behind it.
3. Add the name to `departure` in `Oracle.lean`, to `PDOC` or `WEBRAS` in
   `scripts/export_vectors.py`, and to `docs/disagreements.md`. The export stops if
   the page does not have it.

## Versions

`specVersion` in `Oracle.lean` is the version of the test vectors, the amounts and the fields.
Raise one number when they change:

* the first, when a library must change its code to read them or to give the same results
* the second, for a new edition, field or kind of case
* the third, for anything else

Run the exporter, commit, and tag the commit with the same version, such as `v1.0.0`.

## Add a province rule

All twelve provinces and territories that T4127 covers are in `Province`.
When one gets a new surtax, premium, reduction or credit:

1. Add a case to `ProvRule` in `TaxLean/Params.lean`, and to the matching
   function in `TaxLean/Rules/Provinces.lean`.
2. Add the rule's `kind` to `scripts/gen_amounts.py` and to `ruleJson` in
   `Oracle.lean`.
3. Set the rule in the edition's `amounts/` file, regenerate, and build.

## What each check covers

1. **For every edition, proved once.** Contributions never pass the annual
   maximum over any sequence of pay cheques. Tax is never negative, in every
   province, on regular pay or on a bonus. These proofs use no yearly amount, so they
   hold for editions that do not exist yet. See `TaxLean/Rules/`.
2. **For each edition, proved again by one shared tactic.** The published
   `R × A − K` formula stays within 50 cents of the statutory tax. Each
   published constant is the exact one rounded to the dollar. The published
   maximums match the ceilings and rates. These hold for the federal table
   and for each province's table. See `TaxLean/Verified.lean`. Quebec drops
   the cents of its constants, so its formula is up to a dollar above the
   statutory tax and never below it. See `TaxLean/Editions/QuebecTax.lean`.
3. **Findings about one edition's amounts.** For example, the largest drop
   in computed tax when income rises. See `TaxLean/Editions/*/Findings.lean`.
4. **Agreement with CRA's online calculator (PDOC).** 3,868 recorded PDOC
   results are replayed to the cent against the rules with PDOC's departures
   (`Edition.asPdoc`). See `pdoc/` and `TaxLean/Editions/*/Pdoc.lean`.
5. **Agreement with Revenu Québec's worked examples.** The regular-pay and
   retroactive-pay examples in the 2024 to 2027 guides are replayed to the
   cent. See `TaxLean/Editions/QuebecTax.lean`.
6. **Agreement with Revenu Québec's calculator (WebRAS).** 89 results entered
   by hand, for 2026 and 2027, are replayed to the cent with WebRAS's departures
   (`Edition.asWebras`). They
   cover regular pay, bonuses, pay that varies, extra credits and deductions, benefits,
   exemptions, pensions, commissions with expenses, and moves to Quebec. See `webras/` and
   `TaxLean/Editions/QuebecWebras.lean`.
7. **Employer amounts.** Employer CPP and EI are checked against PDOC's
   remittance summary. Employer QPIP is checked against 11 WebRAS results, and the
   health services fund rate against 22. See `TaxLean/Rules/Employer.lean`.
