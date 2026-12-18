"""Write webras/gaps-2.csv: WebRAS cases for a retroactive increase and the health
services fund exemption, and webras/lump-alone-1.csv: a bonus with no regular pay.

    lake build oracle && python3 scripts/gen_webras_gaps2.py

They are to be typed in by hand: Revenu Québec does not allow automated access.
All are for 2027 with the basic personal amount. The `rules:` columns are what the
oracle gives with `"rules": "webras"`. The format is that of `gaps-1.csv`.

`gen_webras_tests.py` does not read `lump-alone-1.csv` yet. The published rules need
`LASTI` for a bonus alone and WebRAS has no such field, so first see what WebRAS does.
"""
import csv, json, pathlib, subprocess, sys
from webras_cases import OUTPUT, RESULTS, both

root = pathlib.Path(__file__).resolve().parent.parent
path, other = root / "webras" / "gaps-2.csv", root / "webras" / "lump-alone-1.csv"
for file in (path, other):
    if file.exists() and any(v for row in csv.DictReader(file.open()) for k, v in row.items() if k.startswith("WebRAS")):
        sys.exit(f"{file.name} has WebRAS results in it; move it before writing new cases")

base = {"edition": "2027-01", "province": "QC", "P": 26}
d = lambda c: f"{c / 100:.2f}"
RETRO = ("If WebRAS has a field for a retroactive increase, use it and say so in the notes. If not, enter it as a bonus")
LAST = 250000  # the most recent regular pay, for the published rules
CASES = [
    ("retroactive increase", {**base, "I": 250000, "B": 120000}, f"Pay 2500.00 and a retroactive increase of 1200.00 for 6 earlier periods. {RETRO}"),
    ("retroactive increase across a bracket", {**base, "I": 205000, "B": 900000},
     f"Pay 2050.00 and a retroactive increase of 9000.00 for 12 earlier periods. {RETRO}"),
]
ALONE = [
    ("bonus with no regular pay", {**base, "I": 0, "B": 500000}, "No pay this period, and a bonus of 5000.00"),
    ("large bonus with no regular pay", {**base, "I": 0, "B": 3000000}, "No pay this period, and a bonus of 30000.00"),
]
FUND = [  # (what it checks, input, what to enter)
    ("fund exemption, half", {**base, "I": 300000, "HSFPAYROLL": 150600000, "HSFSECTOR": "primary", "HSFEXEMPT": "half"},
     "Total payroll 1506000.00, primary and manufacturing sector, pay 3000.00, with the exemption for agriculture, forestry "
     "and fishing on half of the contribution"),
    ("fund exemption, full", {**base, "I": 300000, "HSFPAYROLL": 150600000, "HSFSECTOR": "primary", "HSFEXEMPT": "full"},
     "As the case before, with the whole exemption"),
]

def published(x):
    out = subprocess.run([root / ".lake/build/bin/oracle"], input=json.dumps(x) + "\n", capture_output=True, text=True, check=True)
    return json.loads(out.stdout)

AMOUNTS = [(column, OUTPUT.get(k, k)) for k, column in RESULTS.items()]
names = [k for k, _ in AMOUNTS]
rows, alone = [], []
for (note, x, words), (o, _) in zip(CASES, both([c[1] for c in CASES])):
    rows.append([note, words, [d(o[f]) if f in o else "" for _, f in AMOUNTS], x])
for note, x, words in ALONE:
    o, p = published({**x, "rules": "webras"}), published({**x, "LASTI": LAST})
    words += (f". WebRAS has no field for the most recent regular pay. With one of {d(LAST)}, the published rules give "
              f"{d(p['provBonus'])} of tax on the bonus: write in the notes how WebRAS estimates the year's income")
    alone.append([note, words, [d(o[f]) if f in o else "" for _, f in AMOUNTS], x])
for note, x, words in FUND:
    o = published(x)
    words += f". Write the fund rate and the contribution in the notes, as \"fund rate 1.48% ($44.40)\": the rules give {d(o['HSFRATE'])}% (${d(o['HSF'])})"
    rows.append([note, words, [""] * len(names), x])
for file, some in ((path, rows), (other, alone)):
    with file.open("w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["case", "what it checks", "what to enter", "pay periods"] + ["rules: " + k for k in names] + ["WebRAS: " + k for k in names] + ["WebRAS: notes", "oracle input"])
        for i, (note, words, res, x) in enumerate(some, 1):
            w.writerow([i, note, words, 26] + res + [""] * (len(names) + 1) + [json.dumps(x)])
    print(file.relative_to(root), len(some), "cases")
