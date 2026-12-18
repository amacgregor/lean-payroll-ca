"""Tests the oracle program itself: the input it refuses (vectors/errors.jsonl), the
edition for a date (vectors/editions.json), known results, and that it answers each
line before it reads the next.

    lake build oracle && python3 scripts/test_oracle.py
"""
import json, pathlib, select, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
oracle = str(root / ".lake/build/bin/oracle")
p = subprocess.Popen([oracle], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)

def ask(x):
    p.stdin.write(json.dumps(x) + "\n")
    p.stdin.flush()
    if not select.select([p.stdout], [], [], 5)[0]:
        p.kill()
        sys.exit(f"no answer within 5 seconds: {x}")
    return json.loads(p.stdout.readline())

on = {"edition": "2027-01", "province": "ON", "P": 26, "I": 200000}
qc = {**on, "province": "QC"}
com = {"edition": "2027-01", "province": "MB", "I1": 50000000, "E": 0, "G": 1000000}
ret = {**on, "RETRO": 100000, "RETRON": 5}
opt = {**on, "option2": True, "n": 3, "IYTD": 400000}
var = {**qc, "option2": True, "n": 6, "IYTD": 1000000}
dated = lambda *d: {**{k: v for k, v in on.items() if k != "edition"}, "date": list(d)}

without = lambda x, k: {a: b for a, b in x.items() if a != k}

refused = [json.loads(l) for l in (root / "vectors/errors.jsonl").read_text().splitlines()]
accepted = [on, qc, com, var, ret, opt, {**opt, "province": "QC", "B": 5000}, {**ret, "province": "QC"}, {**on, "PM": 12}, {**on, "PM": 0}, {**on, "B": 100000, "F3": 90000},
            without(ret, "RETRON"), {**ret, "B1": 100}, {**com, "province": "QC"}, {**com, "province": "QC", "P": 26, "n": 5}, {**var, "COM": 100000, "COMPCT": 8000},
            {**on, "rules": ["oneCent"]}, {**on, "rules": []}, {**on, "rules": "published"}, {**qc, "rules": "webras"}, {**on, "DT": 5, "rules": "pdoc"},
            dated(2024, 2, 29), dated(2027, 12, 31)]
for case in refused:
    a = ask(case["input"])
    assert a == {"error": case["error"]}, (case, a)
    assert "error" not in ask(on)  # an error does not stop the next answer
for x in accepted:
    assert "error" not in ask(x), (x, ask(x))

# A date gives the same result as the edition it belongs to, or is refused.
for row in json.loads((root / "vectors/editions.json").read_text())["dates"]:
    a = ask(dated(*row["date"]))
    assert a == (ask({**on, "edition": row["edition"]}) if row["edition"] else {"error": "no edition on file for that date"}), (row, a)

# By T4127 an increase is a bonus, for every kind of input.
for x in (on, qc, {**on, "P": 12, "I": 30000}, {**qc, "PIYTD": 8000000, "D": 400000}):
    assert ask({**x, "RETRO": 300000, "RETRON": 7, "F3": 5000}) == ask({**x, "B": 300000, "F3": 5000}), x

# Results confirmed by PDOC: the flat tax is on the amount less F3, and a
# retroactive increase is tested against $5,000 with one period's share.
low = {**on, "P": 12, "I": 30000}
for x, want in (({"B": 100000, "F3": 20000}, (8000, 4000)), ({"RETRO": 60000, "RETRON": 2}, (0, 0)),
                ({"RETRO": 300000, "RETRON": 60}, (30000, 15000))):
    a = ask({**low, **x, "rules": "pdoc"})
    assert (a["fedBonus"], a["provBonus"]) == want, (x, a)

# The fund credits are not in PDOC. Worked by hand from T4127: 15% of $4,000 is
# $600 a year; 15% of $10,000 is over the $750 limit; 17.5% of $4,000 is $700.
sk = {"edition": "2027-01", "province": "SK", "P": 12, "I": 600000}
base = ask(sk)
for x, fed, prov in (({"FUND": 400000}, 5000, 0), ({"FUND": 1000000}, 6250, 0), ({"FUNDP": 400000}, 0, 5833), ({"FUNDP": 1000000}, 0, 7292)):
    a = ask({**sk, **x})
    assert abs(base["fedTax"] - a["fedTax"] - fed) <= 1 and abs(base["provTax"] - a["provTax"] - prov) <= 1, (x, a)
