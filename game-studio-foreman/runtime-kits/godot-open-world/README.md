# Godot Open-World Runtime Kit

Version: 0.1.0  
Target: Godot 4.4+ (verify compatibility against the exact project version before integration).

This kit supplies reusable **gameplay/runtime building blocks**, not a finished open-world game. It deliberately delegates physics, pathfinding, terrain rendering and large-world authoring to Godot and the selected addons in the AS manifests.

## Included modules

| Module | Responsibility | Engine dependency |
|---|---|---|
| `world_chunk_streamer.gd` | Manifest-driven asynchronous PackedScene chunk loading/unloading with stable IDs | ResourceLoader |
| `npc_navigation_brain.gd` | Patrol/idle/chase state decisions and path following | CharacterBody3D + NavigationAgent3D |
| `interaction_component.gd` | Camera/raycast-based interaction dispatch | RayCast3D |
| `interactable.gd` | Common interaction contract | Node3D |
| `mission_director.gd` | Data-driven objectives, state transitions and saveable progress | Signals + JSON |
| `save_service.gd` | Versioned JSON save envelope, validation and migration hook | FileAccess |
| `vehicle_input_controller.gd` | Input mapping for engine-native VehicleBody3D | VehicleBody3D + VehicleWheel3D |
| `health_component.gd` | Reusable health/damage/death signals | Node |
| `inventory_component.gd` | Catalog-validated item stacks and save-safe state | JSON + Node |
| `weapon_raycast.gd` | Hitscan interaction/damage adapter | PhysicsRayQueryParameters3D |
| `door_interactable.gd` | Lock/open/close interaction and animation state | AnimationPlayer |
| `chunk_manifest.example.json` | Stable chunk IDs, scene paths and grid coordinates | JSON |
| `mission_manifest.example.json` | Data-driven mission and objective definitions | JSON |

## Installation

Copy `scripts/` into the target Godot project, then attach modules to nodes according to each script's header and this guide. Do not overwrite existing project scripts. Add the example JSON files under `res://data/` and edit the paths/IDs for the actual project.

1. Select the engine and renderer in G0. Confirm exact Godot version and target hardware.
2. Use the engine's built-in physics/navigation systems or a compatible physics addon from `manifests/05_physics_gameplay.json`.
3. Use Terrain3D for large heightfields where appropriate; use real GIS sources and the mandatory asset gate for city/building geometry. This kit does not generate fake city geometry.
4. Build one 100 × 100 m slice, one chunk boundary, one NPC route, one interaction and one mission before expanding.
5. Capture actual engine logs, gameplay and profiler evidence. The modules are parser-tested in CI; that does not prove a project's integration or target-hardware performance.

## Required scene contracts

### Chunk scene
- A PackedScene with a Node3D root.
- Scene origin is the chunk's southwest/local-grid origin; keep all child transforms local to that origin.
- Scene path and stable ID appear in the chunk manifest.
- Bake navigation per chunk and explicitly test connectivity across chunk seams. This streamer does not merge navmeshes or invent off-mesh links.

### NPC scene
- CharacterBody3D root with a NavigationAgent3D child named `NavigationAgent3D`.
- Assign patrol marker Node3D references in the Inspector.
- The brain uses CharacterBody3D's engine movement API; it is not a physics solver. Tune navigation avoidance and collision layers in the actual project.

### Interaction
- Add a RayCast3D to the player camera and assign it to the interaction component.
- Interactable targets extend Node3D and implement `interact(actor)`.
- Use server-authoritative validation for multiplayer; this local component is not a network security boundary.

### Vehicle
- Use a VehicleBody3D root with four correctly configured VehicleWheel3D children.
- This module maps actions to native vehicle properties. Godot documents known limitations in VehicleBody3D and says it is not designed for realistic 3D vehicle physics; it is a prototype baseline, not GTA-grade handling. For production vehicle feel, select and validate a dedicated vehicle physics integration or engine-native alternative. Suspension, tire friction and rigid-body dynamics remain engine-owned and must be tuned/profiled in a vehicle test scene.

## Data formats

See the example chunk, mission and item catalog JSON manifests. IDs must be stable across regeneration and save versions. Chunk coordinates are integer grid coordinates; world position is computed as `grid * chunk_size_m`. Keep GIS CRS/origin transformations in the ingestion sidecar and do not put raw geographic coordinates in the runtime manifest.

## Validation status

- GDScript parse/import smoke test: enforced by repository CI.
- JSON examples: checked by Python unit tests.
- Engine gameplay integration: **not verified by this repository CI**.
- Target hardware performance: **not measured by this repository CI**.
- Art, sound, dataset rights and plugin licenses: project-specific; retain source notices and attribution.
