# Godot Open-World Runtime Kit

Version: 0.2.0  
Target: Godot 4.4+ (pin and verify the exact engine build in the consuming project).

This kit supplies reusable gameplay/runtime building blocks. It is not a finished open-world game, ready-made city or AAA simulation. It delegates physics, pathfinding, terrain, rendering, asset production and export to Godot and project-selected integrations.

## Included modules

| System | Modules | Responsibility |
|---|---|---|
| World | world_chunk_streamer.gd, world_origin_rebaser.gd | Stable-ID async chunk loading and opt-in floating-origin shifts |
| NPCs | npc_navigation_brain.gd | Patrol/idle/chase/return decisions over NavigationAgent3D |
| Traffic | traffic_route_graph.gd, traffic_vehicle_agent.gd, traffic_intersection_controller.gd, traffic_population_manager.gd, pedestrian_crossing_request.gd | Lane graph, vehicle routing, junction reservations, signal phases, bounded population and pedestrian calls |
| Interiors | interior_cell_streamer.gd, interior_cell_trigger.gd, door_interactable.gd | Open-portal room-cell streaming, inactive-cell simulation shutdown and interaction |
| Gameplay | interaction_component.gd, interactable.gd, mission_director.gd, health_component.gd, inventory_component.gd, weapon_raycast.gd | Validated interaction, missions, health, inventory and hitscan adapter |
| Vehicles | vehicle_input_controller.gd | Input mapping for engine-native VehicleBody3D |
| Persistence | save_service.gd | JSON-only save envelope, size/depth limits, checksum, backup recovery and v1 migration |
| Diagnostics | runtime_diagnostics.gd | Bounded frame-time/custom metric sampling with p50/p95/p99 |
| Visuals | scripts/visual_profile.gd, shaders/*.gdshader | Color-grade presets and reusable terrain, wet-surface, foliage and water shader templates |
| Data | data/*.example.json | Example chunk, mission, item, traffic and interior manifests |

## Installation

Copy required scripts into the target Godot project without overwriting existing code. Copy example JSON manifests into res://data/ and replace every placeholder path/ID with authored content. Register node paths in the Inspector or through code.

1. Select engine, renderer, platform and exact engine version before integration.
2. Use engine-native physics/navigation or a compatible addon listed in the AS manifests.
3. Build real environment assets through the GIS/provenance/optimization gates; this runtime kit does not create city geometry.
4. Integrate one small vertical slice first: player, one streamed world chunk, one NPC, one interior portal, one traffic junction, one mission and save/load.
5. Copy the visual profile helper and shader templates only where needed; bind real PBR textures from the asset manifests.
6. Run actual engine scenes, exported builds and target hardware profiles. Keep CPU and GPU frame time separate.

See [Visual Quality Kit](docs/VISUAL-QUALITY.md) for color grades, shader inputs, renderer limits and integration checks. The templates provide reusable rendering techniques, not finished art or a photorealism guarantee.

## Important integration boundaries

- Chunk streaming does not stitch navigation, collision, roads, portals, HLOD or origin shifts automatically.
- Interior cell streaming disables simulation/collision in hidden retained cells but does not implement occlusion portals, navmesh links, acoustic zones or lighting probes.
- Traffic uses authored lane centerlines and conflict tables. The initial LOD throttles route decisions; rigid-body physics remains active. The population manager is not a city-scale demand simulator.
- Native VehicleBody3D is a prototype baseline, not validated realistic vehicle dynamics. Select and test a dedicated vehicle integration when handling quality requires it.
- Weapon hitscan and interactions are local building blocks, not multiplayer anti-cheat; these local adapters are not a network security boundary.
- Save migration preserves v1 subsystem data and adds integrity checking for v2. The checksum is not a security boundary and subsystems must validate imported state.
- Floating-origin support shifts only explicitly registered roots. External systems must be adapted before it is enabled.
- Unreal and Unity currently have integration contracts/source routes, not an equivalent executable runtime kit.

## Validation status

- Repository CI parses runtime GDScript and runs Godot headless behavioral smoke checks plus Python manifest/contract tests.
- The example traffic/interior manifests are schema/contract examples; referenced scenes are placeholders until a consuming project supplies the scenes.
- Editor integration, gameplay correctness, navmesh/physics interaction, exported builds, asset rights, memory behavior and target-hardware performance are not certified by a parser or isolated smoke test.
- Treat every budget as a project gate that must be measured, not a guarantee.

Read docs/PRODUCTION-READINESS.md before using this kit in a release build.
