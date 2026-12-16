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
    ("no such date", [dated(2027, 2, 29), dated(2027, 13, 1), dated(2027, 4, 31), dated(2027, 1, 0)]),
    ("no edition on file", [dated(2023, 1, 15)]),
    ("unknown province", [{**on, "province": "XX"}]),
    ("unknown edition", [{**on, "edition": "2030-01"}]),
]
accepted = [on, qc, com, var, ret, {**ret, "province": "QC"}, {**on, "PM": 12}, {**on, "PM": 0}, {**on, "B": 100000, "F3": 90000},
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
