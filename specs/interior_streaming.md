# Interior Streaming Spec — doors, portals, rooms

> Normative companion to `AGENTS.md` §6.8 and to `manifests/12_interiors_furniture.json`.
> Every enterable building obeys this document. A room that does not is not shipped.

An open world dies indoors. Exterior data is routed (01), exteriors stream on a 500 m grid, and
every surface is measured. Interiors break that model because a city block can hold hundreds of
rooms, each with its own furniture, materials and lights, and no budget written for a street
survives contact with a cupboard.

This spec replaces "interior access" as a cut-list item with a contract: **rooms are cells, doors
are portals, and both are measured.**

---

## 1. Vocabulary (fixed, use these names in code)

| Term | Definition |
|---|---|
| **Room** | One enclosed volume with a floor, ceiling and closed walls except at portals. Bounded by a box. Maps 1:1 to one `.glb` and one occlusion cell. |
| **Cell** | The streaming and culling unit. Always exactly one room. Never split a room across two cells. |
| **Portal** | A door, archway, window or hole that joins two cells. An open passage is a portal with `kind=arch`; a door is a portal with `kind=door`. |
| **Cluster** | Every cell that renders in one frame: the exterior chunk in view, the current room, and the rooms visible through its open portals (at most 4 rooms). The unit both the renderer and `audit_cluster.py` measure. |
| **Shell** | Walls, floor, ceiling and openings — no furniture, no props. |
| **Dressing** | Furniture, wall props, rugs, lights, decals placed inside a shell. |
| **Interior root** | Empty node at the building's ground-floor entrance, world origin for the cell's local space. |

A building with no portal between two enclosed spaces is two rooms, not one. That is a check, not
a style note: see §7.

---

## 2. Door contract

A door is a **portal with behaviour**, never a teleport and never a load screen.

| Property | Required value | Check |
|---|---|---|
| Passage width (clear) | 0.80–0.95 m for a single leaf; 1.50–1.80 m double | **[S]** measure 5 placed doors |
| Passage height (clear) | 2.05–2.15 m | **[S]** measure 5 placed doors |
| Threshold | ≤ 0.02 m step; flush floor both sides | **[S]** raycast 5 thresholds |
| Hinge side | recorded per door (`left` / `right`), never mirrored at runtime | **[S]** read the door's config |
| Swing arc | 90–110°, opening away from the player's approach side | **[S]** read the door's config |
| Open/close duration | 200–400 ms | **[S]** animation length in the project |
| Interaction | one spherecast, radius 2.0 m, from the camera centre | **[S]** grep the interaction call |
| Interaction prompt | appears within 0.1 s of entering the radius | **[R]** screenshot of the prompt at a door |
| Collider | doorway collider removed only when the leaf is > 60% open | **[S]** read the collider state at 50% and 100% |
| Sound | distinct open and close events, both bound | **[S]** action-to-event map |
| Locked state | every door has `locked: bool`; a locked door plays a distinct rattle and never opens | **[S]** dump the door table; count locked doors with an event |
| Persistence | door state (`open`, `locked`) is in the save file | **[X]** reload save, 5 doors keep their state |

Forbidden: camera teleport at the doorway, a full-screen fade to load a room, a door that opens
through the wall, a door whose leaf clips the player when opening.

---

## 3. Room cell contract

A room ships as exactly one `.glb` per LOD plus a placement record.

```json
{
  "room_id": "berlin-mitte-haus1-reception",
  "cell_index": 3,
  "building_id": "osm-way-2381923",
  "shell_source": "ifcopenshell",
  "dressing_source": "polyhaven-models",
  "interior_root_local": [0.0, 0.0, 0.0],
  "bounds_m": { "w": 9.2, "d": 7.4, "h": 3.2 },
  "entrances": [{ "portal_id": "p1", "kind": "door", "hinge": "right", "locked": false }],
  "portals_to": ["hall", "office-1"],
  "lod": ["L0", "L1"],
  "triangles": 41250,
  "draw_calls": 64,
  "texture_vram_mb": 48,
  "materials": 9,
  "furniture_items": 14,
  "distinct_furniture": 9,
  "audit": "pass"
}
```

