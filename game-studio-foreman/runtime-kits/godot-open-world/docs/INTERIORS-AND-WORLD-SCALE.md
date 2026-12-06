# Interior Cells, Floating Origin and Runtime Diagnostics

## Portal-adjacency interior streaming

interior_cell_streamer.gd loads the active room cell plus cells directly connected by open portals. Loaded cells outside that set become hidden and are retained for a short configurable interval before release. It uses threaded PackedScene loading and stable cell/portal IDs.

- Author one Node3D-rooted PackedScene per room cell.
- Keep the room's collision, props, navigation region and visual root inside that cell scene.
- Place an ASInteriorCellTrigger Area3D at each entrance and assign the shared streamer plus the destination cell ID.
- Connect door lock/open state to set_portal_open(portal_id, is_open).
- Keep the active cell correct when the player uses stairs, elevators, teleporters, save/load or fast travel.
- Hidden retained cells have their scene processing disabled and CollisionObject3D layers/masks set to zero; the original settings are restored when the cell becomes active again.
- Bake/test navigation connectivity across portals separately. This streamer does not create navmesh links, occlusion portals, audio zones or light-probe transitions.

This is cell streaming, not an occlusion-culling renderer. Large rooms, windows and complex sightlines need a separate visibility system and measured rendering strategy.

## Floating origin

Use ASWorldOriginRebaser only when the project has a clearly defined set of distinct top-level world roots. Assign the player/camera as focus and register every world root that must shift in the physics tick. The component rejects duplicate roots and parent/child overlap so a subtree is not shifted twice.

The rebaser shifts X/Z in a fixed grid and accumulates the inverse offset. Persist world positions through to_absolute_position(local_position); restore them through to_local_position(absolute_position). Keep GIS/project coordinates in the ingestion/build pipeline and convert to local engine coordinates before spawn.

Do not rebase when external systems hold unshifted physics transforms, network snapshots, animation tracks, navigation maps, audio listeners or scripted absolute positions. Add adapters for every such system before enabling the feature. Test joints, vehicles, navigation, particles, decals, raycasts, save/load and multiplayer correction after repeated rebases.

## Runtime diagnostics

ASRuntimeDiagnostics keeps a bounded frame-time sample ring and reports p50/p95/p99/max. It accepts project-defined numeric metrics (for example active traffic agents, loaded cells, streamed bytes or NPC decision time) with optional thresholds.

The frame-time sampler is not a GPU profiler. Capture GPU time separately with the engine/platform profiler. Run repeatable traversal and gameplay workloads, record CPU and GPU separately, and compare traces on each target device.

## Production acceptance

These modules are parser-tested and contract-tested by repository CI. Engine integration, art/content, occlusion, navmesh seams, sound/lighting, memory budgets, save migration in live projects, and target-device frame-time budgets still require project-specific scenes and evidence.
