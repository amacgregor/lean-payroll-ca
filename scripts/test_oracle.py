"""Tests the oracle program itself: the input it refuses, and that it answers
each line before it reads the next.

    lake build oracle && python3 scripts/test_oracle.py
"""
import json, pathlib, select, subprocess, sys

oracle = str(pathlib.Path(__file__).resolve().parent.parent / ".lake/build/bin/oracle")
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

refused = [
    ("PM must be", [{**on, "PM": 13}, {**com, "PM": 13}, {**qc, "PM": 13}]),
    ("must not be negative", [{**on, "PM": -1}, {**on, "I": -1}, {**on, "D": -1}, {**on, "B": -100}, {**com, "G": -1}, {**var, "QM": -1}, {**ret, "RETRO": -1}]),
    ("must be a whole number", [{**on, "I": 1.5}, {**on, "I": "200000"}, {**on, "D": None}]),
    ("must be true or false", [{**on, "CPPX": 1}, {**on, "PENSION": "yes"}]),
    ("unknown field", [{**on, "GYTD": 5}, {**on, "ITYD": 5}]),
    ("missing field P", [without(on, "P")]),
    ("missing field I", [without(on, "I")]),
    ("missing field IYTD", [without(opt, "IYTD")]),
    ("missing field n", [without(opt, "n")]),
    ("P must be", [{**on, "P": 0}, {**on, "P": 367}]),
    ("N must be", [{**com, "N": 400}]),
    ("I1 must be", [{**com, "I1": 0}]),
    ("F3 must not", [{**on, "B": 100000, "F3": 100000}, {**on, "B": 100000, "F3": 99000}, {**qc, "B": 100000, "F3": 99000},
                     {**ret, "F3": 99000}, {**opt, "B": 100, "F3": 101}]),
    ("F4 must not", [{**on, "B": 100000, "F4": 1}]),
    ("formulaClaims does not", [{**on, "B": 100000, "formulaClaims": True}, {**ret, "formulaClaims": True}]),
    ("RETRO cannot be given", [{**ret, "B": 100}]),
    ("option2 cannot be", [{**opt, "RETRO": 100, "RETRON": 2}, {**opt, "formulaClaims": True}]),
    ("n must be from 1 to P", [{**opt, "n": 0}, {**opt, "n": 27}, {**var, "n": 27}]),
    ("n must not be more than NTOTAL", [{**opt, "NTOTAL": 2}]),
    ("needs option2", [{**on, "IYTD": 5}, {**on, "M1": 5}, {**on, "n": 5}, {**qc, "QM": 5}, {**qc, "COM": 5, "COMPCT": 5}]),
    ("RETRON must be", [{**ret, "RETRON": 0}]),
    ("RETRON needs", [{**on, "RETRON": 5}]),
    ("RETRO needs RETRON", [{**without(ret, "RETRON"), "rules": "pdoc"}]),
    ("RETRO must be", [{**ret, "RETRO": 0}]),
    ("PR must be", [{**qc, "B": 100000, "PR": 27}, {**qc, "B": 100000, "PR": 0}]),
    ("needs B", [{**qc, "PR": 5}, {**on, "F3": 5}]),
    ("G cannot be given", [{**com, "I": 100}]),
    ("a commission with I1 cannot", [{**com, "RETRO": 100}, {**com, "B": 100}, {**com, "option2": True, "IYTD": 0}]),
    ("P and n with a commission are for Quebec", [{**com, "P": 26, "n": 1}]),
    ("needs both P and n", [{**com, "province": "QC", "P": 26}]),
    ("needs I1", [without(com, "I1"), {**on, "PI1": 5}]),
    ("ER must be", [{**on, "ER": 14001}]),
    ("HSFSECTOR", [{**qc, "HSFPAYROLL": 1, "HSFSECTOR": "other"}, {**qc, "HSFSECTOR": "general"}]),
    ("for Quebec only", [{**on, "QPIPX": True}, {**on, "IP": 5}, {**on, "QI": 5}, {**opt, "COM": 5}]),
    ("GROSS must not", [{**on, "PI": 250000, "GROSS": 200000}]),
    ("GROSS1 must not", [{**com, "GROSS1": 5}]),
    ("COM must not", [{**var, "COM": 200001}]),
    ("COMPCT must be", [{**var, "COM": 5, "COMPCT": 10001}]),
    ("COMPCT needs", [{**var, "COMPCT": 5}]),
    ("IEYTD is needed", [{**on, "DT": 5}, {**qc, "D2T": 5}]),
    ("unknown departure", [{**on, "rules": ["nothing"]}]),
    ("rules must be", [{**on, "rules": "PDOC"}, {**on, "rules": 5}]),
    ("no such date", [dated(2027, 2, 29), dated(2027, 13, 1), dated(2027, 4, 31), dated(2027, 1, 0)]),
    ("no edition on file", [dated(2023, 1, 15)]),
    ("unknown province", [{**on, "province": "XX"}]),
    ("unknown edition", [{**on, "edition": "2030-01"}]),
]
accepted = [on, qc, com, var, ret, opt, {**opt, "province": "QC", "B": 5000}, {**ret, "province": "QC"}, {**on, "PM": 12}, {**on, "PM": 0}, {**on, "B": 100000, "F3": 90000},
            without(ret, "RETRON"), {**ret, "B1": 100}, {**com, "province": "QC"}, {**com, "province": "QC", "P": 26, "n": 5}, {**var, "COM": 100000, "COMPCT": 8000},
            {**on, "rules": ["oneCent"]}, {**on, "rules": []}, {**on, "rules": "published"}, {**qc, "rules": "webras"}, {**on, "DT": 5, "rules": "pdoc"},
            dated(2024, 2, 29), dated(2027, 12, 31)]
for why, xs in refused:
    for x in xs:
        a = ask(x)
        assert why in a.get("error", ""), (why, x, a)
        assert "error" not in ask(on)  # an error does not stop the next answer
for x in accepted:
    assert "error" not in ask(x), (x, ask(x))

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

p.stdin.close()
assert p.wait(5) == 0
print(sum(len(xs) for _, xs in refused), "refused,", len(accepted), "accepted, and the known results: all as expected")
