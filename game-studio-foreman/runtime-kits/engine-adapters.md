# Cross-Engine Runtime Adapter Contracts

AS currently ships an executable reference kit for Godot 4.4+. Unreal and Unity remain first-class source routes, but must be integrated through their native runtime systems rather than by translating Godot scripts line-for-line.

## Shared contracts

Every engine adapter should expose equivalent services:

| Contract | Required behavior | Evidence |
|---|---|---|
| World streaming | Stable chunk IDs, async load, visibility/load radii, deterministic placement, unload and cancellation | Repeated boundary traversal + memory trace |
| NPC navigation | Engine navigation path, explicit state machine, perception budget, distance LOD | Patrol/chase/return test + CPU profile |
| Interaction | Server-validated actor/target contract, range/line-of-sight check, prompt and result | Interaction test and negative authorization test |
| Missions | Stable mission/objective IDs, legal state transitions, idempotent completion | State-machine tests |
| Persistence | Versioned schema, migration, corruption handling, no arbitrary object deserialization | Migration and corrupt-save tests |
| Vehicles | Native vehicle/physics system, input abstraction, wheel/constraint tuning | Brake/steer/slope/rollover test |
| Traffic | Stable lane/turn IDs, validated conflict graph, bounded population, safe signal phases, pedestrian priority and deterministic despawn | Junction conflict tests, route coverage and density profile |
| Interior cells | Portal adjacency, async room lifetime, visibility/occupancy policy, navigation/audio integration points | Room traversal, door-state and memory tests |
| Large-world coordinates | Explicit origin-shift contract for physics, navigation, audio, networking and persistence | Repeated rebase test across all registered systems |
| Health/damage | Validated damage events, clamped health, one-shot death transition | Damage boundary tests |
| Profiling | CPU/GPU separately, p50/p95/p99, memory, streaming stalls | Target-device trace |

## Unreal Engine 5 adapter route

Use World Partition for large-world spatial streaming, Data Layers for runtime/editor content sets, HLOD for distant representation, PCG for procedural placement and Mass Entity for populations where profiling justifies it. Use Chaos Vehicles for vehicle simulation, Navigation System for AI paths, Enhanced Input for device abstraction, Gameplay Ability System when the project needs composable replicated abilities/effects, and SaveGame for persistence. Traffic should be expressed through authored lane/road data plus Mass agents and an explicit junction reservation/signal service; do not translate the Godot scene scripts as-is.

Sources:
- [World Partition](https://dev.epicgames.com/documentation/en-us/unreal-engine/world-partition-in-unreal-engine)
- [Data Layers](https://dev.epicgames.com/documentation/en-us/unreal-engine/world-partition---data-layers-in-unreal-engine)
- [PCG Framework](https://dev.epicgames.com/documentation/en-us/unreal-engine/procedural-content-generation--framework-in-unreal-engine)
- [Mass Entity](https://dev.epicgames.com/documentation/en-us/unreal-engine/mass-entity-in-unreal-engine)
- [Chaos Vehicles](https://dev.epicgames.com/documentation/en-us/unreal-engine/chaos-vehicles-in-unreal-engine)
- [Navigation System](https://dev.epicgames.com/documentation/en-us/unreal-engine/navigation-system-in-unreal-engine)
- [Gameplay Ability System](https://dev.epicgames.com/documentation/en-us/unreal-engine/gameplay-ability-system-for-unreal-engine)
- [Enhanced Input](https://dev.epicgames.com/documentation/en-us/unreal-engine/enhanced-input-in-unreal-engine)

## Unity 6 adapter route

Use Addressables for explicit content lifetime/delivery, additive scene loading and a project-defined chunk coordinator for streaming, Entities/Entities Graphics for data-oriented populations only when measured, AI Navigation for pathfinding, Input System for actions/rebinding, Cinemachine for cameras, WheelCollider or a selected vehicle package for vehicles, and ScriptableObjects plus a versioned save envelope for data-driven missions/persistence. Implement traffic with baked lane data, DOTS/Entities or pooled GameObjects as measured, and an explicit signal/reservation system.

Sources:
- [Addressables](https://docs.unity3d.com/Packages/com.unity.addressables@2.7/manual/index.html)
- [AI Navigation](https://docs.unity3d.com/Packages/com.unity.ai.navigation@2.0/manual/index.html)
- [Entities](https://docs.unity3d.com/Packages/com.unity.entities@1.3/manual/index.html)
- [Input System](https://docs.unity3d.com/Packages/com.unity.inputsystem@1.14/manual/index.html)
- [Cinemachine](https://docs.unity3d.com/Packages/com.unity.cinemachine@3.1/manual/index.html)

## Compatibility gate

Pin engine and plugin versions in the project, check the actual package license/third-party notices, create a minimal integration scene, test editor and exported builds, and profile on target hardware. A source URL in AS is a discovery route, not proof that a package is installed or compatible. Unity/Unreal remain documented integration contracts in this release; no executable adapters or equivalent traffic runtime are shipped for those engines.
