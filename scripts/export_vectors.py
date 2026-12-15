"""Write the conformance vectors that libraries in other languages test against.

    lake build oracle && python3 scripts/export_vectors.py

Reads every PDOC result in pdoc/<yyyy-mm>/, runs the Lean oracle on the same
input, and writes vectors/<yyyy-mm>.jsonl. Each line has:

  input     what to pass to the library (integer cents)
  expected  every T4127 factor from the verified rules
  pdoc      the five amounts CRA's calculator returned (for a pay with a
            bonus, also fedB and provB, the tax on the bonus)

A case with "B" is a pay with a bonus. A case with "G" and no "P" and "I" is
a commission payment. "PM" and "N" are counts; everything else is cents.

It stops if the oracle and PDOC disagree. Also writes vectors/amounts.json,
every edition's amounts, and vectors/formula-claims.jsonl: cases with
`formulaClaims` set, where TC and TCP come from the T4127 formulas for an
employee with no TD1. PDOC does not use those formulas, so these lines have
no `pdoc` field; `expected` includes the TC and TCP the formulas give.

For Quebec income tax and QPIP it writes vectors/quebec-webras.jsonl, every
result from Revenu Québec's calculator with its amounts in `webras`, and
vectors/quebec-rules.jsonl, random cases with `expected` only. It stops if the
oracle and WebRAS disagree.
"""
import csv, json, pathlib, random, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
oracle = str(root / ".lake/build/bin/oracle")
KEYS = [("F", "F"), ("U1", "U1"), ("PIYTD", "PIYTD"), ("D_", "D"), ("D", "D"),
        ("D2", "D2"), ("D1", "D1"), ("IEYTD", "IEYTD"), ("TC", "TC"), ("TCP", "TCP"),
        ("B", "B"), ("F3", "F3"), ("B1", "B1"), ("F4", "F4"), ("F5BYTD", "F5BYTD"),
        ("I1", "I1"), ("E", "E"), ("G", "G"), ("FA", "FA")]
COUNTS = ("PM", "N")  # counts, not money
BONUS_PAIRS = [("fedB", "fedBonus"), ("provB", "provBonus")]
PAIRS = [("fed", "fedTax"), ("prov", "provTax"), ("cpp", "C"), ("cpp2", "C2"), ("ei", "EI")]

out = root / "vectors"
out.mkdir(exist_ok=True)
(out / "amounts.json").write_text(subprocess.run([oracle, "amounts"], capture_output=True, text=True, check=True).stdout)
for ydir in sorted((root / "pdoc").iterdir()):
    if not ydir.is_dir():
        continue
    inputs, pdoc = [], []
    for f in sorted(ydir.glob("*.json")):
        cents = (lambda s: int(round(float(s) * 100))) if f.name.startswith("vectors") else int
        for v in json.loads(f.read_text()):
            if "err" in v or v.get("fed") is None or "RETRO" in v or "knownDifference" in v:
                continue
            x = {"edition": ydir.name, "province": v.get("province", "ON")}
            if "G" not in v:
                x.update({"P": v["P"], "I": cents(v["I"])})
            x.update({name: cents(v[k]) for k, name in KEYS if v.get(k) is not None})
            x.update({k: v[k] for k in COUNTS if v.get(k) is not None})
            inputs.append(x)
            pdoc.append({k: cents(v[k]) for k, _ in PAIRS + (BONUS_PAIRS if "B" in v else [])
                         if not (v.get("province") == "QC" and k in ("prov", "provB"))})
    if not inputs:
        continue
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in inputs) + "\n",
                         capture_output=True, text=True, check=True)
    expected = [json.loads(l) for l in res.stdout.splitlines()]
    bad = [(x, e, p) for x, e, p in zip(inputs, expected, pdoc)
           if "error" in e or any(e[o] != p[k] for k, o in PAIRS + BONUS_PAIRS if k in p)]
    if bad:
        sys.exit(f"{ydir.name}: oracle and PDOC disagree on {len(bad)} cases, first: {bad[0]}")
    with open(out / f"{ydir.name}.jsonl", "w") as fh:
        for x, e, p in zip(inputs, expected, pdoc):
            fh.write(json.dumps({"input": x, "expected": e, "pdoc": p}) + "\n")
    print(ydir.name, len(inputs), "vectors")

