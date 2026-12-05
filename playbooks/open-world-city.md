# Playbook — Open-World City

A walkable/drivable district of a real city, three activities, no loading screens inside the AOI.

| | |
|---|---|
| **Slice** | 500 × 500 m of a real district, 3 activities, 10–20 min of play |
| **Engine** | Godot 4 (`godot-engine`) — MIT, headless export, Jolt for physics |
| **Budget** | `01_gis_3d_cities.json` defaults (2 000 draw calls, 3.5 M tris, 1.5 GB VRAM, 500 m chunks) |
| **Routes** | city `jp-plateau` / `de-citygml-lod2-lod3` / `nl-3dbag` / `overture-maps`; detail `osm-overpass`; materials `ambientcg-api`; sky `polyhaven-api`; props `quaternius` or `sketchfab-data-api`; physics `godot-jolt`; terrain `terrain3d`; audio `freesound-api` + `jsfxr` |

## G0 scope

Pick one district with LoD2 buildings and a real landmark within 500 m. Write the pitch in one
sentence: *"Walk a real Berlin block, find three collectibles, drive one car back to the depot."*
Three references: a street-level photo, an aerial of the district, a night shot.

## G1 route

Fill `docs/routes.md` line by line. Any line you cannot fill is a scope cut, not a modelling task.

## G2 blockout

1. `cjio subset --bbox … export --format glb` on the city package; rebase origin to the AOI centre.
2. Cut the AOI on a 500 m grid; one chunk per file.
3. Roads from the OSM graph: centreline splines, lane widths, sidewalks, kerbs.
4. Spawn on a sidewalk at 1.72 m eye height with the landmark visible.
5. Verify: walk from spawn to the landmark without leaving geometry; measure 5 doors and 5 lanes.

## G3 systems

`godot-jolt` as the physics engine; `CharacterBody3D` for walking; a `VehicleBody3D` (or Jolt
`VehicleConstraint`) for driving; interaction on a single spherecast. Save: versioned JSON with seed
and player transform.

## G4 dress

- Buildings: one material family per archetype, 256–512 px/m, 3 LODs.
- Ground: asphalt + 2 decal layers (grime, tyre wear); kerbs with a wear decal every 10 m.
- ≥ 12 distinct street props per 100 m, ≥ 3 facade modules per 100 m.
- Signage on ≥ 50% of ground-floor units; one street-name sign per corner.
- Audio: footsteps per surface, traffic loop, 3 city ambience beds, one music state.
- UI: minimap markers from 03, one icon family, one type scale.

## G5 optimize

Gate every chunk; `gltf-validator` 0 errors; `audit_glb.py` exit 0 per LOD. Target: p95 ≤ 16.7 ms
while driving at speed through the densest chunk, with the streaming hitch ≤ 1 frame.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Spawn read | A stranger can name the city from the spawn screenshot |
| Traversal | Spawn → landmark → depot on foot in under 4 min, no clipping |
| Density | 12 props and 3 facade modules counted per 100 m on the main street |
| Scale | 5/5 doors 2.05–2.15 m, 5/5 lanes 3.2–3.5 m |
| Streaming | Drive the full AOI twice; no hitch over 100 ms, no missing chunks |
| Audio | Every action (step, enter car, collect, damage) triggers a bound sound |
| Budget | Draw calls, tris, VRAM all inside the manifest budget in the worst chunk |

## Cut list (in this order, when time runs out)

1. Second district. 2. Vehicle variety. 3. Dynamic time of day → 3 baked states. 4. NPC traffic →
parked cars only. 5. Basement and sub-levels. Never cut: LODs, audio, scale, licences.

**Interior access is no longer a cut item.** When a building must be enterable, switch to
`dense-interiors.md` and `open-world-manifest/specs/interior_streaming.md`: rooms are routed from
`12_interiors_furniture.json`, streamed as cells and held to a per-room draw-call budget.