Rules:

- One room = one glb = one cell. No exceptions, including a two-floor atrium (split it at the
  floor slab and join with a `kind=stair` portal).
- Shell geometry comes from `12_interiors_furniture.json` or an IFC model of the same building.
  **Never** invent a room's walls from primitives (P2, extended by P15).
- Room bounds are axis-aligned in the interior root's space. The box is the occlusion volume.
- A room's L0 is the only LOD used within 8 m; L1 is a shell-only version for the cluster view
  through a portal. No L2 for interiors: at that distance the room is culled, not simplified.
- Ceiling height: 2.7–3.6 m residential, 3.9–5.0 m retail ground, 3.0–4.0 m office. **[S]** measure 5 rooms.

---

## 4. Per-room draw-call budget (the number the spec exists for)

Applies to **one room as it renders when the player stands inside it**, with its cluster of 3
visible neighbours included in the same frame.

| Metric | Cap per room | Why this number |
|---|---|---|
| Draw calls | **120** | A street chunk gets 2 000 across ~12 buildings; a room is ~1/25 of a building's facade budget, and it is the only thing on screen |
| Triangles | **250 000** | Sits under 1/10 of the exterior chunk so 4 visible rooms plus a street still fit 3.5 M |
| Texture VRAM, resident | **256 MB** | Four visible rooms × 256 MB ≈ 1 GB of the 1.5 GB budget |
| Materials bound | **16** | 1 per furniture family + 4 architecture surfaces + decals |
| Portals per room | **2** | Beyond 2, culling degrades to "render everything"; split the room |
| Visible rooms at once | **4** | One room + 3 through open portals — the `rooms_visible_max` of `defaults.scene_budget`, enforced by `audit_cluster.py` |
| Furniture items | **≥ 8 placed**, **≥ 5 distinct asset ids** | A room with 3 identical chairs reads as a test scene |
| Streaming hitch | **≤ 1 frame** (> 16.7 ms is a failure) | Rooms are small; a hitch means the load is synchronous |

Enforced by `scripts/audit_glb.py --room --budget-from manifests/12_interiors_furniture.json`:

```bash
python3 scripts/audit_glb.py build/rooms/berlin-mitte-haus1-reception_l0.glb \
  --room --budget-from manifests/12_interiors_furniture.json
```

The `--room` flag maps `draw_calls_per_room_max`, `triangles_per_room_max`,
`texture_vram_mb_per_room_max`, `materials_max_per_room` and `lights_max_per_room` onto the
standard audit checks. A room over 120 draw calls is rebuilt (atlas the furniture, instance the
repeats), not excused.

### 4.1 District cap (how many rooms a slice may hold)

The frame cap (4 visible) is a rendering limit. The authoring cap is separate: **24 enterable
rooms across at most 6 buildings** per district slice, of which at most 8 may be gameplay-critical
(a key, a puzzle, a quest turn). The rest are ambient — entered, looked at, left.

24 is where a solo agent stops producing rooms an art director would keep: shell, dress, audit and
save wiring take roughly half an hour each once the pipeline is warm, so 24 rooms is about two
working days, and 6 buildings is where one street still reads as one place. Scope above it looks
like a city and plays like an asset gallery. Count the rows in `docs/rooms.md`; the cap is a scope
check at G0/G1, not a geometry check.

`playbooks/district-with-interiors.md` is the composite playbook for this scope.

---

## 5. Culling and streaming

### 5.1 Portal culling (engine-agnostic)

1. The player's current room is always visible.
2. A room is visible only if a **chain of open portals** connects it to the current room, and the
   chain length is ≤ 1 (current room → neighbour). Deeper chains are culled even if geometrically
   in frustum.
3. Portal rectangles are used as occluders: a neighbour is culled when its portal's screen-space
   area is below 64 px².
4. Doors that are closed cull their neighbour completely. Door state change triggers one cell
   `show()` — not a scene reload.

### 5.2 Engine bindings

