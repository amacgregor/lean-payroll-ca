# Maintaining the rules

## Files

| Path | Contents |
|---|---|
| `TaxLean/Params.lean` | The `Edition` record, with every amount that changes between editions, and `Quirks`, the switches that copy the calculators |
| `TaxLean/Payroll.lean` | The request, the result, the defaults, and what is refused. Start here |
| `TaxLean/Rules/Deduction.lean` | Regular pay. One definition per T4127 factor, named with CRA's symbol |
| `TaxLean/Rules/Bonus.lean` | A pay with a bonus |
| `TaxLean/Rules/Retro.lean` | A pay with a retroactive increase |
| `TaxLean/Rules/Commission.lean` | A commission payment (Form TD1X) |
| `TaxLean/Rules/Extras.lean` | Deductions and credits from Form TD1 or a tax services office: `HD`, `F1`, `K3`, `K3P`, `LCF`, `LCP`, and Ontario dependants |
| `TaxLean/Rules/Cumulative.lean` | Pay that varies (T4127 Option 2) |
| `TaxLean/Rules/Transfer.lean` | Moves between Quebec and another province |
| `TaxLean/Rules/Exempt.lean` | Employees exempt from CPP, EI or QPIP, and pension income |
| `TaxLean/Rules/Employer.lean` | What the employer pays: EI, QPIP and Quebec's health services fund |
| `TaxLean/Rules/Territorial.lean` | The payroll tax that employees pay in the Northwest Territories and Nunavut |
| `TaxLean/Rules/WorkersComp.lean` | Workers' compensation premiums, with each province's maximum by year |
| `TaxLean/PayrollTax.lean` | Yearly payroll taxes on employers in Ontario, British Columbia, Manitoba, and Newfoundland and Labrador, with their amounts |
| `TaxLean/Pier.lean` | CRA's yearly review of the CPP and EI on T4 slips |
| `TaxLean/Pension.lean` | The pension adjustment, with the defined benefit limit by year |
| `TaxLean/T4.lean` | T4 slips from a year of pays, and the T4 Summary |
| `TaxLean/SelfEmployed.lean` | Employment codes in box 29, with the rules for fishers, barbers and taxi drivers |
| `TaxLean/Clergy.lean` | The clergy residence deduction |
| `TaxLean/Pspa.lean` | Past service pension adjustments |
| `TaxLean/RL1.lean` | Quebec's RL-1 slip, and the employer's RL-1 summary |
| `TaxLean/Rules/Quebec.lean` | Federal tax, QPP and EI for an employee in Quebec |
| `TaxLean/Rules/QuebecTax.lean` | Quebec income tax and the QPIP premium, with TP-1015.F's symbols |
| `TaxLean/Rules/Annual.lean` | Annual tax as a function of its inputs, shared by the three calculations |
| `TaxLean/Rules/Claims.lean` | Basic personal amounts that fall as income rises, for employees with no TD1 |
| `TaxLean/Rules/Provinces.lean` | What each province adds: `V1`, `V2`, `S`, `K4P`, `K5P` |
| `TaxLean/Verified.lean` | The properties each edition must satisfy, and the tactic that proves them |
| `TaxLean/Editions.lean` | The editions on file, and which one applies on a pay date |
| `amounts/<yyyy-mm>.json` | Each edition's amounts as T4127 prints them: dollars and decimal rates |
| `printed/` | The same amounts as T4127 and TP-1015.F print them, with the place of each one. `scripts/parse_sources.py` reads them in the documents |
| `TaxLean/Editions/Jan2027/` | `Amounts` (generated), `Verified`, `Findings`, `Pdoc` (generated), `Slow`, and `SlowWeekly`, `SlowSemiMonthly` and `SlowMonthly` (generated) |
| `Oracle.lean` | The command-line program. Reads requests and writes results as JSON |
| `vectors/` | Test cases and amounts as JSON, for other languages |
| `pdoc/<yyyy-mm>/` | Recorded PDOC results. [Where they came from](../pdoc/README.md) |
| `bc-eht/` | Results from British Columbia's employer health tax calculator. The file name is the date of the run |
| `webras/` | Cases entered by hand in Revenu Québec's calculator, and its results. The `rules` columns are from the guide's rounding, before WebRAS's was known |
| `scripts/` | The PDOC runner and the generators. [How to run them](../scripts/README.md) |
| `schema/` | JSON Schemas for a request, a result and the amounts |
| `docs/sources.md` | Links for every guide and Act, and checksums for the guides |
| `docs/readiness.json` | Machine-checked readiness scorecard (evidence declarations and `counts` verified by `scripts/readiness.py --check`) |
| `.github/workflows/ci.yml` | The checks that run on every push and pull request |

