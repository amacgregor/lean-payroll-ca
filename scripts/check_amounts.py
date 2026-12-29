"""Check every amount in amounts/ against the documents that print it.

    python3 scripts/check_amounts.py

It compares amounts/<yyyy-mm>.json with printed/, which scripts/parse_sources.py
writes from the documents, so it runs without them. Each file in printed/ must
be for the document of its name, with the checksum that docs/sources.md gives
for that document, and have amounts. It can't tell if a file was written by
hand with a checksum that is also in docs/sources.md: only someone with the
documents can check that, by running parse_sources.py. A July edition of T4127
prints only what changed, so the rest must match that year's January edition.

It fails if an amount differs from any place that prints it, if no document
prints it, or if a document prints one that the edition doesn't have.

quebec.tax.source names the version of TP-1015.F-V, such as
"Revenu Québec TP-1015.F-V (2027-01)". It must be the latest one in printed/
of the edition's year that isn't later than the edition, unless OTHER_GUIDE
names the edition.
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

# Editions that use another version of TP-1015.F-V than the one for their year, with the reason. For example:
#   "2028-01": ("2027-07", "Revenu Québec published no version for 2028 before January 1")
OTHER_GUIDE = {}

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

def quebec_guide(edition, amounts, printed):
    """The version of TP-1015.F-V that the edition names, or None, and the problems with it."""
    source = amounts.get("quebec", {}).get("tax", {}).get("source")
    named = re.search(r"TP-1015\.F-V \((\d{4}-\d\d)\)", source if isinstance(source, str) else "")
    if not named:
        return None, [f'quebec.tax.source: {json.dumps(source, ensure_ascii=False)}, but it must name the guide as '
                      f'"TP-1015.F-V (yyyy-mm)", such as "Revenu Québec TP-1015.F-V ({edition[:4]}-01)"']
    named = named[1]
    guides = [stem.removeprefix("tp-1015.f-") for stem in printed if stem.startswith("tp-1015.f-")]
    own = max((g for g in guides if g[:4] == edition[:4] and g <= edition), default=None)
    if edition in OTHER_GUIDE:
        other, reason = OTHER_GUIDE[edition]
        if other == own:
            return named, [f"OTHER_GUIDE: TP-1015.F-V ({own}) is the guide for {edition} now, so take it out"]
        if named != other:
            return named, [f"quebec.tax.source names TP-1015.F-V ({named}), but OTHER_GUIDE gives ({other}): {reason}"]
        return named, []
    if own is None:
        return named, [f"printed/ has no TP-1015.F-V for {edition[:4]}. Save the guide and run scripts/parse_sources.py, "
                       f"or add the edition to OTHER_GUIDE with the reason"]
    if named != own:
        return named, [f"quebec.tax.source names TP-1015.F-V ({named}), but the guide for {edition} is TP-1015.F-V ({own})"]
    return named, []

def check(edition, amounts, printed):
    """The problems of one edition, and how many amounts and places it compared. `printed` is by document."""
    year, month = edition.split("-")
    quebec, problems = quebec_guide(edition, amounts, printed)
    if problems:
        return problems, 0, 0
    places = dict(printed[f"t4127-{edition}"]["amounts"])
    if month != "01":
        places = printed[f"t4127-{year}-01"]["amounts"] | places
    for path, found in printed[f"tp-1015.f-{quebec}"]["amounts"].items():
        places[path] = places.get(path, []) + found
    compared = 0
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

def printed_name(document):
    """The file in printed/ for a document, as parse_sources.py names it: t4127-2027.txt is t4127-2027-01."""
    guide, year, month = re.fullmatch(r"(.+)-(\d{4})(-\d\d)?\.\w+", document).groups()
    return f"{guide}-{year}{month or '-01'}"

def checksums():
    """The checksum of each T4127 and TP-1015.F-V document in docs/sources.md, and the problems."""
    found, problems = {}, []
    lines = re.findall(r"^([0-9a-f]{64})  ((?:t4127|tp-1015\.f)-\S+)$", (root / "docs/sources.md").read_text(), re.M)
    for sha, document in lines:
        if document in found:
            problems.append(f"docs/sources.md: {document} has more than one checksum")
        found[document] = sha
    return found, problems

def check_printed(printed):
    """Each file in printed/ is for the document of its name, has its checksum, and has amounts."""
    sums, problems = checksums()
    for name, x in sorted(printed.items()):
        document = x.get("document", "")
        if document not in sums:
            problems.append(f"printed/{name}.json: docs/sources.md gives no checksum for its document, {document!r}")
        elif printed_name(document) != name:
            problems.append(f"printed/{name}.json: its document is {document}, which parse_sources.py writes to "
                            f"printed/{printed_name(document)}.json")
        elif x.get("sha256") != sums[document]:
            problems.append(f"printed/{name}.json: from another copy of {document} than the one docs/sources.md has. "
                            f"Run scripts/parse_sources.py")
        if not x.get("amounts"):
            problems.append(f"printed/{name}.json: no amounts. parse_sources.py always finds some")
    problems += [f"docs/sources.md: {document} has no file in printed/. Run scripts/parse_sources.py"
                 for document in sums if printed_name(document) not in printed]
    return problems

def main():
    printed = {path.stem: json.loads(path.read_text()) for path in (root / "printed").glob("*.json")}
    problems = check_printed(printed)
    for problem in problems:
        print(problem)
    failed = bool(problems)
    for edition in OTHER_GUIDE.keys() - {path.stem for path in (root / "amounts").glob("*.json")}:
        print(f"OTHER_GUIDE has {edition}, which has no file in amounts/")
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
