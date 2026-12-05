#!/usr/bin/env python3
"""Validate every manifest against the schema and the cross-manifest invariants.

Checks performed
----------------
1. JSON syntax of the schema and every manifest.
2. Structural validation against JSON Schema draft 2020-12.
3. Cross-manifest invariants a schema cannot express:
   - entry ids are globally unique
   - `optimization_steps[].entry` resolves to a tool id in 06_optimization_pipeline.json
   - `user_api_token` declares `auth_env_var`
   - `browser_session_or_user_prompt` declares `search_url_template`
   - `strict_2d_only` carries `restriction: 2D_UI_HUD_ONLY`
   - every 3D manifest entry declares `requires_optimization_gate`
   - every 3D manifest publishes a production `budget` in `defaults`
   - the interiors manifest publishes `interior_budget` and `scene_budget` in `defaults`
   - `endpoints[]` does not repeat `url`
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
# Manifests whose entries may carry 3D geometry, so the gate and budget apply.
GATE_MANIFESTS = {
    "01_gis_3d_cities.json",
    "02_3d_models_kits.json",
    "04_pbr_textures_hdri.json",
}
REQUIRED_BUDGET_KEYS = (
    "draw_calls_max",
    "triangles_visible_max",
    "texture_vram_mb_max",
    "materials_max_per_asset",
    "lod_min_levels",
)
INTERIOR_MANIFEST = "12_interiors_furniture.json"
REQUIRED_INTERIOR_KEYS = (
    "draw_calls_per_room_max",
    "triangles_per_room_max",
    "texture_vram_mb_per_room_max",
    "materials_max_per_room",
    "lights_max_per_room",
    "rooms_visible_max",
    "portals_per_room_max",
    "furniture_items_min",
    "distinct_furniture_min",
    "streaming_hitch_frames_max",
)
REQUIRED_SCENE_KEYS = (
    "draw_calls_max",
    "triangles_max",
    "texture_vram_mb_max",
    "materials_max",
    "lights_max",
    "shadow_lights_max",
    "rooms_visible_max",
)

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


def check_budget(name: str, doc: dict) -> None:
    budget = (doc.get("defaults") or {}).get("budget")
    if not isinstance(budget, dict):
        errors.append(f"{name}: 3D manifest must publish defaults.budget")
        return
    for key in REQUIRED_BUDGET_KEYS:
        if key not in budget:
            errors.append(f"{name}: defaults.budget is missing '{key}'")
    lod = budget.get("lod_min_levels")
    if isinstance(lod, int) and lod < 3:
        warnings.append(f"{name}: defaults.budget lod_min_levels={lod} is below the 3-LOD contract")


def check_interior_budget(name: str, doc: dict) -> None:
    budget = (doc.get("defaults") or {}).get("interior_budget")
    if not isinstance(budget, dict):
        errors.append(f"{name}: interiors manifest must publish defaults.interior_budget")
        return
    for key in REQUIRED_INTERIOR_KEYS:
        if key not in budget:
            errors.append(f"{name}: defaults.interior_budget is missing '{key}'")
    rooms = budget.get("rooms_visible_max")
    if isinstance(rooms, int) and rooms > 4:
        warnings.append(
            f"{name}: rooms_visible_max={rooms} exceeds the 4-room portal-culling target "
            f"in specs/interior_streaming.md"
        )
    hitch = budget.get("streaming_hitch_frames_max")
    if isinstance(hitch, int) and hitch > 1:
        warnings.append(f"{name}: streaming_hitch_frames_max={hitch} breaks the 1-frame room-load rule")

    scene = (doc.get("defaults") or {}).get("scene_budget")
    if not isinstance(scene, dict):
        errors.append(f"{name}: interiors manifest must publish defaults.scene_budget")
        return
    for key in REQUIRED_SCENE_KEYS:
        if key not in scene:
            errors.append(f"{name}: defaults.scene_budget is missing '{key}'")
    lights = scene.get("lights_max")
    shadows = scene.get("shadow_lights_max")
    if isinstance(lights, int) and isinstance(shadows, int) and shadows > lights:
        errors.append(f"{name}: scene_budget shadow_lights_max={shadows} exceeds lights_max={lights}")
    if isinstance(lights, int) and lights > 16:
        warnings.append(f"{name}: scene_budget lights_max={lights} is above the 16-light forward-render target")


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
        return report()

    try:
        Draft202012Validator.check_schema(schema)
    except Exception as exc:  # noqa: BLE001 - surfaced verbatim
        errors.append(f"{rel(schema_path)}: invalid JSON Schema: {exc}")
        return report()

    validator = Draft202012Validator(schema)

    files = sorted(manifest_dir.glob("*.json"))
    if not files:
        errors.append(f"{rel(manifest_dir)}: no manifest files found")
        return report()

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

        if path.name in GATE_MANIFESTS:
            check_budget(path.name, doc)
        if path.name == INTERIOR_MANIFEST:
            check_interior_budget(path.name, doc)

        for entry in doc.get("entries") or []:
            if not isinstance(entry, dict) or not isinstance(entry.get("id"), str):
                continue
            eid = entry["id"]
            where = f"{path.name}:{eid}"

            if eid in seen_ids:
                errors.append(f"{where}: duplicate entry id (also in {seen_ids[eid]})")
            else:
                seen_ids[eid] = path.name

            method = entry.get("access_method")
            if method == "user_api_token" and not entry.get("auth_env_var"):
                errors.append(f"{where}: access_method user_api_token requires auth_env_var")
            if method == "browser_session_or_user_prompt" and not entry.get("search_url_template"):
                errors.append(f"{where}: access_method browser_session_or_user_prompt requires search_url_template")
            if method == "strict_2d_only" and entry.get("restriction") != "2D_UI_HUD_ONLY":
                errors.append(f"{where}: access_method strict_2d_only requires restriction 2D_UI_HUD_ONLY")

            if entry.get("url") in (entry.get("endpoints") or []):
                warnings.append(f"{where}: endpoints repeats url; keep endpoints distinct")

            if path.name in GATE_MANIFESTS:
                if "requires_optimization_gate" not in entry:
                    errors.append(f"{where}: must declare requires_optimization_gate explicitly")
                elif entry["requires_optimization_gate"] is True:
                    steps = entry.get("optimization_steps") or []
                    if len(steps) < 2:
                        warnings.append(f"{where}: gated entry lists {len(steps)} optimization step(s)")

    pipeline_doc = documents.get(PIPELINE_FILE, {})
    if not pipeline_doc:
        errors.append(f"missing manifest: {PIPELINE_FILE}")
    tool_ids = {
        e.get("id")
        for e in pipeline_doc.get("entries", [])
        if isinstance(e, dict) and isinstance(e.get("id"), str)
    }

    for name, doc in documents.items():
        for entry in doc.get("entries") or []:
            if not isinstance(entry, dict):
                continue
            for step in entry.get("optimization_steps") or []:
                ref = isinstance(step, dict) and step.get("entry")
                if ref and ref not in tool_ids:
                    errors.append(
                        f"{name}:{entry.get('id')}: optimization step references unknown tool '{ref}'"
                    )

    for path in files:
        doc = documents.get(path.name)
        if doc is None:
            continue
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
