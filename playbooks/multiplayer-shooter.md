# Playbook — Small Multiplayer Shooter

6-player, one map, server-authoritative, built from a real place so the map design is not guesswork.

| | |
|---|---|
| **Slice** | 1 map (~200 × 200 m), 2 weapons, 1 mode, 6 players |
| **Engine** | Godot 4 (`godot-engine`) with its high-level multiplayer API over ENet |
| **Budget** | `01` defaults, but 750 draw calls / 1.5 M tris for the arena |
| **Routes** | map `overture-maps` buildings + `osm-overpass` roads; props `quaternius`/`sketchfab-data-api`; materials `ambientcg-api`; audio `freesound-api` + `jsfxr`; physics `godot-jolt`; UI `kenney-assets` |

## G0 scope

One mode that is fun with two players (team deathmatch or hold-the-point). No progression, no
inventory, no cosmetics. Netcode: authoritative server, client-side prediction only for local
movement, interpolation for remote players.

## G1 route

Weapons: route props, not models — a weapon is a `RigidBody3D`-free hitscan plus a viewmodel from
`sketchfab-data-api` (CC0 filter) or `quaternius`. Sounds from `jsfxr` for shots and `freesound-api`
for impacts and reloads.

## G2 blockout

Real 200 × 200 m block: two parallel streets, one plaza, one interior. Sightlines: no lane longer
than 60 m without cover. Three vertical levels (street, roof access, interior floor). Verify cover
gaps with a top-down capture annotated with distances.

## G3 systems

- Movement: Jolt character with 0.35 m step, 45° slope, coyote time 0.1 s.
- Weapons: hitscan with server validation, 120 ms rewind buffer, per-weapon recoil pattern.
- Damage model: hitbox multipliers (head 2.0, body 1.0, limb 0.75), server only.
- Networking: `MultiplayerSynchronizer` for state, RPCs only for events; never trust client position.

## G4 dress

Muzzle flash, shell ejection, impact decals per surface (concrete, metal, glass), tracer, hit marker,
footstep audio per surface, distant gunfire ambience. UI: crosshair from 03, hit direction indicator,
ammo, scoreboard. No unstyled default labels.

## G5 optimize

Netgraph and frame time captured in a 6-player bot match. Budget applies to the worst client view.
Weapon viewmodels ≤ 30 k tris, ≤ 2 materials. Decals pooled, never spawned unbounded.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Two clients | Spawn, move, shoot, die, respawn correctly with 100 ms simulated latency |
| Authority | A modified client cannot move faster or damage from behind a wall |
| Map | No sightline > 60 m without cover; 3 vertical routes to the plaza |
| Feel | Hit marker + impact sound within 1 frame of the hit; recoil pattern reproducible |
| Budget | 750 draw calls / 1.5 M tris in the worst view at 6 players |
| Evidence | Netgraph trace + screenshots of two clients attached |

## Cut list

1. Second weapon. 2. Scoreboard cosmetics. 3. Third spawn point. 4. Bots. Never cut: server
authority, hit registration, audio feedback.
