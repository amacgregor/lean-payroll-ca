"""Write webras/more-1.csv: WebRAS cases for what the first 40 did not cover.

    lake build oracle && python3 scripts/gen_webras_more.py

* 2024 and 2025, regular pay and one bonus each;
* a bonus after the first pay period;
* extra credits, deductions, tax and fund shares;
* pay that varies (section 2.2 of TP-1015.F).

Earlier amounts come from running the rules on each earlier pay of the year.
They are to be typed in by hand: Revenu Québec does not allow automated access.
"""
import csv, json, pathlib, random, subprocess, sys
from fractions import Fraction as Fr

root = pathlib.Path(__file__).resolve().parent.parent
path = root / "webras" / "more-1.csv"
if path.exists() and any(v for row in csv.DictReader(path.open()) for k, v in row.items() if k.startswith("WebRAS")):
    sys.exit(f"{path.name} has WebRAS results in it; move it before writing new cases")

def oracle(xs):
    lines = "".join(json.dumps({"province": "QC", **x}) + "\n" for x in xs)
    out = subprocess.run([root / ".lake/build/bin/oracle"], input=lines, capture_output=True, text=True, check=True)
    res = [json.loads(l) for l in out.stdout.splitlines()]
    for x, o in zip(xs, res):
        assert "error" not in o, (x, o)
    return res

