# Playbook — Arcade Racing

Three point-to-point tracks laid over real terrain and real roads, one car, one time-trial loop.

| | |
|---|---|
| **Slice** | 3 tracks (3–5 km each), 1 car, time trial + ghost |
| **Engine** | Godot 4 (`godot-engine`), Jolt `VehicleConstraint` or `VehicleBody3D` |
| **Budget** | `01` defaults; terrain chunks 500 m, car ≤ 60 k tris |
| **Routes** | terrain `terrain3d` + LiDAR via `pdal` or heightmaps; roads `osm-overpass` + `osrm`; landscape `polyhaven-api` HDRIs; materials `ambientcg-api`; car `sketchfab-data-api` (CC0) or `quaternius`; SFX `freesound-api` + `jsfxr` |

## G0 scope

Arcade handling, not simulation: 4 wheels, raycast suspension, grip model, drift on handbrake.
Ghost replay of the player's best lap. No damage model, no tuning parts, no open world between tracks.

## G2 blockout

Road splines from OSM centerlines (or `osrm` routes for continuity), widened to 7–8 m of asphalt plus
shoulders. Terrain from LiDAR (`pdal` DTM) where available, else a real DEM. Verify gradients: no
segment steeper than 12% unless it is a designed feature; check every corner's radius against the car
top speed.

## G3 systems

Vehicle: mass 1 200 kg, suspension frequency 2.0 Hz, damping 0.4, grip 1.1 on asphalt / 0.6 on gravel.
Braking: 60–40 front/rear. Steering: speed-sensitive, 35° at rest → 12° at top speed. Reset key returns
the car to the last checkpoint, always.

## G4 dress

Road markings, kerbs, guardrails on the outside of fast corners, skid decals, dust particles off-road,
engine loop pitched to RPM, tyre squeal, wind, checkpoint chimes. HUD: speed, gear, split time, ghost delta.

## G5 optimize

Terrain LOD with 3 rings; track chunks streamed ahead of the car; no per-frame allocation in vehicle
physics. Target p95 ≤ 16.7 ms at 200 km/h with the full track visible.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Drivability | All 3 tracks completed with keyboard and with gamepad, no unrecoverable stuck state |
| Scale | Track width 7–8 m measured at 5 points; car 1.8 m wide |
| Ghost | Best lap replays within 0.05 s of the recorded time |
| Checkpoints | Reset returns to the last checkpoint every time, never backwards |
| Audio | Engine pitch tracks RPM across the full range; surface change swaps tyre sound |
| Budget | Streamed terrain holds p95 ≤ 16.7 ms at top speed |

## Cut list

1. Third track. 2. Ghost. 3. Weather states. 4. Car livery. Never cut: reset, checkpoint logic, audio.