# In Quebec the abatement is on the tax before the fund credit.
a, b = ask({**qc, "P": 12, "I": 600000}), ask({**qc, "P": 12, "I": 600000, "FUND": 1000000})
assert a["T1"] - b["T1"] == 75000, (a, b)
# Extra tax only comes off the take-home pay.
a, b = ask(on), ask({**on, "L": 5000})
assert (b["tax"] - a["tax"], a["netPay"] - b["netPay"]) == (0, 5000), (a, b)

# Option 2 over whole years. PDOC does not have it, so this compares it with
# Option 1: on steady pay the year's tax must be the same to within a dollar,
# and on any pay the year's tax must be the annual tax of the last period.
def year(base, pays, bonuses={}):
    quebec = base["province"] == "QC"  # M and M1 are the federal tax there, and QM is Quebec's
    s = dict.fromkeys((*["QM"] * quebec, "IYTD", "F5AYTD", "M", "M1", "B1", "F5BYTD", "D", "D2", "D1", "PIYTD"), 0)
    for n, pay in enumerate(pays, 1):
        B = bonuses.get(n, 0)
        a = ask({**base, "I": pay, "P": len(pays), "n": n, "option2": True, "B": B, **s})
        assert "error" not in a, a
        for k, v in (("IYTD", pay), ("F5AYTD", a["F5A"]), ("M", a["fedTax" if quebec else "tax"]), ("M1", a["fedBonus" if quebec else "bonusTax"]), *[("QM", a.get("provTax", 0) + a.get("provBonus", 0))] * quebec, ("B1", B), ("F5BYTD", a["F5B"]),
                     ("D", a["C"]), ("D2", a["C2"]), ("D1", a["EI"]), ("PIYTD", pay + B)):
            s[k] += v
    return s["M"] + s["M1"], a["annualTax"], s.get("QM", 0)
for prov in ("ON", "BC", "AB", "YT", "QC"):
    base = {"edition": "2027-01", "province": prov}
    total, annual, quebec = year(base, [230000] * 26)
    one = ask({**base, "P": 26, "I": 230000})
    assert total == annual and abs(total + quebec - 26 * one["tax"]) <= 100, (prov, total, annual, quebec, one)
    total, annual, quebec = year(base, [150000 + 20000 * (n % 9) for n in range(24)], {12: 300000})
    assert total == annual, (prov, total, annual)

# A move between Quebec and another province: T4127's example for EI, and an
# employee who paid the first plan's whole maximum pays nothing into the second.
example = {"edition": "2027-01", "province": "QC", "P": 1, "I": 5000000, "IEYTD": 3000000, "D1": 49200, "DT": 1}
assert (ask(example)["EI"], ask({**example, "rules": "pdoc"})["EI"]) == (52632, 42132)
for prov, full in (("ON", 461160), ("QC", 420900)):
    a = ask({"edition": "2027-01", "province": prov, "P": 12, "I": 900000, "PIYTD": 8740000, "IEYTD": 7080000, "DT": full, "D2T": 42800})
    assert (a["C"], a["C2"]) == (0, 0), a

# Exemptions and pension income. An exempt employee's year-to-date amounts for the
# plan change nothing, for every kind of pay.
for x in (on, qc, com, {**com, "province": "QC"}, ret, {**on, "B": 100000}, opt, {**opt, "province": "QC"}):
    a = ask({**x, "CPPX": True, "EIX": True})
    b = ask({**x, "CPPX": True, "EIX": True, "D": 100000, "D2": 5000, "PIYTD": 8000000, "D1": 40000})
    assert a == b and (a["C"], a["C2"], a["EI"], a["employerEI"]) == (0, 0, 0, 0), (x, a, b)
    a = ask({**x, "PENSION": True})
    assert (a["C"], a["C2"], a["EI"], a.get("QPIP", 0)) == (0, 0, 0, 0), (x, a)