# Formula claims: incomes around each point where a basic personal amount changes.
amounts = json.loads((out / "amounts.json").read_text())
cases = []
for e in amounts:
    edition = e["effective"][:7]
    points = {"ON": [e["fed"]["bpaStart"], e["fed"]["bpaEnd"]], "YT": [e["fed"]["bpaStart"], e["fed"]["bpaEnd"]]}
    for prov, v in e["provinces"].items():
        if v["claim"]["kind"] == "slide":
            points[prov] = [v["claim"]["start"], v["claim"]["stop"]]
    for prov, (start, stop) in sorted(points.items()):
        mid = (start + stop) // 2
        for annual in (start // 2, start - 120000, start + 120000, mid, mid + 333300, stop - 120000, stop + 120000, 2 * stop):
            for P in (12, 26):
                cases.append({"edition": edition, "province": prov, "P": P, "I": annual // P + 250000 // P,
                              "formulaClaims": True})
res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in cases) + "\n",
                     capture_output=True, text=True, check=True)
with open(out / "formula-claims.jsonl", "w") as fh:
    for x, line in zip(cases, res.stdout.splitlines()):
        e = json.loads(line)
        assert "error" not in e, (x, e)
        fh.write(json.dumps({"input": x, "expected": e}) + "\n")
print("formula-claims", len(cases), "vectors")

# Quebec income tax and QPIP.

def run(xs):
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in xs) + "\n",
                         capture_output=True, text=True, check=True)
    outs = [json.loads(l) for l in res.stdout.splitlines()]
    assert len(outs) == len(xs)
    for x, o in zip(xs, outs):
        assert "error" not in o, (x, o)
    return outs

# 1. Every WebRAS result entered by hand. `webras` has what WebRAS returned.
# WebRAS calculates the accrued additional QPP from the QPP totals; that changes
# one case (see scripts/gen_webras_tests.py).
money = lambda v: int(round(float(v) * 100)) if v else 0
FIRST = {"I": "gross pay", "F": "RRSP/RPP", "B": "bonus", "PIYTD": "pensionable pay so far", "D": "QPP so far", "D2": "QPP2 so far"}
MORE = {"I": "gross pay", "F": "RRSP/RPP from pay", "B": "bonus", "F3": "RRSP/RPP from bonus", "QE": "personal credits E", "QJ": "deductions J",
        "QK1": "credits K1", "QL": "extra tax L", "QQ": "fund shares Q", "B1": "earlier: bonuses", "D": "earlier: QPP", "D2": "earlier: QPP2",
        "QPIPYTD": "earlier: QPIP", "F5BYTD": "earlier: additional QPP on bonuses"}
