# Production Readiness Gates

The runtime kit is reusable source code, not a production-certified game. A release is blocked until every applicable row has evidence from the consuming game project.

| Gate | Required evidence before shipping |
|---|---|
| Engine compatibility | Pinned Godot version; editor import; debug and release exports; no parse/runtime errors |
| World streaming | Rapid direction changes, missing resources, repeated boundary traversal, memory and frame-stall traces |
| Navigation | Baked maps, seam links, avoidance/collision validation, patrol/chase/return tests |
| Traffic | Real lane graph, conflict geometry review, safe phase coverage, no conflicting reservations, route coverage and density profiling |
| Vehicles | Brake/steer/reverse/slope/curb/rollover tests, wheel/suspension tuning and target-device handling evidence |
| Interiors | Door/portal traversal, cell lifetime, navmesh links, occlusion, lighting/audio transitions and memory profile |
| Persistence | v1 migration fixture, v2 checksum failure, backup recovery, interrupted-write simulation and subsystem validation |
| Gameplay | Interaction authorization, mission transitions, health/damage, inventory edge cases and combat feel |
| Multiplayer | Server-authoritative validation, replication/interpolation, abuse tests and disconnect/rejoin behavior |
| Content rights | Source/license/attribution sidecars for every external asset, addon and dataset |
| Performance | Repeatable workload; CPU/GPU separate; p50/p95/p99 frame time; memory and streaming stalls on every target tier |
| Platform | Input remapping, accessibility, package/signing, save locations, controller and platform certification checks |

## Automated repository checks

CI parses runtime GDScript with Godot 4.4.1, tests JSON manifest invariants, verifies required runtime contracts, runs Python unit tests and validates repository manifests. These checks catch source-level regressions; they do not prove runtime behavior, content correctness or target-device performance.

## Known scope limits in this release

- Traffic LOD throttles steering decisions only; rigid-body physics remains active.
- Traffic spawn selection is random lane sampling, not demand-driven simulation, traffic AI, parking or city-wide scheduling.
- Intersection conflict geometry is authored by the project and is not inferred from road meshes.
- Interior streaming handles the active cell plus open-portal neighbours; it does not provide occlusion culling, acoustic zones or navmesh stitching.
- Floating-origin support only shifts explicitly registered roots; every external transform holder requires an adapter.
- Unreal/Unity are documented integration contracts only; executable runtime systems in this release target Godot.