# Saying what is already the default changes nothing.
for x in (on, qc, ret, {**on, "B": 100000}, {**qc, "B": 100000}):
    assert ask(x) == ask({**x, "PI": x["I"], "IE": x["I"], "GROSS": x["I"], "CASH": x["I"]} if "B" in x or "RETRO" in x or x is on else {**x, "PI": x["I"], "IE": x["I"], "IP": x["I"], "QI": x["I"], "GROSS": x["I"]}), x
# A benefit that is not cash is taxed, and is not part of the take-home pay.
a, b = ask({**on, "I": 220000}), ask({**on, "I": 220000, "CASH": 200000})
assert a["tax"] == b["tax"] and a["netPay"] - b["netPay"] == 20000, (a, b)
# Form TP-1015.R.13.1-V: 80% of the commission is counted, so $400 less of $2,000.
a = ask({**var, "COM": 200000, "COMPCT": 8000})
b = ask({**var, "QI": 160000, "PI": 200000, "IE": 200000, "IP": 200000})
assert a["G"] == b["G"] == 1160000 and (a["provTax"], a["C"], a["QPIP"]) == (b["provTax"], b["C"], b["QPIP"]), (a, b)
# A Form TD1X commission has the same Quebec tax as the same pay by Option 2.
a = ask({"edition": "2027-01", "province": "QC", "I1": 5200000, "G": 200000, "P": 26, "n": 6, "QIYTD": 1000000, "QM": 90000})
b = ask({**var, "QM": 90000, "IYTD": 1000000})
assert a["provTax"] == b["provTax"] and a["fedTax"] != 0, (a, b)
# The parts add up, for every kind of pay.
for x in (on, qc, ret, com, {**on, "B": 100000}, {**qc, "B": 100000}, var, {**com, "province": "QC", "P": 26, "n": 5}):
    for rules in ("published", "pdoc", "webras"):
        a = ask({**x, "rules": rules})
        pay = x.get("I", x.get("G")) + x.get("B", x.get("RETRO", 0))
        assert a["tax"] == a["fedTax"] + a["provTax"] and a.get("bonusTax", 0) == a.get("fedBonus", 0) + a.get("provBonus", 0), (x, a)
        assert a["netPay"] == pay - a["tax"] - a.get("bonusTax", 0) - a["C"] - a["C2"] - a["EI"] - a.get("QPIP", 0), (x, a)
# All of PDOC's departures by name are the same as "pdoc".
pdoc = ["oneCent", "qppToZero", "bonusRoundedApart", "noBonusCppUnderExemption", "creditByEarnings", "bonusStepCredit", "commissionCredit", "moveCredit",
        "moveEi", "retroSpread", "retroYukon", "bcReductionBeforeHD", "wholePay", "peiThreshold"]
for x in (on, qc, com, ret, {**on, "P": 52, "I": 6731, "B": 1000000}):
    assert ask({**x, "rules": pdoc}) == ask({**x, "rules": "pdoc"}), x

# Results confirmed by WebRAS, and formula claims on a commission.
a = ask({**qc, "I": 441197, "B": 100, "rules": "webras"})
assert (a["provBonus"], a["C"]) == (0, 26954), a
for rules, C in (("webras", 188891), ("published", 188891), ("pdoc", 0)):
    a = ask({**qc, "P": 52, "I": 5000, "B": 3000000, "rules": rules})
    assert a["C"] == C and (rules != "webras" or a["provBonus"] == 157229), (rules, a)
a, b = ask({**com, "formulaClaims": True}), ask({**com, "TC": 1521400, "TCP": 0})
assert a == b and a["provTax"] == 161460, (a, b)