## Add an edition

1. Save the document in `spec/`, add it to `docs/sources.md` with its checksum, and run
   [`parse_sources.py`](../scripts/README.md#parse_sourcespy).
2. Copy `amounts/2027-01.json` to a new file, for example
   `amounts/2027-07.json`. Set `name` and `effective`, and enter the amounts
   from T4127 Chapter 8. Don't copy them from `printed/`, or the check in step 3 compares the script with itself.
3. Run `python3 scripts/check_amounts.py`, and then `python3 scripts/gen_amounts.py`. The second writes the edition's
   `Amounts.lean`.
4. Copy `Verified.lean` from another edition and change the names. Then add the edition to each file that has
   something for every edition:
   * `TaxLean/Editions.lean`: import its `Amounts`, and add it to `editions`
   * `TaxLean.lean`: import its `Verified`
   * `TaxLean/Editions/QuebecTax.lean`: add `table_<name>`
   * `TaxLean/Editions/Quebec.lean` and `TaxLean/Editions/Employer.lean`: add `verified_<name>`
   * `TaxLean/Claims.lean`: import its `Verified`, and add a case to `editions_verified`

   The build fails if one of these leaves the edition out. The import in `TaxLean.lean` is the exception, but
   `TaxLean/Claims.lean` imports the same file, so the build still checks it. The other proofs for every edition, such
   as those in `TaxLean/Editions/Transfer.lean`, use `editions`, so they cover the new edition with no change.
5. Run `lake build`. Each `K` must agree with the rates and thresholds.
6. [Record PDOC results](../scripts/README.md#pdoc_runmjs) for every province and territory, some with year-to-date
   amounts. Run `python3 scripts/gen_pdoc_tests.py`, import the edition's `Pdoc` in `TaxLean.lean`, and build again. If
   this fails, a rule has changed and not only an amount. `scripts/check_pdoc.py` fails until the build compares the
   edition with these results.
7. Raise the second number of `specVersion` in `Oracle.lean`, run `lake build oracle`, and then
   `python3 scripts/export_vectors.py`. The exporter rewrites most files in `vectors/`, and moves the WebRAS cases
   whose pay date is in the new edition to it.

   Then make the counts in `docs/readiness.json` the same as `vectors/summary.json`. The new edition adds cases to
   files such as `t4127-only.jsonl` and `quebec-rules.jsonl`, and `readiness.py --check` fails until the counts agree.
   Also add the edition's `<yyyy-mm>.jsonl` to the PDOC counts in the items `ded-diff-pdoc-webras` and
   `ded-diff-pdoc-23`. The check doesn't fail if you leave it out.

   The check also compares the counts that `README.md`, `docs/maintaining.md` and `docs/disagreements.md` give with
   `vectors/`, and names each one that differs.

For a new calendar year, also add the year to `years` in `TaxLean/PayrollTax.lean`. Check each province's page for new
thresholds first. Ontario adjusts its exemption for inflation in 2029. Add
the year to `maximum` in `TaxLean/Rules/WorkersComp.lean`, and check whether Quebec extended the health services fund
exemption (`reliefYears` in `TaxLean/Rules/Employer.lean`). Add the limit to `benefitLimit` in `TaxLean/Pension.lean`, and
read CRA's T4 page for new codes. For Quebec, read the guides RL-1.G-V and RLZ-1.S.G-V, and add the year to `summaryYears` and
`labourMax` in `TaxLean/RL1.lean` if the rates for labour standards (0.06%) and training (1%) are the same.

## When a calculator disagrees

1. Read the text again. If the rule is wrong, correct it and stop here.
2. If the calculator departs from the text, add a switch to `Quirks`, off by default, and to
   `Quirks.pdoc` or `Quirks.webras`. Put the calculator's behaviour behind the switch.
3. Add the name to `departure` in `Oracle.lean`, to `PDOC` or `WEBRAS` in
   `scripts/export_vectors.py`, and to `docs/disagreements.md`. The export stops if
   that page doesn't mention it.
4. If it looks like a calculator error, add it to `docs/calculator-errors.md`.

## Versions

`specVersion` in `Oracle.lean` covers the test cases, the amounts and the fields. Raise:

* the first, when a library must change its code to read them or to give the same results
* the second, for a new edition, field or kind of case
* the third, for anything else

Run the exporter, commit, and tag the commit with the same version, such as `v1.0.0`.

Then publish a release on GitHub for the tag. Say in its notes what is new for a library: fields, kinds of case, and
any result that changed.

Every release also says what is waiting on a publisher. Sometimes a government has not published a rule yet, such as
a July edition of T4127 or the next year's RL-1 summary guide. Sometimes a guide is silent, and the rules refuse the
case until the agency says. Give the notes a section named "Waiting on a publisher", and list each of these in it:

* what is missing, and who publishes it
* what the rules do until then, such as use the January amounts or refuse the request
* when it is expected, if anyone has said

Take the list from the `deferred` items in [`readiness.json`](readiness.json) that wait on a publisher. Write "Nothing"
if the list is empty, so that a reader knows it was checked.

```sh
git tag -a v1.0.0 -m "Version 1.0.0"
git push origin main v1.0.0
gh release create v1.0.0 --verify-tag --title "Version 1.0.0" --notes-file notes.md
```

## Add a province rule

When a province gets a new surtax, premium, reduction or credit:

1. Add a case to `ProvRule` in `TaxLean/Params.lean`, and to the matching
   function in `TaxLean/Rules/Provinces.lean`.
2. Add the rule's `kind` to `scripts/gen_amounts.py` and to `ruleJson` in
   `Oracle.lean`.
3. Set the rule in the edition's `amounts/` file, regenerate, and build.

## What the build checks

**Amounts** (`scripts/check_amounts.py`, in CI and not in `lake build`). Every amount in `amounts/` is the one that T4127 or
TP-1015.F prints, in every place that prints it. A July edition is compared with its own document, and with January's for
what July doesn't print. The check fails if a document prints an amount that the edition doesn't have. It also covers the
amounts that are in the rules because they never changed: the rates and limits of the labour-sponsored fund credits, and Ontario's
surtax rates and health premium. For those it compares the documents with a copy in the script, and not with the Lean rules.

`quebec.tax.source` names the version of TP-1015.F-V, such as `TP-1015.F-V (2027-01)`. It must be the latest version
in `printed/` of the edition's year that isn't later than the edition. If an edition uses another version on purpose,
`OTHER_GUIDE` in the script has it, with the reason.

The documents aren't in the repository, so CI trusts `printed/`. The check fails if a file in `printed/` isn't for the
document of its name, if its checksum isn't the one that `docs/sources.md` gives for that document, or if it has no
amounts. It can't find a file written by hand with a checksum that is also in `docs/sources.md`. Only someone who has
the documents can rebuild `printed/`: save them in `spec/` and run `parse_sources.py`. When a change adds or replaces a
checksum in `docs/sources.md`, check it against the document.

It doesn't check which rule a province has, the settings for the calculators, or the amounts from other documents, such as
those in `TaxLean/PayrollTax.lean`.

**PDOC results for each edition** (`scripts/check_pdoc.py`, in CI and not in `lake build`). Each edition in `amounts/` is
in `editions`, and the build compares it with PDOC results: at least one for each province and territory, and at least
one with year-to-date amounts. `TaxLean.lean` must import the edition's `Pdoc.lean`. If an edition leaves something out on
purpose, `EXEMPT` in the script has it, with the reason.

PDOC leaves out Quebec income tax, so this check doesn't cover it. WebRAS checks Quebec income tax, with cases that a person
enters by hand, for 2026 and 2027 only.

**Proofs for any amounts** (`TaxLean/Payroll.lean`, `TaxLean/Rules/`). For every request that `calculate` accepts,
income tax is never negative, and CPP, CPP2, EI and QPIP keep the year within the maximum. Over a year of pays of any
kind, each counting the ones before it, the contributions never pass the maximum (`Payroll.C_year` and the others). For an
employee who moved to or from Quebec during the year, EI stays within the rate on what was left of the insurable
ceiling, plus a cent of rounding a pay (`Transfer.ei_year_moved`). These proofs also hold for future editions.

**Claims** (`TaxLean/Claims.lean`). Each claim that the README or `docs/readiness.json` makes is a theorem there, whose
statement is the claim. `scripts/readiness.py --check` fails if a README check or a finished proofs item cites none. A
claim about what the library returns is stated on `calculate`. A claim proved only on the per-pay rules says so.

**Default arguments** (`scripts/lint_defaults.lean`). A theorem about `f x` covers only the default of each argument of
`f` that it leaves out. If `f` gains a parameter with a default, the old theorem still builds and covers less. The lint
fails on any statement that leaves an argument at its default, unless the statement is in its list with the reason.

**Proofs for each edition** (`TaxLean/Verified.lean`), for the federal table and every province's:

* The published `R × A − K` formula is within 50 cents of the statutory tax. The code rounds `R × A` to the cent,
  which adds up to half a cent (`Table.rateTax_close`).
* Each published constant is the exact one rounded to the dollar.
* Income exactly at a threshold is in the higher bracket of T4127's tables, and in the lower bracket of Quebec's
  (`Claims.threshold_brackets`). `Boundary` in `TaxLean/Params.lean` has the rule of each table, and
  [sources.md](sources.md#income-exactly-at-a-threshold) has the text. `vectors/brackets.jsonl` has the cases.
* The published maximums match the ceilings and rates.

Quebec drops the cents of its constants, so its formula is up to a dollar above the statutory tax and never below
(`TaxLean/Editions/QuebecTax.lean`). With the rounding to the cent, it can be half a cent below.

`Claims.editions_verified` makes every edition in `editions` have these proofs, and Quebec's and the employer's
(`TaxLean/Editions/Quebec.lean` and `TaxLean/Editions/Employer.lean`), so a new edition can't leave one out. Every other
proof for all editions uses `editions` too. CI fails if a Lean file lists editions by name. `TaxLean/Editions/*/Findings.lean` has results about single editions, such as the
largest drop in tax when income rises.

**Proofs for payroll taxes on employers** (`TaxLean/PayrollTax.lean`). For one employer alone over a full year, in British
Columbia, Manitoba, and Newfoundland and Labrador a larger payroll never has a smaller tax. An associated employer's tax
depends on the group's payroll and its share of the exemption, so it can drop when the group's payroll passes the end
of the band. Ontario's tax rises by $19,500 when payroll passes $5 million.

**Proof for workers' compensation** (`TaxLean/Rules/WorkersComp.lean`). However the year's pay is split, the assessable
earnings are the total pay or the maximum, whichever is less.

**Proofs for T4 slips** (`TaxLean/T4.lean`). For each amount of a pay, the slips of all the provinces add up to the pays
(`T4.groups_total`). The maximums change nothing but the two kinds of earnings. Boxes 24 and 26 on all the
slips are the year's earnings or the maximum, whichever is less. The shares of a pension adjustment add up to it
(`TaxLean/Pension.lean`). Box G of an RL-1 slip is never over its maximum, and training expenditures are used once
(`TaxLean/RL1.lean`).

**Proofs for CRA's yearly check** (`TaxLean/Pier.lean`). If CPP, CPP2 and EI were right on every pay, the check finds
each short by at most half a cent a pay, and half a cent. For CPP, there are no more pays than the year's pay periods.
The proofs are for an employee with no QPP or QPP2 in the year and, for EI, one who didn't move to or from Quebec. They
are proved on the rules for regular pay (`Claims.year_end_short`).

**Recorded results**, matched to the cent:

| Source | Results | Covers | File |
|---|---:|---|---|
| PDOC | 3,868 | Every edition and province, with PDOC's switches on. Includes employer CPP and EI | `TaxLean/Editions/*/Pdoc.lean` |
| WebRAS | 93 | Quebec in 2026 and 2027, with WebRAS's switches on. Includes 11 for employer QPIP and 24 for the health services fund | `TaxLean/Editions/QuebecWebras.lean` |
| British Columbia | 35 | Its employer health tax, for employers, charities and associated employers | Checked by `scripts/export_vectors.py` |
| TP-1015.F | | Its examples of regular and retroactive pay, 2024 to 2027 | `TaxLean/Editions/QuebecTax.lean` |
