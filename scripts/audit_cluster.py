#!/usr/bin/env python3
"""Audit an aggregate frame: the exterior chunk plus every room visible through open doors.

A per-room audit is necessary and not sufficient. Four rooms that each pass 120 draw calls
still add 480 to whatever the street already costs, and lights are invisible to the per-room
geometry check. This script sums the cells that render in one frame and fails on the total.

    # street chunk in front of the building + the rooms a player can see through open doors
    python3 scripts/audit_cluster.py build/street_chunk.glb build/rooms/*.glb \
        --street --budget-from manifests/12_interiors_furniture.json

    python3 scripts/audit_cluster.py build/rooms/*.glb --budget-from manifests/12_interiors_furniture.json --json

`--street` marks the first path as the exterior chunk, which is not counted against
`rooms_visible_max`. Without it every path is a room.

Caveats stated honestly, because they are where this check stops:
  * Texture VRAM is summed, not deduplicated. It is an upper bound: two rooms sharing an atlas
    are counted twice. Passing is therefore meaningful; failing may be pessimistic.
  * glTF cannot express shadow casting. `shadow_lights_max` is checked against lights whose
    extras declare cast_shadow; anything else needs an engine-side capture (see
    specs/interior_streaming.md §7).
  * This measures the content of a frame, not frame time. The p95 trace is still required.

Exit status: 0 = every aggregate check passed, 1 = violated, 2 = a file could not be read.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from audit_glb import measure  # noqa: E402  (same directory, no package install)

DEFAULT_SCENE_BUDGET = {
    "fps_target": 60,
    "draw_calls_max": 2480,
    "triangles_max": 4_500_000,
    "texture_vram_mb_max": 1536,
    "materials_max": 160,
    "lights_max": 8,
    "shadow_lights_max": 2,
    "rooms_visible_max": 4,
}

# (check name, aggregate stat, human label)
AGGREGATE_CHECKS = (
    ("draw_calls_max", "draw_calls", "draw calls"),
    ("triangles_max", "triangles", "triangles"),
    ("texture_vram_mb_max", "texture_mb", "texture VRAM (MB, upper bound)"),
    ("materials_max", "materials_used", "materials bound"),
    ("lights_max", "lights", "punctual lights"),
    ("shadow_lights_max", "lights_shadow_declared", "lights declaring cast_shadow"),
    ("rooms_visible_max", "rooms", "visible rooms"),
)


def load_scene_budget(path: Path | None, overrides: list[str]) -> dict:
    budget = dict(DEFAULT_SCENE_BUDGET)
    if path is not None:
        doc = json.loads(path.read_text(encoding="utf-8"))
        declared = (doc.get("defaults") or {}).get("scene_budget")
        if not declared:
            raise ValueError(f"{path} has no defaults.scene_budget block")
        budget.update(declared)
    for item in overrides:
        key, _, raw = item.partition("=")
        if key not in budget:
            raise ValueError(f"unknown scene budget key: {key}")
        budget[key] = json.loads(raw)
    return budget


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Audit the aggregate budget of one rendered frame (street + visible rooms)."
    )
    parser.add_argument("glbs", nargs="+", help="every .glb that renders in this frame")
    parser.add_argument("--street", action="store_true",
                        help="the first path is the exterior chunk, not a room")
    parser.add_argument("--budget-from", help="manifest whose defaults.scene_budget applies")
    parser.add_argument("--set", dest="overrides", action="append", default=[],
                        metavar="KEY=VALUE", help="override one scene budget value")
    parser.add_argument("--json", action="store_true", help="machine-readable report")
    args = parser.parse_args()

    per_file = []
    for raw in args.glbs:
        path = Path(raw)
        try:
            stats = measure(path)
        except Exception as exc:  # noqa: BLE001 - surfaced verbatim with the path
            sys.stderr.write(f"ERROR: cannot read {path}: {exc}\n")
            return 2
        per_file.append((path, stats))

    try:
        budget = load_scene_budget(
            Path(args.budget_from) if args.budget_from else None, args.overrides
        )
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        sys.stderr.write(f"ERROR: cannot load scene budget: {exc}\n")
        return 2

    aggregate = {
        "files": len(per_file),
        "draw_calls": sum(s["draw_calls"] for _, s in per_file),
        "triangles": sum(s["triangles"] for _, s in per_file),
        "texture_mb": round(sum(s["texture_mb"] for _, s in per_file), 2),
        "materials_used": sum(s["materials_used"] for _, s in per_file),
        "lights": sum(s["lights"] for _, s in per_file),
        "lights_shadow_declared": sum(s["lights_shadow_declared"] for _, s in per_file),
        "untextured_primitives": sum(s["untextured_primitives"] for _, s in per_file),
        "rooms": len(per_file) - 1 if args.street else len(per_file),
    }

    checks = []
    for key, stat, label in AGGREGATE_CHECKS:
        value, cap = aggregate[stat], budget[key]
        checks.append({
            "check": key,
            "label": label,
            "passed": value <= cap,
            "value": value,
            "cap": cap,
            "detail": f"{value:,} / {cap:,}" if isinstance(value, int) else f"{value} / {cap}",
        })
    checks.append({
        "check": "no_untextured_primitives",
        "label": "untextured primitives",
        "passed": aggregate["untextured_primitives"] == 0,
        "value": aggregate["untextured_primitives"],
        "cap": 0,
        "detail": f"{aggregate['untextured_primitives']} across {aggregate['files']} file(s)",
    })

    failed = [c for c in checks if not c["passed"]]

    if args.json:
        print(json.dumps({
            "cluster": [str(p) for p, _ in per_file],
            "street": str(per_file[0][0]) if args.street else None,
            "budget": budget,
            "aggregate": aggregate,
            "per_file": [
                {"file": str(p), "draw_calls": s["draw_calls"], "triangles": s["triangles"],
                 "texture_mb": s["texture_mb"], "materials": s["materials_used"],
                 "lights": s["lights"]}
                for p, s in per_file
            ],
            "checks": checks,
            "passed": not failed,
        }, indent=2))
    else:
        print(f"\n  cluster of {aggregate['files']} file(s)"
              f"{'  (first = street)' if args.street else ''}\n")
        for path, stats in per_file:
            print(f"    {path.name:<44} draws {stats['draw_calls']:>5,}  "
                  f"tris {stats['triangles']:>9,}  tex {stats['texture_mb']:>6} MB  "
                  f"lights {stats['lights']:>3}")
        print()
        for item in checks:
            print(f"  {'PASS' if item['passed'] else 'FAIL'}  {item['check']:<28} {item['detail']}"
                  f"   ({item['label']})")
        print("\n  note: texture VRAM is summed, not deduplicated — an upper bound.")

    if failed:
        print(f"\nFAILED: {len(failed)} aggregate violation(s). This frame does not ship.\n")
        return 1
    print("\nOK: the aggregate frame is inside the scene budget.\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
