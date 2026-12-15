"""Write the conformance vectors that libraries in other languages test against.

    lake build oracle && python3 scripts/export_vectors.py

Reads every PDOC result in pdoc/<yyyy-mm>/, runs the Lean oracle on the same
input, and writes vectors/<yyyy-mm>.jsonl. Each line has:

  input     what to pass to the library (integer cents)
  expected  every T4127 factor from the verified rules
  pdoc      the five amounts CRA's calculator returned (for a pay with a
            bonus, also fedB and provB, the tax on the bonus)

A case with "B" is a pay with a bonus. A case with "G" and no "P" and "I" is
a commission payment. "PM" and "N" are counts; everything else is cents.

It stops if the oracle and PDOC disagree. Also writes vectors/amounts.json,
every edition's amounts, and vectors/formula-claims.jsonl: cases with
`formulaClaims` set, where TC and TCP come from the T4127 formulas for an
employee with no TD1. PDOC does not use those formulas, so these lines have
no `pdoc` field; `expected` includes the TC and TCP the formulas give.
"""
import json, pathlib, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
oracle = str(root / ".lake/build/bin/oracle")
KEYS = [("F", "F"), ("U1", "U1"), ("PIYTD", "PIYTD"), ("D_", "D"), ("D", "D"),
        ("D2", "D2"), ("D1", "D1"), ("IEYTD", "IEYTD"), ("TC", "TC"), ("TCP", "TCP"),
        ("B", "B"), ("F3", "F3"), ("B1", "B1"), ("F4", "F4"), ("F5BYTD", "F5BYTD"),
        ("I1", "I1"), ("E", "E"), ("G", "G"), ("FA", "FA")]
COUNTS = ("PM", "N")  # counts, not money
BONUS_PAIRS = [("fedB", "fedBonus"), ("provB", "provBonus")]
PAIRS = [("fed", "fedTax"), ("prov", "provTax"), ("cpp", "C"), ("cpp2", "C2"), ("ei", "EI")]

out = root / "vectors"
out.mkdir(exist_ok=True)
(out / "amounts.json").write_text(subprocess.run([oracle, "amounts"], capture_output=True, text=True, check=True).stdout)
for ydir in sorted((root / "pdoc").iterdir()):
    if not ydir.is_dir():
        continue
    inputs, pdoc = [], []
    for f in sorted(ydir.glob("*.json")):
        cents = (lambda s: int(round(float(s) * 100))) if f.name.startswith("vectors") else int
        for v in json.loads(f.read_text()):
            if "err" in v or v.get("fed") is None or "RETRO" in v or "knownDifference" in v:
                continue
            x = {"edition": ydir.name, "province": v.get("province", "ON")}
            if "G" not in v:
                x.update({"P": v["P"], "I": cents(v["I"])})
            x.update({name: cents(v[k]) for k, name in KEYS if v.get(k) is not None})
            x.update({k: v[k] for k in COUNTS if v.get(k) is not None})
            inputs.append(x)
            pdoc.append({k: cents(v[k]) for k, _ in PAIRS + (BONUS_PAIRS if "B" in v else [])
                         if not (v.get("province") == "QC" and k in ("prov", "provB"))})
    if not inputs:
        continue
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in inputs) + "\n",
                         capture_output=True, text=True, check=True)
    expected = [json.loads(l) for l in res.stdout.splitlines()]
    bad = [(x, e, p) for x, e, p in zip(inputs, expected, pdoc)
           if "error" in e or any(e[o] != p[k] for k, o in PAIRS + BONUS_PAIRS if k in p)]
    if bad:
        sys.exit(f"{ydir.name}: oracle and PDOC disagree on {len(bad)} cases, first: {bad[0]}")
    with open(out / f"{ydir.name}.jsonl", "w") as fh:
        for x, e, p in zip(inputs, expected, pdoc):
            fh.write(json.dumps({"input": x, "expected": e, "pdoc": p}) + "\n")
    print(ydir.name, len(inputs), "vectors")

# Formula claims: incomes around each point where a basic personal amount changes.
amounts = json.loads((out / "amounts.json").read_text())
cases = []
for e in amounts:
    edition = e["effective"][:7]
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
res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in cases) + "\n",
                     capture_output=True, text=True, check=True)
with open(out / "formula-claims.jsonl", "w") as fh:
    for x, line in zip(cases, res.stdout.splitlines()):
        e = json.loads(line)
        assert "error" not in e, (x, e)
        fh.write(json.dumps({"input": x, "expected": e}) + "\n")
print("formula-claims", len(cases), "vectors")
