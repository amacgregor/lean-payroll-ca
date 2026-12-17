"""Checks the files in vectors/ against schema/, and the request fields in the
schema against those that the oracle accepts.

    lake build oracle && uv run --no-project --with jsonschema python scripts/check_schemas.py
"""
import json, pathlib, subprocess, sys
from jsonschema import Draft202012Validator

root = pathlib.Path(__file__).resolve().parent.parent
load = lambda p: json.loads((root / p).read_text())
schema = {}
for name in ("request", "result", "amounts"):
    s = load(f"schema/{name}.schema.json")
    Draft202012Validator.check_schema(s)
    schema[name] = Draft202012Validator(s)

def check(name, value, where):
    for e in schema[name].iter_errors(value):
        sys.exit(f"{where}: {e.json_path}: {e.message[:300]}")

out = subprocess.run([root / ".lake/build/bin/oracle", "fields"], capture_output=True, text=True, check=True).stdout
accepted = {k for v in json.loads(out).values() for k in v}
written = set(schema["request"].schema["properties"])
if accepted != written:
    sys.exit(f"the oracle and schema/request.schema.json do not have the same fields: {sorted(accepted ^ written)}")

check("amounts", load("vectors/amounts.json"), "amounts.json")
n = 0
for f in sorted((root / "vectors").glob("*.jsonl")):
    for i, line in enumerate(f.read_text().splitlines(), 1):
        v, where = json.loads(line), f"{f.name}, line {i}"
        n += 1
        if f.name == "errors.jsonl":
            check("result", {"error": v["error"]}, where)
        else:
            check("request", v["input"], where)
            check("result", v["expected"], where)
version = load("vectors/amounts.json")["specVersion"]
for name in ("summary", "editions"):
    assert load(f"vectors/{name}.json")["specVersion"] == version, name
print(n, "lines and the amounts match the schemas, version", version)
