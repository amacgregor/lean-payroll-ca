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
var = {"edition": "2027-01", "province": "QC", "P": 26, "n": 6, "GYTD": 1200000}
dated = lambda *d: {**{k: v for k, v in on.items() if k != "edition"}, "date": list(d)}

refused = [
    ("PM must be", [{**on, "PM": 13}, {**com, "PM": 13}, {**qc, "PM": 13}]),
    ("must not be negative", [{**on, "PM": -1}, {**on, "I": -1}, {**on, "D": -1}, {**on, "B": -100}, {**com, "G": -1}, {**var, "M": -1}]),
    ("P must be", [{**on, "P": 0}, {**on, "P": 367}]),
    ("N must be", [{**com, "N": 400}]),
    ("I1 must be", [{**com, "I1": 0}]),
    ("F3 must not", [{**on, "B": 100000, "F3": 100000}, {**on, "B": 100000, "F3": 99000}, {**qc, "B": 100000, "F3": 99000}]),
    ("F4 must not", [{**on, "B": 100000, "F4": 1}]),
    ("formulaClaims does not", [{**on, "B": 100000, "formulaClaims": True}, {**ret, "formulaClaims": True}]),
    ("RETRO cannot be given", [{**ret, "B": 100}, {**ret, "B1": 100}]),
    ("option2 cannot be", [{**opt, "RETRO": 100, "RETRON": 2}, {**opt, "formulaClaims": True}]),
    ("n must be from 1 to the number", [{**opt, "n": 0}, {**opt, "n": 27}]),
    ("GYTD cannot be given with DT", [{**var, "DT": 5}]),
    ("needs option2", [{**on, "IYTD": 5}, {**on, "M1": 5}]),
    ("missing field IYTD", [{k: v for k, v in opt.items() if k != "IYTD"}]),
    ("RETRON must be", [{**ret, "RETRON": 0}]),
    ("RETRON needs", [{**on, "RETRON": 5}]),
    ("RETRO must be", [{**ret, "RETRO": 0}]),
    ("must not be negative", [{**ret, "RETRO": -1}]),
    ("PR must be", [{**qc, "B": 100000, "PR": 27}, {**qc, "B": 100000, "PR": 0}]),
    ("G cannot be given", [{**com, "RETRO": 100}, {**com, "P": 26}, {**com, "I": 100}, {**com, "B": 100}]),
    ("GYTD cannot be given", [{**var, "I": 100}, {**var, "G": 100}]),
    ("GYTD is for Quebec", [{**var, "province": "ON"}]),
    ("n must be", [{**var, "n": 27}, {**var, "n": 0}]),
    ("ER must be", [{**on, "ER": 14001}]),
    ("HSFSECTOR", [{**qc, "HSFPAYROLL": 1, "HSFSECTOR": "other"}, {**qc, "HSFSECTOR": "general"}]),
    ("must be true or false", [{**on, "CPPX": 1}, {**on, "PENSION": "yes"}]),
    ("is for Quebec only", [{**on, "QPIPX": True}, {**on, "IP": 5}, {**on, "QI": 5}]),
    ("GROSS must not", [{**on, "PI": 250000, "GROSS": 200000}]),
    ("go together", [{**var, "COM": 5}, {**var, "COMPCT": 5}, {**qc, "COM": 5, "COMPCT": 5}]),
    ("PAY", [{**var, "PAY": 5}, {**var, "COM": 5, "COMPCT": 5, "PAY": 1200001}]),
    ("COMPCT must be", [{**var, "COM": 5, "COMPCT": 10001}]),
    ("needs G", [{**on, "PI1": 5}]),
    ("no such date", [dated(2027, 2, 29), dated(2027, 13, 1), dated(2027, 4, 31), dated(2027, 1, 0)]),
    ("no edition on file", [dated(2023, 1, 15)]),
    ("unknown province", [{**on, "province": "XX"}]),
    ("unknown edition", [{**on, "edition": "2030-01"}]),
]
accepted = [on, qc, com, var, ret, opt, {**opt, "province": "QC", "B": 5000}, {**ret, "province": "QC"}, {**on, "PM": 12}, {**on, "PM": 0}, {**on, "B": 100000, "F3": 90000},
            dated(2024, 2, 29), dated(2027, 12, 31)]
for why, xs in refused:
    for x in xs:
        a = ask(x)
        assert why in a.get("error", ""), (why, x, a)
        assert "error" not in ask(on)  # an error does not stop the next answer
for x in accepted:
    assert "error" not in ask(x), (x, ask(x))