# The payroll tax of the territories: on all the pay, with benefits and a lump sum. PDOC
# leaves it out.
nu = {**on, "province": "NU"}
for x, want in ((nu, 4000), ({**nu, "province": "NT", "B": 100000}, 6000), ({**nu, "I": 0, "IE": 200000}, 4000), ({**nu, "PTPAY": 50000}, 1000),
                ({**nu, "PTPAY": 0}, 0), ({**nu, "PENSION": True}, 0), ({**on, "PTPAY": 50000}, 1000), ({**nu, "I": 1025}, 21), (on, None),
                ({**nu, "rules": "pdoc"}, None)):
    a, b = ask(x), ask({**x, "PTPAY": 0})
    assert a.get("payrollTax") == want and b["netPay"] - a["netPay"] == (want or 0), (x, a)

# A bonus with no regular pay has almost the same tax as one with the most recent pay:
# the CPP exemption and F5A are different, which matters more if the bonus crosses a
# bracket, so these do not. CPP is on all of the bonus.
for prov in ("ON", "BC", "YT", "QC"):
    for last, B in ((260000, 100000), (330000, 300000), (800000, 500000)):
        base = {**on, "province": prov, "B": B}
        a, b = ask({**base, "I": 0, "LASTI": last}), ask({**base, "I": last})
        assert a["tax"] == 0 and abs(a["bonusTax"] - b["bonusTax"]) <= 400, (prov, last, B, a["bonusTax"], b["bonusTax"])
        rate = 630 if prov == "QC" else 575
        assert a["C"] == (2 * rate * B + 10000) // 20000, a
        assert a["bonusTax"] > ask({**base, "I": 0, "LASTI": 0})["bonusTax"], a
assert "error" not in ask({**on, "I": 0, "B": 100000, "rules": "pdoc"})
# The fund's exemption: no change in the rate (2.4176%, rounded to 2.42%), and half or
# none of the contribution.
fund = {**qc, "HSFPAYROLL": 300000000}
a = [ask({**fund, "HSFEXEMPT": k}) for k in ("none", "half", "full")]
assert [x["HSF"] for x in a] == [4840, 2420, 0] and len({x["HSFRATE"] for x in a}) == 1 and a[0] == ask(fund), a
# Workers' compensation: $1.30 for each $100 of $2,000, then up to the maximum. Only the employer pays.
a, b = ask({**on, "WCBRATE": 1300}), ask({**on, "WCBRATE": 1300, "WCBYTD": 12670000 - 50000})
assert (a["WCB"], b["WCB"], b["WCBBASE"], a["netPay"]) == (2600, 650, 50000, ask(on)["netPay"]), (a, b)

p.stdin.close()
assert p.wait(5) == 0

def taxes(xs, mode="payroll-tax"):
    out = subprocess.run([oracle, mode], input="\n".join(map(json.dumps, xs)) + "\n", capture_output=True, text=True, check=True).stdout
    return [json.loads(l) for l in out.splitlines()]
bad = [json.loads(l) for l in (root / "vectors/payroll-tax-errors.jsonl").read_text().splitlines()]
for case, a in zip(bad, taxes([c["input"] for c in bad]), strict=True):
    assert a == {"error": case["error"]}, (case, a)
refused += bad
bad = [json.loads(l) for l in (root / "vectors/pier-errors.jsonl").read_text().splitlines()]
for case, a in zip(bad, taxes([c["input"] for c in bad], "pier"), strict=True):
    assert a == {"error": case["error"]}, (case, a)
refused += bad
# T4 slips, for $52,000 in 2027. The yearly CPP is (52000 - 3500) * 5.75% and EI is 1.64%.
# 26 pays are a few cents from it. With 27 pays and the exemption for 26, the employee has
# one exemption too many, and CPP is short by 5.75% of it, less rounding.
for n, low, high in ((15, 0, 8), (26, 0, 13), (27, 760, 788)):
    pay = 200000
    one = json.loads(subprocess.run([oracle], input=json.dumps({"edition": "2027-01", "province": "ON", "P": 26, "I": pay}), capture_output=True, text=True, check=True).stdout)
    slip = {"year": 2027, "province": "ON", "P": 26, "n": n, "box26": n * pay, "box24": n * pay, "box16": n * one["C"], "box18": n * one["EI"]}
    a, = taxes([slip], "pier")
    assert low <= a["shortC"] <= high and a["shortEI"] <= 13 and a["C"] == (2 * 575 * (n * pay - min(350000, n * 13461 if n < 26 else 350000)) + 10000) // 20000, (n, a)
