#!/usr/bin/env python3
"""Validate every manifest in ../manifests against ../schema/manifest.schema.json.

Checks performed
----------------
1. JSON syntax of the schema and every manifest.
2. Structural validation against the JSON Schema (draft 2020-12).
3. Cross-manifest invariants that a schema cannot express:
   - entry ids are globally unique
   - tool ids referenced by `optimization_steps[].entry` exist in 06_optimization_pipeline.json
   - `user_api_token` entries declare `auth_env_var`
   - `browser_session_or_user_prompt` entries declare `search_url_template`
   - `direct_download` / `strict_2d_only` Kenney boundary: 2D entries must carry the restriction
   - every 3D-bearing manifest entry sets `requires_optimization_gate` explicitly
   - no `http://` endpoints
4. Prints a per-file summary and exits 1 on any error.

Usage
-----
    pip install jsonschema
    python3 scripts/validate_manifests.py
    python3 scripts/validate_manifests.py --manifest-dir manifests --schema schema/manifest.schema.json
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

try:
    from jsonschema import Draft202012Validator
    from jsonschema.exceptions import best_match
except ImportError:  # pragma: no cover
    sys.stderr.write(
        "ERROR: the 'jsonschema' package is required.\n"
        "       Install it with:  pip install jsonschema\n"
    )
    raise SystemExit(2)

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SCHEMA = REPO_ROOT / "schema" / "manifest.schema.json"
DEFAULT_MANIFEST_DIR = REPO_ROOT / "manifests"

PIPELINE_FILE = "06_optimization_pipeline.json"
GATE_MANIFESTS = {
    "01_gis_3d_cities.json",
    "02_3d_models_kits.json",
    "04_pbr_textures_hdri.json",
}

errors: list[str] = []
warnings: list[str] = []


def rel(path: Path) -> str:
    try:
        return str(path.relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def load_json(path: Path) -> Any:
    try:
        with path.open("r", encoding="utf-8") as fh:
            return json.load(fh)
    except json.JSONDecodeError as exc:
        errors.append(f"{rel(path)}: invalid JSON at line {exc.lineno} col {exc.colno}: {exc.msg}")
        return None


def check_url(where: str, field: str, value: str) -> None:
    if isinstance(value, str) and value.startswith("http://"):
        errors.append(f"{where}: {field} must use https, got {value}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate open-world-manifest JSON files.")
    parser.add_argument("--schema", default=str(DEFAULT_SCHEMA), help="path to manifest.schema.json")
    parser.add_argument("--manifest-dir", default=str(DEFAULT_MANIFEST_DIR), help="directory of manifest files")
    args = parser.parse_args()

    schema_path = Path(args.schema).resolve()
    manifest_dir = Path(args.manifest_dir).resolve()

    if not schema_path.is_file():
        sys.stderr.write(f"ERROR: schema not found: {schema_path}\n")
        return 2
    if not manifest_dir.is_dir():
        sys.stderr.write(f"ERROR: manifest directory not found: {manifest_dir}\n")
        return 2

    schema = load_json(schema_path)
    if schema is None:
        report()
        return 1

    try:
        Draft202012Validator.check_schema(schema)
    except Exception as exc:  # noqa: BLE001 - surfaced to the user verbatim
        errors.append(f"{rel(schema_path)}: invalid JSON Schema: {exc}")
        report()
        return 1

    validator = Draft202012Validator(schema)

    files = sorted(manifest_dir.glob("*.json"))
    if not files:
        errors.append(f"{rel(manifest_dir)}: no manifest files found")
        report()
        return 1

    documents: dict[str, dict] = {}
    seen_ids: dict[str, str] = {}

    for path in files:
        doc = load_json(path)
        if doc is None:
            continue
        documents[path.name] = doc

        for err in sorted(validator.iter_errors(doc), key=lambda e: list(e.path)):
            match = best_match([err]) or err
            location = "/".join(str(p) for p in match.absolute_path) or "<root>"
            errors.append(f"{rel(path)}: {location}: {match.message}")

        entries = doc.get("entries") or []
        if not isinstance(entries, list):
            continue

        for entry in entries:
            if not isinstance(entry, dict):
                continue
            eid = entry.get("id")
            if not isinstance(eid, str):
                continue

            if eid in seen_ids:
                errors.append(f"{rel(path)}: duplicate entry id '{eid}' (also in {seen_ids[eid]})")
            else:
                seen_ids[eid] = path.name

            where = f"{rel(path)}:{eid}"

            if "https://" not in str(entry.get("url", "")):
                errors.append(f"{where}: url must be https")
            check_url(where, "url", entry.get("url", ""))
            check_url(where, "api_docs_url", entry.get("api_docs_url", ""))
            check_url(where, "homepage", entry.get("homepage", ""))
            for ep in entry.get("endpoints") or []:
                check_url(where, "endpoints[]", ep)

            method = entry.get("access_method")
            if method == "user_api_token" and not entry.get("auth_env_var"):
                errors.append(f"{where}: access_method user_api_token requires auth_env_var")
            if method == "browser_session_or_user_prompt" and not entry.get("search_url_template"):
                errors.append(f"{where}: access_method browser_session_or_user_prompt requires search_url_template")
            if method == "strict_2d_only" and entry.get("restriction") != "2D_UI_HUD_ONLY":
                errors.append(f"{where}: access_method strict_2d_only requires restriction 2D_UI_HUD_ONLY")
            if entry.get("restriction") == "2D_UI_HUD_ONLY" and method != "strict_2d_only":
                warnings.append(f"{where}: 2D restriction present but access_method is '{method}'")

            if path.name in GATE_MANIFESTS:
                if "requires_optimization_gate" not in entry and method != "strict_2d_only":
                    errors.append(f"{where}: must declare requires_optimization_gate explicitly")
                if entry.get("requires_optimization_gate") is True:
                    steps = entry.get("optimization_steps") or []
                    if len(steps) < 2:
                        warnings.append(f"{where}: gated entry lists {len(steps)} optimization step(s)")

    # Cross-file: optimization tool references must resolve.
    pipeline_doc = documents.get(PIPELINE_FILE, {})
    tool_ids = {
        e.get("id")
        for e in pipeline_doc.get("entries", [])
        if isinstance(e, dict) and isinstance(e.get("id"), str)
    }
    if not pipeline_doc:
        errors.append(f"missing manifest: {PIPELINE_FILE}")

    for name, doc in documents.items():
        for entry in doc.get("entries") or []:
            if not isinstance(entry, dict):
                continue
            for step in entry.get("optimization_steps") or []:
                if not isinstance(step, dict):
                    continue
                ref = step.get("entry")
                if ref and ref not in tool_ids:
                    errors.append(
                        f"{rel(manifest_dir / name)}:{entry.get('id')}: "
                        f"optimization step references unknown tool entry '{ref}'"
                    )

    if schema.get("$defs", {}).get("entry", {}).get("properties", {}).get("access_method", {}).get("enum"):
        allowed = set(schema["$defs"]["entry"]["properties"]["access_method"]["enum"])
        for name, doc in documents.items():
            for entry in doc.get("entries") or []:
                if isinstance(entry, dict) and entry.get("access_method") not in allowed:
                    errors.append(
                        f"{rel(manifest_dir / name)}:{entry.get('id')}: "
                        f"unknown access_method '{entry.get('access_method')}'"
                    )

    for path in files:
        if path.name not in documents:
            continue
        doc = documents[path.name]
        entries = doc.get("entries") or []
        print(
            f"  {path.name:<32} entries={len(entries):>2}  "
            f"manifest_id={doc.get('manifest_id', '?')}  version={doc.get('version', '?')}"
        )

    print(f"\n  files checked: {len(documents)}   unique entry ids: {len(seen_ids)}")
    return report()


def report() -> int:
    for warning in warnings:
        print(f"WARN  {warning}")
    if errors:
        print(f"\nFAILED: {len(errors)} error(s)\n")
        for err in errors:
            print(f"  ERROR  {err}")
        return 1
    print("\nOK: all manifests are valid, unique, and internally consistent.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
