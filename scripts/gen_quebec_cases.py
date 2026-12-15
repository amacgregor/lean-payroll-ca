"""Write PDOC test cases for Quebec employees.

    python3 scripts/gen_quebec_cases.py <yyyy-mm> <salary> <bonus> <commission> <seed> > cases.json

PDOC calculates federal tax, QPP, QPP2 and EI for Quebec, not Quebec tax or
QPIP. The mix is like `gen_cases.py`, with more cases around the QPP, EI and
QPIP ceilings. Amounts are integer cents.
"""
import json, math, pathlib, random, sys

root = pathlib.Path(__file__).resolve().parent.parent
ed, ns, nb, nc, seed = sys.argv[1], *map(int, sys.argv[2:6])
e = json.loads((root / "amounts" / f"{ed}.json").read_text())
c = lambda v: int(round(float(v) * 100))
bp = lambda v: int(round(float(v) * 10000))
ympe, yampe, ex, max2 = (c(e["cpp"][k]) for k in ("ympe", "yampe", "exemption", "max2"))
q = e["quebec"]
rate, maxc = bp(q["qpp"]["rate"]), c(q["qpp"]["maxTotal"])
mi, eir, maxei = c(e["ei"]["maxInsurable"]), bp(q["ei"]["rate"]), c(q["ei"]["maxPremium"])
qmax = c(q["qpip"]["maxInsurable"])
r = random.Random(seed)

def ytd(x, earned):
    py = min(earned, yampe)
    x["PIYTD"] = py
    x["D"] = min(maxc, round(rate * max(0, py - ex) / 10000))
    if py > ympe:
        x["D"], x["D2"] = maxc, min(max2, round(0.04 * (py - ympe)))
    x["IEYTD"] = min(mi, earned)
    x["D1"] = min(maxei, round(eir * x["IEYTD"] / 10000))

def pay(lo=12000, hi=350000):
    P = r.choice([12, 24, 26, 52])
    return P, max(100, round(math.exp(r.uniform(math.log(lo), math.log(hi))) * 100 / P))

out = []
for i in range(ns):
    P, I = pay()
    x = {"province": "QC", "P": P, "I": I}
    k = i % 10
    if k == 1: x["TC"] = r.choice([0, 2500000, 4000000])
    if k == 2: x["F"], x["U1"] = r.randint(100, max(101, I // 5)), r.randint(100, max(101, I // 40))
    if k == 3: x["I"] = round(qmax / P) + r.choice([-1, 0, 1, 5000])
    if k == 4: x["PM"] = r.randint(1, 11)
    if k == 5: ytd(x, r.randint(1000000, 5000000))
    if k == 6: ytd(x, max(1, mi - x["I"] + r.choice([-1, 0, 1])))
    if k == 7: ytd(x, max(1, ympe - x["I"] + r.choice([-1, 0, 1])))
    if k == 8: ytd(x, r.randint(ympe, yampe))
    if k == 9: x["I"] = r.randint(1000, ex // P + 5000)
    out.append(x)
for i in range(nb):
    P, I = pay(15000, 250000)
    x = {"province": "QC", "P": P, "I": I, "B": round(math.exp(r.uniform(math.log(200), math.log(60000))) * 100)}
    k = i % 8
    if k == 1: x["B1"] = r.randint(50000, 2000000); x["F5BYTD"] = round(x["B1"] * 0.008)
    if k == 2: x["F3"], x["F"] = r.randint(1000, x["B"] // 2), r.randint(100, max(101, I // 5))
    if k == 3: x["I"] = round(r.randint(100000, 450000) / P); x["B"] = r.randint(10000, 150000)
    if k == 4: ytd(x, r.randint(2000000, 5500000))
    if k == 5: ytd(x, max(1, mi - I - x["B"] // 2))
    if k == 6: x["I"] = r.randint(1000, ex // P); x["B"] = r.randint(1500000, 5000000)
    if k == 7: x["PM"] = r.randint(1, 11)
    out.append(x)
for i in range(nc):
    I1 = round(math.exp(r.uniform(math.log(15000), math.log(250000))) * 100)
    x = {"province": "QC", "I1": I1, "E": r.randint(100, I1 // 5), "N": r.choice([7, 14, 30, 90]),
         "G": max(5000, round(I1 / r.choice([4, 12, 26]) * r.uniform(0.4, 2)))}
    if i % 3 == 1: ytd(x, r.randint(3000000, yampe))
    if i % 3 == 2: x["FA"] = r.randint(100000, max(100001, I1 // 6))
    out.append(x)
print(json.dumps(out))
