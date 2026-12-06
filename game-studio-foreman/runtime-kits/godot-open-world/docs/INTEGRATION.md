# Integration Notes

## Project input actions

Create these actions in Project Settings → Input Map (or in project.godot):

- `interact`
- `vehicle_accelerate`
- `vehicle_reverse`
- `vehicle_brake`
- `vehicle_left`
- `vehicle_right`

Bind keyboard and controller inputs separately. Persist user remapping in a project settings/save subsystem; do not hardcode controller-specific assumptions into gameplay.

## Chunk streaming

1. Build chunk scenes from approved GIS/building sources, not primitive stand-ins.
2. Give each scene a Node3D root; keep geometry local to the chunk origin.
3. Create `res://data/chunks.json` from the example. IDs must be unique and stable.
4. Add a Node3D named WorldChunkStreamer, attach `world_chunk_streamer.gd`, set manifest path and focus path to the player.
5. Set load/unload radius from measured memory/visibility budgets. The defaults are not a performance guarantee.
6. Add collision/navigation data and test movement in both directions over every seam. This module only streams scenes; it does not stitch navigation or collision seams automatically.

## NPC navigation

1. NPC root: CharacterBody3D. Add NavigationAgent3D child named exactly `NavigationAgent3D`.
2. Bake a NavigationRegion3D in the test scene and wait for map synchronization before testing path queries.
3. Assign patrol markers and optional target_actor in the Inspector.
4. Tune agent radius/height, path desired distance, avoidance and collision layers against the character capsule.
5. Capture idle, patrol, chase, lose-target and return states. Add animation/audio transitions in the project.
6. Use distance-based update tiers for large populations. Do not run every distant NPC at full decision frequency.

## Missions and persistence

Load the mission manifest once from a central director:

```gdscript
var missions := ASMissionDirector.new()
add_child(missions)
assert(missions.load_manifest("res://data/missions.json"))
missions.start_mission("first_delivery")
missions.complete_objective("first_delivery", "collect_package")
```

For saving, each subsystem exports a dictionary under its stable key, for example:

```gdscript
var payload := {
    "missions": missions.export_state(),
    "player_health": health.export_state()
}
save_service.write_save(payload)
```

After load, validate each subsystem payload and restore it explicitly. Never deserialize arbitrary object instances or execute code from a save file. Add migrations before changing the save schema version.

## Vehicle tuning

The input adapter expects VehicleBody3D and correctly configured VehicleWheel3D children. Set wheel positions, use_as_traction/use_as_steering, wheel radius, suspension and friction in a dedicated test scene. Validate braking, reverse, slope, curb impact, rollover and controller input. Use a physics plugin only when its Godot version and target platform are confirmed; preserve its license notices.

## Multiplayer boundary

These modules are local single-player building blocks. Before network use, make the server authoritative for mission state, inventory, damage, vehicle ownership and chunk visibility. Validate every client request server-side. Add replication/interpolation deliberately; do not trust a client-side signal or save file.
