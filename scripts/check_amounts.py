"""Check every amount in amounts/ against the documents that print it.

    python3 scripts/check_amounts.py

It compares amounts/<yyyy-mm>.json with printed/, which scripts/parse_sources.py
writes from the documents, so it runs without them. A July edition of T4127
prints only what changed, so the rest must match that year's January edition.

It fails if an amount differs from any place that prints it, if no document
prints it, or if a document prints one that the edition doesn't have.
"""
import json, pathlib, re, sys
from fractions import Fraction

root = pathlib.Path(__file__).resolve().parent.parent

# These aren't amounts: names, switches, and which rule a province has. `calculatorPE` copies PDOC, not T4127.
NOT_AMOUNTS = re.compile(r"name|effective|source|creditFloor|calculator\..*|calculatorPE\..*|.*\.kind|"
                         r"quebec\.tax\.(source|workersByPeriod)")

# Amounts that a document prints and an edition leaves out on purpose.
LEFT_OUT = {
    "2025-07": {"provinces.NS.claim": "Chapter 5 gives $11,744 to everyone. The formula is optional, for employers "
                                      "who used the one from January, and isn't modelled"},
}

# Amounts that are in the Lean rules, because every edition so far has the same ones. If one changes here, the rule
# needs an amount for each edition. They are LCF and LCP in TaxLean/Rules/Extras.lean, and V1 and V2 in
# TaxLean/Rules/Provinces.lean.
IN_RULES = {"rules": {
    "fund": {"Federal": {"rate": "0.15", "max": 750}, "MB": {"rate": "0.15", "max": 1800},
             "NB": {"rate": "0.20", "max": 2000}, "NS": {"rate": "0.20", "max": 2000},
             "SK": {"rate": "0.175", "max": 875}},
    "surtax1": "0.20", "surtax2": "0.36",
    "healthPremium": {"A": [20000, 36000, 48000, 72000, 200000], "rate": ["0.06", "0.06", "0.25", "0.25", "0.25"],
                      "max": [300, 450, 600, 750, 900]}}}

def number(x):
    """A number as printed: 58,523 or 3.56% or 0.04/0.06."""
    x = str(x).replace(",", "").replace("$", "")
    if x.endswith("%"):
        return Fraction(x[:-1]) / 100
    top, _, bottom = x.partition("/")
    return Fraction(top) / Fraction(bottom or 1)

def value(x):
    return [number(i) for i in x] if isinstance(x, list) else number(x)

def leaves(x, path=""):
    if not isinstance(x, dict):
        return {path: x}
    x = dict(x)
    if "rateNum" in x:
        x["rate"] = f"{x.pop('rateNum')}/{x.pop('rateDen')}"
    return {k: v for key, item in x.items() for k, v in leaves(item, f"{path}.{key}".lstrip(".")).items()}

def check(edition, amounts, printed):
    """The problems of one edition, and how many amounts and places it compared. `printed` is by document."""
    year, month = edition.split("-")
    quebec = re.search(r"TP-1015\.F-V \((.+)\)", amounts["quebec"]["tax"]["source"])[1]
    places = dict(printed[f"t4127-{edition}"]["amounts"])
    if month != "01":
        places = printed[f"t4127-{year}-01"]["amounts"] | places
    for path, found in printed[f"tp-1015.f-{quebec}"]["amounts"].items():
        places[path] = places.get(path, []) + found
    problems, compared = [], 0
    for left_out in LEFT_OUT.get(edition, {}):
        gone = [p for p in places if p.startswith(left_out)]
        if not gone:
            problems.append(f"{left_out}: no document prints it now, so take it out of LEFT_OUT")
        for p in gone:
            del places[p]
    ours = {p: x for p, x in leaves(amounts | IN_RULES).items() if not NOT_AMOUNTS.fullmatch(p)}
    for path, x in ours.items():
        if path not in places:
            problems.append(f"{path}: {x}, and no document prints it")
        for place in places.get(path, []):
            compared += 1
            if value(x) != value(place["printed"]):
                problems.append(f"{path}: {x}, but {place['at']} prints {place['printed']}")
    for path in places.keys() - ours.keys():
        at = places[path][0]
        problems.append(f"{path}: not in the edition, but {at['at']} prints {at['printed']}")
    return sorted(problems), len(ours), compared

def main():
    printed = {path.stem: json.loads(path.read_text()) for path in (root / "printed").glob("*.json")}
    checksums = (root / "docs/sources.md").read_text()
    failed = False
    for name, document in sorted(printed.items()):
        if f"{document['sha256']}  {document['document']}" not in checksums:
            print(f"printed/{name}.json: from another copy than docs/sources.md has. Run scripts/parse_sources.py")
            failed = True
    for path in sorted((root / "amounts").glob("*.json")):
        try:
            problems, amounts, places = check(path.stem, json.loads(path.read_text()), printed)
        except KeyError as missing:
            problems = [f"{missing} isn't in printed/. Save the document and run scripts/parse_sources.py"]
        if problems:
            failed = True
            print(f"{path.name}:", *problems, sep="\n  ")
        else:
            print(f"{path.name}: {amounts} amounts match the documents, in {places} places")
    sys.exit(failed)

if __name__ == "__main__":
    main()
