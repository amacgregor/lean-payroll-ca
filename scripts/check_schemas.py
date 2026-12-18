"""Checks the files in vectors/ against schema/, and the request fields in the
schema against those that the oracle accepts.

    lake build oracle && uv run --no-project --with jsonschema python scripts/check_schemas.py
"""
import json, pathlib, subprocess, sys
from jsonschema import Draft202012Validator

root = pathlib.Path(__file__).resolve().parent.parent
load = lambda p: json.loads((root / p).read_text())
schema = {}
for name in ("request", "result", "amounts", "payroll-tax-request", "payroll-tax-result", "pier-request", "pier-result", "t4-request", "t4-result", "rl1-summary-request", "rl1-summary-result", "t4-summary-request", "t4-summary-result", "clergy-request", "clergy-result", "pspa-request", "pspa-result", "territorial-request", "territorial-result"):
    s = load(f"schema/{name}.schema.json")
    Draft202012Validator.check_schema(s)
    schema[name] = Draft202012Validator(s)

def check(name, value, where):
    for e in schema[name].iter_errors(value):
        sys.exit(f"{where}: {e.json_path}: {e.message[:300]}")

out = subprocess.run([root / ".lake/build/bin/oracle", "fields"], capture_output=True, text=True, check=True).stdout
fields = json.loads(out)
names = fields.pop("rl1Names")
tax, pier, t4, pay, rl1, t4sum, clergy, pspa, territorial = (set(fields.pop(k)) for k in ("payrollTax", "pier", "t4", "t4Pay", "rl1Summary", "t4Summary", "clergy", "pspa", "territorial"))
for name, accepted in (("request", {k for v in fields.values() for k in v}), ("payroll-tax-request", tax), ("pier-request", pier), ("t4-request", t4), ("rl1-summary-request", rl1), ("t4-summary-request", t4sum), ("clergy-request", clergy), ("pspa-request", pspa), ("territorial-request", territorial)):
    written = set(schema[name].schema["properties"])
    if accepted != written:
        sys.exit(f"the oracle and schema/{name}.schema.json do not have the same fields: {sorted(accepted ^ written)}")

written = schema["t4-request"].schema["properties"]["pays"]["items"]["properties"]
if pay != set(written) or any(set(v) != set(written[k]["properties"]) for k, v in names.items()):
    sys.exit("the oracle and schema/t4-request.schema.json do not have the same fields in a pay")

check("amounts", load("vectors/amounts.json"), "amounts.json")
n = 0
for f in sorted((root / "vectors").glob("*.jsonl")):
    for i, line in enumerate(f.read_text().splitlines(), 1):
        v, where = json.loads(line), f"{f.name}, line {i}"
        n += 1
        kind = next((k for k in ("payroll-tax-", "pier-", "t4-summary-", "t4-", "rl1-summary-", "clergy-", "pspa-", "territorial-") if f.name.startswith((k, k[:-1] + "."))), "")
        if "error" in v:
            check(kind + "result", {"error": v["error"]}, where)
        else:
            check(kind + "request", v["input"], where)
            check(kind + "result", v["expected"], where)
version = load("vectors/amounts.json")["specVersion"]
for name in ("summary", "editions"):
    assert load(f"vectors/{name}.json")["specVersion"] == version, name
print(n, "lines and the amounts match the schemas, version", version)