amounts = {ed: json.loads((root / "amounts" / f"{ed}.json").read_text()) for ed in ("2024-01", "2025-01", "2026-01", "2027-01")}
cents = lambda v: int(round(float(v) * 100))
half = lambda x: int((2 * x.numerator + x.denominator) // (2 * x.denominator))
twice = lambda x: half(Fr(half(x * 10), 10))

def annual(ed, i, credits):
    """Annual Quebec tax in cents, not rounded."""
    t = amounts[ed]["quebec"]["tax"]
    i = max(Fr(0), i)
    k = max(n for n, a in enumerate(t["A"]) if n == 0 or i > a * 100)
    return max(Fr(0), Fr(str(t["T"][k])) * i - t["K"][k] * 100 - Fr(14 * credits, 100))

def once(x, o):
    """Regular tax as WebRAS does it, but with one rounding at the end."""
    h = min(Fr(6 * x["P"] * x["I"], 100), Fr(cents(amounts[x["edition"]]["quebec"]["tax"]["workersMax"])))
    return half(annual(x["edition"], x["P"] * (x["I"] - o["F5"]) - h, o["QE"]) / x["P"])

def earlier(ed, P, pays, bonuses={}):
    """Year-to-date amounts after the given pays. `bonuses` maps a period to a bonus."""
    y = dict(PIYTD=0, D=0, D2=0, IEYTD=0, D1=0, QPIPYTD=0, G1=0, H1=0, CSA1=0, B1=0, F5BYTD=0)
    for n, I in enumerate(pays, 1):
        B = bonuses.get(n, 0)
        o = oracle([{"edition": ed, "P": P, "I": I, "B": B, "PIYTD": y["PIYTD"], "D": y["D"], "D2": y["D2"],
                     "IEYTD": y["IEYTD"], "D1": y["D1"], "QPIPYTD": y["QPIPYTD"]}])[0]
        for k, v in dict(PIYTD=I + B, IEYTD=I + B, D=o["C"], D2=o["C2"], D1=o["EI"], QPIPYTD=o["QPIP"], G1=I, H1=o["H"],
                         CSA1=o["CSA"], B1=B, F5BYTD=o["CSB"]).items():
            y[k] += v
    return y

cases = []  # (group, note, input, period number)
rng = random.Random(11)
for ed in ("2024-01", "2025-01"):
    pool = [{"edition": ed, "P": P, "I": rng.randint(4000000 // P, 19000000 // P)} for P in (52, 26, 24, 12) for _ in range(500)]
    res = list(zip(pool, oracle(pool)))
    guide = [x for x, o in res if o["qcTax"] != o["qcTaxGuide"]]
    double = [x for x, o in res if o["qcTax"] != once(x, o)]
    for P in (52, 24):
        cases.append((ed[:4], "differs from the guide's rounding", next(x for x in guide if x["P"] == P), 1))
    for P in (26, 12):
        cases.append((ed[:4], "depends on rounding twice at the end", next(x for x in double if x["P"] == P), 1))
    cases.append((ed[:4], "bonus, first period", {"edition": ed, "P": 52, "I": 100000, "B": 1000000}, 1))

ed = "2027-01"
def mid(note, P, pays, I, B, bonuses={}):
    y = earlier(ed, P, pays, bonuses)
    cases.append(("mid-year bonus", note, {"edition": ed, "P": P, "I": I, "B": B, "PR": P - len(pays), **y}, len(pays) + 1))
mid("same pay all year", 26, [250000] * 12, 250000, 500000)
mid("a raise earlier in the year", 26, [150000] * 19, 300000, 800000)
mid("a second bonus this year", 26, [190000] * 12, 190000, 500000, {5: 400000})
mid("last period, QPP at its maximum", 12, [900000] * 11, 900000, 2000000)
mid("low pay: worker deduction below its maximum", 26, [60000] * 12, 60000, 300000)

base = {"edition": ed, "P": 26, "I": 300000}
for note, extra in (("more personal credits (E)", {"QE": 2874500}), ("annual deductions, line 19 (J)", {"QJ": 432100}),
                    ("additional tax requested (L)", {"QL": 2500}), ("fund shares, Fonds de solidarité FTQ (Q)", {"QQ": 7500}),
                    ("authorized annual credits (K1)", {"QK1": 61700}), ("RRSP from pay and from bonus", {"F": 20000, "B": 500000, "F3": 150000})):
    tries = [{**base, "I": base["I"] + k, **extra} for k in range(2000)]
    x = next(x for x, o in zip(tries, oracle(tries)) if o["qcTax"] != o["qcTaxGuide"])
    cases.append(("extras", note, x, 1))

rows = []
for (group, note, x, n), o in zip(cases, oracle([c[2] for c in cases])):
    rows.append({"group": group, "note": note, "pay date": x["edition"][:4] + "-01-15" if n == 1 else f"period {n} of {x['edition'][:4]}",
        "pay periods": x["P"], "this period": n, "gross pay": x["I"], "RRSP/RPP from pay": x.get("F"), "bonus": x.get("B"), "RRSP/RPP from bonus": x.get("F3"),
        "personal credits E": o["QE"], "deductions J": x.get("QJ"), "credits K1": x.get("QK1"), "extra tax L": x.get("QL"), "fund shares Q": x.get("QQ"),
        "earlier: pay": x.get("G1"), "earlier: bonuses": x.get("B1"), "earlier: QPP": x.get("D"), "earlier: QPP2": x.get("D2"), "earlier: QPIP": x.get("QPIPYTD"),
        "earlier: worker deduction": x.get("H1"), "earlier: additional QPP on pay": x.get("CSA1"), "earlier: additional QPP on bonuses": x.get("F5BYTD"),
        "rules: tax on pay": o["qcTax"], "rules: tax on bonus": o.get("qcBonus"), "rules: QPP": o["C"], "rules: QPP2": o["C2"], "rules: QPIP": o["QPIP"],
        "guide rounding: tax on pay": o["qcTaxGuide"]})

def variable(note, P, pays):
    """Tax on the last of `pays`, on a cumulative average."""
    t = amounts[ed]["quebec"]["tax"]
    y, g, csa, m, n = earlier(ed, P, pays[:-1]), 0, 0, 0, len(pays)
    sofar = dict(PIYTD=0, D=0, D2=0, IEYTD=0, D1=0)
    for k, I in enumerate(pays[:-1], 1):
        o = oracle([{"edition": ed, "P": P, "I": I, **sofar}])[0]
        g, csa = g + I, csa + o["F5"]
        m += oracle([{"edition": ed, "P": P, "n": k, "GYTD": g, "CSAYTD": csa, "M": m}])[0]["qcTaxGuide"]
        for f, v in dict(PIYTD=I, IEYTD=I, D=o["C"], D2=o["C2"], D1=o["EI"]).items():
            sofar[f] += v
    # Raise the last pay by up to $20 to find one where the rounding matters.
    lasts = [pays[-1] + k for k in range(2000)]
    outs = oracle([{"edition": ed, "P": P, "I": I, "QPIPYTD": y["QPIPYTD"], **sofar} for I in lasts])
    taxes = oracle([{"edition": ed, "P": P, "n": n, "GYTD": g + I, "CSAYTD": csa + o["F5"], "M": m} for I, o in zip(lasts, outs)])
    found = []
    for I, o, guide in zip(lasts, outs, taxes):
        h = min(Fr(6 * (g + I), 100), Fr(cents(t["workersMax"]) * n, P))
        late = max(0, twice(annual(ed, Fr(P, n) * (g + I - h - csa - o["F5"]), cents(t["basic"])) * n / P - m))
        found.append((I, o, late, guide["qcTaxGuide"]))
    I, o, late, tax = next((f for f in found if f[2] != f[3]), found[0])
    rows.append({"group": "pay that varies", "note": note, "pay date": f"period {n} of 2027", "pay periods": P, "this period": n, "gross pay": I,
        "personal credits E": cents(t["basic"]), "earlier: pay": g, "earlier: QPP": y["D"], "earlier: QPP2": y["D2"], "earlier: QPIP": y["QPIPYTD"],
        "earlier: additional QPP on pay": csa, "earlier: Quebec tax withheld": m,
        "rules: tax on pay": late, "rules: QPP": o["C"], "rules: QPP2": o["C2"], "rules: QPIP": o["QPIP"], "guide rounding: tax on pay": tax})

variable("first period", 26, [412345])
variable("uneven commission", 26, [210000, 455500, 98750, 320040, 187333, 501234])
variable("a low period after high ones", 12, [900000, 1150000, 780000, 45000])
variable("weekly, middle of the year", 52, [rng.randint(60000, 260000) for _ in range(27)])
variable("last period", 12, [rng.randint(300000, 900000) for _ in range(12)])

COUNTS = ("case", "pay periods", "this period")
heads = ["case", "group", "note", "pay date", "pay periods", "this period", "gross pay", "RRSP/RPP from pay", "bonus", "RRSP/RPP from bonus", "personal credits E",
         "deductions J", "credits K1", "extra tax L", "fund shares Q", "earlier: pay", "earlier: bonuses", "earlier: QPP", "earlier: QPP2", "earlier: QPIP",
         "earlier: worker deduction", "earlier: additional QPP on pay", "earlier: additional QPP on bonuses", "earlier: Quebec tax withheld",
         "rules: tax on pay", "rules: tax on bonus", "rules: QPP", "rules: QPP2", "rules: QPIP", "guide rounding: tax on pay",
         "WebRAS: tax on pay", "WebRAS: tax on bonus", "WebRAS: QPP", "WebRAS: QPP2", "WebRAS: QPIP", "WebRAS: notes"]
with path.open("w", newline="") as fh:
    w = csv.DictWriter(fh, heads)
    w.writeheader()
    for i, r in enumerate(rows, 1):
        r["case"] = i
        w.writerow({k: "" if v is None else v if k in COUNTS or isinstance(v, str) else f"{v / 100:.2f}" for k, v in r.items()})
print(path.name, len(rows), "cases")
