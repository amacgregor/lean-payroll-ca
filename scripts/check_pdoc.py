"""Check that the build compares every edition with recorded PDOC results.

    python3 scripts/check_pdoc.py

An edition is a file amounts/<yyyy-mm>.json, and `editions` in TaxLean/Editions.lean must list it. Among its results
in pdoc/<yyyy-mm>/ that scripts/gen_pdoc_tests.py turns into proofs, there must be:

* at least one for each province and territory that PDOC serves, and
* at least one with year-to-date amounts.

TaxLean.lean must also import the edition's Pdoc.lean, or `lake build TaxLean` doesn't compare them.

PDOC leaves out Quebec income tax, so this doesn't check it. WebRAS checks it with cases that a person enters by hand,
for 2026 and 2027 only.
"""
import json, pathlib, re, sys
import pdoc_cases

root = pathlib.Path(__file__).resolve().parent.parent
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
PLACES = ("AB", "BC", "MB", "NB", "NL", "NS", "NT", "NU", "ON", "PE", "QC", "SK", "YT")
YEAR_TO_DATE = ("PIYTD", "D", "D_", "D2", "DT", "D2T", "IEYTD", "D1", "F5BYTD")

# What an edition leaves out on purpose: a place, or "year-to-date", with the reason. For example:
#   "2027-07": {"NU": "PDOC refused every case for Nunavut until ..."}
EXEMPT = {}

def year_to_date(v):
    return any(float(str(v.get(k) or 0)) != 0 for k in YEAR_TO_DATE)

def check(edition, name, listed, imports):
    """The problems of one edition, and what it has."""
    year, month = edition.split("-")
    module = f"TaxLean.Editions.{MONTHS[int(month) - 1]}{year}.Pdoc"
    results = [v for f in sorted((root / "pdoc" / edition).glob("*.json")) for v in json.loads(f.read_text())
               if pdoc_cases.compared(v)]
    places = {v.get("province", "ON") for v in results}
    found = {p for p in PLACES if p in places} | ({"year-to-date"} if any(map(year_to_date, results)) else set())
    exempt = EXEMPT.get(edition, {})
    problems = []
    if name not in listed:
        problems.append(f"{name} isn't in `editions` in TaxLean/Editions.lean, so the rules don't serve it")
    if not results:
        problems.append(f"no PDOC results in pdoc/{edition}/ that the build compares")
    else:
        if missing := [p for p in PLACES if p not in found and p not in exempt]:
            problems.append(f"no PDOC results that the build compares for {', '.join(missing)}")
        if "year-to-date" not in found and "year-to-date" not in exempt:
            problems.append("no PDOC result with year-to-date amounts that the build compares")
        if module not in imports:
            problems.append(f"TaxLean.lean doesn't import {module}, so the build doesn't compare its results")
    problems += [f"{x}: it has results now, so take it out of EXEMPT" for x in exempt if x in found]
    with_ytd = sum(map(year_to_date, results))
    return problems, f"{len(results)} results in {len(found - {'year-to-date'})} places, {with_ytd} with year-to-date amounts"

def main():
    listed = re.search(r"def editions : List Edition := \[(.*?)\]", (root / "TaxLean/Editions.lean").read_text(), re.S)[1]
    listed = {x.strip() for x in listed.split(",")}
    imports = set(re.findall(r"^import (\S+)", (root / "TaxLean.lean").read_text(), re.M))
    editions = {path.stem: json.loads(path.read_text())["name"] for path in sorted((root / "amounts").glob("*.json"))}
    failed = False
    for edition in EXEMPT.keys() - editions.keys():
        failed = True
        print(f"EXEMPT has {edition}, which has no file in amounts/")
    for edition, name in editions.items():
        problems, has = check(edition, name, listed, imports)
        if problems:
            failed = True
            print(f"{edition} ({name}):", *problems, sep="\n  ")
            if any("PDOC results" in x for x in problems):
                print("  Record them with scripts/pdoc_run.mjs: docs/maintaining.md, \"Add an edition\", step 6")
        else:
            print(f"{edition}: {has}")
    sys.exit(failed)

if __name__ == "__main__":
    main()
