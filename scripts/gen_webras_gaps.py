"""Write webras/gaps-1.csv: WebRAS cases for benefits, reserve income, pensions,
exemptions, commissions with expenses, and a move to Quebec.

    lake build oracle && python3 scripts/gen_webras_gaps.py

They are to be typed in by hand: Revenu Québec does not allow automated access.
All are for 2027 with the basic personal amount. `what to enter` says it in words,
because the rules' names are not WebRAS's.
"""
import csv, json, pathlib, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
path = root / "webras" / "gaps-1.csv"
if path.exists() and any(v for row in csv.DictReader(path.open()) for k, v in row.items() if k.startswith("WebRAS")):
    sys.exit(f"{path.name} has WebRAS results in it; move it before writing new cases")

base = {"edition": "2027-01", "province": "QC", "P": 26}
d = lambda c: f"{c / 100:.2f}"
CASES = [
    ("$310.00 benefit that is not in cash", {**base, "I": 251000, "IP": 220000, "GROSS": 251000},
     "Pay 2200.00 in cash and a taxable benefit of 310.00 not in cash"),
    ("the same, with a bonus", {**base, "I": 251000, "IP": 220000, "B": 400000},
     "As case 1, and a bonus of 4000.00"),
    ("part of the pay is on a reserve", {**base, "I": 300000, "PI": 210000, "QF": 90000},
     "Pay 3000.00. Of it 900.00 is income on a reserve: a deduction from income, and not pensionable"),
    ("exempt from QPP", {**base, "I": 287654, "CPPX": True}, "Pay 2876.54, exempt from QPP"),
    ("exempt from QPP, with a bonus", {**base, "I": 287654, "B": 350000, "CPPX": True}, "Pay 2876.54 and a bonus of 3500.00, exempt from QPP"),
    ("exempt from QPIP", {**base, "I": 287654, "QPIPX": True}, "Pay 2876.54, exempt from QPIP"),
    ("pension", {**base, "I": 245678, "PENSION": True}, "Pension or retirement income of 2456.78, not salary"),
    ("moved to Quebec, under the maximums", {**base, "I": 310000, "PIYTD": 4030000, "DT": 206000},
     "Pay 3100.00. Earlier this year, same employer, outside Quebec: pensionable pay 40300.00, CPP 2060.00, CPP2 0.00. No QPP so far"),
    ("moved to Quebec, QPP reaches its maximum", {**base, "I": 350000, "PIYTD": 7650000, "DT": 419000},
     "Pay 3500.00. Earlier this year, same employer, outside Quebec: pensionable pay 76500.00, CPP 4190.00, CPP2 0.00. No QPP so far"),
]
VARIABLE = [  # commission with form TP-1015.R.13.1-V: tax only
    ("commission with 80% counted, first period", {**base, "n": 1, "GYTD": 100000, "COM": 250000, "COMPCT": 8000}, 350000, {}),
    ("commission with 66.67% counted, period 5", {**base, "n": 5, "GYTD": 900000, "COM": 234567, "COMPCT": 6667, "M": 40000}, 234567, {"PIYTD": 1200000, "D": 70000}),
]

def ask(xs):
    out = subprocess.run([root / ".lake/build/bin/oracle"], input="".join(json.dumps(x) + "\n" for x in xs), capture_output=True, text=True, check=True)
    res = [json.loads(l) for l in out.stdout.splitlines()]
    for x, o in zip(xs, res):
        assert "error" not in o, (x, o)
    return res

AMOUNTS = [("tax on pay", "qcTax"), ("tax on bonus", "qcBonus"), ("QPP", "QPP"), ("QPP2", "QPP2"), ("QPIP", "QPIP")]
rows = []
for (note, x, words), o in zip(CASES, ask([c[1] for c in CASES])):
    rows.append([note, words, {k: d(o[f]) if f in o else "" for k, f in AMOUNTS}, x])
for note, x, whole, ytd in VARIABLE:
    q = ask([{**base, "I": whole, **ytd}])[0]          # QPP and QPIP are on the whole pay
    x = {**x, "PAY": whole - x["COM"], "CSAYTD": ytd["D"] * 100 // 630 if ytd else 0, **ytd}
    o = ask([x])[0]
    words = (f"Pay that varies, period {x['n']} of 26. This period: salary {d(x['GYTD']) if x['n'] == 1 else '0.00'}, commission {d(x['COM'])}, "
             f"form TP-1015.R.13.1-V percentage {x['COMPCT'] / 100:.2f}%.")
    if ytd:
        words += f" Earlier this year: taxable pay {d(x['GYTD'])}, pensionable pay {d(ytd['PIYTD'])}, QPP {d(ytd['D'])}, Quebec tax withheld {d(x['M'])}"
    rows.append([note, words, {"tax on pay": d(o["qcTax"]), "tax on bonus": "", **{k: d(q[k]) for k in ("QPP", "QPP2", "QPIP")}}, x])
with path.open("w", newline="") as fh:
    w = csv.writer(fh)
    names = [k for k, _ in AMOUNTS]
    w.writerow(["case", "what it checks", "what to enter", "pay periods"] + ["rules: " + k for k in names] + ["WebRAS: " + k for k in names] + ["WebRAS: notes", "oracle input"])
    for i, (note, words, res, x) in enumerate(rows, 1):
        w.writerow([i, note, words, 26] + [res[k] for k in names] + [""] * (len(names) + 1) + [json.dumps(x)])
    w.writerow([len(rows) + 1, "fund rate, primary sector", "Total payroll 1506000.00, primary and manufacturing sector, pay 3000.00. Write the fund rate in the notes: the rules give 1.48",
                26] + [""] * (2 * len(names) + 1) + [json.dumps({**base, "I": 300000, "HSFPAYROLL": 150600000, "HSFSECTOR": "primary"})])
print(len(rows) + 1, "cases")
