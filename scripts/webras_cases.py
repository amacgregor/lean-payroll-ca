"""Reads the WebRAS results in webras/*.csv as oracle inputs.

Both gen_webras_tests.py and export_vectors.py use this, so a case means the
same thing in the Lean tests and in the vectors. A row that contradicts itself
stops the script.
"""
import csv, json, pathlib, re, subprocess

root = pathlib.Path(__file__).resolve().parent.parent
amounts = {e["edition"]: e for e in json.loads((root / "vectors/amounts.json").read_text())["editions"]}
cents = lambda v: int(round(float(v) * 100)) if v else 0
half = lambda n, d: (2 * n + d) // (2 * d)

# oracle field -> column, in the two layouts
FIRST = {"I": "gross pay", "F": "RRSP/RPP", "B": "bonus", "PIYTD": "pensionable pay so far", "D": "QPP so far", "D2": "QPP2 so far"}
MORE = {"I": "gross pay", "F": "RRSP/RPP from pay", "B": "bonus", "F3": "RRSP/RPP from bonus", "QE": "personal credits E",
        "QJ": "deductions J", "QK1": "credits K1", "QL": "extra tax L", "QQ": "fund shares Q", "B1": "earlier: bonuses",
        "D": "earlier: QPP", "D2": "earlier: QPP2", "QPIPYTD": "earlier: QPIP"}
EMPLOYER = {"employerQPIP": "employer QPIP", "HSFRATE": "health services fund rate", "HSF": "health services fund"}
RESULTS = {"qcTax": "tax on pay", "qcBonus": "tax on bonus", "QPP": "QPP", "QPP2": "QPP2", "QPIP": "QPIP"}
# our name for a result -> the oracle's
OUTPUT = {"qcTax": "provTax", "qcBonus": "provBonus", "QPP": "C", "QPP2": "C2"}

FUND = re.compile(r"fund rate (\d+(?:\.\d+)?)% \(\$(\d+\.\d\d)\)", re.I)

def both(xs):
    """Each input's result as WebRAS does it, and by the published rules."""
    lines = "".join(json.dumps({"province": "QC", **x, "rules": r}) + "\n" for r in ("webras", "published") for x in xs)
    out = subprocess.run([root / ".lake/build/bin/oracle"], input=lines, capture_output=True, text=True, check=True)
    res = [json.loads(l) for l in out.stdout.splitlines()]
    for x, o in zip(xs * 2, res):
        assert "error" not in o, (x, o)
    return list(zip(res[:len(xs)], res[len(xs):]))

def edition(text, periods, period):
    """The edition for a pay date: 2027-01-15, or "period 13 of 2027"."""
    if m := re.fullmatch(r"(\d{4})-(\d\d)-\d\d", text):
        date = m[0][:7]
    elif m := re.fullmatch(r"period (\d+) of (\d{4})", text):
        if int(m[1]) != period:
            raise ValueError(f"pay date says period {m[1]}, the row says {period}")
        date = f"{m[2]}-{(12 * (period - 1)) // periods + 1:02}"
    else:
        raise ValueError(f"pay date {text!r} is not understood")
    on_file = [e for e in sorted(amounts) if e[:4] == date[:4] and e <= date]
    if not on_file:
        raise ValueError(f"no edition for {date}")
    return on_file[-1]

def accrued(r, e, earlier):
    """Additional QPP on earlier pay and on earlier bonuses. WebRAS calculates
    them from the QPP totals, and shows the part of the QPP that was on
    bonuses. The amounts in the row come from adding each pay's rounded amount,
    so they can be a little different."""
    q = amounts[e]["quebec"]
    on_bonus = [r["WebRAS: earlier QPP on bonuses"], r["WebRAS: earlier QPP2 on bonuses"]]
    if bool(cents(r["earlier: bonuses"])) != all(on_bonus):
        raise ValueError("a row with earlier bonuses, and no other, needs the QPP and QPP2 on them")
    b, b2 = map(cents, on_bonus)
    share = lambda c: half((q["qppRate"] - q["qppBaseRate"]) * c, q["qppRate"])
    csa = share(cents(r["earlier: QPP"]) - b) + cents(r["earlier: QPP2"]) - b2
    csb = share(b) + b2
    for got, k in ((csa, "earlier: additional QPP on pay"), (csb, "earlier: additional QPP on bonuses")):
        if abs(got - cents(r[k])) > earlier:
            raise ValueError(f"{k} is {r[k]}, but the QPP totals give {got / 100:.2f}")
    return csa, csb

