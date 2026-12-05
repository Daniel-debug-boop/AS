#!/usr/bin/env python3
"""Validate the provenance and cleanup record attached to an imported 3D asset."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sidecar", type=Path)
    parser.add_argument("--schema", type=Path, default=Path("schemas/asset-provenance.schema.json"))
    args = parser.parse_args()
    try:
        sidecar = json.loads(args.sidecar.read_text(encoding="utf-8"))
        schema = json.loads(args.schema.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    errors = sorted(Draft202012Validator(schema).iter_errors(sidecar), key=lambda error: list(error.path))
    for error in errors:
        location = ".".join(str(part) for part in error.path) or "<root>"
        print(f"SIDECAR FAIL {location}: {error.message}")
    if errors:
        print(f"NOT READY: {len(errors)} provenance error(s)")
        return 1
    print(f"SIDECAR READY: {sidecar.get('asset_id', args.sidecar.stem)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
