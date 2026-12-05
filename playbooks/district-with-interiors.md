# Playbook — District with Enterable Buildings (GTA-shaped, honestly scoped)

A real district you can walk, with buildings you can walk **into**: a street, 3 activities, and a
bounded set of enterable rooms with working doors and no load screens. This is the composite scope
that used to deadlock G0 — "city + interiors" is now a declared scope with a number, not a refusal.

| | |
|---|---|
| **Slice** | 500 × 500 m real district · **≤ 6 enterable buildings · ≤ 24 rooms** · 3 activities · 20–30 min of play |
| **Engine** | Godot 4 (`godot-engine`) — visibility ranges + baked occluders + Jolt |
| **Budgets** | `01_gis_3d_cities.json` defaults.budget (street) · `12_interiors_furniture.json` defaults.interior_budget (per room) · `defaults.scene_budget` (street + visible rooms) |
| **Spec** | `open-world-manifest/specs/interior_streaming.md` — binding, including the §4.1 district cap |
| **Routes** | city `jp-plateau` / `de-citygml-lod2-lod3` / `nl-3dbag` / `overture-maps`; detail `osm-overpass`; shells `ifcopenshell` / `sweethome3d` / `openscad`; furniture `polyhaven-models` / `quaternius-furniture` / `poly-pizza` / `google-scanned-objects`; materials `ambientcg-api`; physics `godot-jolt`; nav `recastnavigation`; audio `freesound-api`; UI `03` |

## The cap (this is the number G0 was missing)

| Limit | Value | Why |
|---|---|---|
| Enterable buildings | **6** | One street, walked end to end, still reads as one place |
| Rooms total | **24** | 6 buildings × 4 rooms; ~30 min per room to shell, dress, audit and wire |
| Gameplay-critical rooms | **8** | The rest are ambient — entered, looked at, left |
| Rooms per building | ≤ 6 | More than 6 in one building is `dense-interiors.md`; pick one building and drop the rest |
| Rooms rendering at once | 4 | Frame cap, `scene_budget.rooms_visible_max`, machine-checked |
| Activities | 3 | One traversal, one collection, one vehicle or delivery |

Write `enterable_rooms_max: 24` and the six building ids into `docs/budget.json` at G0. Going over
the cap is a scope decision the critic signs off on in `docs/DECISIONS.md` — never a silent drift.

## G0 scope

Declare **district with enterable buildings**, then one paragraph:

> *"Walk a real Berlin block at dusk, collect three delivery parcels from enterable ground floors,
> and drive one van back to the depot. Six buildings open, three of them hold a parcel."*

Non-goals written down: no NPC schedules, no interiors above the first floor (a stairwell may exist
as one cell and stops at a locked door), no combat indoors, no basement, no second district.

The G0 test is arithmetic, not taste: 6 buildings, ≤ 24 room rows, 3 activities, one core verb.

## G1 route (+ the room registry)

`docs/routes.md` as usual, then **`docs/rooms.md`** — one row per enterable room. This file is the
cap's source of truth and the check that stops an agent from inventing rooms mid-build:

```markdown
| room_id | building_id | floor | shell_source | dressing_source | critical | budget_run |
|---|---|---|---|---|---|---|
| haus1-reception | osm-way-2381923 | 0 | ifcopenshell | polyhaven-models | yes | pending |
| haus1-office | osm-way-2381923 | 0 | ifcopenshell | polyhaven-models | no | pending |
```

Rules: one furniture family per building (not per room); `critical` totals ≤ 8; every row needs a
shell source. A room with no row does not get built, and a row with no shell source is a cut.

## G2 district blockout

Follow `open-world-city.md` §G2 unchanged (cjio subset → 500 m chunks → OSM roads → spawn at
1.72 m). Then pick the six enterable buildings:

1. Each needs LoD2 geometry, a street-facing ground-floor opening, and a footprint wide enough for
   two rooms (≥ 7 m). Record the OSM id in `docs/rooms.md`.
2. **Anchor the doors before modelling anything.** For each chosen building, place an empty named
   `door_anchor_<building>_<n>` at the centre of the facade opening, in world space, and record its
   local position relative to the interior root. The interior shell's doorway must land on that
   coordinate — this is the alignment that otherwise fails late.
3. If a building has no facade opening, choose another building. Do not carve doorways at runtime
   and do not place a door in a blank wall. (This is the known gap: no tool aligns openings for
   you; the anchor empties are the manual fix, and the acceptance test below measures it.)
4. Verify: walk spawn → each of the six doors; measure 5 door openings against the 0.80–0.95 m
   clear-width rule from the spec.

## G2b building interiors (per building, six times)

For each building, run `dense-interiors.md` §G2–§G4 with its own room rows. Only the differences:

- The shell's doorway lands on the building's `door_anchor` from G2. Check it by raycasting through
  the facade opening before dressing the room: if the ray hits shell wall, the anchor is wrong.
