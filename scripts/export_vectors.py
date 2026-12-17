"""Write the conformance vectors that libraries in other languages test against.

    lake build oracle && python3 scripts/export_vectors.py

Reads every PDOC result in pdoc/<yyyy-mm>/, runs the Lean oracle on the same
input, and writes vectors/<yyyy-mm>.jsonl. Each line has:

  input     what to pass to the library (integer cents)
  expected  every T4127 factor from the verified rules
  pdoc      the five amounts CRA's calculator returned (for a pay with a
            bonus or a retroactive increase, also fedB and provB, the tax on it; in newer
            results cppR, cpp2R and eiR, the employer's amounts)

A case with "B" is a pay with a bonus. A case with "RETRO" is a pay with a
retroactive increase that applies to "RETRON" pay periods. A case with "G" and no "P" and "I" is
a commission payment. "PM", "N", "RETRON" and "DEPENDANTS" are counts and "ER" is in parts per 10,000; everything else is
cents.

It stops if the oracle and PDOC disagree. Also writes vectors/amounts.json,
every edition's amounts, and vectors/formula-claims.jsonl: cases with
`formulaClaims` set, where TC and TCP come from the T4127 formulas for an
employee with no TD1. PDOC does not use those formulas, so these lines have
no `pdoc` field; `expected` includes the TC and TCP the formulas give.

For Quebec income tax and QPIP it writes vectors/quebec-webras.jsonl, every
result from Revenu Québec's calculator with its amounts in `webras`, and
vectors/quebec-rules.jsonl, random cases with `expected` only. It stops if the
oracle and WebRAS disagree. vectors/summary.json has the number of cases in
each file, what they were checked against, and how many PDOC results were left
out and why.
"""
import collections, json, pathlib, random, subprocess, sys
import pdoc_cases

root = pathlib.Path(__file__).resolve().parent.parent
oracle = str(root / ".lake/build/bin/oracle")
KEYS = [("F", "F"), ("U1", "U1"), ("PIYTD", "PIYTD"), ("D_", "D"), ("D", "D"),
        ("D2", "D2"), ("DT", "DT"), ("D2T", "D2T"), ("D1", "D1"), ("IEYTD", "IEYTD"), ("TC", "TC"), ("TCP", "TCP"),
        ("B", "B"), ("F3", "F3"), ("B1", "B1"), ("F4", "F4"), ("F5BYTD", "F5BYTD"), ("RETRO", "RETRO"), ("L", "L"), ("HD", "HD"), ("F1", "F1"), ("F2", "F2"),
        ("K3A", "K3"), ("K3PA", "K3P"),
        ("I1", "I1"), ("E", "E"), ("G", "G"), ("FA", "FA")]
COUNTS = ("PM", "N", "ER", "RETRON")  # counts, not money
BONUS_PAIRS = [("fedB", "fedBonus"), ("provB", "provBonus")]
EMPLOYER_PAIRS = [("cppR", "employerC"), ("cpp2R", "employerC2"), ("eiR", "employerEI")]  # in newer results
PAIRS = [("fed", "fedTax"), ("prov", "provTax"), ("cpp", "C"), ("cpp2", "C2"), ("ei", "EI")]

def run(xs):
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in xs) + "\n",
                         capture_output=True, text=True, check=True)
    outs = [json.loads(l) for l in res.stdout.splitlines()]
    if len(outs) != len(xs):
        sys.exit(f"{len(xs)} inputs, {len(outs)} results")
    for x, o in zip(xs, outs):
        assert "error" not in o, (x, o)
    return outs

