"""Write random PDOC test cases for one edition and province.

    python3 scripts/gen_cases.py <year or yyyy-mm> <province> <count> <seed> > cases.json

The mix: plain pay, unusual pay frequencies, claim amounts, RRSP and union
dues, low incomes (where provincial reductions apply), consistent
year-to-date amounts, and earnings one cent below, on and above the CPP and
EI ceilings. Amounts are integer cents.
"""
import json, math, pathlib, random, sys

root = pathlib.Path(__file__).resolve().parent.parent

def main():
    edition, prov, count, seed = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
    if "-" not in edition:
        edition += "-01"
    e = json.loads((root / "amounts" / f"{edition}.json").read_text())
    c = lambda v: int(round(float(v) * 100))
    ympe, yampe, ex, maxc, max2 = (c(e["cpp"][k]) for k in ("ympe", "yampe", "exemption", "maxTotal", "max2"))
    rate = round(float(e["cpp"]["rate"]) * 10000)
    mi, maxei, eir = c(e["ei"]["maxInsurable"]), c(e["ei"]["maxPremium"]), round(float(e["ei"]["rate"]) * 10000)
    bpa, basic = c(e["federal"]["bpaMax"]), c(e["provinces"][prov]["basic"])
    rnd = random.Random(seed)

    def ytd(c, py):
        c["PIYTD"] = py
        c["D"] = min(maxc, round(rate * max(0, py - ex) / 10000))
        if py > ympe:
            c["D"] = maxc
            c["D2"] = min(max2, round(0.04 * (py - ympe)))
        c["IEYTD"] = min(mi, py)
        c["D1"] = min(maxei, round(eir * c["IEYTD"] / 10000))

    out = []
    for i in range(count):
        k = i % 10
        P = rnd.choice([10, 13, 22, 27, 53]) if k == 3 else rnd.choice([12, 24, 26, 52])
        annual = math.exp(rnd.uniform(math.log(8000), math.log(450000)))
        c = {"province": prov, "P": P, "I": max(100, round(annual * 100 / P))}
        if k == 4:
            c["TC"] = rnd.choice([0, bpa + rnd.randint(0, 2500000)])
            c["TCP"] = rnd.choice([0, basic + rnd.randint(0, 1700000)])
        elif k == 5:
            c["F"] = rnd.randint(0, int(c["I"] * 0.3))
            c["U1"] = rnd.randint(0, int(c["I"] * 0.03))
        elif k in (6, 9):
            c["I"] = round(rnd.randint(1400000, 5500000) / P)
        elif k == 7:
            ytd(c, rnd.randint(1, yampe))
        elif k == 8:
            c["I"] = round(rnd.randint(3000000, 14000000) / P)
            ceiling = rnd.choice([ympe, mi])
            ytd(c, ceiling - c["I"] + rnd.choice([-1, 0, 1]))
        out.append(c)
    json.dump(out, sys.stdout)

main()
