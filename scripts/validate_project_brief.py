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

    if not isinstance(brief, dict):
        print("SCHEMA FAIL <root>: project brief must be a JSON object")
        return 1
    errors = sorted(Draft202012Validator(schema).iter_errors(brief), key=lambda error: tuple(str(part) for part in error.path))
    for error in errors:
        location = ".".join(str(part) for part in error.path) or "<root>"
        print(f"SCHEMA FAIL {location}: {error.message}")

    blockers: list[str] = []
    def require_known(path: tuple[str, ...], value: object) -> None:
        if not isinstance(value, str) or not value.strip() or value.strip().lower() in {"unknown", "verify"} or value.strip().lower().startswith("replace-me") or "replace-with" in value.lower():
            blockers.append(".".join(path) + " must be replaced with a confirmed value")

    project = brief.get("project") if isinstance(brief.get("project"), dict) else {}
    engine = brief.get("engine") if isinstance(brief.get("engine"), dict) else {}
    geography = brief.get("geography") if isinstance(brief.get("geography"), dict) else {}
    require_known(("project", "name"), project.get("name"))
    require_known(("project", "pitch"), project.get("pitch"))
    require_known(("project", "core_verb"), project.get("core_verb"))
    require_known(("engine", "id"), engine.get("id"))
    require_known(("engine", "version"), engine.get("version"))
    require_known(("engine", "renderer"), engine.get("renderer"))
    for key in ("place", "dataset_id", "dataset_release_or_date", "source_crs", "target_crs", "vertical_datum", "aoi_bounds"):
        require_known(("geography", key), geography.get(key))

    hardware = brief.get("target_hardware") if isinstance(brief.get("target_hardware"), dict) else {}
    if hardware.get("status") != "confirmed":
        blockers.append("target_hardware.status must be 'confirmed' before implementation")
    for key in ("os", "cpu", "gpu", "quality_preset"):
        require_known(("target_hardware", key), hardware.get(key))

    references = brief.get("references") if isinstance(brief.get("references"), list) else []
    for index, reference in enumerate(references):
        if not isinstance(reference, dict):
            blockers.append(f"references.{index} must be an object")
            continue
        require_known(("references", str(index), "url"), reference.get("url"))
        if isinstance(reference.get("url"), str) and not reference["url"].startswith("https://"):
            blockers.append(f"references.{index}.url must use HTTPS")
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