xs, seen = [], []
for f in sorted((root / "webras").glob("*.csv")):
    more = f.stem.startswith("more")
    for r in csv.DictReader(f.open()):
        if not r["WebRAS: tax on pay"]:
            continue
        x = {"edition": "2027-01" if more else f.stem[6:], "province": "QC", "P": int(r["pay periods"])}
        x.update({k: money(r[c]) for k, c in (MORE if more else FIRST).items() if money(r[c])})
        w = {"qcTax": money(r["WebRAS: tax on pay"])}
        contributions = {"C": money(r["WebRAS: QPP"]), "C2": money(r["WebRAS: QPP2"]), "QPIP": money(r["WebRAS: QPIP"])}
        if more:
            n, pay = int(r["this period"]), money(r["earlier: pay"])
            csa1 = money(r["earlier: additional QPP on pay"])
            if pay + money(r["earlier: bonuses"]):
                x["PIYTD"] = pay + money(r["earlier: bonuses"])
            if r["case"] == "13":
                csa1, x["F5BYTD"] = 21276, 3909
            if r["group"] == "pay that varies":
                # Contributions and tax are two calls: the tax needs year-to-date totals.
                xs.append(x); seen.append(contributions)
                f5 = run([x])[0]["F5"]
                x = {"edition": x["edition"], "province": "QC", "P": x["P"], "n": n, "GYTD": pay + x["I"], "CSAYTD": csa1 + f5,
                     "M": money(r["earlier: Quebec tax withheld"])}
                contributions = {}
            elif r["bonus"]:
                x.update(PR=x["P"] - n + 1, G1=pay, H1=money(r["earlier: worker deduction"]), CSA1=csa1)
        if r["bonus"]:
            w["qcBonus"] = money(r["WebRAS: tax on bonus"])
        xs.append(x); seen.append({**w, **contributions})
outs = run(xs)
bad = [(x, o, w) for x, o, w in zip(xs, outs, seen) if any(o[k] != v for k, v in w.items())]
if bad:
    sys.exit(f"oracle and WebRAS disagree: {bad[:3]}")
with open(out / "quebec-webras.jsonl", "w") as fh:
    for x, o, w in zip(xs, outs, seen):
        fh.write(json.dumps({"input": x, "expected": o, "webras": w}) + "\n")
print("quebec-webras", len(xs), "vectors")

# 2. Random cases for every edition, from the rules only: pay that varies, and
# pay with Quebec credits and deductions, with and without a bonus.
rng = random.Random(2027)
xs = []
for e in amounts:
    q = {"edition": e["effective"][:7], "province": "QC"}
    for i in range(40):
        P = rng.choice([12, 24, 26, 52])
        n = [1, P, rng.randint(1, P), rng.randint(1, P)][i % 4]
        g = n * rng.randint(2000000, 20000000) // P
        x = {**q, "P": P, "n": n, "GYTD": g, "CSAYTD": min(g // 100, 110000)}
        if n > 1: x["M"] = g * rng.randint(0, 16) // 100
        if i % 5 == 1: x["FYTD"] = rng.randint(1, g // 10)
        if i % 5 == 2: x["BYTD"] = rng.randint(50000, 2000000); x["CSBYTD"] = x["BYTD"] // 100
        if i % 5 == 3: x["QL"], x["QQ"] = rng.randint(100, 10000), rng.randint(100, 9000)
        if i % 5 == 4: x["QE"], x["QJ"], x["QK1"] = 100 * rng.randint(19000, 35000), rng.randint(0, 500000), rng.randint(0, 100000)
        xs.append(x)
    for i in range(40):
        P = rng.choice([12, 24, 26, 52])
        x = {**q, "P": P, "I": rng.randint(1500000, 20000000) // P}
        if i % 4 == 0: x["QE"] = 100 * rng.randint(19000, 35000)
        if i % 4 == 1: x["QJ"], x["QK1"] = rng.randint(1, 500000), rng.randint(1, 100000)
        if i % 4 == 2: x["QL"], x["QQ"] = rng.randint(100, 10000), rng.randint(100, 9000)
        if i % 4 == 3: x["F"] = x["I"] // 12; x["QF"] = x["I"] // 10
        if i >= 20:
            n = rng.randint(1, P)
            before = (n - 1) * rng.randint(1500000, 15000000) // P
            x.update(B=rng.randint(50000, 2000000), PR=P - n + 1, G1=before, CSA1=before // 110,
                     H1=min(6 * before // 100, e["quebec"]["workersMax"] * (n - 1) // P), PIYTD=before)
        xs.append(x)
with open(out / "quebec-rules.jsonl", "w") as fh:
    for x, o in zip(xs, run(xs)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("quebec-rules", len(xs), "vectors")