# Both shares are owed: CPP twice, and EI with the employer's 1.4 times.
a, = taxes([{"year": 2027, "province": "ON", "box26": 5000000, "box24": 5000000}], "pier")
assert a["owed"] == 2 * a["C"] + a["EI"] + (14 * a["EI"] + 5) // 10 and a["C"] == 267375, a
bad = [json.loads(l) for l in (root / "vectors/t4-errors.jsonl").read_text().splitlines()]
for case, a in zip(bad, taxes([c["input"] for c in bad], "t4"), strict=True):
    assert a == {"error": case["error"]}, (case, a)
refused += bad
# CRA's examples of a move from Ontario to Quebec: box 24 for 2026, and 24 and 26 for 2025.
years = [json.loads(l) for l in (root / "vectors/t4.jsonl").read_text().splitlines()]
box = lambda v, k: [s.get(k, 0) for s in v["expected"]["slips"]]
assert box(years[0], "box24") == [3000000, 3890000]
assert (box(years[1], "box24"), box(years[1], "box26")) == ([4500000, 2070000], [4500000, 3620000])
# Every year: the slips add up to the pays, and the check finds nothing short but rounding.
years = years[:82]
for v in years:
    pays = v["input"]["pays"]
    for k, boxes in (("I", ["box14"]), ("C", ["box16", "box17"]), ("C2", ["box16A", "box17A"]), ("EI", ["box18"]), ("QPIP", ["box55"]), ("U1", ["box44"])):
        assert sum(x.get(k, 0) for x in pays) == sum(sum(box(v, b)) for b in boxes), (k, v)
    assert sum(x.get("fedTax", 0) + (x.get("provTax", 0) if x["province"] != "QC" else 0) for x in pays) == sum(box(v, "box22")), v
for v in years[2:]:
    c = v["expected"]["check"]
    assert c.get("shortC", 0) <= 14 and c.get("shortC2", 0) <= 14 and c["shortEI"] <= 14, (v["input"]["year"], c)
# A move from Quebec: QPP, converted to the CPP rate, comes off the CPP maximum. An employee
# at the QPP maximum owes no CPP.
q = {"year": 2027, "P": 2}
def moved(*pays):
    return taxes([{**q, "pays": [{"province": a, "I": i, "C": c} for a, i, c in pays]}], "t4")[0]["check"]
