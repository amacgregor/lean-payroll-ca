# Scripts

Run these from the project folder. For those marked *oracle*, run `lake build oracle` first.

| To | Run |
|---|---|
| Change an edition's amounts | Edit `amounts/<yyyy-mm>.json`, then `check_amounts.py` and `gen_amounts.py` |
| Read the amounts in T4127 and TP-1015.F | [`parse_sources.py`](#parse_sourcespy), which writes `printed/` |
| Check `amounts/` against the documents | `check_amounts.py`. It reads `printed/`, so it doesn't need the documents |
| Add PDOC results | [`pdoc_run.mjs`](#pdoc_runmjs), then `gen_pdoc_tests.py` |
| Check that the build compares each edition with PDOC | `check_pdoc.py` |
| Add WebRAS results | [Enter cases by hand](#webras-cases), then `gen_webras_tests.py` |
| Change a take-home proof in `Slow.lean` | `gen_slow_periods.py`, which writes the proofs for the other pay periods |
| Run British Columbia's employer health tax calculator | [`bc_eht_run.mjs`](#bc_eht_runmjs) |
| Update `vectors/` | `export_vectors.py` (oracle) |
| Test the oracle | `test_oracle.py` (oracle) |
| Check `vectors/` against `schema/` | `uv run --no-project --with jsonschema python scripts/check_schemas.py` (oracle) |
| Print or check the readiness scorecard | `readiness.py` (`--check`, `--gate`, `--all-open`, `--json`, `--root`). `--check` also makes each claim cite `TaxLean/Claims.lean`, and compares the counts in the docs with `vectors/` |
| Find theorems that leave an argument at its default | `lake env lean scripts/lint_defaults.lean` |
| Write random PDOC cases | `gen_cases.py`, or `gen_quebec_cases.py` for Quebec |
| Save a page as text | [`fetch_text.mjs`](#fetch_textmjs) |

The `.py` files without a command above run as `python3 scripts/<name>`. `pdoc_cases.py` and `webras_cases.py` only
hold code that the others share.

`export_vectors.py` stops if the oracle, with a calculator's switches on, doesn't give that calculator's recorded
results. It leaves `errors.jsonl` and the `*-errors.jsonl` files in `vectors/` alone. Add a line there by hand for each new kind of bad request, and
`test_oracle.py` will check it.

## `parse_sources.py`

Finds each amount in the documents by its table, row and column, or by the words of its formula. It writes the amount as
printed, with the place, to `printed/`. Run it after you add or replace a document:

1. Save the document in `spec/`: T4127 with [`fetch_text.mjs`](#fetch_textmjs), and TP-1015.F by hand as a PDF.
2. Put its checksum in [`docs/sources.md`](../docs/sources.md). The script stops if the file has another one.
3. Run `python3 scripts/parse_sources.py`. The PDF files need `pdftotext`, from poppler.

It fails if a table or a formula isn't there, or has a form that it doesn't know, and names the document and the table.
Change the script then, and not `printed/`. It also fails if a document isn't the English T4127 or TP-1015.F-V of the
edition in its file name, such as the French guide TP-1015.F.

## `pdoc_run.mjs`

Runs cases through CRA's calculator in a headless browser:

```sh
python3 scripts/gen_cases.py 2027 BC 60 11 > scripts/cases.json   # year, province, number of cases, seed
cd scripts && npm ci
node pdoc_run.mjs cases.json out.json 2000 2027
```

The last two arguments are the pause between cases in milliseconds, and the pay date. A year alone means
January 15. For July, give a full date such as `2026-07-15`.

`cases.json` is a list of inputs in cents: `P`, `I`, and optionally `province` (`"ON"` by default), `F`, `U1`, `TC`,
`TCP`, `PIYTD`, `D`, `D2`, `IEYTD` and `D1`.

To test the rules against the results, save `out.json` in `pdoc/<yyyy-mm>/`, under a name that doesn't start
with `vectors`, and run:

```sh
python3 scripts/gen_pdoc_tests.py && lake build
```

For Quebec, write the cases with `gen_quebec_cases.py`:

```sh
python3 scripts/gen_quebec_cases.py 2027-01 60 32 15 21 > scripts/cases.json
```

## `bc_eht_run.mjs`

Runs cases through British Columbia's employer health tax calculator in a headless browser:

```sh
cd scripts && node bc_eht_run.mjs cases.json ../bc-eht/2027-06-30.json
```

A case has the fields of an `oracle payroll-tax` request, without `year` and `province`. `export_vectors.py` takes the
year from the file name and stops if a result doesn't match the rules.

## WebRAS cases

Revenu Québec doesn't allow automated access, so never script WebRAS. These scripts write a CSV file with the inputs and
the results that the rules give. Type each case into WebRAS and fill in its `WebRAS` columns. They need the oracle, and won't replace a file that
has results in it.

| Script | Writes in `webras/` | Cases |
|---|---|---|
| `gen_webras_cases.py 2027-01` | `cases-2027-01.csv` | 20 for one edition |
| `gen_webras_more.py` | `more-1.csv` | 26 for 2024 and 2025, later bonuses, extra credits and deductions, pay that varies |
| `gen_webras_employer.py` | `cases-2027-01-employer.csv` | 9 for employer QPIP and the health services fund |
| `gen_webras_gaps.py` | `gaps-1.csv` | 12 for benefits, reserve income, exemptions, pensions, commissions with expenses, moves to Quebec, and the primary sector's fund rate |
| `gen_webras_gaps2.py` | `gaps-2.csv`, `lump-alone-1.csv` | 4 for retroactive increases and the health services fund exemption, and 2 for a bonus with no regular pay, which the tests don't read yet |

Then run `gen_webras_tests.py`, which writes `TaxLean/Editions/QuebecWebras.lean`. It stops if a row contradicts itself.
If a row has earlier bonuses, fill in the QPP and QPP2 that WebRAS gave on them, in the two `WebRAS: earlier …` columns.

The `rules` columns are out of date in three places, because we wrote them before we knew how WebRAS works: all of
`cases-2027-01-fund-rate.csv`, case 6 of the employer file, and cases 10 and 11 of `gaps-1.csv`.

## `fetch_text.mjs`

Saves the main text of a web page. Use it to keep a copy of a T4127 edition. [Sources](../docs/sources.md) has the links.

```sh
cd scripts && node fetch_text.mjs <url> ../spec/t4127-2026-07.txt
```

Add `links` as a third argument to save the page's links instead of its text. CRA lists earlier editions under "Previous-year T4127
Payroll Deductions Formulas".
