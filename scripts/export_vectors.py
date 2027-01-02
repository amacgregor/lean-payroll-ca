"""Write the conformance vectors that libraries in other languages test against.

    lake build oracle && python3 scripts/export_vectors.py

Reads every PDOC result in pdoc/<yyyy-mm>/ and writes vectors/<yyyy-mm>.jsonl. Each
line has:

  input       what to pass to the library (integer cents)
  expected    the result by the published rules, with every step
  pdoc        the amounts CRA's calculator returned: fed, prov, cpp, cpp2 and ei; for a
              bonus or a retroactive increase also fedB and provB; in newer results
              cppR, cpp2R and eiR, the employer's amounts
  departures  only if `pdoc` is not the same as `expected`: why, by the names in
              docs/disagreements.md

"PM", "N", "P", "n", "RETRON" and "DEPENDANTS" are counts, "ER" and "COMPCT" are in
parts per 10,000, and "WCBRATE" is in parts per 100,000; everything else is cents.

It runs every case twice: with "rules": "pdoc", which must give PDOC's result to the
cent, and by the published rules, for `expected`.

vectors/quebec-webras.jsonl is the same for Revenu Québec's calculator, with `webras`.
vectors/formula-claims.jsonl, t4127-only.jsonl, brackets.jsonl, quebec-rules.jsonl, lump-alone.jsonl and
employer.jsonl have cases that no
calculator was asked, with `expected` only. vectors/amounts.json has every edition's
amounts, vectors/summary.json the number of cases in each file, and
vectors/disagreements.json how often and by how much each departure matters.
vectors/payroll-tax.jsonl has employers and years for `oracle payroll-tax`, and `calculator`
is what British Columbia's calculator gave. vectors/editions.json has the edition for dates around each change. The requests to refuse,
in vectors/errors.jsonl, payroll-tax-errors.jsonl, pier-errors.jsonl, t4-summary-errors.jsonl, rl1-summary-errors.jsonl,
clergy-errors.jsonl, pspa-errors.jsonl, territorial-errors.jsonl and t4-errors.jsonl, are written by hand.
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
PAIRS, BONUS_PAIRS, EMPLOYER_PAIRS = pdoc_cases.PAIRS, pdoc_cases.BONUS_PAIRS, pdoc_cases.EMPLOYER_PAIRS

def run(xs):
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in xs) + "\n",
                         capture_output=True, text=True, check=True)
    outs = [json.loads(l) for l in res.stdout.splitlines()]
    if len(outs) != len(xs):
        sys.exit(f"{len(xs)} inputs, {len(outs)} results")
    for x, o in zip(xs, outs):
        assert "error" not in o, (x, o)
    return outs

PDOC = ["oneCent", "qppToZero", "bonusRoundedApart", "noBonusCppUnderExemption", "creditByEarnings", "bonusStepCredit",
        "commissionCredit", "moveCredit", "moveEi", "retroSpread", "retroYukon", "bcReductionBeforeHD", "wholePay", "peiThreshold"]
WEBRAS = ["qppToZero", "webrasRounding", "noFlatLump", "fullWorkers", "commissionCsa", "employerQpip", "hsfRounding"]
page = (root / "docs/disagreements.md").read_text()
for d in PDOC + WEBRAS:
    if f"`{d}`" not in page and f"### {d}\n" not in page:
        sys.exit(f"docs/disagreements.md has nothing about {d}")
disagreements, best = {}, {}
x_real = lambda x: x.get("RETRON", 0) <= x.get("P", 0)  # an increase for no more than a year

def compare(name, calculator, all_of_it, inputs, seen):
    """`seen` is what the calculator returned, by the oracle's names. Returns the
    published results and, for each case, the departures that explain a difference."""
    copied = run([{**x, "rules": calculator} for x in inputs])
    bad = [(x, o, w) for x, o, w in zip(inputs, copied, seen) if any(o.get(k) != v for k, v in w.items())]
    if bad:
        sys.exit(f"{name}: the oracle and {calculator} disagree on {len(bad)} cases, first: {bad[0]}")
    published = run(inputs)
    differ = [i for i, (o, w) in enumerate(zip(published, seen)) if any(o.get(k) != v for k, v in w.items())]
    why, found = {i: [] for i in differ}, []
    for d in all_of_it if differ else []:
        # What the departure does: alone, and what is missing without it.
        rest = [k for k in all_of_it if k != d]
        alone = run([{**inputs[i], "rules": [d]} for i in differ])
        without = run([{**inputs[i], "rules": rest} for i in differ])
        for i, o1, o2 in zip(differ, alone, without):
            # Only the amounts that the calculator gives differently.
            off = [k for k, v in seen[i].items() if published[i].get(k) != v]
            effect = [(abs(o1[k] - published[i][k]) or abs(o2[k] - copied[i][k]), k) for k in off]
            if not effect or max(effect)[0] == 0:
                continue
            why[i].append(d)
            e = disagreements.setdefault(d, {"calculators": [], "cases": 0, "largest": 0})
            e["calculators"] += [calculator] * (calculator not in e["calculators"])
            e["cases"] += 1
            e["largest"] = max(e["largest"], max(effect)[0])
            found.append((d, i, *max(effect)))
    # The example is the largest effect of a departure that is alone in its case, if any is.
    for d, i, gap, k in found:
        e, x, rank = disagreements[d], inputs[i], (len(why[i]) == 1, x_real(inputs[i]), gap)
        if rank > best.get(d, (False, False, 0)):
            best[d] = rank
            e.update(amount=k, published=published[i][k], returned=seen[i][k], example=x)
    assert all(why.values()), name
    return published, why

out = root / "vectors"
out.mkdir(exist_ok=True)
summary = {}
for name in ("amounts", "editions"):
    (out / f"{name}.json").write_text(subprocess.run([oracle, name], capture_output=True, text=True, check=True).stdout)
spec_version = json.loads((out / "amounts.json").read_text())["specVersion"]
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
                x.update({**due, "G": due["I"], **pdoc_cases.commission_inputs(v)})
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
    seen = [{o: p[k] for k, o in PAIRS + BONUS_PAIRS + EMPLOYER_PAIRS if k in p} for p in pdoc]
    expected, why = compare(ydir.name, "pdoc", PDOC, inputs, seen)
    with open(out / f"{ydir.name}.jsonl", "w") as fh:
        for i, (x, e, p) in enumerate(zip(inputs, expected, pdoc)):
            fh.write(json.dumps({"input": x, "expected": e, "pdoc": p, **({"departures": why[i]} if i in why else {})}) + "\n")
    print(ydir.name, len(inputs), "vectors")
    summary[f"{ydir.name}.jsonl"] = {"checked against": "PDOC", "cases": len(inputs), "not the published result": len(why), "left out": dict(sorted(excluded.items()))}

# Formula claims: incomes around each point where a basic personal amount changes.
amounts = json.loads((out / "amounts.json").read_text())["editions"]
cases = []
for e in amounts:
    edition = e["edition"]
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
            x = {"edition": e["edition"], "province": prov, "option2": True, "P": P, "n": n, "I": now, "IYTD": before,
                 "PIYTD": before, "M": before * rng.randint(5, 25) // 100, "F5AYTD": before // 110}
            if i == 2: x.update(B=rng.randint(50000, 1000000), F3=10000, F=now // 15, FYTD=before // 15)
            if i == 3: x.update(B1=500000, F4=20000, F5BYTD=4000, M1=120000, U1=2000, U1YTD=2000 * (n - 1), HD=rng.randint(1000, 300000))
            cases.append(x)
    for prov in ("MB", "NB", "NS", "SK", "ON", "QC"):
        for cost in (200000, 2000000):
            cases.append({"edition": e["edition"], "province": prov, "P": 26, "I": 300000, "FUND": cost, "FUNDP": cost})
# Pay that is not all taxed, pensionable and insurable, by T4127's rules: no GROSS,
# so CPP is on pensionable earnings only. And the same, and exemptions, in Option 2.
own = random.Random(2030)
for e in amounts:
    for prov in ("ON", "YT", "QC"):
        for i in range(6):
            P = own.choice([12, 24, 26, 52])
            I = own.randint(3000000, 12000000) // P
            away = I * own.randint(10, 40) // 100
            x = {"edition": e["edition"], "province": prov, "P": P, "I": I - away, "PI": I - away + own.choice([0, I // 20]), "IE": I,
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
# The cent rounding of the fund credits: costs where the credit rounds up, and a cent less of credit changes the
# tax of the pay. Each candidate has a neighbour with a lower cost and that lower credit. The first two that differ
# from their neighbour are kept. A library that drops the fraction fails them.
for e in amounts:
    for prov, field, num, den, most in (("ON", "FUND", 15, 100, 499999), ("MB", "FUNDP", 15, 100, 1199999), ("NB", "FUNDP", 20, 100, 999999),
                                        ("NS", "FUNDP", 20, 100, 999999), ("SK", "FUNDP", 175, 1000, 499999)):
        own, pairs = random.Random(f"fund {e['edition']} {prov}"), []
        while len(pairs) < 400:
            cost = own.randint(10000, most)
            less = next((cost - k for k in range(1, 12) if (2 * num * (cost - k) + den) // (2 * den) == num * cost // den), None)
            if 2 * (num * cost % den) < den or less is None:
                continue
            x = {"edition": e["edition"], "province": prov, "P": own.choice([12, 24, 26, 52]), "I": own.randint(250000, 900000)}
            pairs.append(({**x, field: cost}, {**x, field: less}))
        key = "fedTax" if field == "FUND" else "provTax"
        found = [x for (x, _), o, lower in zip(pairs, run([x for x, _ in pairs]), run([y for _, y in pairs])) if o[key] != lower[key]]
        if len(found) < 2:
            sys.exit(f"t4127-only: no two cases show the rounding of {field} for {prov} in {e['edition']}")
        cases += found[:2]
with open(out / "t4127-only.jsonl", "w") as fh:
    for x, o in zip(cases, run(cases)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("t4127-only", len(cases), "vectors")
summary["t4127-only.jsonl"] = {"checked against": None, "cases": len(cases)}

# Income one cent below, at and one cent above every threshold. T4127 starts a bracket at its threshold, and
# TP-1015.F ends one there. The tax is worked out here from the tables in amounts/, as the documents print them, and
# not with the oracle. The export stops if the oracle gives another amount. One pay a year, with no CPP, QPP or EI and
# no claim amount, so the annual income is the pay and the only credits are the few below.
from decimal import Decimal, ROUND_HALF_UP
to_cent = lambda v: int((v * 100).quantize(Decimal(1), ROUND_HALF_UP))

def table_tax(starts, rates, constants, income, ends=False):
    """R x A - K in cents, for income in cents. `ends`: a threshold is in the bracket below it."""
    a = Decimal(income) / 100
    i = max(n for n, t in enumerate(starts) if n == 0 or (Decimal(str(t)) < a if ends else Decimal(str(t)) <= a))
    return to_cent(Decimal(str(rates[i])) * a) - to_cent(Decimal(str(constants[i])))

cases, want = [], []
for e in amounts:
    doc = json.loads((root / "amounts" / f"{e['edition']}.json").read_text(), parse_float=Decimal)
    fed, q = doc["federal"], doc["quebec"]
    around = lambda starts: [to_cent(Decimal(str(t))) + d for t in starts[1:] for d in (-1, 0, 1)]
    fed_tax = lambda a: table_tax(fed["A"], fed["R"], fed["K"], a)
    cea = lambda rate: to_cent(Decimal(str(rate)) * Decimal(str(fed["cea"])))
    alone = {"edition": e["edition"], "P": 1, "TC": 0, "CPPX": True, "EIX": True}
    for prov, v in doc["provinces"].items():
        # Alberta's cases are also the federal ones. T3 and T4 are the tax less the Canada employment amount,
        # which only Yukon has of the provinces.
        for a in around(v["A"]) + (around(fed["A"]) if prov == "AB" else []):
            cases.append({**alone, "province": prov, "I": a, "TCP": 0})
            want.append({"A": a, "T3": fed_tax(a) - cea(fed["R"][0]),
                         "T4": table_tax(v["A"], v["V"], v["KP"], a) - (cea(v["V"][0]) if prov == "YT" else 0)})
    # Quebec's own tax, on pay less the deduction for workers, and then the federal table for an employee in Quebec.
    t, workers = q["tax"], to_cent(Decimal(str(q["tax"]["workersMax"])))
    for a in around(t["A"]):
        cases.append({**alone, "province": "QC", "I": a + workers, "QE": 0, "QPIPX": True})
        want.append({"H": workers, "provTax": table_tax(t["A"], t["T"], t["K"], a, ends=True)})
    for a in around(fed["A"]):
        cases.append({**alone, "province": "QC", "I": a, "QE": 0, "QPIPX": True})
        want.append({"A": a, "fedTax": to_cent((1 - Decimal(str(q["abatement"]))) * (fed_tax(a) - cea(fed["R"][0])) / 100)})
with open(out / "brackets.jsonl", "w") as fh:
    for x, o, w in zip(cases, run(cases), want):
        if any(o[k] != v for k, v in w.items()):
            sys.exit(f"brackets: the oracle doesn't give the tax from the published table: {x}: {w}, {({k: o[k] for k in w})}")
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("brackets", len(cases), "vectors")
summary["brackets.jsonl"] = {"checked against": None, "cases": len(cases)}

# Quebec income tax and QPIP.

# 1. Every WebRAS result entered by hand. `webras` has what WebRAS returned.
import webras_cases  # reads vectors/amounts.json, written above
xs, seen = [], []
for case in webras_cases.cases():
    xs.append(webras_cases.request(case))
    seen.append({webras_cases.OUTPUT.get(k, k): v for k, v in case["webras"].items()})
expected, why = compare("quebec-webras", "webras", WEBRAS, xs, seen)
with open(out / "quebec-webras.jsonl", "w") as fh:
    for i, (x, o, w) in enumerate(zip(xs, expected, seen)):
        fh.write(json.dumps({"input": x, "expected": o, "webras": w, **({"departures": why[i]} if i in why else {})}) + "\n")
print("quebec-webras", len(xs), "vectors")
summary["quebec-webras.jsonl"] = {"checked against": "WebRAS", "cases": len(xs), "not the published result": len(why)}

# 2. Random cases for every edition, from the rules only: pay that varies, and
# pay with Quebec credits and deductions, with and without a bonus.
rng = random.Random(2027)
xs = []
for e in amounts:
    q = {"edition": e["edition"], "province": "QC"}
    for i in range(40):
        P = rng.choice([12, 24, 26, 52])
        n = [1, P, rng.randint(1, P), rng.randint(1, P)][i % 4]
        g = n * rng.randint(2000000, 20000000) // P
        now = g // n
        x = {**q, "option2": True, "P": P, "n": n, "I": now, "IYTD": g - now, "PIYTD": g - now, "F5AYTD": min((g - now) // 100, 110000)}
        if n > 1: x["QM"] = (g - now) * rng.randint(0, 16) // 100
        if i % 5 == 1: x["F"], x["FYTD"] = now // 12, (g - now) // 12
        if i % 5 == 2: x["B"] = rng.randint(50000, 2000000)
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
    q = {"edition": e["edition"], "province": "QC"}
    upper = e["quebec"]["hsf"]["upper"]
    for sector in ("general", "primary", "public"):
        for payroll in (50000000, 100000000, own.randint(100000000, upper), own.randint(100000000, upper), upper, 2 * upper):
            xs.append({**q, "P": 26, "I": own.randint(100000, 800000), "HSFPAYROLL": payroll, "HSFSECTOR": sector})
    # Commissions with Form TD1X and form TP-1015.R.13.1-V, for all the deductions at once.
    for i in range(6):
        P, year = own.choice([12, 24, 26]), own.randint(4000000, 16000000)
        n = own.randint(1, P)
        xs.append({**q, "P": P, "n": n, "I1": year, "E": year // 12, "G": year // P, "COMPCT": own.randint(7000, 10000),
                   "QIYTD": (n - 1) * year // P, "PIYTD": (n - 1) * year // P, "QM": (n - 1) * year // P // 7})
    # A year of pay that varies under the basic amount, with a bonus: the flat 7%.
    xs.append({**q, "option2": True, "P": 26, "n": 2, "I": 40000, "IYTD": 40000, "B": 50000})
    for left in (1, 500, 3000):
        xs.append({**q, "P": 12, "I": 900000, "QPIPYTD": e["quebec"]["qpipMaxPremium"] - left})
# Pay that varies with a lump sum, where the projected year has half a cent or more: the rounded total is one cent
# over the basic amount, so there is no flat 7%, and then one cent less, so there is. A library that drops the
# fraction gives the 7% in the first of each two.
edge = []
for e in amounts:
    for P, n, now, before in ((26, 3, 50000, 100001), (53, 2, 25000, 25001), (52, 7, 17143, 102860)):
        assert 2 * (P * (now + before) % n) >= n
        B = e["quebec"]["basicAmount"] + 1 - (2 * P * (now + before) + n) // (2 * n)
        edge += [{"edition": e["edition"], "province": "QC", "option2": True, "P": P, "n": n, "I": now, "IYTD": before, "PIYTD": before, "B": b} for b in (B, B - 1)]
for x, o in zip(edge, run(edge)):
    if (o["bonusTax"] == 0) != (edge.index(x) % 2 == 0):
        sys.exit(f"quebec-rules: the 7% threshold is not where the case puts it: {x}")
xs += edge
with open(out / "quebec-rules.jsonl", "w") as fh:
    for x, o in zip(xs, run(xs)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("quebec-rules", len(xs), "vectors")
summary["quebec-rules.jsonl"] = {"checked against": None, "cases": len(xs)}
# A lump sum with no regular pay: the tax on it uses the most recent pay.
rng = random.Random(2032)
xs = []
for e in amounts:
    for prov in ("AB", "BC", "MB", "NB", "NL", "NS", "NT", "NU", "ON", "PE", "SK", "YT", "QC"):
        for i in range(4):
            P = rng.choice([12, 24, 26, 52])
            last = [0, rng.randint(2500000, 7000000), rng.randint(7000000, 12000000), rng.randint(12000000, 30000000)][i] // P
            paid = rng.randint(0, P - 1)
            x = {"edition": e["edition"], "province": prov, "P": P, "I": 0, "LASTI": last, "RETRO" if i == 2 else "B": rng.randint(20000, 3000000),
                 "PIYTD": paid * last, "IEYTD": paid * last}
            if i == 3: x.update(B1=300000, F4=20000, F5BYTD=3000, F3=10000)
            if prov == "QC" and i: x.update(PR=P - paid, G1=paid * last)
            xs.append(x)
with open(out / "lump-alone.jsonl", "w") as fh:
    for x, o in zip(xs, run(xs)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("lump-alone", len(xs), "vectors")
summary["lump-alone.jsonl"] = {"checked against": None, "cases": len(xs)}

# What employers pay: workers' compensation on both sides of the maximum, and the health
# services fund with its exemption.
rng = random.Random(2033)
xs = []
table = {y["year"]: y for y in json.loads((out / "amounts.json").read_text())["workersComp"]}
for e in amounts:
    for prov, top in table[int(e["edition"][:4])].items():
        if prov == "year":
            continue
        own_max = {} if top else {"WCBMAX": 11000000}
        top = top or own_max["WCBMAX"]
        pay = rng.randint(200000, 900000)
        for ytd in (0, top - pay - 1, top - pay, top - pay + 1, top - 1, top, top + 500):
            xs.append({"edition": e["edition"], "province": prov, "P": 26, "I": pay, "WCBRATE": rng.randint(10, 1500) * 10, "WCBYTD": ytd, **own_max})
        xs.append({"edition": e["edition"], "province": prov, "P": 12, "I": pay, "B": 250000, "WCBRATE": 1305, "WCBPAY": pay - 12345, **own_max})
    if e["edition"] >= "2026":
        for relief in ("none", "half", "full"):
            for sector in ("general", "primary"):
                xs.append({"edition": e["edition"], "province": "QC", "P": 26, "I": rng.randint(100000, 800001), "HSFPAYROLL": rng.randint(50000000, 900000000),
                           "HSFSECTOR": sector, "HSFEXEMPT": relief})
with open(out / "employer.jsonl", "w") as fh:
    for x, o in zip(xs, run(xs)):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("employer", len(xs), "vectors")
summary["employer.jsonl"] = {"checked against": None, "cases": len(xs)}

# Payroll taxes on employers: every case from British Columbia's calculator, then cases on
# both sides of every limit, and random ones.
def run_tax(xs, mode="payroll-tax"):
    res = subprocess.run([oracle, mode], input="\n".join(json.dumps(x) for x in xs) + "\n",
                         capture_output=True, text=True, check=True)
    outs = [json.loads(l) for l in res.stdout.splitlines()]
    assert len(outs) == len(xs)
    for x, o in zip(xs, outs):
        assert "error" not in o, (x, o)
    return outs
rows = []
for f in sorted((root / "bc-eht").glob("*.json")):
    for v in json.loads(f.read_text()):
        rows.append(({"year": int(f.name[:4]), "province": "BC", **{k: w for k, w in v.items() if k != "tax"}}, v["tax"]))
for (x, tax), o in zip(rows, run_tax([x for x, _ in rows])):
    if o["tax"] != tax:
        sys.exit(f"payroll-tax: British Columbia's calculator gave {tax} and the oracle {o['tax']} for {x}")
checked = len(rows)
rng = random.Random(2031)
for y in json.loads((out / "amounts.json").read_text())["payrollTaxes"]:
    for key in ("ON", "BC", "BCcharity", "MB", "NL"):
        a, q = y[key], {"year": y["year"], "province": key[:2], **({"charity": True} if key == "BCcharity" else {})}
        limits = [a[k] for k in ("exemption", "top", "limit") if k in a] + [t["upTo"] for t in a.get("tiers", [])]
        for p in [0] + [v + d for v in limits for d in (-1, 0, 1)] + [rng.randint(1, 2 * max(limits)) for _ in range(6)]:
            rows.append(({**q, "payroll": p}, None))
            if key == "ON":
                rows.append(({**q, "payroll": p, "eligible": False}, None))
        if key == "ON":
            rows += [({**q, "payroll": p, "charity": True}, None) for p in (90000000, 500000001, 800000000)]
        if key != "NL":
            rows += [({**q, "payroll": rng.randint(1, max(limits)), "days": d}, None) for d in (1, 100, 181, 364, 365)]
        if key in ("ON", "BC", "NL"):
            for share in (0, a["exemption"] // 3, a["exemption"]):
                for group in (a["exemption"], a.get("top", a.get("limit", 300000000)), a.get("top", a.get("limit", 300000000)) + 1):
                    rows.append(({**q, "payroll": rng.randint(1, group), "groupPayroll": group, "exemptionShare": share}, None))
                    if key in ("ON", "BC"):  # for part of the year: the group's days, and this employer's
                        part = random.Random(f"{y['year']} {key} {share} {group}")  # its own, so the other cases stay the same
                        gd = part.choice([120, 200, 306, 365])
                        d = part.randint(1, gd)
                        rows.append(({**q, "payroll": part.randint(1, group), "groupPayroll": group, "exemptionShare": share * gd // 366,
                                      "days": d, **({"groupDays": gd} if gd < 365 else {})}, None))
# For part of the year: the payroll at the rounded end of Ontario's limit and of the notch band, and a cent on each
# side, for days where rounding goes up. A library that drops the fraction fails these. No random numbers, so the
# cases above stay the same.
for y in json.loads((out / "amounts.json").read_text())["payrollTaxes"]:
    full = 366 if y["year"] % 4 == 0 and (y["year"] % 100 != 0 or y["year"] % 400 == 0) else 365
    for key, field, base in (("ON", "limit", full), ("BC", "top", 365), ("BCcharity", "top", 365), ("MB", "top", full)):
        a, q = y[key], {"year": y["year"], "province": key[:2], **({"charity": True} if key == "BCcharity" else {})}
        up = [d for d in range(1, base) if 2 * (a[field] * d % base) >= base]
        for d in (up[0], up[len(up) // 3], up[2 * len(up) // 3], up[-1]):
            end = (2 * a[field] * d + base) // (2 * base)
            rows += [({**q, "payroll": p, "days": d}, None) for p in (end - 1, end, end + 1)]
            if key in ("ON", "BC"):  # associated employers, with the group's payroll at the end
                share = (2 * a["exemption"] * d + base) // (2 * base) // 2
                rows.append(({**q, "payroll": end // 2, "groupPayroll": end, "exemptionShare": share, "days": d, "groupDays": d}, None))
with open(out / "payroll-tax.jsonl", "w") as fh:
    for (x, tax), o in zip(rows, run_tax([x for x, _ in rows])):
        fh.write(json.dumps({"input": x, "expected": o, **({} if tax is None else {"calculator": tax})}) + "\n")
print("payroll-tax", len(rows), "vectors")
summary["payroll-tax.jsonl"] = {"checked against": "British Columbia's calculator", "cases": len(rows), "checked": checked}

# T4 slips. The examples in T4001 and on CRA's pages, limits on both sides, and years of pays from the rules,
# added up.
rng = random.Random(2034)
xs = [{"year": 2025, "province": "ON", "PM": 6, "P": 26, "n": 13, "box16": 66937, "box24": 2600000, "box26": 1300000},
      {"year": 2025, "province": "ON", "PM": 2, "P": 52, "n": 9, "box16": 67235, "box16A": 3005, "box26": 1263465},
      {"year": 2025, "province": "ON", "PM": 7, "P": 26, "n": 15, "box16": 77235, "box26": 1500000},
      {"year": 2026, "province": "ON", "P": 27, "n": 15, "box16": 196681, "box26": 3500000},
      {"year": 2026, "province": "ON", "P": 12, "n": 12, "box16": 187425, "box26": 3500000},
      {"year": 2026, "province": "ON", "box16": 423045, "box16A": 41600, "box26": 9000000}]
for e in amounts:
    if not e["edition"].endswith("-01"):
        continue
    y, c = int(e["edition"][:4]), e["cpp"]
    for pm in range(13):
        top, top2 = c["ympe"] * pm // 12, c["yampe"] * pm // 12
        for box in {0, c["exemption"] * pm // 12, top - 1, top, top + 1, top + 13, top2, top2 + 100, rng.randint(0, 9000000)} if pm else {0}:
            if box >= 0:
                xs.append({"year": y, "province": "ON", "PM": pm, "P": 24, "n": 2 * pm, "box26": box, "box16": rng.randint(0, 500000), "box16A": rng.randint(0, 50000)})
    for prov in ("AB", "QC"):
        for box in (0, 1, e["ei"]["maxInsurable"] - 1, e["ei"]["maxInsurable"], e["ei"]["maxInsurable"] + 1, rng.randint(1, 7000000)):
            xs.append({"year": y, "province": prov, "box24": box, "box18": rng.randint(0, 120000), "ER": rng.choice([14000, 12500])})
    for P, n in ((12, 12), (24, 24), (26, 26), (26, 27), (52, 52), (52, 40), (26, 11)):
        for prov in ("BC", "QC"):
            q = {"edition": e["edition"], "province": prov, "P": P}
            pays, D, D2, D1, ytd = [rng.randint(0, 9500000) // P for _ in range(n)], 0, 0, 0, 0
            for pay in pays:
                o = run([{**q, "I": pay or 1, "PIYTD": ytd, "IEYTD": ytd, "D": D, "D2": D2, "D1": D1}])[0]
                D, D2, D1, ytd = D + o["C"], D2 + o["C2"], D1 + o["EI"], ytd + (pay or 1)
            slip = {"year": y, "province": prov, "box18": D1, "box24": min(ytd, e["ei"]["maxInsurable"])}
            xs.append(slip if prov == "QC" else {**slip, "box16": D, "box16A": D2, "P": P, "n": n, "box26": min(ytd, c["yampe"])})
with open(out / "pier.jsonl", "w") as fh:
    for x, o in zip(xs, run_tax(xs, "pier")):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("pier", len(xs), "vectors")
summary["pier.jsonl"] = {"checked against": None, "cases": len(xs)}

# Years of pays for T4 slips: CRA's examples of a move, then pays from the rules, in one
# province or with a move, with a bonus, a part year and low or high pay.
rng = random.Random(2035)
xs = [{"year": 2026, "P": 12, "pays": [{"province": "ON", "I": 3000000}, {"province": "QC", "I": 4000000}]},
      {"year": 2025, "P": 12, "pays": [{"province": "ON", "I": 4500000}, {"province": "QC", "I": 4500000}]}]
for e in amounts:
    if not e["edition"].endswith("-01"):
        continue
    for a, b in (("ON", "ON"), ("QC", "QC"), ("BC", "AB"), ("ON", "QC"), ("QC", "NS")):
        for annual in (2000000, 6500000, 8300000, 15000000):
            P = rng.choice([12, 24, 26])
            n, pays = rng.choice([P, P - 5]), []
            s = {k: 0 for k in ("D", "D2", "D1", "QPIPYTD", "PIYTD", "IEYTD", "DT", "D2T")}
            here = a
            for i in range(n):
                prov = a if i < n // 2 else b
                if prov != here:
                    if "QC" in (a, b):
                        s["DT"], s["D2T"], s["D"], s["D2"] = s["D"], s["D2"], 0, 0
                    here = prov
                x = {"edition": e["edition"], "province": prov, "P": P, "I": annual // P + rng.randint(0, 999),
                     **({k: v for k, v in s.items() if k != "QPIPYTD" or prov == "QC"})}
                if prov == a or "QC" not in (a, b): x = {k: v for k, v in x.items() if k not in ("DT", "D2T")}
                if i == n - 2: x["B"] = 150000
                alone = i == n - 1 and annual == 6500000
                if alone: x.update(LASTI=x["I"], I=0, B=70000)
                if prov == "QC" and "B" in x: x["PR"] = P - i
                o, total = run([x])[0], x["I"] + x.get("B", 0)
                pay = {"province": prov, "I": total, "fedTax": o["fedTax"] + o.get("fedBonus", 0), "provTax": o["provTax"] + o.get("provBonus", 0),
                       "C": o["C"], "C2": o["C2"], "EI": o["EI"], "U1": 2500}
                if alone: pay["alone"] = True
                if prov == "QC": pay["QPIP"] = o["QPIP"]; s["QPIPYTD"] += o["QPIP"]
                pays.append(pay)
                s["D"] += o["C"]; s["D2"] += o["C2"]; s["D1"] += o["EI"]; s["PIYTD"] += total; s["IEYTD"] += total
            xs.append({"year": int(e["edition"][:4]), "P": P, "pays": pays})
y = {"year": 2027, "P": 26}
xs += [{**y, "pays": [{"province": "QC", "I": 100000, "IP": 90000, "RPP": 500, "DONATIONS": 100}]},
       {**y, "pays": [{"province": "QC", "I": 0, "PI": 75000, "IE": 0, "C": 4000}]},
       {**y, "pays": [{"province": "QC", "I": 100000, "IE": 0, "PI": 0}]},
       {**y, "PM": 0, "pays": [{"province": "ON", "I": 100000, "PI": 0, "EI": 1640}]},
       {**y, "pays": [{"province": "ON", "I": 100000, "C": 5750, "alone": True}]}]
# Box 28, the codes, and box 52.
part = lambda prov, I, **k: {"province": prov, "I": I, **k}
for e in amounts:
    if not e["edition"].endswith("-01"):
        continue
    y = {"year": int(e["edition"][:4]), "P": 26}
    for prov in ("ON", "QC"):
        xs += [{**y, "pays": [part(prov, 100000, **z)]} for z in ({"PI": 0}, {"IE": 0}, {"PI": 0, "IE": 0}, {"PI": 0, "C": 100})]
        xs.append({**y, "CPT30": True, "pays": [part(prov, 100000, PI=0)]})
        xs.append({**y, "pays": [part(prov, 0, codes={"66": 500000, "67": 10000})]})
    top = e["ei"]["maxInsurable"]
    xs.append({**y, "pays": [part("ON", top, EI=100), part("BC", 100000)]})
    xs.append({**y, "pays": [part("ON", 100000, RPP=3000, codes={"40": 5000, "38": 2000, "39": 1000, "74": 3000, "87": 100000}),
                             part("ON", 90000, codes={"40": 1, "42": 90000, "32": 700, "33": 700}), part("AB", 5000, codes={"30": 5000, "85": 12345})]})
    xs.append({**y, "pays": [part("ON", 100000, codes={"90": 10000, "91": 5000} if y["year"] < 2026 else {"71": 20000, "96": 120000})]})
    limit = next(l["limit"] for l in json.loads((out / "amounts.json").read_text())["benefitLimits"] if l["year"] == y["year"])
    for plans in ([{"type": "MP", "contributions": 410049}], [{"type": "MP", "contributions": 410000, "forfeitures": 49, "surplus": 1}],
                  [{"type": "DPSP", "contributions": 100000, "paidOut": 99951}], [{"type": "DPSP", "contributions": 100000, "forfeitures": 5, "paidOut": 200000}],
                  *([{"type": "DB", "benefit": b}] for b in (0, 6666, 6667, 6673, 77777, limit - 1, limit, limit + 1)),
                  [{"type": "DB", "benefit": 36000, "offset": 30000}, {"type": "DB", "benefit": 39000, "offset": 30000}, {"type": "MP", "contributions": 5000}]):
        xs.append({**y, "plans": plans, "pays": [part("ON", 100000)]})
        xs.append({**y, "plans": plans, "pays": [part("ON", 100000), part("BC", 200001), part("AB", 33333)]})
    # The limits on the pension adjustment: 18% of earnings, the money purchase limit, and half of it for profit sharing.
    mp = next(l["moneyPurchase"] for l in json.loads((out / "amounts.json").read_text())["benefitLimits"] if l["year"] == y["year"])
    for comp, plans in ((None, [{"type": "MP", "contributions": 18001}]), (20000000, [{"type": "MP", "contributions": mp}]),
                        (20000000, [{"type": "MP", "contributions": mp + 100}]), (20000000, [{"type": "DPSP", "contributions": mp // 2 + 100}]),
                        (5000000, [{"type": "DPSP", "contributions": 900000}, {"type": "DB", "benefit": 30000}]), (0, [{"type": "DB", "benefit": 30000}])):
        xs.append({**y, "plans": plans, "pays": [part("ON", 100000)], **({} if comp is None else {"compensation": comp})})
    xs.append({**y, "plans": [{"type": "MP", "contributions": 50000}], "died": True, "pays": [part("ON", 100000)]})
    xs.append({**y, "plans": [{"type": "MP", "contributions": 50000}], "pays": [part("ON", 0), part("BC", 0)]})
    # Moves each way, once and more.
    xs += [{**y, "pays": [part(a, 2500000) for a in z]} for z in (("ON", "QC"), ("QC", "ON"), ("ON", "QC", "ON"), ("QC", "QC", "ON", "ON"), ("QC", "ON", "QC", "AB", "QC"))]
    # RL-1 slips: each box on both sides of its limits, and what goes in the blank boxes.
    q, qc = part("QC", 1000000), e["quebec"]
    for x in ({"PI": e["cpp"]["ympe"] + 1}, {"PI": e["cpp"]["ympe"] + 1, "C2": 1}, {"PI": e["cpp"]["yampe"] + 1, "C2": 1}, {"IP": qc["qpipMaxInsurable"]},
              {"IP": qc["qpipMaxInsurable"] + 1}, {"QI": 1200000, "boxes": {"J": 200000, "M": 900000, "S": 60000, "T": 40000}, "provTax": 90000},
              {"O": {"RJ": 500000}}, {"O": {"RJ": 1000000, "RC": 500000}, "boxes": {"Q": 7000}},
              {"boxes": {"R": 3100000}, "O": {"RJ": 500000}, "rl1Codes": {"R-1": 2600000}}, {"RPP": 3000, "rl1Codes": {"D-1": 1000, "D-2": 2000, "G-1": 418905}},
              {"QI": 30000, "boxes": {"J": 10000, "W": 20000}, "rl1Codes": {"211": 30000}}):
        xs.append({**y, "pays": [{**q, **x}]})
    xs.append({**y, "pays": [{**q, "boxes": {"J": 100}}, {**q, "boxes": {"J": 50, "V": 1}}, part("ON", 7000000, C=350000, C2=100), {**q, "C": 60000, "C2": 5}]})
    # Dental benefits, and workers who are not employees.
    xs += [{**y, "dental": d, "pays": [part("ON", 100000), part("BC", 100000)]} for d in (1, 2, 3, 4, 5)]
    for prov in ("ON", "QC"):
        w = lambda work, *pays, **k: xs.append({"year": y["year"], "P": 52, "work": work, **k, "pays": [{**part(prov, 0), **p} for p in pays]})
        w(11, {"codes": {"81": 150000}, "PI": 150000, "IE": 150000, "C": 8000, "EI": 2000})
        w(11, {"codes": {"81": 150000}, "PI": 150000, "C": 8000, "fedTax": 20000})
        for work, code in ((12, "82"), (13, "83")):
            w(work, *({"codes": {code: 90000}, "days": d, "EI": 500} for d in range(8)), dental=1)
            w(work, {"codes": {code: 9000000}, "IE": 8000000, "EI": 100000})
            w(work, {"codes": {"88": 90000}, "days": 0}, CPT30=True)
        w(17, {"catch": {"type": 1, "gross": 120000}, "EI": 1400})
        w(17, *({"catch": {"type": 1, "gross": 100000, "crew": 25500, "share": s}} for s in (6000, 4000)), {"catch": {"type": 2, "gross": 85000, "share": 1500}})
        w(17, {"catch": {"type": 2, "gross": 10000}, "codes": {"78": 10000}, "fedTax": 2000}, {"catch": {"type": 1, "gross": 10001, "wages": 1, "share": 3333}})
        w(17, {"catch": {"type": 1, "gross": 1000, "crew": 700, "wages": 100}}, {"codes": {"78": 30000000, "79": 20000000}})
        # Employees with an employment code, and in Quebec the RL-1 slips of workers who are not employees.
        w(14, {"I": 80000, "IE": 100000, "C": 4000, "EI": 1600}, {"I": 100000, "IE": 0, "C": 5000})
        w(15, {"I": 80000, "C": 4000, "EI": 1300})
    for place in ("US", "ZZ"):
        xs.append({"year": y["year"], "P": 52, "work": 16, "pays": [{"province": place, "I": 0, "PI": 200000, "C": 11000}] * 3})
        xs.append({"year": y["year"], "P": 52, "work": 16, "pays": [{"province": place, "I": 200000, "IE": 0, "C": 11000, "fedTax": 100}]})
    w(12, {"codes": {"82": 90000}, "O": {"RD": 80000}, "provTax": 9000}, {"codes": {"82": 90000}})
    w(13, {"codes": {"83": 90000}, "O": {"RD": 80000, "RM": 1000}, "EI": 900})
    w(17, {"catch": {"type": 1, "gross": 120000}, "O": {"RD": 120000}, "provTax": 100, "QPIP": 400, "EI": 1200})
with open(out / "t4.jsonl", "w") as fh:
    for x, o in zip(xs, run_tax(xs, "t4")):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("t4", len(xs), "vectors")
summary["t4.jsonl"] = {"checked against": None, "cases": len(xs)}

# T4 summaries: the balance on both sides of 0, and random accounts.
rng = random.Random(2037)
xs = [{"year": 2026, "box16": 100, "box18": 5, "paid": p} for p in (0, 211, 212, 213)] + [{"year": 2024}]
for _ in range(40):
    x = {"year": rng.choice([2024, 2025, 2026, 2027]), "box14": rng.randint(0, 10**9), "box16": rng.randint(0, 10**7), "box16A": rng.randint(0, 10**6), "box18": rng.randint(0, 10**7),
         "box20": rng.randint(0, 10**7), "box22": rng.randint(0, 10**8), "box52": 100 * rng.randint(0, 10**5), "ER": rng.choice([14000, 12340])}
    xs.append({**x, "paid": 2 * x["box16"] + 2 * x["box16A"] + x["box18"] * 12 // 5 + x["box22"] + rng.randint(-5000, 5000)})
for x in xs: x["paid"] = max(0, x.get("paid", 0))
with open(out / "t4-summary.jsonl", "w") as fh:
    for x, o in zip(xs, run_tax(xs, "t4-summary")):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("t4-summary", len(xs), "vectors")
summary["t4-summary.jsonl"] = {"checked against": None, "cases": len(xs)}

# RL-1 summaries: payrolls on both sides of each limit, then random employers.
rng = random.Random(2036)
xs = []
for year in (2025, 2026, 2024):
    b = {"year": year, "A": 250000000, "HSFPAYROLL": 250000000, "labour": 240000000}
    for p in (0, 99999999, 100000000, 100000001, 199999999, 200000000, 200000001, 779999999, 780000000, 780000001):
        for sector in ("general", "primary", "public"):
            xs.append({**b, "A": p, "HSFPAYROLL": p, "labour": p, "HSFSECTOR": sector})
    xs += [{**b, "training": 2000000, "trainingCarried": 300000}, {**b, "training": 2500000}, {**b, "training": 2500001}, {**b, "certificate": True, "training": 5},
           {**b, "trainingPay": 200000000, "training": 300000, "trainingCarried": 150000}, {**b, "project": 50000000}, {**b, "HSFPAY": 240000001, "HSFPAYROLL": 900000000}]
    top = {2024: 9400000, 2025: 9800000, 2026: 10300000}[year]
    if year == 2024:
        xs += [{**b, "labourType": t, "labour": x} for t, x in ((1, 240000000), (2, 1000), (3, 999), (4, [top + 1]))]
    xs += [{**b, "labour": x} for x in ([], [top - 1, top, top + 1], [5000000, 20000000])]
    if year == 2026:
        xs += [{**b, "HSFEXEMPT": x, "HSFPAY": pay} for x in ("full", "half") for pay in (250000000, 250000001)]
    for _ in range(40):
        A = rng.randint(1000000, 1000000000)
        x = {"year": year, "A": A, "BA": A * 6 // 100, "BB": rng.randint(0, A // 200), "H": A * 4 // 1000, "I": A * 9 // 10, "E": A // 8,
             "tax25": rng.randint(0, 100000), "tax2": rng.randint(0, 100000), "HSFPAYROLL": A + rng.choice([0, rng.randint(0, 500000000)]),
             "HSFSECTOR": rng.choice(["general", "primary", "public"]), "labour": A * 95 // 100, "training": rng.randint(0, A // 80), "trainingCarried": rng.randint(0, 500000)}
        xs.append({**x, "paidQPP": 2 * x["BA"] + rng.randint(-1000, 1000), "paidQPIP": A // 100, "paidTax": x["E"], "paidHSF": A * rng.randint(1, 4) // 100, "paidLabour": rng.choice([0, 1000])})
with open(out / "rl1-summary.jsonl", "w") as fh:
    for x, o in zip(xs, run_tax(xs, "rl1-summary")):
        fh.write(json.dumps({"input": x, "expected": o}) + "\n")
print("rl1-summary", len(xs), "vectors")
summary["rl1-summary.jsonl"] = {"checked against": None, "cases": len(xs)}

# The clergy residence deduction, and past service pension adjustments.
rng = random.Random(2038)
xs = [{"income": 5300000, "months": m, "cost": x} for m in (0, 1, 10, 12) for x in (0, 100000, 1766666, 1766667, 1766668)]
xs += [{"income": 5450000, "months": 12, "provided": 1950000}, {"income": 1000000, "months": 12, "provided": 800000, "cost": 900000}, {"income": 500000, "months": 12, "cost": 5000, "claimed": 6000}]
for _ in range(40):
    i = rng.randint(0, 9000000)
    xs.append({"income": i, "months": rng.randint(0, 12), "cost": rng.randint(0, 3000000), "claimed": rng.choice([0, rng.randint(0, 500000)]), "provided": rng.choice([0, rng.randint(0, i)])})
many = {"clergy": xs}
# The territories' payroll tax for a year: around $5,000 of share, around half of the days, and all the year inside.
xs = [{"remuneration": r} for r in (0, 1, 499999, 500000, 500001, 12345678)]
for r, d, n in ((4000000, 30, 240), (4000800, 30, 240), (4000000, 0, 240), (9000000, 119, 240), (9000000, 120, 240), (9000000, 121, 240), (500000, 365, 365), (700001, 1, 3)):
    xs += [{"remuneration": r, "days": d, "employed": n}, {"remuneration": r, "days": d, "employed": n, "outside": True}, {"remuneration": r, "days": d, "employed": n, "outside": False}]
for _ in range(40):
    n = rng.randint(1, 366)
    xs.append({"remuneration": rng.randint(0, 20000000), "days": rng.randint(0, n), "employed": n, **rng.choice([{}, {"outside": True}, {"outside": False}])})
many["territorial"] = xs
xs = []
for year in (2024, 2025, 2026, 2027):
    e = {"year": year, "years": [{"year": y, "before": 40000 + y, "after": 60000 + y} for y in (1995, 1996, 1997, 2010, 2023)]}
    up = {**e, "years": [{"year": y, "after": 500000} for y in range(1996, 2020)]}
    xs += [e, {**e, "transfers": 100000, "excess": 5}, {**e, "transfers": 10**9}, up, {**up, "method": "modified", "paid": 850000, "nonVested": 350000}]
    xs += [{**e, "years": [{"year": 2010, "before": 198000, "after": 180000}], "method": "modified", "paid": p, "nonVested": 350000} for p in (850000, 5)]
    xs += [{**up, "method": "individual", "room": r, "assets": a, "service": 24, "age": g, "liability": l} for r in (2000000, -5000000) for a in (90000000, 200000000) for g, l in ((59, 92938700), (30, 50000000))]
    # The savings of an individual plan, where the cents of assets x years / (age - 18) round up to 50: by 2, 3 and 35.
    xs += [{"year": year, "years": [{"year": 2020}], "method": "individual", "room": 0, "age": g, "service": s, "assets": v, "liability": l}
           for g, s, v, l in ((20, 1, 99, 100000), (21, 1, 149, 100000), (60, 10, 3500174, 5000000))]
    for _ in range(25):
        ys = [{"year": y, "before": rng.randint(0, 200000), "after": rng.randint(100000, 450000)} for y in range(rng.randint(1995, 2023), 2024)]
        xs.append({"year": year, "years": ys, "transfers": rng.choice([0, rng.randint(0, 5000000)]), "room": rng.randint(-1000000, 6000000), "accumulated": rng.choice([0, 100000]), "withdrawals": rng.choice([0, 50000]), "reversal": rng.choice([0, 70000])})
many["pspa"] = xs
for kind, xs in many.items():
    with open(out / f"{kind}.jsonl", "w") as fh:
        for x, o in zip(xs, run_tax(xs, kind)):
            fh.write(json.dumps({"input": x, "expected": o}) + "\n")
    print(kind, len(xs), "vectors")
    summary[f"{kind}.jsonl"] = {"checked against": None, "cases": len(xs)}
(out / "disagreements.json").write_text(json.dumps(dict(sorted(disagreements.items(), key=lambda kv: -kv[1]["cases"])), indent=2) + "\n")
# The files of errors are written by hand, and scripts/test_oracle.py checks them.
for name in ("errors.jsonl", "payroll-tax-errors.jsonl", "pier-errors.jsonl", "t4-errors.jsonl", "t4-summary-errors.jsonl", "rl1-summary-errors.jsonl", "clergy-errors.jsonl", "pspa-errors.jsonl", "territorial-errors.jsonl"):
    summary[name] = {"checked against": None, "cases": len((out / name).read_text().splitlines())}
(out / "summary.json").write_text(json.dumps({"specVersion": spec_version, "files": summary}, indent=2) + "\n")
