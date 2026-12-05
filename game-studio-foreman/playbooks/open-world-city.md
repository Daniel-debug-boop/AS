# Playbook — Open-World City (Vertical Slice First)

A production method for growing a real, walkable city without pretending a small team or coding agent can deliver an entire AAA world in one pass.

**Default rule:** prove one dense, playable block before expanding the map. Scale by repeating a measured chunk contract, not by asking an agent to generate a huge city.

## Slice contract (default)

| Item | First milestone |
|---|---|
| Geographic area | One real block, normally 100 × 100 m; expand to 250 × 250 m only when the block needs its full street context |
| Buildings | 3–8 exterior shells from the selected GIS source |
| Enterable building | One building, 2–4 rooms, one connected street-to-room navigation route |
| Portals | Real door/arch portal links; no teleport, fade or scene swap |
| Gameplay | One core verb and one complete 3–5 minute loop |
| Landmark | One recognizable, source-grounded landmark or corner |
| Streaming | One chunk boundary crossed in both directions, with no visible missing geometry |
| Engine | One engine selected at G0; this playbook's default implementation path is Godot 4 |
| Performance | Explicit target hardware, renderer, resolution and frame-time budget recorded before implementation |

The 100 × 100 m dimensions are a starting scope, not a universal engine limit. The producer may adjust them after documenting why the gameplay loop requires it.

## G0 — Freeze the project brief

Create `docs/project-brief.json` from `templates/project-brief.example.json`. Do not start world generation until it contains:

- Engine and exact engine version; renderer and export target.
- Target operating system, CPU, GPU/adapter, system RAM, display resolution and quality preset.
- Geographic source, dataset release/date, source CRS, target local CRS, AOI polygon/bounds and vertical datum if known.
- Core gameplay loop, player movement mode, camera, session length and one success condition.
- Slice dimensions, building count, enterable-room count, chunk size and explicit non-goals.
- Frame-time budget in milliseconds (not FPS alone), memory budget and worst-case test route.
- Three reference images with source URLs and usage rights, stored under `docs/references/`.

If hardware is unknown, mark it `unknown` and do not claim a performance target has been validated. If the user says “realistic open world” without specifying engine, area, hardware or gameplay, ask for the missing decisions instead of guessing. Use the example profile as a proposal, never as confirmed user intent.

## G1 — Data route and provenance

Create `docs/routes.md` and record one source ID for every road, building, terrain, material, prop, sound and system. Record the dataset date/version, query/bbox, CRS, license and attribution. Never silently combine datasets with incompatible coordinate reference systems or vertical datums.

Use `specs/gis_asset_ingestion.md` and validate each provenance sidecar with `scripts/validate_asset_sidecar.py`. Keep source data immutable in `raw_assets/`; generated/cleaned artifacts go to `build/` and carry a sidecar with source, transformation, units, CRS, tool version and license.

## G2 — Build only the slice

1. Fetch the AOI plus a small context buffer; do not download a whole city for the first milestone.
2. Reproject geographic coordinates to a suitable local metric CRS before measuring, slicing or physics setup. Record the transform and rebase the local origin near the slice.
3. Produce one exterior chunk with stable IDs for buildings, roads and portals.
4. Clean invalid geometry, normals, UVs and material bindings before engine import. Run the GLB audit and glTF Validator.
5. Place one spawn, one landmark and one traversal path. A stranger must understand the space from the spawn view.
6. Implement one complete gameplay loop; no unrelated systems until the loop is playable.
7. For the enterable building, split each room into a cell, connect cells with door portals, bake navigation and add explicit door off-mesh links. Test a path from street to every included room.
8. Record a playable capture and the worst-case camera path.

## G3 — Interior and navigation proof

- First building: 2–4 rooms only. Expand the room count only after room streaming, portal visibility and navigation tests pass.
- Room cells load asynchronously; the main thread must not wait on asset decoding or navmesh generation.
- Closed portals occlude connected rooms; open portals expose only cells visible through the portal chain.
- Door collision, locked state and save persistence follow `specs/interior_streaming.md`.
- Produce a machine-readable room table and a street-to-room navigation test report.
- Test portal open/close, traversal in both directions, door obstruction and save/load.

## G4 — Profile on the declared hardware

Static GLB and cluster audits are pre-import checks only. They do not measure GPU frame time, decoded texture allocation, shader compilation, physics cost, streaming stalls or actual video memory.

For Godot 4.4+, add `addons/as_profiler/as_profiler.gd` to the project, capture the same worst-case route in a release-like build, and run `scripts/validate_engine_profile.py` against the project's budget. The recorder samples Godot frame/physics monitors and RenderingServer counters; GPU frame time must come from an external GPU profiler trace where the renderer/platform does not expose it. See `specs/engine_profiling.md`.

Capture at least:
- 60 seconds after a 10-second warm-up, on the declared target hardware.
- Spawn, densest street view, fastest traversal, open-door worst case and chunk-boundary crossing.
- p50/p95/p99 CPU and GPU frame time, physics process time, draw calls, primitives, peak reported video/texture memory and pipeline-compilation counts.
- Streaming hitch timings, failed/missing chunk count and navmesh path test results.
- GPU frame-time trace when available. Never substitute CPU frame time for GPU frame time.

## G5 — Expand by a repeatable chunk contract

Only expand after G0–G4 pass and the critic review is resolved.

- Add one adjacent chunk at a time; keep stable world IDs and shared origin/CRS rules.
- Add buildings in batches, not all at once. Add new enterable buildings only after the first building's room/portal/navmesh tests pass.
- Re-run the aggregate visible-frame audit and the runtime capture after each expansion.
- Maintain a regression route that crosses every loaded chunk seam.
- Track performance deltas against the previous accepted slice. If p95 regresses beyond the budget, stop expansion and profile before adding content.

The target city may eventually be huge. The verified production unit remains a chunk plus its visible interior cluster.

## Acceptance gates

| Test | Pass condition | Evidence |
|---|---|---|
| Scope | Brief complete; one loop; non-goals explicit | `docs/project-brief.json` |
| GIS provenance | Dataset, date, CRS, AOI, license and transforms recorded | `docs/routes.md` + sidecars |
| Geometry | No invalid bounds/NaNs; UV/material coverage checked; scale/origin reviewed | audit JSON + Blender review |
| Traversal | Spawn → landmark → objective → return works without clipping | video capture + test notes |
| Interiors | 2–4 rooms connected through portals; no teleport/fade | capture + room table |
| Navigation | Street-to-each-room paths succeed; door links tested | navigation test report |
| Static budget | Every asset and visible cluster passes static budgets | GLB/cluster JSON |
| Runtime budget | p95 CPU frame time and memory fit the target; GPU trace attached when required | engine profile JSON + GPU trace |
| Streaming | No missing chunks; worst hitch within declared budget | profile JSON + log |
| Critic | Five review questions answered with screenshots | `docs/reviews/` |

A missing artifact is **unverified**, not passed.

## First milestone non-goals

No second district, citywide traffic simulation, crowds, multiplayer, destructible buildings, full day/night simulation, procedural quest system, hundreds of enterable buildings or cinematic campaign. These are later milestones with separate budgets.

## Cut order

When the slice is too expensive, cut in this order: decorative props → secondary interiors → extra activities → distant detail → dynamic weather. Never cut scale validation, licensing, source provenance, the core loop, navigation correctness or runtime profiling.

## Reference profile

See `templates/project-brief.example.json` for a Godot 4 desktop profile designed to be editable for low-end hardware. Its hardware assumptions and budgets are examples only; they are not proof of compatibility with any specific machine.
