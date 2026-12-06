# Traffic, Junctions and Pedestrian Crossings

The traffic runtime is a bounded reference implementation for authored lane networks. It is not a city traffic simulator until the project supplies correct road geometry, junction conflict data, vehicle scenes, collision tests and target-device measurements.

## Runtime modules

| Module | Responsibility |
|---|---|
| traffic_route_graph.gd | Loads and validates stable lane IDs, ordered world-local points, successors, speed limits and intersection references |
| traffic_vehicle_agent.gd | Follows lane geometry and requests an exclusive junction movement reservation |
| traffic_intersection_controller.gd | Runs green/yellow/all-red/walk phases and prevents conflicting reservations |
| traffic_population_manager.gd | Bounded spawn/despawn around a focus actor and distance-based decision-frequency LOD |
| pedestrian_crossing_request.gd | Connects an interactable button/trigger to pedestrian crossing priority |

## Authoring pipeline

1. Generate lane centerlines from reviewed road geometry. Split lanes at junction boundaries and use stable IDs that survive rebuilds.
2. Ensure lane point order follows travel direction. Coordinates are metres in the traffic world's current local origin, not raw latitude/longitude.
3. Add successor lanes only where a legal connection exists. Set movements_by_successor for every controlled lane transition.
4. For each intersection, author a movement for every legal from/to lane pair. The conflicts list must reflect swept vehicle paths, not merely different lane IDs.
5. Build signal phases so no phase contains conflicting movements. Keep the conflict relation symmetric.
6. Create one vehicle scene per traffic class. Its root must use ASTrafficVehicleAgent and contain a tuned VehicleBody3D, wheel nodes, collision shape and visual mesh.
7. Place one ASTrafficIntersectionController per controlled junction and call configure(graph.get_intersection(id)) after the graph loads.
8. On ASTrafficPopulationManager, register a Dictionary mapping every intersection ID to the NodePath of its controller relative to the manager. The manager injects this registry into spawned agents and refuses startup when a graph intersection has no controller.
9. Connect the pedestrian request control to the relevant controller. A WALK phase begins only after the vehicle phase clears and all movement reservations are released.
10. Test opposing turns, simultaneous non-conflicting movements, conflicting reservation rejection, a pedestrian call during green, a stuck reservation and vehicle despawn while inside a junction.

## Setup

Load the graph with ASTrafficRouteGraph.new() and load_from_file("res://data/traffic_network.json"). For each ID in graph.get_intersection_ids(), configure its controller with graph.get_intersection(id). Set the controller-path registry on the population manager, assign a focus actor and a PackedScene whose root is ASTrafficVehicleAgent.

## LOD and performance limits

- Tier 0 updates route steering decisions at 20 Hz; tier 1 updates route steering decisions at 5 Hz.
- Vehicle rigid-body physics still runs at the engine physics tick in both tiers. This is deliberately not described as physics LOD.
- Agents despawn beyond the configured radius and total active count is bounded.
- Initial spawn selection samples a random valid lane and position inside the spawn radius. Replace it with lane demand, spawn zones, per-road density limits, parking, emergency vehicle policies and deterministic save/restore for a full simulation.
- The example manifest is a tiny test junction, not a real city network.
- VehicleBody3D suspension, tire friction, collision behavior and handling remain project/engine responsibilities. Measure braking, steering, curb impacts, junction traversal and target-device performance.

## Required acceptance tests

Record evidence for: lane manifest invalidation; route transition; no-successor stop; phase progression; no conflicting concurrent reservations; pedestrian priority only after clearance; reservation cleanup on despawn; spawn separation; maximum population; spawn/despawn boundary churn; and p50/p95/p99 frame time at the target traffic count.

Do not claim realistic traffic density or AAA-grade driving from this reference layer alone.
