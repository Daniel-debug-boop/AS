# Playbook — Survival Horror

One building, one antagonist, one resource. Scarcity and sound do the work that geometry cannot.

| | |
|---|---|
| **Slice** | 1 building interior (~40 rooms), 1 pursuer, 1 resource (batteries), 20–30 min |
| **Engine** | Godot 4 (`godot-engine`), Jolt physics, no combat system |
| **Budget** | ≤ 500 draw calls, ≤ 750 k tris, 1 GB VRAM (interiors are dense, views are short) |
| **Routes** | building shell `de-citygml-lod2-lod3` or modelled rooms from `quaternius` kits; props `sketchfab-data-api` (CC0); materials `ambientcg-api` (peeling paint, damp concrete, wood); audio `freesound-api` + `jsfxr`; UI `kenney-assets` |

## G0 scope

No weapons. One monster with a hearing-based AI, one flashlight with a draining battery, one exit.
Write the fear curve on paper first: calm → wrong → chase → safe room, repeated three times.

## G2 blockout

Corridors 1.6–2.2 m wide, rooms 3–6 m, ceiling 2.7–3.2 m. Sightlines broken every 8–12 m. One
loop that lets the player circle the pursuer. Doors 2.05–2.10 m with real openings; keyholes and
peepholes as affordances. Verify the player can always hear the pursuer before seeing it.

## G3 systems

- Pursuer: navigation agent on the navmesh, hearing radius 12 m (sprint) / 4 m (walk), search state
  on lost contact, no teleporting through walls.
- Flashlight: spotlight with battery drain, flicker below 20%, audible click on toggle.
- Interaction: doors, drawers, notes — one interactor, prompt strings drive UI and SFX.
- Death: fade, respawn at last safe room, progress kept, tension kept.

## G4 dress

Darkness is the material: one weak ambient, flashlight as key light, practicals as accents.
Grime decals on every contact surface, wet floor in one room, dust motes in light beams.
Audio: room tone per space, footsteps per surface, one breathing loop, silence before the reveal.
No jump-scare music stingers — diegetic sound only.

## G5 optimize

Interiors cull well: verify occlusion culling actually removes rooms behind walls (draw-call count
must drop when a door closes). Texture budget matters more than triangles here.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Fear curve | Three chase sequences, each with a distinct trigger and a safe room after |
| Pursuer | Never clips through a wall; loses the player after 15 s out of hearing range |
| Scarcity | Batteries last 4–6 min of continuous use; at least 3 pickups per run |
| Sound | Every interaction, door and footstep has a distinct, positioned sound |
| Readability | In a screenshot, a player can tell where the exit light is |
| Budget | Draw calls drop ≥ 40% with doors closed (proves occlusion) |

## Cut list

1. Second monster type. 2. Notes/lore. 3. Inventory. 4. Weather. Never cut: audio, occlusion, lighting.
