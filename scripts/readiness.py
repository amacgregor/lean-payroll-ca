#!/usr/bin/env python3
"""Compute and validate project readiness from docs/readiness.json."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

VALID_STATUSES = ("done", "n/a", "open", "deferred", "out-of-scope")
NOTE_REQUIRED_STATUSES = ("n/a", "open", "deferred", "out-of-scope")
PROOF_DECL_KW = r"(?:theorem|lemma|def|structure|abbrev|instance)"
LEAN_DECL_KW = r"(?:theorem|lemma|def|structure|abbrev|instance|inductive|class)"


def default_readiness_path() -> Path:
    return Path(__file__).resolve().parent.parent / "docs" / "readiness.json"


def repo_root_for(readiness_path: Path) -> Path:
    parent = readiness_path.resolve().parent
    if parent.name == "docs":
        return parent.parent
    return parent


def load_readiness(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        sys.exit(f"error: {path} not found")
    except json.JSONDecodeError as exc:
        sys.exit(f"error: invalid JSON in {path}: {exc}")


def strip_lean_comments(text: str) -> str:
    """Remove Lean line comments (-- ...) and nested block comments (/- ... -/)."""
    out: list[str] = []
    i = 0
    n = len(text)
    block_depth = 0
    in_string = False

    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""

        if block_depth > 0:
            if ch == "/" and nxt == "-":
                block_depth += 1
                out.append("  ")
                i += 2
            elif ch == "-" and nxt == "/":
                block_depth -= 1
                out.append("  ")
                i += 2
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
            continue

        if in_string:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(nxt)
                i += 2
            else:
                if ch == '"':
                    in_string = False
                i += 1
            continue

        if ch == '"':
            in_string = True
            out.append(ch)
            i += 1
        elif ch == "-" and nxt == "-":
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
        elif ch == "/" and nxt == "-":
            block_depth = 1
            out.append("  ")
            i += 2
        else:
            out.append(ch)
            i += 1

    return "".join(out)


def match_lean_decl(stripped_text: str, symbol: str, keywords: str) -> bool:
    if "." in symbol:
        pattern = rf"\b{keywords}\s+{re.escape(symbol)}(?![A-Za-z0-9_'.])"
    else:
        pattern = (
            rf"\b{keywords}\s+(?:[A-Za-z0-9_']+\.)*{re.escape(symbol)}(?![A-Za-z0-9_'.])"
        )
    return re.search(pattern, stripped_text) is not None


def read_cached_text(
    target: Path, file_cache: dict[Path, str]
) -> tuple[str | None, str | None]:
    if target not in file_cache:
        try:
            file_cache[target] = target.read_text(encoding="utf-8")
        except OSError as exc:
            return None, str(exc)
    return file_cache[target], None


def check_evidence(
    evidence: list,
    iprefix: str,
    dimension: str,
    repo_root: Path,
    file_cache: dict[Path, str],
    lean_cache: dict[Path, str],
) -> list[str]:
    errors: list[str] = []
    is_proof = dimension == "proofs"

    for edx, entry in enumerate(evidence):
        if not isinstance(entry, str) or not entry.strip():
            errors.append(f"{iprefix}.evidence[{edx}] must be a non-empty string")
            continue

        if ":" in entry:
            rel_path, symbol = entry.split(":", 1)
        else:
            rel_path, symbol = entry, None

        if is_proof:
            if symbol is None or not symbol.strip():
                errors.append(
                    f"{iprefix}.evidence[{edx}] proofs item must cite a Lean declaration as path.lean:symbol"
                )
                continue
            if not rel_path.endswith(".lean"):
                errors.append(
                    f"{iprefix}.evidence[{edx}] proofs item must point to a .lean file: {rel_path}"
                )
                continue

        target = repo_root / rel_path
        if not target.exists():
            errors.append(f"{iprefix}.evidence[{edx}] path not found: {rel_path}")
            continue

        if symbol is None:
            continue

        if not symbol.strip():
            errors.append(f"{iprefix}.evidence[{edx}] has empty symbol after ':'")
            continue
        if not target.is_file():
            errors.append(
                f"{iprefix}.evidence[{edx}] cannot check symbol in non-file: {rel_path}"
            )
            continue

        text, read_err = read_cached_text(target, file_cache)
        if read_err is not None or text is None:
            errors.append(
                f"{iprefix}.evidence[{edx}] could not read {rel_path}: {read_err}"
            )
            continue

        if rel_path.endswith(".lean"):
            if target not in lean_cache:
                lean_cache[target] = strip_lean_comments(text)
            stripped = lean_cache[target]

            if is_proof:
                if not match_lean_decl(stripped, symbol, PROOF_DECL_KW):
                    errors.append(
                        f"{iprefix}.evidence[{edx}] Lean declaration {symbol!r} not found in {rel_path}"
                    )
            elif re.fullmatch(r"[A-Za-z_][A-Za-z0-9_'.]*", symbol):
                if not match_lean_decl(stripped, symbol, LEAN_DECL_KW):
                    errors.append(
                        f"{iprefix}.evidence[{edx}] Lean declaration {symbol!r} not found in {rel_path}"
                    )
            else:
                if symbol not in stripped:
                    errors.append(
                        f"{iprefix}.evidence[{edx}] Lean snippet {symbol!r} not found outside comments in {rel_path}"
                    )
        else:
            if symbol not in text:
                errors.append(
                    f"{iprefix}.evidence[{edx}] substring {symbol!r} not found in {rel_path}"
                )

    return errors


def resolve_json_path(doc, path: list, cprefix: str) -> tuple[int | None, str | None]:
    cur = doc
    for step in path:
        if isinstance(cur, dict) and isinstance(step, str) and step in cur:
            cur = cur[step]
        elif (
            isinstance(cur, list)
            and isinstance(step, int)
            and not isinstance(step, bool)
            and 0 <= step < len(cur)
        ):
            cur = cur[step]
        else:
            return None, f"{cprefix} path {path!r} not found at {step!r}"
    if isinstance(cur, bool) or not isinstance(cur, int):
        return None, f"{cprefix} path {path!r} did not resolve to an integer (got {cur!r})"
    return cur, None


def check_counts(
    counts: list,
    iprefix: str,
    repo_root: Path,
    json_cache: dict[Path, object],
) -> list[str]:
    errors: list[str] = []
    for cdx, spec in enumerate(counts):
        cprefix = f"{iprefix}.counts[{cdx}]"
        if not isinstance(spec, dict):
            errors.append(f"{cprefix} must be an object")
            continue

        rel_file = spec.get("file")
        if not isinstance(rel_file, str) or not rel_file.strip():
            errors.append(f"{cprefix}.file must be a non-empty string")
            continue

        expected = spec.get("equals")
        if isinstance(expected, bool) or not isinstance(expected, int):
            errors.append(f"{cprefix}.equals must be an integer")
            continue

        has_path = "path" in spec
        has_paths = "paths" in spec
        if has_path == has_paths:
            errors.append(f"{cprefix} must specify exactly one of 'path' or 'paths'")
            continue

        if has_path:
            raw_path = spec["path"]
            if not isinstance(raw_path, list) or not raw_path:
                errors.append(f"{cprefix}.path must be a non-empty list")
                continue
            path_list = [raw_path]
        else:
            raw_paths = spec["paths"]
            if (
                not isinstance(raw_paths, list)
                or not raw_paths
                or not all(isinstance(p, list) and p for p in raw_paths)
            ):
                errors.append(f"{cprefix}.paths must be a non-empty list of non-empty lists")
                continue
            path_list = raw_paths

        target = repo_root / rel_file
        if not target.is_file():
            errors.append(f"{cprefix}.file not found: {rel_file}")
            continue

        if target not in json_cache:
            try:
                json_cache[target] = json.loads(target.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError) as exc:
                errors.append(f"{cprefix}.file could not be parsed ({rel_file}): {exc}")
                continue

        doc = json_cache[target]
        total = 0
        failed = False
        for path in path_list:
            val, err = resolve_json_path(doc, path, cprefix)
            if err is not None or val is None:
                errors.append(err or f"{cprefix} failed to resolve {path!r}")
                failed = True
                break
            total += val

        if not failed and total != expected:
            errors.append(
                f"{cprefix} mismatch in {rel_file}: expected {expected}, got {total}"
            )

    return errors


def validate(data, repo_root: Path) -> list[str]:
    if not isinstance(data, dict):
        return ["root JSON value must be an object"]

    errors: list[str] = []

    if data.get("schemaVersion") != 3:
        errors.append("schemaVersion must be 3")

    project = data.get("project")
    if not isinstance(project, str) or not project.strip():
        errors.append("project must be a non-empty string")

    dimensions = data.get("dimensions")
    if (
        not isinstance(dimensions, list)
        or not dimensions
        or not all(isinstance(d, str) and d.strip() for d in dimensions)
    ):
        errors.append("dimensions must be a non-empty list of strings")
        dimensions = []
    elif len(set(dimensions)) != len(dimensions):
        errors.append("dimensions must not contain duplicates")

    domains = data.get("domains")
    if not isinstance(domains, list) or not domains:
        errors.append("domains must be a non-empty list")
        return errors

    domain_ids: set[str] = set()
    item_ids: set[str] = set()
    file_cache: dict[Path, str] = {}
    lean_cache: dict[Path, str] = {}
    json_cache: dict[Path, object] = {}

    for idx, domain in enumerate(domains):
        prefix = f"domains[{idx}]"
        if not isinstance(domain, dict):
            errors.append(f"{prefix} must be an object")
            continue

        did = domain.get("id")
        if not isinstance(did, str) or not did.strip():
            errors.append(f"{prefix}.id must be a non-empty string")
        elif did in domain_ids:
            errors.append(f"duplicate domain id: {did}")
        else:
            domain_ids.add(did)

        dname = domain.get("name")
        if not isinstance(dname, str) or not dname.strip():
            errors.append(f"{prefix}.name must be a non-empty string")

        items = domain.get("items")
        if not isinstance(items, list) or not items:
            errors.append(f"{prefix}.items must be a non-empty list")
            continue

        for jdx, item in enumerate(items):
            iprefix = f"{prefix}.items[{jdx}]"
            if not isinstance(item, dict):
                errors.append(f"{iprefix} must be an object")
                continue

            iid = item.get("id")
            if not isinstance(iid, str) or not iid.strip():
                errors.append(f"{iprefix}.id must be a non-empty string")
            elif iid in item_ids:
                errors.append(f"duplicate item id: {iid}")
            else:
                item_ids.add(iid)

            for field in ("scope", "title"):
                val = item.get(field)
                if not isinstance(val, str) or not val.strip():
                    errors.append(f"{iprefix}.{field} must be a non-empty string")

            dim = item.get("dimension")
            if dim not in dimensions:
                errors.append(f"{iprefix}.dimension {dim!r} not in {dimensions}")

            weight = item.get("weight", 1)
            if isinstance(weight, bool) or not isinstance(weight, int) or weight < 1:
                errors.append(f"{iprefix}.weight must be an integer >= 1")

            status = item.get("status")
            if status not in VALID_STATUSES:
                errors.append(
                    f"{iprefix}.status {status!r} not in {list(VALID_STATUSES)}"
                )
            elif status in NOTE_REQUIRED_STATUSES:
                note = item.get("note")
                if not isinstance(note, str) or not note.strip():
                    errors.append(
                        f"{iprefix}.note is required when status is {status!r}"
                    )

            evidence = item.get("evidence")
            if status == "done":
                if not isinstance(evidence, list) or not evidence:
                    errors.append(
                        f"{iprefix}.evidence is required and must be non-empty when status is 'done'"
                    )
                else:
                    errors.extend(
                        check_evidence(
                            evidence,
                            iprefix,
                            dim if isinstance(dim, str) else "",
                            repo_root,
                            file_cache,
                            lean_cache,
                        )
                    )
            elif evidence is not None:
                if not isinstance(evidence, list):
                    errors.append(f"{iprefix}.evidence must be a list of strings")
                else:
                    errors.extend(
                        check_evidence(
                            evidence,
                            iprefix,
                            dim if isinstance(dim, str) else "",
                            repo_root,
                            file_cache,
                            lean_cache,
                        )
                    )

            counts = item.get("counts")
            if counts is not None:
                if not isinstance(counts, list) or not counts:
                    errors.append(f"{iprefix}.counts must be a non-empty list")
                else:
                    errors.extend(check_counts(counts, iprefix, repo_root, json_cache))

    active = data.get("activeDomain")
    if active is not None and active not in domain_ids:
        errors.append(f"activeDomain {active!r} does not match any domain id")

    errors.extend(check_claims(data, repo_root, lean_cache))
    errors.extend(check_doc_counts(repo_root))
    return errors


def readme_bullets(text: str, heading: str) -> list[str] | None:
    """The bullets of the README section under `## heading`, each with its continuation lines."""
    match = re.search(rf"^## {re.escape(heading)}[ \t]*$(.*?)(?=^## |\Z)", text, re.M | re.S)
    if match is None:
        return None
    bullets: list[str] = []
    open_bullet = False
    for line in match.group(1).splitlines():
        if re.match(r"^[*-] ", line):
            bullets.append(line[2:].strip())
            open_bullet = True
        elif open_bullet and line.startswith("  ") and line.strip():
            bullets[-1] += " " + line.strip()
        else:
            open_bullet = False
    return bullets


def doc_counts(repo_root: Path) -> list[tuple[str, str, list[str], str]]:
    """The counts that the docs quote, as (file, text, values, source). `{}` in the text stands for each value."""
    vectors = repo_root / "vectors"
    files = json.loads((vectors / "summary.json").read_text(encoding="utf-8"))["files"]
    disagreements = json.loads((vectors / "disagreements.json").read_text(encoding="utf-8"))
    read = lambda name: [json.loads(line) for line in (vectors / name).read_text(encoding="utf-8").splitlines()]
    number, money = (lambda n: f"{n:,}"), (lambda cents: f"${cents / 100:,.2f}")

    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import pdoc_cases

    names = dict(pdoc_cases.PAIRS + pdoc_cases.BONUS_PAIRS + pdoc_cases.EMPLOYER_PAIRS)
    pdoc_files = [name for name, x in files.items() if x.get("checked against") == "PDOC"]
    pdoc = sum(files[name]["cases"] for name in pdoc_files)
    pdoc_diff = sum(files[name]["not the published result"] for name in pdoc_files)
    largest = [max(abs(v - row["expected"][names[k]]) for k, v in row["pdoc"].items())
               for name in pdoc_files for row in read(name) if "departures" in row]
    webras = files["quebec-webras.jsonl"]
    webras_rows = read("quebec-webras.jsonl")
    same = webras["cases"] - webras["not the published result"]
    bc = files["payroll-tax.jsonl"]["checked"]
    summary, cases = "vectors/summary.json", "vectors/disagreements.json"
    counts = [
        ("README.md", "| PDOC | {} | {} | {} |", [number(pdoc), number(pdoc - pdoc_diff), number(pdoc)], summary),
        ("README.md", "| WebRAS | {} | {} | {} |", [number(webras["cases"]), number(same), number(webras["cases"])], summary),
        ("README.md", "in all {} cases we tried", [number(bc)], summary),
        ("README.md", "We found [{} differences]", [number(len(disagreements))], cases),
        ("docs/disagreements.md", "PDOC differs from the formulas in {} of {} recorded results, by one cent in {} and by "
         "more than $10 in {}.", [number(pdoc_diff), number(pdoc), number(largest.count(1)),
                                  number(sum(x > 1000 for x in largest))], "the PDOC files in vectors/"),
        ("docs/disagreements.md", "WebRAS differs in {} of {}.",
         [number(webras["not the published result"]), number(webras["cases"])], summary),
        ("docs/maintaining.md", "| PDOC | {} |", [number(pdoc)], summary),
        ("docs/maintaining.md", "| WebRAS | {} |", [number(webras["cases"])], summary),
        ("docs/maintaining.md", "Includes {} for employer QPIP and {} for the health services fund",
         [number(sum("employerQPIP" in row["webras"] for row in webras_rows)),
          number(sum("HSFPAYROLL" in row["input"] for row in webras_rows))], "vectors/quebec-webras.jsonl"),
        ("docs/maintaining.md", "| British Columbia | {} |", [number(bc)], summary),
    ]
    return counts


def switch_counts(repo_root: Path) -> list[str]:
    """Each switch in docs/disagreements.md has its cases, and its largest effect where the table has one, as in
    vectors/disagreements.json. A switch that no table has says them in its section."""
    disagreements = json.loads((repo_root / "vectors" / "disagreements.json").read_text(encoding="utf-8"))
    text = (repo_root / "docs" / "disagreements.md").read_text(encoding="utf-8")
    number, money = (lambda n: f"{n:,}"), (lambda cents: f"${cents / 100:,.2f}")
    rows, header = {}, None
    for line in text.splitlines():
        if not line.startswith("|"):
            header = None
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if cells[0] == "Switch":
            header = cells
        elif header and (m := re.fullmatch(r"\[?`(\w+)`\]?(?:\(#\w+\))?", cells[0])):
            rows[m[1]] = dict(zip(header, cells))
    errors, where = [], "docs/disagreements.md"
    for name, x in disagreements.items():
        if name in rows:
            row = rows[name]
            if row.get("Cases") != number(x["cases"]):
                errors.append(f"{where}: `{name}` has {row.get('Cases')} cases in its table, but "
                              f"vectors/disagreements.json has {number(x['cases'])}")
            if "Largest" in row and row["Largest"] != money(x["largest"]):
                errors.append(f"{where}: `{name}` has {row['Largest']} as the largest in its table, but "
                              f"vectors/disagreements.json has {money(x['largest'])}")
            continue
        section = re.search(rf"^### {name}\n(.*?)(?=^#|\Z)", text, re.M | re.S)
        sentence = f"This changes {number(x['cases'])} results, by up to {money(x['largest'])}."
        if section is None or sentence not in " ".join(section[1].split()):
            errors.append(f"{where}: `{name}` is in no table, and its section doesn't say {sentence!r}, "
                          f"from vectors/disagreements.json")
    return errors


def check_doc_counts(repo_root: Path) -> list[str]:
    """The counts that README.md and the docs quote must be the ones in vectors/."""
    if not (repo_root / "vectors" / "summary.json").is_file():
        return []
    errors, texts = [], {}
    for rel_file, text, values, source in doc_counts(repo_root):
        if rel_file not in texts:
            texts[rel_file] = " ".join((repo_root / rel_file).read_text(encoding="utf-8").split())
        pattern = re.escape(text).replace(re.escape("{}"), r"(\$?\d[\d,]*(?:\.\d+)?)")
        found = re.search(pattern, texts[rel_file])
        expected = text.format(*values)
        if found is None:
            errors.append(f"{rel_file}: no text like {text.format(*['…'] * len(values))!r}. "
                          f"It should be {expected!r}, from {source}")
        elif list(found.groups()) != values:
            errors.append(f"{rel_file}: {found[0]!r} should be {expected!r}, from {source}")
    return errors + switch_counts(repo_root)


def check_claims(data: dict, repo_root: Path, lean_cache: dict[Path, str]) -> list[str]:
    """A proof claim must cite a theorem in the claims file.

    The claims file states each claim in Lean, on what the library returns. If a theorem changes
    so that it no longer proves the claim, the claims file stops building. So every proofs item
    that is done, and every bullet of the README section that lists the proofs, cites a theorem
    there.
    """
    claims = data.get("claims")
    if claims is None:
        return []
    if not isinstance(claims, dict) or not all(
        isinstance(claims.get(k), str) and claims[k] for k in ("file", "readme", "section")
    ):
        return ["claims must be an object with non-empty strings file, readme and section"]
    errors: list[str] = []
    claims_path = repo_root / claims["file"]
    if not claims_path.is_file():
        return [f"claims.file not found: {claims['file']}"]
    text, err = read_cached_text(claims_path, lean_cache)
    if text is None:
        return [f"could not read claims.file {claims['file']}: {err}"]
    stripped = strip_lean_comments(text)
    declared = set(re.findall(r"\b(?:theorem|lemma)\s+(?:[A-Za-z0-9_']+\.)*([A-Za-z0-9_']+)", stripped))
    if not declared:
        errors.append(f"claims.file {claims['file']} declares no theorem")

    for domain in data.get("domains", []):
        for item in domain.get("items", []):
            if item.get("dimension") != "proofs" or item.get("status") != "done":
                continue
            cited = [
                e.split(":", 1)[1]
                for e in item.get("evidence") or []
                if isinstance(e, str) and e.split(":", 1)[0] == claims["file"] and ":" in e
            ]
            if not any(c.split(".")[-1] in declared for c in cited):
                errors.append(
                    f"proofs item {item.get('id')!r} is done but cites no theorem in {claims['file']}"
                )

    readme_path = repo_root / claims["readme"]
    if not readme_path.is_file():
        return errors + [f"claims.readme not found: {claims['readme']}"]
    bullets = readme_bullets(readme_path.read_text(encoding="utf-8"), claims["section"])
    if bullets is None:
        return errors + [f"{claims['readme']} has no section '## {claims['section']}'"]
    if not bullets:
        errors.append(f"{claims['readme']} section '{claims['section']}' has no bullets")
    for bullet in bullets:
        names = {n.split(".")[-1] for n in re.findall(r"`([A-Za-z_][A-Za-z0-9_.']*)`", bullet)}
        if not names & declared:
            errors.append(
                f"{claims['readme']} '{claims['section']}': this claim cites no theorem in "
                f"{claims['file']}: {bullet[:80]}"
            )
    return errors


def tally_items(items: list[dict]) -> dict:
    counts = {s: 0 for s in VALID_STATUSES}
    ready_weight = 0
    denom_weight = 0
    for item in items:
        status = item["status"]
        weight = item.get("weight", 1)
        counts[status] += 1
        if status != "out-of-scope":
            denom_weight += weight
            if status in ("done", "n/a"):
                ready_weight += weight
    ready = counts["done"] + counts["n/a"]
    denom = len(items) - counts["out-of-scope"]
    pct = None if denom_weight == 0 else round((ready_weight / denom_weight) * 100.0, 1)
    return {
        "counts": counts,
        "ready": ready,
        "denominator": denom,
        "readyWeight": ready_weight,
        "denominatorWeight": denom_weight,
        "percent": pct,
    }


def summarize(data: dict) -> dict:
    dimensions: list[str] = data["dimensions"]
    all_items: list[dict] = []
    domain_rows = []

    for domain in data["domains"]:
        items = domain["items"]
        all_items.extend(items)
        raw = tally_items(items)

        per_dim: dict[str, float | None] = {}
        active_dim_scores: list[float] = []
        for dim in dimensions:
            dim_items = [i for i in items if i["dimension"] == dim]
            dim_stats = tally_items(dim_items)
            per_dim[dim] = dim_stats["percent"]
            if dim_stats["percent"] is not None:
                active_dim_scores.append(dim_stats["percent"])

        domain_pct = (
            100.0
            if not active_dim_scores
            else round(sum(active_dim_scores) / len(active_dim_scores), 1)
        )

        domain_rows.append(
            {
                "id": domain["id"],
                "name": domain["name"],
                "active": domain["id"] == data.get("activeDomain"),
                "gatePassed": raw["counts"]["open"] == 0,
                "percent": domain_pct,
                "dimensionScores": per_dim,
                "counts": raw["counts"],
                "ready": raw["ready"],
                "denominator": raw["denominator"],
            }
        )

    dim_rows = []
    for dim in dimensions:
        dim_items = [i for i in all_items if i["dimension"] == dim]
        stats = tally_items(dim_items)
        dim_rows.append({"dimension": dim, **stats})

    overall_raw = tally_items(all_items)
    overall_pct = (
        100.0
        if not domain_rows
        else round(sum(d["percent"] for d in domain_rows) / len(domain_rows), 1)
    )

    return {
        "project": data["project"],
        "activeDomain": data.get("activeDomain"),
        "overall": {
            "percent": overall_pct,
            "counts": overall_raw["counts"],
            "ready": overall_raw["ready"],
            "denominator": overall_raw["denominator"],
        },
        "domains": domain_rows,
        "dimensions": dim_rows,
    }


def format_table(headers: list[str], rows: list[list[str]], right_align: set[int]) -> str:
    widths = [len(h) for h in headers]
    for row in rows:
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(cell))

    def fmt_row(row: list[str]) -> str:
        parts = []
        for i, cell in enumerate(row):
            if i in right_align:
                parts.append(cell.rjust(widths[i]))
            else:
                parts.append(cell.ljust(widths[i]))
        return "  ".join(parts)

    sep = "  ".join("-" * w for w in widths)
    lines = [fmt_row(headers), sep]
    lines.extend(fmt_row(r) for r in rows)
    return "\n".join(lines)


def fmt_pct(value: float | None) -> str:
    return "n/a" if value is None else f"{value:.1f}%"


def print_report(data: dict, summary: dict, show_all_open: bool) -> None:
    overall = summary["overall"]
    active = summary["activeDomain"]
    print(f"Project: {summary['project']}")
    print(
        f"Overall readiness: {overall['percent']:.1f}% "
        f"(dimension-balanced; {overall['ready']}/{overall['denominator']} items ready, "
        f"{overall['counts']['open']} open, "
        f"{overall['counts']['deferred']} deferred, "
        f"{overall['counts']['out-of-scope']} out-of-scope)"
    )
    if active:
        print(f"Active domain: {active}")
    print()

    domain_rows = []
    for d in summary["domains"]:
        marker = "* " if d["active"] else "  "
        gate = "PASS" if d["gatePassed"] else f"BLOCKED ({d['counts']['open']} open)"
        domain_rows.append(
            [
                f"{marker}{d['name']} ({d['id']})",
                f"{d['percent']:.1f}%",
                f"{d['ready']}/{d['denominator']}",
                str(d["counts"]["open"]),
                str(d["counts"]["deferred"]),
                str(d["counts"]["out-of-scope"]),
                gate,
            ]
        )

    print(
        format_table(
            ["Domain", "Score", "Items", "Open", "Deferred", "Excluded", "Gate"],
            domain_rows,
            {1, 2, 3, 4, 5},
        )
    )
    print()

    dim_rows = []
    for d in summary["dimensions"]:
        dim_rows.append(
            [
                d["dimension"],
                fmt_pct(d["percent"]),
                f"{d['ready']}/{d['denominator']}",
                str(d["counts"]["open"]),
                str(d["counts"]["deferred"]),
            ]
        )

    print(
        format_table(
            ["Dimension", "Score", "Items", "Open", "Deferred"],
            dim_rows,
            {1, 2, 3, 4},
        )
    )

    domains_to_list = data["domains"] if show_all_open else [
        d for d in data["domains"] if d["id"] == active
    ]
    open_entries = []
    for d in domains_to_list:
        for item in d["items"]:
            if item["status"] == "open":
                open_entries.append((d["id"], item))

    if open_entries:
        heading = (
            "All open blockers:"
            if show_all_open
            else f"Open blockers in active domain ({active}):"
        )
        print(f"\n{heading}")
        for did, item in open_entries:
            w = item.get("weight", 1)
            print(
                f"  - [{did} / {item['scope']} / {item['dimension']} / w={w}] "
                f"{item['title']} ({item['id']})"
            )
            print(f"      {item['note']}")
    elif active and not show_all_open:
        print(f"\nActive domain ({active}) has no open blockers.")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Compute and validate project readiness from docs/readiness.json."
    )
    parser.add_argument(
        "--file",
        type=Path,
        default=default_readiness_path(),
        help="Path to readiness.json (default: docs/readiness.json)",
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=None,
        help="Repository root for resolving evidence and counts paths (default: parent of docs/)",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--check",
        action="store_true",
        help="Validate docs/readiness.json schema, evidence pointers, and counts.",
    )
    mode.add_argument(
        "--gate",
        nargs="?",
        const="__active__",
        default=None,
        metavar="DOMAIN_ID",
        help="Exit non-zero if DOMAIN_ID (or activeDomain) has any open items.",
    )
    mode.add_argument(
        "--json",
        action="store_true",
        help="Print machine-readable JSON summary.",
    )
    parser.add_argument(
        "--all-open",
        action="store_true",
        help="List all open items across every domain (text report mode).",
    )
    args = parser.parse_args()

    data = load_readiness(args.file)
    root = args.root.resolve() if args.root is not None else repo_root_for(args.file)
    errors = validate(data, root)
    if errors:
        for err in errors:
            print(f"validation error: {err}", file=sys.stderr)
        return 1

    summary = summarize(data)

    if args.check:
        overall = summary["overall"]
        print(
            f"readiness.json OK: {summary['project']} — "
            f"{overall['percent']:.1f}% ({overall['ready']}/{overall['denominator']} items, "
            f"{overall['counts']['open']} open)"
        )
        return 0

    if args.gate is not None:
        target = data.get("activeDomain") if args.gate == "__active__" else args.gate
        if not target:
            print(
                "gate error: no activeDomain set and no DOMAIN_ID given",
                file=sys.stderr,
            )
            return 1
        matches = [d for d in summary["domains"] if d["id"] == target]
        if not matches:
            print(f"gate error: unknown domain {target!r}", file=sys.stderr)
            return 1
        domain = matches[0]
        if not domain["gatePassed"]:
            print(
                f"GATE BLOCKED: domain '{target}' has {domain['counts']['open']} open item(s).",
                file=sys.stderr,
            )
            for d in data["domains"]:
                if d["id"] == target:
                    for item in d["items"]:
                        if item["status"] == "open":
                            print(
                                f"  - [{item['scope']} / {item['dimension']}] "
                                f"{item['title']} ({item['id']}): {item['note']}",
                                file=sys.stderr,
                            )
            return 2
        print(f"GATE PASSED: domain '{target}' has 0 open items.")
        return 0

    if args.json:
        print(json.dumps(summary, indent=2))
        return 0

    print_report(data, summary, show_all_open=args.all_open)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
