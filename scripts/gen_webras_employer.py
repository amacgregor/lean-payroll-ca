"""Write webras/cases-2027-01-employer.csv: cases to enter by hand in WebRAS
for the employer amounts that the guide does not settle.

    lake build oracle && python3 scripts/gen_webras_employer.py

Revenu Québec does not allow automated access to its site, so nothing here
opens it.
"""
import csv, json, pathlib, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
path = root / "webras" / "cases-2027-01-employer.csv"
if path.exists() and any(v for row in csv.DictReader(path.open()) for k, v in row.items() if k.startswith("WebRAS")):
    sys.exit(f"{path.name} has WebRAS results in it; move it before writing new cases")

def oracle(xs):
    lines = "".join(json.dumps({"edition": "2027-01", "province": "QC", "P": 26, **x}) + "\n" for x in xs)
    out = subprocess.run([root / ".lake/build/bin/oracle"], input=lines, capture_output=True, text=True, check=True)
    return [json.loads(l) for l in out.stdout.splitlines()]

def first(start, want, **x):
    """The first pay from `start` for which `want(pay, result)` holds."""
    pays = range(start, start + 3000)
    return next({"I": p, **x} for p, o in zip(pays, oracle([{"I": p, **x} for p in pays])) if want(p, o))

M = 100000000  # one million dollars, in cents
differ = lambda sign: lambda p, o: sign * (o["employerQPIP"] - o["employerQPIPGuide"]) > 0
half = lambda p, o: o["HSFRATE"] * p % 10000 == 5000
# A payroll whose rate has exactly 5 in the third decimal place: 1.2662 + 0.3838 S = 2.345
tie = next(s for s in range(281000000, 281100000) if 10000 * ((12662 * M + 3838 * s) % (100 * M)) >= 10000 * 50 * M)
cases = [
    ("employer QPIP above the guide's formula", first(310000, differ(1), HSFPAYROLL=M // 2)),
    ("employer QPIP below the guide's formula", first(420000, differ(-1), HSFPAYROLL=M // 2)),
    ("QPIP reaches its maximum", {"I": 600000, "QPIPYTD": 45000, "HSFPAYROLL": M // 2}),
    ("health fund: half a cent", first(250000, half, HSFPAYROLL=M)),
    ("health fund: rate between the limits", {"I": 300000, "HSFPAYROLL": 345678900}),
    ("health fund: rate just rounds up", {"I": 300000, "HSFPAYROLL": tie}),
    ("health fund: top rate", {"I": 300000, "HSFPAYROLL": 9 * M}),
    ("health fund: primary sector", {"I": 300000, "HSFPAYROLL": 456789000, "HSFSECTOR": "primary"}),
    ("health fund: public sector", {"I": 300000, "HSFPAYROLL": 2 * M, "HSFSECTOR": "public"}),
]
money = lambda c: f"{c / 100:.2f}" if c else ""
with path.open("w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["case", "why", "pay periods", "gross pay", "RRSP/RPP", "bonus", "pensionable pay so far", "QPP so far", "QPP2 so far",
                "QPIP so far", "total payroll", "sector", "rules: employer QPIP", "guide's formula: employer QPIP",
                "rules: health services fund rate", "rules: health services fund",
                "WebRAS: tax on pay", "WebRAS: tax on bonus", "WebRAS: QPP", "WebRAS: QPP2", "WebRAS: QPIP",
                "WebRAS: employer QPIP", "WebRAS: health services fund rate", "WebRAS: health services fund"])
    for n, ((why, x), o) in enumerate(zip(cases, oracle([x for _, x in cases])), 1):
        w.writerow([n, why, 26, money(x["I"]), "", "", "", "", "", money(x.get("QPIPYTD")), money(x["HSFPAYROLL"]),
                    x.get("HSFSECTOR", "general"), money(o["employerQPIP"]), money(o["employerQPIPGuide"]),
                    money(o["HSFRATE"]), money(o["HSF"])] + [""] * 8)
print(path.relative_to(root), len(cases), "cases")
