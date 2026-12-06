# Integration Notes

## Project input actions

Create these actions in Project Settings → Input Map (or in project.godot):

- interact
- vehicle_accelerate
- vehicle_reverse
- vehicle_brake
- vehicle_left
- vehicle_right

Bind keyboard and controller inputs separately. Persist user remapping in the project settings/save subsystem.

## World chunks and NPCs

Use Node3D-rooted chunk scenes with stable IDs, local origins and real collision/navigation data. Attach world_chunk_streamer.gd to a Node3D, assign its focus path and size radii from measurements. This streamer does not stitch navigation meshes, collision or road seams.

NPC roots use CharacterBody3D with NavigationAgent3D named exactly NavigationAgent3D. Bake navigation regions and test map synchronization, avoidance, patrol, chase, target loss and return. Distance-throttle AI decisions for large populations.

## Missions and persistence

Load the mission manifest once and export each subsystem as a JSON-safe dictionary under a stable key. The v2 save envelope checksums its payload, rotates a .bak file, recovers a valid backup when the primary file is damaged, and reads legacy v1 envelopes. The checksum detects accidental corruption; it is not a security or anti-cheat boundary. Each subsystem must validate its own semantic state before applying it.

Never deserialize arbitrary object instances or execute code from a save file.

## Inventory and combat

Copy item_catalog.example.json into res://data/items.json and define stable item IDs and stack limits. Attach inventory_component.gd and use add_item/remove_item. Attach weapon_raycast.gd, assign camera/actor paths and add a fire_weapon action. Add ammo, reload, recoil, effects, audio, line-of-sight and accessibility in the consuming game.

Local hitscan and interaction adapters are not a network security boundary. Add server-authoritative validation for damage, inventory, interaction range/line-of-sight, mission transitions and vehicle ownership before any multiplayer use.

## Doors and interior cells

Attach door_interactable.gd to a door root with an AnimationPlayer containing open/close animations. Create one Node3D-rooted PackedScene per interior cell and add interior_cell_streamer.gd to a shared service node. Place an Area3D with interior_cell_trigger.gd at every cell entrance and assign the destination cell ID.

Connect door state to set_portal_open(portal_id, is_open). The streamer loads the active cell and its directly connected open-portal neighbours. It does not generate navmesh links, room occlusion, acoustic zones, or lighting transitions.

## Traffic and pedestrian crossings

Follow docs/TRAFFIC-AND-POPULATION.md. Author and validate a versioned lane graph and conflict geometry. Use one ASTrafficIntersectionController per controlled intersection and call configure(graph.get_intersection(intersection_id)) after the route graph loads.

On ASTrafficPopulationManager, set intersection_controller_paths to a Dictionary keyed by intersection ID, with each value a NodePath to the corresponding controller relative to the manager. The manager validates that every intersection in the manifest has a controller before spawning. Vehicle agents receive this registry and fail closed when a controlled movement has no valid controller.

The pedestrian crossing interactable calls request_pedestrian_crossing(). The controller waits for the vehicle phase to clear and all reservations to be released before showing WALK. Do not treat authored conflict tables as automatically derived from road meshes; review them against swept vehicle paths.

Traffic LOD only throttles route-steering decisions. VehicleBody3D physics still runs at the physics tick. Spawn selection is a basic random lane sample, not demand-driven traffic.

## Vehicles

The player input adapter maps actions to VehicleBody3D properties. Configure wheel positions, traction/steering flags, wheel radius, suspension and friction in a dedicated test scene. Validate reverse, braking, slopes, curbs and rollover. Do not claim realistic handling without vehicle-specific testing.

## Floating origin and diagnostics

Use world_origin_rebaser.gd only with explicit non-overlapping world-root paths. Every physics, navigation, audio, networking, animation and save system that stores world positions needs an adapter. Persist absolute positions through to_absolute_position() and restore with to_local_position().

runtime_diagnostics.gd samples bounded frame-time and custom metrics with p50/p95/p99. It does not measure GPU time; capture GPU separately with the engine profiler.

## Multiplayer boundary

These modules are local single-player building blocks. Add server-authoritative validation, replication, interpolation, abuse tests and disconnect/rejoin behavior before online release. Never trust client-side signals or save files.
