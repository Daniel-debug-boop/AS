#!/usr/bin/env python3
"""Audit a .glb against the production budget before it may enter an engine.

Parses the binary glTF container directly (no dependencies) and measures static content
metrics: triangles, draw calls, material count, embedded texture payload bytes, bounds,
root scale, and base-color bindings. It cannot measure decoded texture allocation,
GPU VRAM, or runtime frame time.

The budget comes from a manifest's `defaults.budget` block:

    python3 scripts/audit_glb.py build/aoi.glb --budget-from manifests/01_gis_3d_cities.json
    python3 scripts/audit_glb.py build/hero.glb --budget-from manifests/02_3d_models_kits.json --json
    python3 scripts/audit_glb.py build/rooms/lobby_l0.glb --room \
        --budget-from manifests/12_interiors_furniture.json

Exit status: 0 = every check passed, 1 = budget violated, 2 = the file could not be
read. A failing audit means the asset does not go into the game, full stop.
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
from pathlib import Path

MAGIC = 0x46546C67
CHUNK_JSON = 0x4E4F534A
CHUNK_BIN = 0x004E4942

IDENTITY = (1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0)

DEFAULT_BUDGET = {
    "fps_target": 60,
    "draw_calls_max": 1500,
    "triangles_visible_max": 3_000_000,
    "texture_vram_mb_max": 1024,
    "materials_max_per_asset": 8,
    "lod_min_levels": 3,
    "streaming_chunk_m": 500,
    "texel_density_px_per_m": [256, 512],
    "lights_max": 8,
}

# specs/interior_streaming.md: a room is audited against its own caps, not the district's.
INTERIOR_KEY_MAP = {
    "draw_calls_per_room_max": "draw_calls_max",
    "triangles_per_room_max": "triangles_visible_max",
    "texture_vram_mb_per_room_max": "texture_vram_mb_max",
    "materials_max_per_room": "materials_max_per_asset",
    "lights_max_per_room": "lights_max",
}
DEFAULT_INTERIOR_BUDGET = {
    "draw_calls_per_room_max": 120,
    "triangles_per_room_max": 250_000,
    "texture_vram_mb_per_room_max": 256,
    "materials_max_per_room": 16,
    "lights_max_per_room": 4,
}


def read_glb(path: Path) -> tuple[dict, int]:
    data = path.read_bytes()
    if len(data) < 12:
        raise ValueError("file is shorter than a GLB header")
    magic, version, total = struct.unpack_from("<III", data, 0)
    if magic != MAGIC:
        raise ValueError("not a GLB: bad magic (expected glTF)")
    if version != 2:
        raise ValueError(f"unsupported glTF version {version}")
    if total != len(data):
        raise ValueError(f"GLB header declares {total} bytes but file contains {len(data)}")
    offset, doc, bin_length = 12, None, 0
    while offset + 8 <= total:
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        if offset + length > total:
            raise ValueError("GLB chunk extends beyond the declared file length")
        chunk = data[offset : offset + length]
        offset += length
        if kind == CHUNK_JSON and doc is None:
            doc = json.loads(chunk.decode("utf-8").rstrip("\x00 "))
        elif kind == CHUNK_BIN:
            bin_length = length
    if offset != total:
        raise ValueError("GLB ends with an incomplete chunk header")
    if not isinstance(doc, dict):
        raise ValueError("GLB has no valid JSON object chunk")
    return doc, bin_length


def mat_mul(a: tuple, b: tuple) -> tuple:
    out = [0.0] * 16
    for col in range(4):
        for row in range(4):
            out[col * 4 + row] = sum(a[k * 4 + row] * b[col * 4 + k] for k in range(4))
    return tuple(out)


def local_matrix(node: dict) -> tuple:
    if "matrix" in node and len(node["matrix"]) == 16:
        return tuple(float(v) for v in node["matrix"])

    tx, ty, tz = node.get("translation", (0.0, 0.0, 0.0))
    sx, sy, sz = node.get("scale", (1.0, 1.0, 1.0))
    qx, qy, qz, qw = node.get("rotation", (0.0, 0.0, 0.0, 1.0))
    norm = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw) or 1.0
    qx, qy, qz, qw = qx / norm, qy / norm, qz / norm, qw / norm

    m = [
        1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy + qz * qw), 2 * (qx * qz - qy * qw), 0.0,
        2 * (qx * qy - qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz + qx * qw), 0.0,
        2 * (qx * qz + qy * qw), 2 * (qy * qz - qx * qw), 1 - 2 * (qx * qx + qy * qy), 0.0,
        0.0, 0.0, 0.0, 1.0,
    ]
    for i in (0, 1, 2):
        m[i] *= sx
        m[4 + i] *= sy
        m[8 + i] *= sz
    m[12], m[13], m[14] = float(tx), float(ty), float(tz)
    return tuple(m)


def transform_point(m: tuple, point: tuple) -> tuple:
    x, y, z = point
    return (
        m[0] * x + m[4] * y + m[8] * z + m[12],
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
    )


def primitive_triangles(doc: dict, primitive: dict) -> int:
    mode = primitive.get("mode", 4)
    if "indices" in primitive:
        count = doc["accessors"][primitive["indices"]]["count"]
    else:
        attributes = primitive.get("attributes", {})
        if "POSITION" not in attributes:
            return 0
        count = doc["accessors"][attributes["POSITION"]]["count"]
    if mode == 4:
        return count // 3
    if mode in (5, 6):
        return max(0, count - 2)
    return 0


def measure(path: Path) -> dict:
    doc, bin_length = read_glb(path)
    accessors = doc.get("accessors", [])
    materials = doc.get("materials", [])
    textures = doc.get("textures", [])
    images = doc.get("images", [])
    buffer_views = doc.get("bufferViews", [])
    nodes = doc.get("nodes", [])

    stats = {
        "file_bytes": path.stat().st_size,
        "bin_bytes": bin_length,
        "nodes": len(nodes),
        "meshes": len(doc.get("meshes", [])),
        "materials": len(materials),
        "textures": len(textures),
        "images": len(images),
        "animations": len(doc.get("animations", [])),
        "triangles": 0,
        "vertices": 0,
        "draw_calls": 0,
        "untextured_primitives": 0,
        "missing_texcoord_primitives": 0,
        "external_images": sum(1 for image in images if isinstance(image, dict) and isinstance(image.get("uri"), str)),
        "materials_used": set(),
        "root_scale_max_deviation": 0.0,
        "lights": 0,
        "lights_shadow_declared": 0,
    }

    # glTF carries punctual lights but no shadow flag: shadow count is engine-side evidence.
    punctual = (doc.get("extensions") or {}).get("KHR_lights_punctual") or {}
    declared_lights = punctual.get("lights") or []
    stats["lights"] = len(declared_lights)
    stats["lights_shadow_declared"] = sum(
        1
        for light in declared_lights
        if isinstance(light, dict) and (light.get("extras") or {}).get("cast_shadow")
    )

    lo = [math.inf] * 3
    hi = [-math.inf] * 3

    def add_bbox(primitive: dict, world: tuple) -> None:
        position = (primitive.get("attributes") or {}).get("POSITION")
        if position is None:
            return
        accessor = accessors[position]
        amin, amax = accessor.get("min"), accessor.get("max")
        if not amin or not amax or len(amin) < 3:
            return
        for xi in (amin[0], amax[0]):
            for yi in (amin[1], amax[1]):
                for zi in (amin[2], amax[2]):
                    point = transform_point(world, (xi, yi, zi))
                    for axis in range(3):
                        lo[axis] = min(lo[axis], point[axis])
                        hi[axis] = max(hi[axis], point[axis])

    def add_mesh(node: dict, world: tuple) -> None:
        for primitive in doc["meshes"][node["mesh"]].get("primitives", []):
            stats["draw_calls"] += 1
            stats["triangles"] += primitive_triangles(doc, primitive)
            position = (primitive.get("attributes") or {}).get("POSITION")
            if position is not None:
                stats["vertices"] += accessors[position]["count"]
            material_index = primitive.get("material")
            if material_index is None:
                stats["untextured_primitives"] += 1
            else:
                stats["materials_used"].add(material_index)
                material = materials[material_index] if material_index < len(materials) else {}
                pbr = material.get("pbrMetallicRoughness", {})
                base_texture = pbr.get("baseColorTexture")
                has_texture_or_factor = isinstance(base_texture, dict) or "baseColorFactor" in pbr
                if not has_texture_or_factor:
                    stats["untextured_primitives"] += 1
                if isinstance(base_texture, dict):
                    texcoord_index = base_texture.get("texCoord", 0)
                    texcoord_name = f"TEXCOORD_{texcoord_index}"
                    if texcoord_name not in (primitive.get("attributes") or {}):
                        stats["missing_texcoord_primitives"] += 1
            add_bbox(primitive, world)

    def walk(index: int, parent: tuple, seen: set[int]) -> None:
        if index in seen or index >= len(nodes):
            return
        seen.add(index)
        node = nodes[index]
        world = mat_mul(parent, local_matrix(node))
        if "mesh" in node and node["mesh"] < len(doc.get("meshes", [])):
            add_mesh(node, world)
        for child in node.get("children", []):
            walk(child, world, seen)

    scenes = doc.get("scenes") or []
    scene_index = doc.get("scene", 0)
    roots: list[int] = []
    if scenes and scene_index < len(scenes):
        roots = list(scenes[scene_index].get("nodes", []))
    if not roots:
        referenced = {c for n in nodes for c in n.get("children", [])}
        roots = [i for i in range(len(nodes)) if i not in referenced]

    seen: set[int] = set()
    for root in roots:
        walk(root, IDENTITY, seen)
        if root < len(nodes):
            node = nodes[root]
            if "matrix" in node and len(node["matrix"]) == 16:
                matrix = [float(value) for value in node["matrix"]]
                scale = (
                    math.sqrt(sum(matrix[i] ** 2 for i in (0, 1, 2))),
                    math.sqrt(sum(matrix[i] ** 2 for i in (4, 5, 6))),
                    math.sqrt(sum(matrix[i] ** 2 for i in (8, 9, 10))),
                )
            else:
                scale = node.get("scale", (1.0, 1.0, 1.0))
            deviation = max(abs(float(value) - 1.0) for value in scale)
            stats["root_scale_max_deviation"] = max(stats["root_scale_max_deviation"], deviation)

    if math.isfinite(lo[0]):
        stats["bbox_min"] = [round(v, 4) for v in lo]
        stats["bbox_max"] = [round(v, 4) for v in hi]
        stats["size_m"] = [round(hi[i] - lo[i], 4) for i in range(3)]
    else:
        stats["bbox_min"] = stats["bbox_max"] = [0.0, 0.0, 0.0]
        stats["size_m"] = [0.0, 0.0, 0.0]

    texture_bytes = 0
    for image in images:
        view_index = image.get("bufferView")
        if isinstance(view_index, int) and view_index < len(buffer_views):
            texture_bytes += int(buffer_views[view_index].get("byteLength", 0))
    stats["texture_bytes"] = texture_bytes
    stats["texture_mb"] = round(texture_bytes / (1024 * 1024), 6)
    stats["texture_memory_note"] = (
        "Embedded image payload only; excludes external images, decoded mipmaps, "
        "GPU format alignment, residency, and runtime allocations. Not a VRAM measurement."
    )
    stats["materials_used"] = len(stats["materials_used"])
    return stats


def load_budget(path: Path | None, overrides: list[str], room: bool = False) -> dict:
    budget = dict(DEFAULT_BUDGET)
    if room:
        # Interiors are capped per room: no L2 (the room is culled, not simplified).
        budget["lod_min_levels"] = 2
        budget.update(DEFAULT_INTERIOR_BUDGET)
    if path is not None:
        doc = json.loads(path.read_text(encoding="utf-8"))
        defaults = doc.get("defaults") or {}
        if room:
            declared = defaults.get("interior_budget")
            if not declared:
                raise ValueError(f"{path} has no defaults.interior_budget block")
            for source, target in INTERIOR_KEY_MAP.items():
                if source in declared:
                    budget[target] = declared[source]
        else:
            declared = defaults.get("budget")
            if not declared:
                raise ValueError(f"{path} has no defaults.budget block")
            budget.update(declared)
    for item in overrides:
        key, _, raw = item.partition("=")
        if key not in budget:
            raise ValueError(f"unknown budget key: {key}")
        budget[key] = json.loads(raw)
    return budget


def evaluate(stats: dict, budget: dict) -> list[dict]:
    checks = []

    def check(name: str, passed: bool, detail: str) -> None:
        checks.append({"check": name, "passed": bool(passed), "detail": detail})

    check(
        "triangles_visible_max",
        stats["triangles"] <= budget["triangles_visible_max"],
        f"{stats['triangles']:,} / {budget['triangles_visible_max']:,}",
    )
    check(
        "draw_calls_max",
        stats["draw_calls"] <= budget["draw_calls_max"],
        f"{stats['draw_calls']:,} / {budget['draw_calls_max']:,}",
    )
    check(
        "materials_max_per_asset",
        stats["materials_used"] <= budget["materials_max_per_asset"],
        f"{stats['materials_used']} / {budget['materials_max_per_asset']}",
    )

    height = stats["size_m"][1]
    tolerance = max(0.02 * height, 0.01)
    check(
        "pivot_bottom_center",
        abs(stats["bbox_min"][1]) <= tolerance,
        f"bbox.min.y = {stats['bbox_min'][1]} m (tolerance {round(tolerance, 3)} m)",
    )
    check(
        "units_meters_plausible",
        0.02 <= max(stats["size_m"]) <= 200_000,
        f"largest dimension {max(stats['size_m'])} m",
    )
    check(
        "root_scale_uniform",
        stats["root_scale_max_deviation"] <= 1e-3,
        f"max deviation from 1.0 = {stats['root_scale_max_deviation']}",
    )
    check(
        "no_untextured_primitives",
        stats["untextured_primitives"] == 0,
        f"{stats['untextured_primitives']} primitive(s) without a base colour texture or factor",
    )
    check(
        "textured_primitives_have_uvs",
        stats["missing_texcoord_primitives"] == 0,
        f"{stats['missing_texcoord_primitives']} textured primitive(s) missing the UV set required by baseColorTexture",
    )
    lights_max = budget.get("lights_max", 8)
    check(
        "lights_max",
        stats["lights"] <= lights_max,
        f"{stats['lights']} / {lights_max} punctual lights (glTF cannot express shadow casting — confirm in-engine)",
    )
    return checks


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit a .glb against the production budget.")
    parser.add_argument("glb", help="path to the optimized .glb")
    parser.add_argument("--budget-from", help="manifest whose defaults.budget applies")
    parser.add_argument("--set", dest="overrides", action="append", default=[],
                        metavar="KEY=VALUE", help="override one budget value")
    parser.add_argument("--room", action="store_true",
                        help="audit a single interior room cell against defaults.interior_budget")
    parser.add_argument("--json", action="store_true", help="machine-readable report")
    args = parser.parse_args()

    path = Path(args.glb)
    try:
        stats = measure(path)
    except (OSError, ValueError, struct.error, json.JSONDecodeError) as exc:
        sys.stderr.write(f"ERROR: cannot read {path}: {exc}\n")
        return 2

    try:
        budget = load_budget(
            Path(args.budget_from) if args.budget_from else None, args.overrides, room=args.room
        )
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        sys.stderr.write(f"ERROR: cannot load budget: {exc}\n")
        return 2

    checks = evaluate(stats, budget)
    failed = [c for c in checks if not c["passed"]]

    if args.json:
        print(json.dumps({"asset": str(path), "budget": budget, "stats": stats,
                          "checks": checks, "passed": not failed,
                          "requires_engine_validation": ["texture_vram_mb_max", "p95_frame_time"]}, indent=2))
    else:
        print(f"\n  {path}  ({stats['file_bytes'] / 1024 / 1024:.2f} MB)\n")
        print(f"  triangles        {stats['triangles']:>12,}")
        print(f"  vertices         {stats['vertices']:>12,}")
        print(f"  draw calls       {stats['draw_calls']:>12,}")
        print(f"  materials used   {stats['materials_used']:>12,}")
        print(f"  punctual lights  {stats['lights']:>12,}   ({stats['lights_shadow_declared']} declare cast_shadow)")
        print(f"  textures         {stats['textures']:>12,}   ({stats['texture_mb']} MB embedded payload; not VRAM)")
        print("  note             profile GPU memory in the target engine; this is not a VRAM measurement")
        print(f"  size (x, y, z)   {stats['size_m'][0]:>12} {stats['size_m'][1]:>8} {stats['size_m'][2]:>8}  m")
        print(f"  bbox min         {stats['bbox_min']}")
        print()
        for item in checks:
            print(f"  {'PASS' if item['passed'] else 'FAIL'}  {item['check']:<28} {item['detail']}")

    if failed:
        print(f"\nFAILED: {len(failed)} budget violation(s). Do not import this asset.\n")
        return 1
    print("\nOK: asset passes the production budget.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
