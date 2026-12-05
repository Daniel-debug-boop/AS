#!/usr/bin/env python3
"""Generate ATTRIBUTIONS.md from asset sidecars, and fail when a required credit is missing.

Routing at scale means hundreds of CC BY objects: Google Scanned Objects from
`google-scanned-objects`, Sketchfab CC BY models, Poly Pizza CC BY, Sweet Home 3D catalogue
models. Hand-writing those rows is how attribution quietly goes missing, and a missing credit is
a licence violation, not a documentation nit (AGENTS.md §7).

A sidecar is the JSON written next to each asset by the optimization gate (§4). This script reads
every sidecar, resolves `source_entry` against the manifests, and emits one deterministic table.

    # generate from a project's asset folder
    python3 scripts/attributions.py --sidecars ../assets --out ATTRIBUTIONS.md

    # gate: exit 1 if a credit is missing, an entry is unknown, or a non-commercial licence appears
    python3 scripts/attributions.py --sidecars ../assets --check

Sidecar shape (the `attribution` block is optional for CC0 and REQUIRED for CC BY):

    {
      "asset_id": "berlin-mitte-haus1-reception-sofa_l0",
      "source_entry": "polyhaven-models",
      "attribution": {
        "title": "Sofa 01",
        "author": "Kirill Sannikov",
        "source_url": "https://polyhaven.com/a/sofa_01",
        "licence": { "spdx": "CC0-1.0", "name": "CC0 1.0", "url": "https://..." }
      }
    }

`attribution.licence` overrides the entry licence, which is how a per-asset licence from a mixed
source (Sketchfab, Poly Pizza) is recorded without lying about the source.

Exit status: 0 = clean (or written), 1 = a credit is missing or forbidden, 2 = bad usage.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_MANIFEST_DIR = REPO_ROOT / "manifests"

FORBIDDEN_SPDX = ("NC", "NONCOMMERCIAL")
PUBLIC_DOMAIN = ("CC0-1.0", "PUBLIC-DOMAIN")


def rel(path: Path) -> str:
    try:
        return str(path.relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def load_entries(manifest_dir: Path) -> tuple[dict[str, dict], list[str]]:
    entries: dict[str, dict] = {}
    problems: list[str] = []
    files = sorted(manifest_dir.glob("*.json"))
    if not files:
        problems.append(f"{rel(manifest_dir)}: no manifests found")
    for path in files:
        try:
            doc = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append(f"{rel(path)}: invalid JSON: {exc}")
            continue
        for entry in doc.get("entries") or []:
            if isinstance(entry, dict) and isinstance(entry.get("id"), str):
                entries[entry["id"]] = entry
    return entries, problems


def find_sidecars(raw_paths: list[str]) -> tuple[list[Path], list[str]]:
    found: list[Path] = []
    problems: list[str] = []
    for raw in raw_paths:
        path = Path(raw)
        if path.is_dir():
            found.extend(sorted(path.rglob("*.json")))
        elif path.is_file():
            found.append(path)
        else:
            problems.append(f"{raw}: no such file or directory")
    return found, problems


def collect(sidecars: list[Path], entries: dict[str, dict]) -> tuple[list[dict], list[str]]:
    rows: dict[tuple, dict] = {}
    problems: list[str] = []
    used = 0

    for path in sidecars:
        try:
            sidecar = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append(f"{rel(path)}: invalid JSON: {exc}")
            continue
        if not isinstance(sidecar, dict) or not sidecar.get("asset_id") or not sidecar.get("source_entry"):
            continue  # not a sidecar (budget file, routes file, …)
        used += 1

        entry_id = sidecar["source_entry"]
        entry = entries.get(entry_id)
        if entry is None:
            problems.append(
                f"{rel(path)}: source_entry '{entry_id}' does not resolve to any manifest entry"
            )
            licence = {}
            source_name = entry_id
        else:
            licence = entry.get("license") or {}
            source_name = entry.get("name", entry_id)

        attribution = sidecar.get("attribution") or {}
        effective = attribution.get("licence") or licence
        spdx = (effective or {}).get("spdx", "UNKNOWN")
        required = bool((effective or {}).get("attribution_required", True))
        title = (attribution.get("title") or sidecar.get("asset_id") or "").strip()
        author = (attribution.get("author") or "").strip()
        source_url = (attribution.get("source_url") or (entry or {}).get("url") or "").strip()

        if any(token in spdx.upper() for token in FORBIDDEN_SPDX):
            problems.append(
                f"{rel(path)}: '{spdx}' is non-commercial and forbidden in a commercial build (§7)"
            )
        if required and spdx not in PUBLIC_DOMAIN:
            missing = [name for name, value in
                       (("author", author), ("title", title), ("source_url", source_url)) if not value]
            if missing:
                problems.append(
                    f"{rel(path)}: licence {spdx} requires attribution but {', '.join(missing)} is missing"
                )

        key = (entry_id, spdx, title, author, source_url)
        row = rows.setdefault(key, {
            "source_entry": entry_id,
            "source_name": source_name,
            "spdx": spdx,
            "licence_name": (effective or {}).get("name", spdx),
            "licence_url": (effective or {}).get("url", ""),
            "attribution_required": required and spdx not in PUBLIC_DOMAIN,
            "title": title,
            "author": author,
            "source_url": source_url,
            "assets": [],
        })
        row["assets"].append(str(sidecar["asset_id"]))

    if used == 0 and sidecars:
        problems.append("no sidecars found: expected JSON with 'asset_id' and 'source_entry'")
    return sorted(rows.values(), key=lambda r: (r["spdx"], r["source_entry"], r["title"], r["author"])), problems


def cell(text: str) -> str:
    return str(text).replace("|", "\\|").replace("\n", " ").strip()


def render(rows: list[dict]) -> str:
    required = [r for r in rows if r["attribution_required"]]
    free = [r for r in rows if not r["attribution_required"]]

    lines = [
        "# Attributions",
        "",
        "Generated by `scripts/attributions.py` from asset sidecars. Do not edit by hand:",
        "re-run the script after adding or removing assets. Regenerating is also the check —",
        "a source that cannot be credited makes the script exit non-zero.",
        "",
        f"Assets recorded: **{sum(len(r['assets']) for r in rows)}** "
        f"across **{len(rows)}** source/licence rows.",
        "",
        "## Attribution required",
        "",
    ]
    if required:
        lines += [
            "| Title | Author | Source | Licence | Assets |",
            "|---|---|---|---|---|",
        ]
        for row in required:
            licence = f"[{cell(row['licence_name'])}]({row['licence_url']})" if row["licence_url"] else cell(row["licence_name"])
            source = f"[{cell(row['source_name'])}]({row['source_url']})" if row["source_url"] else cell(row["source_name"])
            lines.append(
                f"| {cell(row['title'])} | {cell(row['author'])} | {source} | {licence} | {len(row['assets'])} |"
            )
    else:
        lines.append("_None. Every recorded asset is public domain or licence-free._")

    lines += ["", "## No attribution required (CC0 / public domain)", ""]
    if free:
        lines += ["| Source | Licence | Assets |", "|---|---|---|"]
        for row in free:
            licence = f"[{cell(row['licence_name'])}]({row['licence_url']})" if row["licence_url"] else cell(row["licence_name"])
            lines.append(f"| {cell(row['source_name'])} | {licence} | {len(row['assets'])} |")
    else:
        lines.append("_None recorded._")

    lines += [
        "",
        "## Tools",
        "",
        "GPL/LGPL tools (Blender, FreeCAD, IfcOpenShell, OpenSCAD, Sweet Home 3D) are used to",
        "process assets, not shipped inside them. Their licences do not extend to the output; see",
        "`AGENTS.md` §7. Engine and middleware credits belong in the product's own credits screen.",
        "",
    ]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate ATTRIBUTIONS.md from asset sidecars.")
    parser.add_argument("--sidecars", nargs="+", default=["assets"],
                        help="sidecar files or directories to scan (default: assets)")
    parser.add_argument("--manifest-dir", default=str(DEFAULT_MANIFEST_DIR))
    parser.add_argument("--out", default="ATTRIBUTIONS.md", help="Markdown output path")
    parser.add_argument("--json", action="store_true", help="print the resolved rows as JSON")
    parser.add_argument("--check", action="store_true",
                        help="do not write; exit 1 when a credit is missing or forbidden")
    args = parser.parse_args()

    manifest_dir = Path(args.manifest_dir)
    if not manifest_dir.is_dir():
        sys.stderr.write(f"ERROR: manifest directory not found: {manifest_dir}\n")
        return 2

    entries, problems = load_entries(manifest_dir)
    sidecars, path_problems = find_sidecars(args.sidecars)
    problems.extend(path_problems)
    rows, row_problems = collect(sidecars, entries)
    problems.extend(row_problems)

    if args.json:
        print(json.dumps({"rows": rows, "problems": problems}, indent=2))
    else:
        markdown = render(rows)
        if args.check:
            print(f"  sidecars scanned: {len(sidecars)}   rows: {len(rows)}")
        else:
            out = Path(args.out)
            out.write_text(markdown, encoding="utf-8")
            print(f"  wrote {out}  ({len(rows)} rows, {sum(len(r['assets']) for r in rows)} assets)")

    if problems:
        print(f"\nFAILED: {len(problems)} attribution problem(s)\n")
        for problem in problems:
            print(f"  ERROR  {problem}")
        return 1
    print("\nOK: every recorded asset has a resolvable licence and complete credit.\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