out = root / "vectors"
out.mkdir(exist_ok=True)
summary = {}
(out / "amounts.json").write_text(subprocess.run([oracle, "amounts"], capture_output=True, text=True, check=True).stdout)
for ydir in sorted((root / "pdoc").iterdir()):
    if not ydir.is_dir():
        continue
    inputs, pdoc, excluded = [], [], collections.Counter()
    for f in sorted(ydir.glob("*.json")):
        cents = (lambda s: int(round(float(s) * 100))) if f.name.startswith("vectors") else int
        for v in json.loads(f.read_text()):
            why = ("refused by PDOC" if "err" in v or v.get("fed") is None else "known difference" if "knownDifference" in v else None)
            if why:
                excluded[why] += 1
                continue
            x = {"edition": ydir.name, "province": v.get("province", "ON")}
            if "G" not in v:
                x.update({"P": v["P"], "I": cents(v["I"])})
            x.update({name: cents(v[k]) for k, name in KEYS if v.get(k) is not None})
            x.update({k: v[k] for k in COUNTS if v.get(k) is not None})
            if "G" in v:
                due = pdoc_cases.inputs(v, v["G"])
                x.update({**due, "G": due["I"], **pdoc_cases.commission_year(v)})
                del x["I"]
            else:
                x.update(pdoc_cases.inputs(v, x["I"]))
                if v.get("QTB"):
                    x["QI"] = x["I"] + v["QTB"]
            x.update({k: True for k in pdoc_cases.EXEMPT if v.get(k)})
            if "CHILD" in v or "DIS" in v:
                x["DEPENDANTS"] = v.get("CHILD", 0) + v.get("DIS", 0)
            inputs.append(x)
            pdoc.append({k: cents(v[k]) for k, _ in PAIRS + (BONUS_PAIRS if "B" in v or "RETRO" in v else []) + (EMPLOYER_PAIRS if "eiR" in v else [])
                         if not (v.get("province") == "QC" and k in ("prov", "provB")) and v.get(k) is not None})
    if not inputs:
        continue
    expected = run(inputs)
    bad = [(x, e, p) for x, e, p in zip(inputs, expected, pdoc)
           if "error" in e or any(e[o] != p[k] for k, o in PAIRS + BONUS_PAIRS + EMPLOYER_PAIRS if k in p)]
    if bad:
        sys.exit(f"{ydir.name}: oracle and PDOC disagree on {len(bad)} cases, first: {bad[0]}")
    with open(out / f"{ydir.name}.jsonl", "w") as fh:
        for x, e, p in zip(inputs, expected, pdoc):
            fh.write(json.dumps({"input": x, "expected": e, "pdoc": p}) + "\n")
    print(ydir.name, len(inputs), "vectors")
    summary[f"{ydir.name}.jsonl"] = {"checked against": "PDOC", "cases": len(inputs), "left out": dict(sorted(excluded.items()))}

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
        # Commission, where the income is the year's, from Form TD1X.
        for I1 in (start // 2, start, start + 120000, mid, stop, stop + 2000000):
            cases.append({"edition": edition, "province": prov, "I1": I1, "E": I1 // 50, "G": I1 // 12, "formulaClaims": True})
    # Quebec has only the federal amount, on income less QPP additional contributions.
    start, stop = points["ON"]
    for annual in (start - 120000, start + 120000, (start + stop) // 2, stop + 120000):
        cases.append({"edition": edition, "province": "QC", "P": 26, "I": annual // 26 + 10000, "formulaClaims": True})
        cases.append({"edition": edition, "province": "QC", "I1": annual, "E": 0, "G": annual // 12, "formulaClaims": True})
with open(out / "formula-claims.jsonl", "w") as fh:
    for x, e in zip(cases, run(cases)):
        fh.write(json.dumps({"input": x, "expected": e}) + "\n")
print("formula-claims", len(cases), "vectors")
summary["formula-claims.jsonl"] = {"checked against": None, "cases": len(cases)}

# Pay that varies, T4127 Option 2, and labour-sponsored fund credits. PDOC has
# neither, so these follow the T4127 text.
rng = random.Random(2029)
cases = []
for e in amounts:
    for prov in ("AB", "BC", "MB", "NB", "NL", "NS", "NT", "NU", "ON", "PE", "SK", "YT", "QC"):
        for i in range(4):
            P = rng.choice([12, 24, 26, 52])
            n = [1, P, rng.randint(2, P - 1), rng.randint(2, P - 1)][i]
            usual = rng.randint(2500000, 16000000) // P
            before = (n - 1) * usual
            now = usual * rng.randint(40, 180) // 100
            x = {"edition": e["effective"][:7], "province": prov, "option2": True, "P": P, "n": n, "I": now, "IYTD": before,
                 "PIYTD": before, "M": before * rng.randint(5, 25) // 100, "F5AYTD": before // 110}
            if i == 2: x.update(B=rng.randint(50000, 1000000), F3=10000, F=now // 15, FYTD=before // 15)
            if i == 3: x.update(B1=500000, F4=20000, F5BYTD=4000, M1=120000, U1=2000, U1YTD=2000 * (n - 1), HD=rng.randint(1000, 300000))
            cases.append(x)
    for prov in ("MB", "NB", "NS", "SK", "ON", "QC"):
        for cost in (200000, 2000000):
            cases.append({"edition": e["effective"][:7], "province": prov, "P": 26, "I": 300000, "FUND": cost, "FUNDP": cost})
# Pay that is not all taxed, pensionable and insurable, by T4127's rules: no GROSS,
# so CPP is on pensionable earnings only. And the same, and exemptions, in Option 2.
own = random.Random(2030)
for e in amounts:
    for prov in ("ON", "YT", "QC"):
        for i in range(6):
            P = own.choice([12, 24, 26, 52])
            I = own.randint(3000000, 12000000) // P
            away = I * own.randint(10, 40) // 100
            x = {"edition": e["effective"][:7], "province": prov, "P": P, "I": I - away, "PI": I - away + own.choice([0, I // 20]), "IE": I,
                 "PIYTD": own.randint(0, 8000000)}
            x["D"] = min(x["PIYTD"] // 20, 380000)
            if i == 1: x["B"] = own.randint(50000, 900000)
            if i == 2: x.update(RETRO=own.randint(50000, 500000), RETRON=own.randint(2, 9))
            if i >= 3:
                n = own.randint(2, P)
                x.update(option2=True, n=n, IYTD=(n - 1) * x["I"], PEYTD=(n - 1) * x["PI"], IEYTD=(n - 1) * I, M=(n - 1) * I // 8)
            if i == 4: x["CPPX"] = True
            if i == 5: x["EIX"] = True
            cases.append(x)
with open(out / "t4127-only.jsonl", "w") as fh:
    for x, o in zip(cases, run(cases)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("t4127-only", len(cases), "vectors")
summary["t4127-only.jsonl"] = {"checked against": None, "cases": len(cases)}

# Quebec income tax and QPIP.

# 1. Every WebRAS result entered by hand. `webras` has what WebRAS returned.
import webras_cases  # reads vectors/amounts.json, written above
xs, seen = [], []
for case in webras_cases.cases():
    x, w = case["input"], case["webras"]
    if v := case.get("variable"):
        # Contributions and tax are two calls: the tax needs year-to-date totals.
        xs.append(x); seen.append({k: w[k] for k in ("QPP", "QPP2", "QPIP")})
        x = {"edition": x["edition"], "province": "QC", "P": x["P"], "n": v["n"], "GYTD": v["GYTD"],
             "CSAYTD": v["CSA1"] + run([x])[0]["F5"], "M": v["M"]}
        w = {"qcTax": w["qcTax"]}
    if whole := case.get("contributions"):
        xs.append(whole); seen.append({k: w[k] for k in ("QPP", "QPP2", "QPIP")})
        w = {"qcTax": w["qcTax"]}
    xs.append(x); seen.append(w)
outs = run(xs)
bad = [(x, o, w) for x, o, w in zip(xs, outs, seen) if any(o[k] != v for k, v in w.items())]
if bad:
    sys.exit(f"oracle and WebRAS disagree: {bad[:3]}")
with open(out / "quebec-webras.jsonl", "w") as fh:
    for x, o, w in zip(xs, outs, seen):
        fh.write(json.dumps({"input": x, "expected": o, "webras": w}) + "\n")
print("quebec-webras", len(xs), "vectors")
summary["quebec-webras.jsonl"] = {"checked against": "WebRAS", "cases": len(xs)}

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
    # A very small bonus at each bracket, and a bonus on pay under the QPP exemption.
    for b in e["quebec"]["brackets"][1:]:
        for P in (12, 26, 52):
            for up in (100, 102, 104, 106, 108):
                xs.append({**q, "P": P, "I": b["threshold"] * up // (100 * P), "B": 100})
    for P in (12, 26, 52):
        for B in (10000, 1000000, 3000000):
            xs.append({**q, "P": P, "I": 350000 // P - 1000, "B": B})
# Employer amounts, with their own seed so the cases above stay the same: each
# sector, and payrolls on both sides of each limit.
own = random.Random(2028)
for e in amounts:
    q = {"edition": e["effective"][:7], "province": "QC"}
    upper = e["quebec"]["hsf"]["upper"]
    for sector in ("general", "primary", "public"):
        for payroll in (50000000, 100000000, own.randint(100000000, upper), own.randint(100000000, upper), upper, 2 * upper):
            xs.append({**q, "P": 26, "I": own.randint(100000, 800000), "HSFPAYROLL": payroll, "HSFSECTOR": sector})
    for left in (1, 500, 3000):
        xs.append({**q, "P": 12, "I": 900000, "QPIPYTD": e["quebec"]["qpipMaxPremium"] - left})
with open(out / "quebec-rules.jsonl", "w") as fh:
    for x, o in zip(xs, run(xs)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("quebec-rules", len(xs), "vectors")
summary["quebec-rules.jsonl"] = {"checked against": None, "cases": len(xs)}
(out / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