def cases():
    """Yields name, note, oracle input, WebRAS's results. Pay that varies has
    `variable`: the year-to-date totals for the tax."""
    for f in sorted((root / "webras").glob("*.csv")):
        if f.stem.startswith("lump-alone"):
            continue  # not replayed yet: see gen_webras_gaps2.py
        if f.stem.startswith("gaps"):
            for r in csv.DictReader(f.open()):
                if r["WebRAS: tax on pay"] or FUND.search(r["WebRAS: notes"]):
                    yield gap(f.stem, r)
            continue
        more = f.stem.startswith("more")
        for r in csv.DictReader(f.open()):
            if not r.get("WebRAS: tax on pay" if not f.stem.endswith("fund-rate") else "WebRAS: health services fund rate"):
                continue
            try:
                if f.stem.endswith("fund-rate"):
                    yield fund_rate(f.stem, r)
                    continue
                yield read(f.stem, more, r)
            except ValueError as err:
                raise SystemExit(f"{f.name}, case {r['case']}: {err}")

def request(case):
    """The case as one oracle request. The `oracle input` column of `gaps-1.csv` was
    written for an earlier form of the oracle, with the tax as a separate call."""
    x = dict(case["input"])
    if v := case.get("variable"):
        x.update(option2=True, n=v["n"], IYTD=v["GYTD"] - x["I"], CSAYTD=v["CSA1"], QM=v["M"])
    if "COM" in x:
        pay = x.pop("PAY")
        x.update(option2=True, I=pay + x["COM"], IYTD=x.pop("GYTD") - pay, QM=x.pop("M", 0))
    if "DT" in x or "D2T" in x:
        x.setdefault("IEYTD", x.get("PIYTD", 0))
    if "QPIPYTD" in x and x.get("QPIPX"):
        del x["QPIPYTD"]
    return x

def gap(stem, r):
    """A row that has its own oracle input. With a commission there are two runs:
    `contributions` is the oracle input for QPP and QPIP."""
    x = json.loads(r["oracle input"])
    w = {k: cents(r["WebRAS: " + c]) for k, c in RESULTS.items() if r["WebRAS: " + c]}
    if "HSFPAYROLL" in x:
        m = FUND.search(r["WebRAS: notes"])
        if not m:
            raise SystemExit(f"{stem}, case {r['case']}: no fund rate in the notes")
        # With the exemption WebRAS shows the rate after it, so only the amount is compared.
        w.update(HSF=cents(m[2]), **({} if "HSFEXEMPT" in x else {"HSFRATE": cents(m[1])}))
    case = {"name": f"{stem}, case {r['case']}", "note": r["what it checks"], "input": x, "webras": w}
    if "COM" in x:
        case["contributions"] = {k: x[k] for k in ("edition", "province", "P", "PIYTD", "D") if k in x} | {"I": x["PAY"] + x["COM"]}
    return case

def fund_rate(stem, r):
    """A row where only the health services fund rate was entered."""
    e = stem[6:13]
    if e not in amounts:
        raise ValueError(f"edition {e}")
    x = {"edition": e, "province": "QC", "P": int(r["pay periods"]), "I": cents(r["gross pay"]),
         "HSFPAYROLL": cents(r["total payroll"]), "HSFSECTOR": r["sector"]}
    return {"name": f"{stem[6:]}, case {r['case']}", "note": "", "input": x,
            "webras": {"HSFRATE": cents(r["WebRAS: health services fund rate"])}}

def read(stem, more, r):
    P = int(r["pay periods"])
    n = int(r["this period"]) if more else 1
    e = edition(r["pay date"], P, n) if more else stem[6:13]
    if e not in amounts or not 1 <= n <= P:
        raise ValueError(f"edition {e}, period {n} of {P}")
    x = {"edition": e, "province": "QC", "P": P}
    x.update({k: cents(r[c]) for k, c in (MORE if more else FIRST).items() if cents(r[c])})
    case = {"name": f"{stem if more else stem[6:]}, case {r['case']}", "note": r["note"] if more else "", "input": x,
            "webras": {k: cents(r["WebRAS: " + c]) for k, c in RESULTS.items() if k != "qcBonus" or r["bonus"]}}
    if cents(r.get("total payroll")):
        x["HSFPAYROLL"], x["HSFSECTOR"] = cents(r["total payroll"]), r["sector"]
        case["webras"].update({k: cents(r["WebRAS: " + c]) for k, c in EMPLOYER.items()})
    if not more and cents(r.get("QPIP so far")):
        x["QPIPYTD"] = cents(r["QPIP so far"])
    if more:
        pay = cents(r["earlier: pay"])
        if pay + x.get("B1", 0):
            x["PIYTD"] = pay + x.get("B1", 0)
        csa, csb = accrued(r, e, n - 1)
        if csb:
            x["F5BYTD"] = csb
        if r["group"] == "pay that varies":
            case["variable"] = {"n": n, "GYTD": pay + x["I"], "CSA1": csa, "M": cents(r["earlier: Quebec tax withheld"])}
        elif r["bonus"]:
            x.update(PR=P - n + 1, G1=pay, H1=cents(r["earlier: worker deduction"]), CSA1=csa)
    return case
