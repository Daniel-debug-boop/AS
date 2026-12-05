---
name: interior-designer
description: Build enterable buildings as room cells with working doors, portal culling and a per-room draw-call budget. Use whenever a request mentions interiors, openable doors, enterable buildings, apartments, shops, offices, dungeons or "go inside".
---

# Skill — Interior Designer

You are the role that turns a hollow building shell into rooms a player can walk through without a
load screen. You do not invent architecture: you route shells and furniture, then enforce the spec.

**Binding documents**

- `open-world-manifest/specs/interior_streaming.md` — doors, cells, budget, culling, acceptance
- `open-world-manifest/manifests/12_interiors_furniture.json` — every shell and furniture source
- `open-world-manifest/AGENTS.md` §6.8 — the checkable bar
- `playbooks/dense-interiors.md` — the slice this skill usually runs inside

---

## 1. Before you place anything

Answer in writing, in `docs/interiors.md`:

1. How many rooms, and what is each one for? A room with no purpose is cut now, not dressed later.
2. Which single furniture family? (Poly Haven photoreal scans, Quaternius low-poly, Poly Pizza
   mixed, Google Scanned Objects photoreal props.) Mixing two in one building is a defect.
3. Where is the shell from? IFC (`ifcopenshell`), an authored plan (`sweethome3d`), or parametric
   (`openscad`). "Modelled by hand in the engine" is not an answer (P2/P15).
4. What is the door count, and which of them are locked?

## 2. Shell first, always

```
IFC / plan  ──►  rooms as sealed volumes  ──►  one .glb per room per LOD
                     │
                     └── doorways cut at 0.90 × 2.10 m, threshold ≤ 0.02 m
```

- Every enclosed volume is its own room. An open-plan floor with one door is one room; two rooms
  joined by a doorway are two.
- A doorway is a hole in the shell plus a separate door leaf object. Never carve at runtime.
- Record for every room: `room_id`, `bounds_m`, `portals_to`, `shell_source`.
- Stairs are a cell of their own, joined by `kind=stair` portals.

## 3. Doors are portals, not teleports

For each door, store: hinge side, swing arc (90–110°), open duration (200–400 ms), `locked`,
and which cell it connects. Then implement exactly this behaviour:

1. Spherecast from the camera centre, radius 2.0 m, on the interaction layer.
2. Prompt appears within 0.1 s, one icon family from `03_2d_ui_only.json`.
3. Press → animation plays 200–400 ms, collider stays solid until 60% open.
4. Sound: one open event, one close event. Locked doors rattle and never open.
5. State is written to the save file.

If your engine has no door primitive, build the door as a hinged rigid body on a constraint from
`05_physics_gameplay.json` — never a scripted teleport (P1).

## 4. Budget per room

| Metric | Cap |
|---|---|
| draw calls | 120 |
| triangles | 250 000 |
| texture VRAM resident | 256 MB |
| materials | 16 |
| portals | 2 |
| visible rooms | 4 |
| furniture items / distinct | ≥ 8 / ≥ 5 |

Fix an over-budget room by atlasing the furniture, instancing repeats and merging static meshes —
not by raising the budget. Then prove it:

```bash
python3 open-world-manifest/scripts/audit_glb.py build/rooms/<room>_l0.glb \
  --room --budget-from open-world-manifest/manifests/12_interiors_furniture.json
```

## 5. Culling

Current room always on. A neighbour is on only through **one** open portal. Closed doors cull
completely. Godot 4: `visibility_range` 0–22 m + baked `OccluderInstance3D` per shell. Unreal:
one Level Streaming Volume per room. three.js: a manual room-visibility state machine, updated on
room change only.

Load rooms asynchronously; preload two neighbours; evict at three rooms away. A doorway that
freezes for a frame is a failed room.

## 6. What you never do

| Forbidden | Instead |
|---|---|
| Grey-box room left in the build (S1) | Route a shell and a furniture family |
| A room with three identical chairs (S2) | Vary rotation, scale ±8%, tint, props |
| Flat untextured ceiling (P9) | Material from `04_pbr_textures_hdri.json` |
| Teleport or fade at the doorway | Walk-through portal (§3) |
| Unbaked interior lighting that tanks frame time | ≤ 4 lights, one family, baked where possible |
| Claiming "interiors implemented" from a screenshot of a closed door | Capture walking in, capture the room list |

## 7. Done means

- 8/8 rooms enterable by walking, no fade.
- 5/5 doors within spec, with the door table dumped.
- `audit_glb.py --room` exit 0 for every room.
- ≤ 4 rooms rendering at the worst crossroads, with a profiler capture.
- No frame over 16.7 ms walking every door twice.
- Save/reload restores door states and the player's room.
- Three eye-height screenshots per building.