# Results confirmed by PDOC: the flat tax is on the amount less F3, and a
# retroactive increase is tested against $5,000 with one period's share.
low = {**on, "P": 12, "I": 30000}
for x, want in (({"B": 100000, "F3": 20000}, (8000, 4000)), ({"RETRO": 60000, "RETRON": 2}, (0, 0)),
                ({"RETRO": 300000, "RETRON": 60}, (30000, 15000))):
    a = ask({**low, **x})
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
# Extra tax is only added at the end.
a, b = ask(on), ask({**on, "L": 5000})
assert (b["T"] - a["T"], a["netPay"] - b["netPay"], b["fedTax"] - a["fedTax"]) == (5000, 5000, 0), (a, b)

# Option 2 over whole years. PDOC does not have it, so this compares it with
# Option 1: on steady pay the year's tax must be the same to within a dollar,
# and on any pay the year's tax must be the annual tax of the last period.
def year(base, pays, bonuses={}):
    s = dict.fromkeys(("IYTD", "F5AYTD", "M", "M1", "B1", "F5BYTD", "D", "D2", "D1", "PIYTD"), 0)
    for n, pay in enumerate(pays, 1):
        B = bonuses.get(n, 0)
        a = ask({**base, "I": pay, "P": len(pays), "n": n, "option2": True, "B": B, **s})
        assert "error" not in a, a
        for k, v in (("IYTD", pay), ("F5AYTD", a["F5A"]), ("M", a["tax"]), ("M1", a["bonusTax"]), ("B1", B), ("F5BYTD", a["F5B"]),
                     ("D", a["C"]), ("D2", a["C2"]), ("D1", a["EI"]), ("PIYTD", pay + B)):
            s[k] += v
    return s["M"] + s["M1"], a["annualTax"]
for prov in ("ON", "BC", "AB", "YT", "QC"):
    base = {"edition": "2027-01", "province": prov}
    total, annual = year(base, [230000] * 26)
    one = ask({**base, "P": 26, "I": 230000})
    assert total == annual and abs(total - 26 * (one["fedTax"] + one.get("provTax", 0))) <= 100, (prov, total, annual, one)
    total, annual = year(base, [150000 + 20000 * (n % 9) for n in range(24)], {12: 300000})
    assert total == annual, (prov, total, annual)

# A move between Quebec and another province: T4127's example for EI, and an
# employee who paid the first plan's whole maximum pays nothing into the second.
a = ask({"edition": "2027-01", "province": "QC", "P": 1, "I": 5000000, "IEYTD": 3000000, "D1": 49200, "DT": 1})
assert (a["EI"], a["EIMoved"]) == (42132, 52632), a
for prov, full in (("ON", 461160), ("QC", 420900)):
    a = ask({"edition": "2027-01", "province": prov, "P": 12, "I": 900000, "PIYTD": 8740000, "DT": full, "D2T": 42800})
    assert (a["C"], a["C2"]) == (0, 0) and "EIMoved" not in a, a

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
    assert ask(x) == ask({**x, "PI": x["I"], "IE": x["I"], "GROSS": x["I"], "CASH": x["I"]} if "B" in x or "RETRO" in x or x is on else {**x, "PI": x["I"], "IE": x["I"], "IP": x["I"], "QI": x["I"], "GROSS": x["I"], "HSFPAY": x["I"]}), x
# A benefit that is not cash is taxed, and is not part of the take-home pay.
a, b = ask({**on, "I": 220000}), ask({**on, "I": 220000, "CASH": 200000})
assert a["T"] == b["T"] and a["netPay"] - b["netPay"] == 20000, (a, b)
# Form TP-1015.R.13.1-V: 80% of the commission is counted.
a, b = ask({**var, "GYTD": 1000000, "COM": 250000, "COMPCT": 8000}), ask({**var, "GYTD": 1200000})
b = ask({**var, "GYTD": 1200000, "CSAYTD": a["CSAYTD"]})
assert a["qcTax"] == b["qcTax"] and a["GYTD"] == 1200000, (a, b)

# Results confirmed by WebRAS, and formula claims on a commission.
a = ask({**qc, "I": 441197, "B": 100})
assert (a["qcBonus"], a["QPP"]) == (0, 26954), a
a = ask({**qc, "P": 52, "I": 5000, "B": 3000000})
assert (a["qcBonus"], a["QPP"], a["C"]) == (157229, 188891, 0), a
a, b = ask({**com, "formulaClaims": True}), ask({**com, "TC": 1521400, "TCP": 0})
assert a == b and a["provTax"] == 161460, (a, b)

p.stdin.close()
assert p.wait(5) == 0
print(sum(len(xs) for _, xs in refused), "refused,", len(accepted), "accepted, and the known results: all as expected")
