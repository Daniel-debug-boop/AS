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
    parser.add_argument("--manifests-dir", type=Path, default=Path("manifests"))
    args = parser.parse_args()
    try:
        sidecar = json.loads(args.sidecar.read_text(encoding="utf-8"))
        schema = json.loads(args.schema.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    if not isinstance(sidecar, dict):
        print("SIDECAR FAIL <root>: sidecar must be a JSON object")
        return 1
    errors = sorted(Draft202012Validator(schema).iter_errors(sidecar), key=lambda error: tuple(str(part) for part in error.path))
    for error in errors:
        location = ".".join(str(part) for part in error.path) or "<root>"
        print(f"SIDECAR FAIL {location}: {error.message}")
    blockers = []
    for key in ("asset_id", "source_entry_id", "dataset_name", "dataset_version_or_date",
                "download_query_or_bbox", "source_crs", "target_crs", "units_before", "axis_mapping", "license_spdx", "attribution"):
        value = sidecar.get(key)
        if not isinstance(value, str) or not value.strip() or "replace-" in value.lower() or value.strip().lower() == "unknown":
            blockers.append(f"{key} must contain a confirmed value")
    axis_mapping = str(sidecar.get("axis_mapping", "")).lower()
    if axis_mapping.startswith("document exact") or "replace-" in axis_mapping:
        blockers.append("axis_mapping must state the actual source-to-engine axis conversion")
    attribution = str(sidecar.get("attribution", "")).lower()
    if "exact required attribution" in attribution or "replace-" in attribution:
        blockers.append("attribution must contain the actual credit or explicitly state none")
    pipeline = sidecar.get("transform_pipeline")
    if not isinstance(pipeline, list) or not pipeline or any(
        not isinstance(step, str) or "replace-" in step.lower() or step.lower().startswith("tool version")
        for step in pipeline
    ):
        blockers.append("transform_pipeline must contain exact tool versions and commands")
    source_url = sidecar.get("source_url", "")
    if not isinstance(source_url, str) or not source_url.startswith("https://") or "replace-" in source_url.lower():
        blockers.append("source_url must use HTTPS")
    vertical_datum = str(sidecar.get("vertical_datum", "")).lower()
    if not vertical_datum or vertical_datum.strip() == "unknown":
        blockers.append("vertical_datum must be identified or explicitly marked approximate")

    manifest_id = sidecar.get("source_manifest_id")
    entry_id = sidecar.get("source_entry_id")
    manifest_found = False
    expected_license = None
    if isinstance(manifest_id, str) and isinstance(entry_id, str) and args.manifests_dir.is_dir():
        for manifest_path in args.manifests_dir.glob("*.json"):
            try:
                document = json.loads(manifest_path.read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            if not isinstance(document, dict):
                continue
            if document.get("manifest_id") == manifest_id:
                manifest_entry = next(
                    (item for item in document.get("entries", [])
                     if isinstance(item, dict) and item.get("id") == entry_id),
                    None,
                )
                manifest_found = manifest_entry is not None
                if manifest_entry is not None:
                    license_data = manifest_entry.get("license")
                    if isinstance(license_data, dict):
                        expected_license = license_data.get("spdx")
                break
    if not manifest_found:
        blockers.append(f"source route {manifest_id}/{entry_id} does not resolve to an entry in {args.manifests_dir}")
    elif expected_license and expected_license != "MIXED-CHECK-PER-ASSET":
        if sidecar.get("license_spdx") != expected_license:
            blockers.append(f"license_spdx must match manifest route license {expected_license}")
    elif sidecar.get("license_spdx") == "MIXED-CHECK-PER-ASSET":
        blockers.append("license_spdx must record the exact per-asset license, not the manifest's mixed-license marker")

    for blocker in blockers:
        print("SIDECAR BLOCKER " + blocker)
    if errors or blockers:
        print(f"NOT READY: {len(errors)} schema error(s), {len(blockers)} provenance blocker(s)")
        return 1
    print(f"SIDECAR READY: {sidecar.get('asset_id', args.sidecar.stem)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