assert moved(("QC", 8740000, 461160), ("ON", 8740000, 0))["shortC"] == 0
assert moved(("QC", 8740000, 461160 // 2), ("ON", 8740000, 0)).get("C") == 0  # no pensionable room is left in box 26
a = moved(("QC", 2000000, 115000), ("ON", 2000000, 0))
assert a["C"] == (2 * 575 * (2000000 - 175000) + 10000) // 20000 and a["shortC"] == a["C"], a
assert moved(("QC", 5000000, 304000), ("ON", 3740000, 0))["C"] == round(420900 - 304000 * 575 / 630)
# Two moves with the full QPP and CPP, as the Act divides them: nothing is short.
a = moved(("QC", 3000000, 100000), ("ON", 3000000, 100000), ("QC", 3000000, 100000))
assert a["C"] == min(420900 - round(200000 * 575 / 630), (2 * 575 * (3000000 - 175000) + 10000) // 20000), a
assert "C" not in moved(("QC", 100000, 0))
# A second slip with nothing left under the EI maximum is not exempt.
a, = taxes([{**q, "pays": [{"province": "ON", "I": 7080000}, {"province": "BC", "I": 100000}]}], "t4")
assert a["slips"][1]["box24"] == 0 and "box28" not in a["slips"][1], a
# Box 52: 9 times $861 less $600, divided by income in whole dollars.
a, = taxes([{**q, "plans": [{"type": "DB", "benefit": 86100}], "pays": [{"province": p, "I": i} for p, i in (("ON", 100000), ("BC", 200000))]}], "t4")
assert [s["box52"] for s in a["slips"]] == [238300, 476600], a
# Its limit is 18% of box 14, here $540 of $3,000, and the adjustment is $6,609 over it.
assert a["pension"] == {"most": 54000, "over": 660900, "profitSharingMost": 54000, "profitSharingOver": 0}, a
# RL-1 slips: the two examples of box G in the guide for 2026, the example of box O, and a move.
def rl1(*pays, year=2026):
    return taxes([{"year": year, "P": 26, "pays": [{"province": "QC", **p} for p in pays]}], "t4")[0].get("rl1")
a = rl1({"I": 760000, "PI": 341095, "C": 5000, "rl1Codes": {"G-1": 418905}})
assert (a["boxA"], a["boxG"], a["boxBA"], a["codes"]) == (760000, 341095, 5000, {"G-1": 418905}), a
assert rl1({"I": 9000000, "PI": 3524603, "C": 200000})["boxG"] == 3524603
a = rl1({"I": 0, "O": {"RJ": 1000000, "RC": 500000}})
assert (a["boxO"], a["codeO"], a["codes"], a["boxG"]) == (1500000, "RZ", {"RZ-RJ": 1000000, "RZ-RC": 500000}, 0), a
assert [rl1({"I": 20000000, **x})["boxG"] for x in ({"C": 1}, {"C": 1, "C2": 1})] == [7460000, 8500000]
assert rl1({"I": 20000000})["boxI"] == 10300000
a = rl1({"I": 5000000, "C": 1}, {"province": "ON", "I": 4000000, "C": 200, "C2": 30})
assert (a["boxA"], a["boxG"], a["codes"]) == (5000000, 5000000, {"B-1": 200, "B-2": 30, "G-2": 3500000}), a
assert rl1({"province": "ON", "I": 5000000}) is None
# Every year of pays: the slip adds up to the pays in Quebec.
for v in years:
    here = [x for x in v["input"]["pays"] if x["province"] == "QC"]
    for k, b in (("I", "boxA"), ("C", "boxBA"), ("C2", "boxBB"), ("EI", "boxC"), ("provTax", "boxE"), ("U1", "boxF"), ("QPIP", "boxH")) if here else ():
        assert sum(x.get(k, 0) for x in here) == v["expected"]["rl1"].get(b, 0), (k, v)
# The RL-1 summary. The guide's example of training: $2,000 for 2026.
bad = [json.loads(l) for l in (root / "vectors/rl1-summary-errors.jsonl").read_text().splitlines()]
for case, a in zip(bad, taxes([c["input"] for c in bad], "rl1-summary"), strict=True):
    assert a == {"error": case["error"]}, (case, a)
refused += bad
b = {"year": 2026, "A": 250000000, "HSFPAYROLL": 250000000, "labour": 100000000}
a, c = taxes([{**b, "training": 2000000, "trainingCarried": 300000, "I": 100000000, "BA": 100, "BB": 10, "H": 7, "E": 1000}, {**b, "HSFEXEMPT": "half"}], "rl1-summary")
assert (a["line75"], a["line73"], a["trainingLeft"]) == (200000, 2500000, 0), a
# At $2,500,000 the rate is 1.2662 + 0.3838 x 2.5 = 2.2257, so 2.23%. Labour standards are 0.06%.
assert (a["line54"], a["line55"], a["line29"], a["line63"], a["line38"]) == (223, 5575000, 602000, 60000, 220 + 7 + 602000 + 1000), a
assert a["line80"] == a["line38"] + a["line55"] + 60000 + 200000 and 2 * c["line55"] == a["line55"] and c["code52"] == "02", (a, c)
# The T4 Summary.
bad = [json.loads(l) for l in (root / "vectors/t4-summary-errors.jsonl").read_text().splitlines()]
for case, a in zip(bad, taxes([c["input"] for c in bad], "t4-summary"), strict=True):
    assert a == {"error": case["error"]}, (case, a)
refused += bad
a, c = taxes([{"year": 2026, "box16": 10000, "box16A": 300, "box18": 5000, "box22": 70000, "paid": p} for p in (102000, 103000)], "t4-summary")
assert (a["line19"], a["line80"], a["line86"], c["line84"]) == (7000, 102600, 600, 400) and "line84" not in a and "line86" not in c, (a, c)
# Workers who are not employees: CRA's examples of a barber's week in 2024 and of two owners of a boat.
def worker(work, year=2024, **pay):
    return taxes([{"year": year, "P": 52, "work": work, "pays": [{"province": "ON", "I": 0, **pay}]}], "t4")[0]["slips"][0]
a = worker(13, days=3, codes={"83": 90000})
assert a == {"box10": "ON", "box24": 48615, "box26": 0, "box28": ["CPP"], "box29": 13, "codes": {"83": 90000}}, a
assert worker(12, days=6)["box24"] == 81026
a = worker(17, catch={"type": 1, "gross": 100000, "crew": 25500, "share": 6000})
assert (a["box24"], a["codes"]) == (29700, {"78": 100000, "79": 29700}), a
# An agency's worker that the client pays: CPP and tax, and no EI.
a = worker(11, PI=150000, C=8000, fedTax=100, codes={"81": 150000})
assert (a["box26"], a["box16"], a["box22"], a["box28"]) == (150000, 8000, 100, ["EI"]), a
# The clergy residence deduction and past service adjustments.
for kind in ("clergy", "pspa", "territorial"):
    bad = [json.loads(l) for l in (root / f"vectors/{kind}-errors.jsonl").read_text().splitlines()]
    for case, a in zip(bad, taxes([c["input"] for c in bad], kind), strict=True):
        assert a == {"error": case["error"]}, (case, a)
    refused += bad
# The territories' tax for a year: $5,000 of share is exempt for an employee who normally works outside, and a cent more is not.
a, c = taxes([{"remuneration": 4000000, "days": 30, "employed": 240}, {"remuneration": 4000800, "days": 30, "employed": 240}], "territorial")
assert (a, c) == ({"share": 500000, "tax": 0}, {"share": 500100, "tax": 10002}), (a, c)
a, c = taxes([{"income": 5450000, "months": 12, "provided": 1950000}, {"income": 6000000, "months": 6, "cost": 2500000, "claimed": 100000}], "clergy")
assert (a["taxable"], c["line10"], c["deduction"]) == (3500000, 2000000, 2000000), (a, c)
e = {"year": 2026, "years": [{"year": y, "before": b, "after": 3 * b // 2} for y, b in ((2018, 35000), (2019, 36000), (2020, 37000))]}
a, c = taxes([e, {**e, "room": -500000}], "pspa")
assert a == {"after": 1278000, "before": 792000, "pspa": 486000}, a
assert (c["most"], c["certified"], c["withdrawal"]) == (300000, False, 186000), c
# A worker abroad who stays in the CPP, a leave that the employee saved for, and fees with Quebec tax.
a = taxes([{"year": 2026, "P": 52, "work": 16, "pays": [{"province": "ZZ", "I": 0, "PI": 200000, "C": 11000}]}], "t4")[0]["slips"][0]
assert a == {"box10": "ZZ", "box16": 11000, "box24": 0, "box26": 200000, "box28": ["EI"], "box29": 16}, a
a = taxes([{"year": 2026, "P": 52, "work": 14, "pays": [{"province": "ON", "I": 80000, "IE": 100000}, {"province": "ON", "I": 100000, "IE": 0}]}], "t4")[0]["slips"][0]
assert (a["box14"], a["box24"], a["box26"], a["box29"]) == (180000, 100000, 180000, 14), a
a = taxes([{"year": 2026, "P": 52, "work": 12, "pays": [{"province": "QC", "I": 0, "IE": 60000, "provTax": 9000, "O": {"RD": 80000}}]}], "t4")[0]["rl1"]
assert a == {"boxE": 9000, "boxG": 0, "boxI": 0, "boxO": 80000, "codeO": "RD"}, a
print(len(refused), "refused,", len(accepted), "accepted, and the known results: all as expected")
