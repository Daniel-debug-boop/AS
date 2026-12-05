# Playbook — 2D Metroidvania

One biome, twenty rooms, three abilities, one shortcut loop. The fastest route to a genuinely
finished game with an AI in the loop.

| | |
|---|---|
| **Slice** | 20 rooms, 3 abilities, 2 bosses, 25–40 min |
| **Engine** | Godot 4 2D (`godot-engine`) |
| **Budget** | ≤ 200 draw calls, one atlas per layer, 1 920 × 1 080 base resolution |
| **Routes** | levels `ldtk`; sprites `pixelorama`; UI `kenney-assets` (2D only); SFX `jsfxr`; music `lmms`; atlas `free-tex-packer`; physics = engine 2D physics |

## G0 scope

Movement is the game: run, jump, dash, wall-slide. Three abilities gate three routes. One biome
palette, 16 colours maximum, locked. Room size 40 × 23 tiles at 16 px tiles.

## G1 route

All art is original or CC0. If a sprite cannot be produced, use a Kenney 2D placeholder **only**
during blockout and replace it before G5 — the manifest restricts Kenney to UI, and a sprite standing
in for a character is exactly what that rule forbids in a shipped build.

## G2 blockout

LDtk project with one world, 20 levels, entity layers for spawns, checkpoints, gates and pickups.
Collision from a dedicated tile layer, never inferred from art. Jump arc: 3.5 tiles high, 6 tiles
long; every gap sized against that arc, never eyeballed.

## G3 systems

- Controller: coyote time 0.1 s, jump buffer 0.15 s, variable jump height, dash with i-frames 0.15 s.
- Camera: room-locked with 0.2 s smoothing, look-ahead 1.5 tiles.
- Save: versioned JSON, checkpoint ids, ability flags, map reveal state.
- Damage: knockback, 0.5 s invulnerability with blink, no death loop longer than 3 s.

## G4 dress

Parallax: 3 layers with distinct value ranges. Idle animation for the player (breathing), hit flash,
dust on landing, particles on dash. UI: health pips, ability icons, map from one atlas.
Audio: jump/land/dash/hit/pickup, plus one ambient loop and one boss theme.

## G5 optimize

One atlas per layer; no per-frame texture swaps; verify the room loads in ≤ 1 frame. Confirm the
game holds 60 fps in the busiest room with all particles active.

## Acceptance tests

| Test | Pass condition |
|---|---|
| Movement | Jump reaches 3.5 tiles; every gap in the biome is clearable with the intended ability |
| Gating | Each ability opens exactly one new route; no sequence break into the boss room |
| Save | Quit mid-room, relaunch, resume at the checkpoint with abilities and map intact |
| Readability | Player, hazards and pickups are distinguishable in a 1-bit silhouette test |
| Audio | Every action has a distinct sound; music state changes per biome/boss |
| Budget | 200 draw calls max; 60 fps in the densest room |

## Cut list

1. Second boss. 2. Map screen → minimap. 3. Second biome. 4. Cutscene intro. Never cut: movement
feel, save integrity, audio feedback.
