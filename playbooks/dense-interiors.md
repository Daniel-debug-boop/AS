# Playbook — Dense Interiors (many openable rooms)

A single building with **8–12 enterable rooms**, working doors, no load screens, one street outside.
This is the playbook the earlier cut list used to delete. It is now the primary scope when the
request is "interiors".

| | |
|---|---|
| **Slice** | One building, 8–12 rooms, 2 floors, 1 stairwell, 3 interactions inside, 10–15 min of play |
| **Engine** | Godot 4 (`godot-engine`) — visibility ranges + baked occluders; Jolt for physics |
| **Budget** | `12_interiors_furniture.json` `defaults.interior_budget` (120 draw calls, 250 k tris, 256 MB VRAM per room) |
| **Spec** | `open-world-manifest/specs/interior_streaming.md` — binding |
| **Routes** | shell `ifcopenshell` / `sweethome3d` / `openscad`; furniture `polyhaven-models` / `quaternius-furniture` / `poly-pizza` / `google-scanned-objects`; materials `ambientcg-api`; door hardware `sketchfab-data-api`; audio `freesound-api`; nav `recastnavigation` |

## G0 scope

One building on a real street from `01_gis_3d_cities.json`, with an address. Pitch in one sentence:
*"Enter a Berlin apartment block, find three tenants' keys, open the roof door."*

Non-goals written down: no NPC schedules, no combat indoors, no second building, no basement.

## G1 route

Fill `docs/routes.md`. One line per room, naming its shell source and its furniture family. Two
different furniture families in one building is a scope error — pick one.

## G2 shell

1. Get the building's footprint from 01, its interior from `ifcopenshell` (or author the shell
   parametrically in `openscad` when no IFC exists). Never model walls by hand.
2. Split the shell into **rooms**, one sealed volume each. Every room is a box in the interior
   root's space. Record `bounds_m`.
3. Cut doorways at 0.90 × 2.10 m, thresholds flush. One door leaf object per doorway, hinge side
   recorded.
4. Build the stairwell as its own cell, joined to both floors by `kind=stair` portals.
5. Verify with the real-dimension table: eye 1.72 m, door 2.10 m, room height 2.7–3.6 m, corridor
   1.2 m clear from every portal.

## G3 cells and portals

1. Export one `.glb` per room per LOD (L0, L1 shell-only).
2. Bake an occluder per shell. Set `visibility_range_begin = 0`, `end = 22 m`.
3. Implement the portal state machine from spec §5.1: current room always visible; a neighbour is
   visible only through one open portal; closed doors cull their neighbour.
4. Doors: spherecast interaction at 2.0 m, 200–400 ms swing, collider released past 60% open,
   open/close sound, `locked` state, state in the save file.
5. Async load rooms off the main thread. Preload the two neighbours. Evict at 3 rooms.

## G4 dress

- One furniture family per building; ≥ 8 items and ≥ 5 distinct ids per room.
- Floor ≠ wall material in every room; ≥ 1 wall prop per room; ceiling textured (P9).
- ≤ 4 lights per room, one family; bake where possible.
- Wear decals at every door frame and stair edge.
- No furniture intersecting walls or other furniture; 1.2 m clear at every doorway.
- Audio: door open, door close, floor-material footsteps, one room ambience bed, one music state.

## G5 optimize

Gate every room glb (gltf-transform → gltfpack → gltf-validator), then:

```bash
python3 open-world-manifest/scripts/audit_glb.py build/rooms/<room>_l0.glb \
  --room --budget-from open-world-manifest/manifests/12_interiors_furniture.json
```

All rooms exit 0. Then measure the worst case: stand in the room with 3 open doors and capture 60 s
of frame time. p95 ≤ 16.7 ms, no hitch over one frame while walking through every door twice.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Enterable | 8/8 nominated rooms reachable by walking; no teleport, no fade |
| Doors | 5/5 doors 2.05–2.15 m clear, 90–110° swing, no leaf clip |
| Cells | Room count equals cell count equals sealed collider volumes |
| Budget | `audit_glb.py --room` exit 0 for every room |
| Cluster | ≤ 4 rooms rendering at the worst crossroads |
| Hitch | No frame > 16.7 ms walking every doorway twice |
| Navmesh | Path query street → every room succeeds |
| Save | Door states and room position survive quit/reload |
| Density | ≥ 8 items, ≥ 5 distinct furniture ids per room |
| Look | 3 eye-height screenshots per building: entrance, room, stairwell |

## Cut list (in this order)

1. Second floor. 2. Rooftop access. 3. Locked-door puzzles → all doors unlocked. 4. Room-specific
ambience → one building bed. 5. Basement. Never cut: door behaviour, per-room budget, cell split,
save state.
