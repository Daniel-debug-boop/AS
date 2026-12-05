#!/usr/bin/env python3
"""Validate a project's G0 brief and reject unresolved production-critical assumptions."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("brief", type=Path)
    parser.add_argument("--schema", type=Path, default=Path("schemas/project-brief.schema.json"))
    args = parser.parse_args()
    try:
        brief = json.loads(args.brief.read_text(encoding="utf-8"))
        schema = json.loads(args.schema.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    errors = sorted(Draft202012Validator(schema).iter_errors(brief), key=lambda error: list(error.path))
    for error in errors:
        location = ".".join(str(part) for part in error.path) or "<root>"
        print(f"SCHEMA FAIL {location}: {error.message}")

    blockers: list[str] = []
    def require_known(path: tuple[str, ...], value: object) -> None:
        if not isinstance(value, str) or not value.strip() or value.strip().lower() in {"unknown", "replace-me", "verify"} or "replace-with" in value.lower():
            blockers.append(".".join(path) + " must be replaced with a confirmed value")

    require_known(("engine", "version"), (brief.get("engine") or {}).get("version"))
    require_known(("geography", "place"), (brief.get("geography") or {}).get("place"))
    require_known(("geography", "dataset_id"), (brief.get("geography") or {}).get("dataset_id"))
    require_known(("geography", "source_crs"), (brief.get("geography") or {}).get("source_crs"))
    require_known(("geography", "target_crs"), (brief.get("geography") or {}).get("target_crs"))
    require_known(("geography", "aoi_bounds"), (brief.get("geography") or {}).get("aoi_bounds"))

    hardware = brief.get("target_hardware") or {}
    if hardware.get("status") != "confirmed":
        blockers.append("target_hardware.status must be 'confirmed' before implementation")
    for key in ("os", "cpu", "gpu", "quality_preset"):
        require_known(("target_hardware", key), hardware.get(key))

    references = brief.get("references") or []
    for index, reference in enumerate(references):
        require_known(("references", str(index), "url"), reference.get("url"))
        require_known(("references", str(index), "rights"), reference.get("rights"))

    for blocker in blockers:
        print("G0 BLOCKER " + blocker)

    if errors or blockers:
        print(f"NOT READY: {len(errors)} schema error(s), {len(blockers)} unresolved blocker(s)")
        return 1
    print("G0 READY: project brief is structurally valid and required assumptions are explicit.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
