"""Write random PDOC test cases for one edition and province.

    python3 scripts/gen_cases.py <year> <ON|BC> <count> <seed> > cases.json

The mix: plain pay, unusual pay frequencies, claim amounts, RRSP and union
dues, low incomes (where provincial reductions apply), consistent
year-to-date amounts, and earnings one cent below, on and above the CPP and
EI ceilings. Amounts are integer cents.
"""
import json, math, random, sys

# ympe, yampe, exemption, rate(bp), maxTotal, max2, maxInsurable, eiRate(bp), maxPremium, bpaMax, basic ON, basic BC
AMOUNTS = {
    2024: (6850000, 7320000, 350000, 595, 386750, 18800, 6320000, 166, 104912, 1570500, 1239900, 1258000),
    2026: (7460000, 8500000, 350000, 595, 423045, 41600, 6890000, 163, 112307, 1645200, 1298900, 1321600),
    2027: (7670000, 8740000, 350000, 575, 420900, 42800, 7080000, 164, 116112, 1687900, 1326100, 1321600),
}

def main():
    year, prov, count, seed = int(sys.argv[1]), sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
    ympe, yampe, ex, rate, maxc, max2, mi, eir, maxei, bpa, on, bc = AMOUNTS[year]
    basic = on if prov == "ON" else bc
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
