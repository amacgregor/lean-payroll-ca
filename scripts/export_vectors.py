"""Write the conformance vectors that libraries in other languages test against.

    lake build oracle && python3 scripts/export_vectors.py

Reads every PDOC result in pdoc/<yyyy-mm>/, runs the Lean oracle on the same
input, and writes vectors/<yyyy-mm>.jsonl. Each line has:

  input     what to pass to the library (integer cents)
  expected  every T4127 factor from the verified rules
  pdoc      the five amounts CRA's calculator returned

It stops if the oracle and PDOC disagree. Also writes vectors/amounts.json,
every edition's amounts.
"""
import json, pathlib, subprocess, sys

root = pathlib.Path(__file__).resolve().parent.parent
oracle = str(root / ".lake/build/bin/oracle")
KEYS = [("F", "F"), ("U1", "U1"), ("PIYTD", "PIYTD"), ("D_", "D"), ("D", "D"),
        ("D2", "D2"), ("D1", "D1"), ("IEYTD", "IEYTD"), ("TC", "TC"), ("TCP", "TCP")]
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
            if "err" in v or v.get("fed") is None:
                continue
            x = {"edition": ydir.name, "province": v.get("province", "ON"), "P": v["P"], "I": cents(v["I"])}
            x.update({name: cents(v[k]) for k, name in KEYS if v.get(k) is not None})
            inputs.append(x)
            pdoc.append({k: cents(v[k]) for k, _ in PAIRS})
    if not inputs:
        continue
    res = subprocess.run([oracle], input="\n".join(json.dumps(x) for x in inputs) + "\n",
                         capture_output=True, text=True, check=True)
    expected = [json.loads(l) for l in res.stdout.splitlines()]
    bad = [(x, e, p) for x, e, p in zip(inputs, expected, pdoc)
           if "error" in e or any(e[o] != p[k] for k, o in PAIRS)]
    if bad:
        sys.exit(f"{ydir.name}: oracle and PDOC disagree on {len(bad)} cases, first: {bad[0]}")
    with open(out / f"{ydir.name}.jsonl", "w") as fh:
        for x, e, p in zip(inputs, expected, pdoc):
            fh.write(json.dumps({"input": x, "expected": e, "pdoc": p}) + "\n")
    print(ydir.name, len(inputs), "vectors")
