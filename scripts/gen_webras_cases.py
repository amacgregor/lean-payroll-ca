"""Write webras/cases-<yyyy-mm>.csv: cases to enter by hand in Revenu Québec's
WebRAS calculator, with the results the rules give.

    lake build oracle && python3 scripts/gen_webras_cases.py 2027-01

Revenu Québec does not allow automated access to its site, so nothing here
opens it. Most regular pays are chosen so that rounding every step to the
cent (the rules) and rounding only the final tax give different answers.
"""
import csv, json, pathlib, random, subprocess, sys
from fractions import Fraction as Fr

root = pathlib.Path(__file__).resolve().parent.parent
ed = sys.argv[1]
q = json.loads((root / "amounts" / f"{ed}.json").read_text())["quebec"]
t = q["tax"]
cents = lambda v: int(round(float(v) * 100))
half = lambda x: int((2 * x.numerator + x.denominator) // (2 * x.denominator))

def oracle(xs):
    lines = "".join(json.dumps({"edition": ed, "province": "QC", **x}) + "\n" for x in xs)
    out = subprocess.run([root / ".lake/build/bin/oracle"], input=lines, capture_output=True, text=True, check=True)
    return [json.loads(l) for l in out.stdout.splitlines()]

def late(x, r):
    """Quebec tax on a regular pay with only the last step rounded."""
    P, I = x["P"], x["I"]
    h = min(Fr(6 * I, 100), Fr(cents(t["workersMax"]), P))
    csa = r["C"] * Fr("0.01") / Fr(str(q["qpp"]["rate"])) + r["C2"]
    i = max(0, P * (I - x.get("F", 0) - h - csa))
    k = max(n for n, a in enumerate(t["A"]) if n == 0 or i > a * 100)
    y = Fr(str(t["T"][k])) * i - t["K"][k] * 100 - Fr(14 * r["QE"], 100)
    return half(max(Fr(0), y) / P)

r = random.Random(7)
pool = [{"P": P, "I": r.randint(40000 * 100 // P, 190000 * 100 // P)} for P in (52, 26, 24, 12) for _ in range(400)]
split = [x for x, o in zip(pool, oracle(pool)) if late(x, o) != o["qcTax"]]
picked = [x for P in (52, 26, 24, 12) for x in [x for x in split if x["P"] == P][:3]]
cases = [("rounding", x) for x in picked] + [
    ("appendix 2 salary", {"P": 52, "I": 150000, "F": 10000}),
    ("no tax", {"P": 52, "I": 40000}),
    ("top bracket", {"P": 26, "I": 600000}),
    ("QPP of a few cents", {"P": 52, "I": 6735}),
    ("QPP at its maximum", {"P": 12, "I": 1000000, "PIYTD": 8000000, "D": cents(q["qpp"]["maxTotal"]), "D2": 13200}),
    ("bonus", {"P": 26, "I": 250000, "B": 500000}),
    ("bonus across a bracket", {"P": 52, "I": 100000, "B": 1000000}),
    ("small bonus", {"P": 52, "I": 25000, "B": 50000}),
]
money = lambda c: "" if c is None else f"{c / 100:.2f}"
path = root / "webras" / f"cases-{ed}.csv"
if path.exists() and any(v for row in csv.DictReader(path.open()) for k, v in row.items() if k.startswith("WebRAS")):
    sys.exit(f"{path.name} has WebRAS results in it; move it before writing new cases")
with path.open("w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["case", "why", "pay periods", "gross pay", "RRSP/RPP", "bonus", "pensionable pay so far", "QPP so far", "QPP2 so far",
                "rules: tax on pay", "rules: tax on bonus", "rules: QPP", "rules: QPP2", "rules: QPIP", "tax if only the last step is rounded",
                "WebRAS: tax on pay", "WebRAS: tax on bonus", "WebRAS: QPP", "WebRAS: QPP2", "WebRAS: QPIP"])
    for n, ((why, x), o) in enumerate(zip(cases, oracle([x for _, x in cases])), 1):
        w.writerow([n, why, x["P"], money(x["I"]), money(x.get("F")), money(x.get("B")), money(x.get("PIYTD")), money(x.get("D")), money(x.get("D2")),
                    money(o["qcTax"]), money(o.get("qcBonus")), money(o["C"]), money(o["C2"]), money(o["QPIP"]),
                    money(late(x, o)) if "B" not in x else ""] + [""] * 5)
print(path.name, len(cases), "cases;", len(split), "of", len(pool), "random pays depend on the rounding rule")