- Floor 0 only, unless the building is the one `dense-interiors` case; a stair cell that ends at a
  locked door is allowed and counts as a room.
- One furniture family per building, so six buildings may show three families across the district —
  not six. Write the family per building in `docs/rooms.md`.
- Ambient rooms still need: floor ≠ wall material, one wall prop, ceiling textured, ≤ 4 lights,
  wear decal at the door frame, 1.2 m clear at the portal.

## G3 systems

`open-world-city.md` §G3 plus:

- Door state and player room id persist in the save, per building (`door_id → {open, locked}`).
- The room registry (`docs/rooms.md` → project JSON at build time) drives streaming, the minimap
  floor layer and the save schema. One registry, three consumers, no duplicate room lists.
- Interaction stays one spherecast at 2.0 m; inside, it targets doors, not props.
- Entering a building never changes scene, never fades, never teleports the camera.

## G4 dress

Street per `open-world-city.md` §G4. Interiors per `dense-interiors.md` §G4. One addition: the
street outside each enterable building must show the business the interior belongs to — a sign, a
light spill at the door, a threshold decal. An enterable door that looks identical to the 40
closed doors beside it is the defect a player notices first.

## G5 optimize (three audits, in this order)

```bash
# 1. every room, per-room budget
python3 open-world-manifest/scripts/audit_glb.py build/rooms/<room>_l0.glb \
  --room --budget-from open-world-manifest/manifests/12_interiors_furniture.json

# 2. each building: the street chunk outside it + its rooms
python3 open-world-manifest/scripts/audit_cluster.py build/street_<chunk>.glb build/rooms/haus1-*.glb \
  --street --budget-from open-world-manifest/manifests/12_interiors_furniture.json

# 3. the worst crossroads: street + rooms from two buildings, still ≤ 4 rooms total
python3 open-world-manifest/scripts/audit_cluster.py build/street_<chunk>.glb build/rooms/haus1-*.glb \
  build/rooms/haus2-reception_l0.glb --street \
  --budget-from open-world-manifest/manifests/12_interiors_furniture.json

# 4. credits, once, at the end
python3 open-world-manifest/scripts/attributions.py --sidecars assets --check
```

Then the frame-time trace: stand at the crossroads with the most open doors in view, walk through
every door of all six buildings twice, p95 ≤ 16.7 ms, no frame over one frame while a room loads.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Cap | `docs/rooms.md` ≤ 24 rows, ≤ 6 buildings, ≤ 8 critical; `docs/budget.json` agrees |
| Enterable | 6/6 buildings enterable by walking; no fade, no teleport, no scene swap |
| Alignment | 6/6 doors: raycast through the facade opening hits the room, not shell wall; clear width 0.80–0.95 m |
| Doors | 5/5 doors 2.05–2.15 m clear, 90–110° swing, 200–400 ms, no leaf clip |
| Rooms | Room count = cell count = sealed collider volumes, per building |
| Budget | `audit_glb.py --room` exit 0 for every room |
| Cluster | `audit_cluster.py --street` exit 0 for every building and for the worst crossroads |
| Lights | ≤ 4 per room, ≤ 8 in the frame, ≤ 2 casting shadows |
| Hitch | Walking every door twice: no frame > 16.7 ms |
| Navmesh | Path query street → every room succeeds, off-mesh links at every door |
| Save | Quit/reload: door states across all six buildings and the player's room restored |
| Credits | `attributions.py --check` exits 0; `ATTRIBUTIONS.md` shipped |
| Density | Every ambient room: ≥ 8 items, ≥ 5 distinct furniture ids |

## Cut list (in this order)

1. Sixth building → five. 2. Ambient rooms per building 4 → 2. 3. Vehicle activity → parcel only.
4. Second floor stair cell in every building. 5. Building-specific music → one district bed.
6. Building-specific furniture family → one family for the whole district.

Never cut: door behaviour, the room registry, per-room budget, the cluster audit, save state,
attribution. Cutting a *building* is allowed; leaving a door that fades to load is not.

## Failure modes to expect, in this order

1. **Interior does not line up with the facade.** The doorway lands in wall, or 0.4 m off the
   opening. Cause: shell built before the anchor existed. Fix: anchors in G2, raycast before dress.
2. **Twenty-four rooms, one look.** Six buildings sharing one furniture family and one wall
   material reads as a single apartment repeated. Vary per building: floor material, wall colour,
   one signature prop.
3. **The cap quietly growing.** An agent adds "just one more room" per gate. The registry is the
   only room list; a room without a row is deleted, not debugged.
4. **Cluster measured at one building only.** The worst frame is a crossroads where two buildings'
   doors are open. Test that one.
5. **Every door enterable, nothing inside worth entering.** Critical rooms carry the activity; the
   rest are dressing. If a player can name no reason to enter, the building is a cut.