| Engine | Mechanism | Setting |
|---|---|---|
| Godot 4 | `GeometryInstance3D.visibility_range_begin/end` per room node + `OccluderInstance3D` for the shell | room shows at 0 m, hides at 22 m; occluder baked per shell |
| Unreal 5 | Level Streaming Volumes per cell + World Partition, HLOD off for interiors | one volume per room, `Streaming Distance` 25 m |
| Unity | Additive scene per room + `CullingGroup` on room bounds | one scene per room, cull at 25 m |
| three.js / babylon.js | Manual: room node `visible` flag driven by the portal test in §5.1 | update on camera room change only, never per-frame allocation |

Godot 4 has no portal node (that was Godot 3). Visibility ranges plus baked occluders plus the
§5.1 state machine are the replacement. Do not port a Godot 3 portal tutorial.

### 5.3 Loading

- Rooms load asynchronously in a worker/thread; the main thread never parses geometry.
- Preload the two rooms adjacent to the player's current room. Evict at 3 rooms away.
- A room load that blocks the main thread longer than 1 frame fails §4 and is retried with a
  smaller atlas.
- First entry to a building may take up to 400 ms of *background* work; the doorway must stay
  walkable during it, or the building is not shippable.

---

## 6. Interior dressing rules

| Rule | Check |
|---|---|
| Floor material differs from wall material in every room | **[S]** material id per surface, 5 rooms |
| At least one wall prop (sign, picture, clock, vent) per room | **[S]** count wall props per room |
| Ceiling never a flat untextured plane (P9) | **[M]** `audit_glb.py` `no_untextured_primitives` |
| One light source family per room, ≤ 4 lights | **[S]** count lights per room |
| Wear decal at every interior door frame and stair edge | **[S]** distance query, 5 door frames |
| No furniture intersecting walls or each other | **[S]** bounds-overlap query returns 0 pairs |
| Furniture never blocks a doorway (1.2 m clear corridor from every portal) | **[S]** navmesh query from each portal centre |
| Room has a name used by the save, the minimap and the audio reverb zone | **[S]** room table dump |

---

## 7. Acceptance tests (an interior is done when these pass)

| Test | Pass condition | Tag |
|---|---|---|
| Enterable | 8 of 8 nominated buildings can be entered by walking, no keypress, no fade | **[X]** 8 × 10 s capture |
| Doors | 5/5 doors open 90–110° in 200–400 ms, clear 2.05–2.15 m, no leaf clip | **[S]** door table + 1 capture |
| Rooms are rooms | Every enclosed volume is a separate cell; a camera teleport finds no hidden gap | **[S]** cell list vs collider count |
| Budget | Every room `audit_glb.py --room` exit 0 | **[M]** JSON per room |
| Cluster | Never more than 4 rooms rendering; measure at a 3-door crossroads room | **[M]** `audit_cluster.py --street` exits 0; **[X]** profiler capture with the room list |
| District cap | `docs/rooms.md` has ≤ 24 room rows across ≤ 6 buildings | **[S]** count the registry rows |
| Hitch | Walk every door of one building twice; no frame > 16.7 ms | **[X]** frame-time trace |
| Navmesh | Every room reachable from the street through the navmesh, including through doors | **[S]** path query street → each room |
| Save | Quit and reload: door states, player room and interior position restored | **[X]** save diff |
| Audio | Door open, door close, footstep per floor material, room ambience | **[S]** event map |
| Look | 3 eye-height screenshots per building: entrance, one room, one stairwell | **[R]** attached |

---

## 8. Failure modes to expect, in order

1. **Rooms as one giant mesh.** One glb for a whole building → one cell → 900 draw calls → fails §4. Split by room.
2. **Furniture from a different art direction.** Poly Haven scans next to Quaternius low-poly in one room reads as an asset flip. One furniture family per building, recorded in the room record.
3. **Doors modelled as walls.** If the shell came from an IFC/LoD2 exterior, the doorway is a hole; a door leaf must be added as a separate portal object, not carved at runtime.
4. **Lights per room.** Unbaked interior lights blow the frame; bake or use one emissive family.
5. **Synchronous load at the doorway.** The most common shipped defect in agent-built interiors.
