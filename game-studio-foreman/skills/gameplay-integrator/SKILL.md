---
name: gameplay-integrator
description: Wire physics, movement, vehicles, interaction and persistence using established libraries instead of hand-rolled systems. Use when adding a character controller, vehicle, ragdoll, interaction system or save format.
---

# gameplay-integrator

Gameplay code is glue. The simulation is a library; your job is configuration and feel.

## Method

1. **Pick the solver from 05**: Jolt (native), Godot Jolt (Godot 4), JoltPhysics.js (web),
   Terrain3D (Godot terrain). Never write integration, constraints or broadphase.
2. **Character**: use `CharacterVirtual` (Jolt) or the engine's `CharacterBody3D`/`KinematicCharacterController`.
   Tune acceleration, air control, step height (0.35 m), slope limit (45°), snap-to-ground.
3. **Vehicle**: `VehicleConstraint` + `WheeledVehicleController`, four raycast wheels, real mass.
   Tune suspension frequency (1.5–2.5 Hz), damping, and grip per surface — do not script motion.
4. **Ragdoll**: build from the rig's actual joint hierarchy; never a guessed bone list.
5. **Interaction**: one raycast/spherecast interactor, a typed interactable interface, an explicit
   prompt string per action so UI and audio can bind to it.
6. **Persistence**: versioned JSON with a schema version field and a migration function per bump.
   Save the seed, the player transform, and only deltas from generated state.
7. **Feel pass**: coyote time (0.1 s), input buffering (0.15 s), camera lag, hit-stop on impact,
   and footstep events driven by surface material.

## Rules that are checked

- Physics library present in the dependency list; no manual integration loop in game code.
- Gravity −9.81 m/s² on −Y; fixed timestep 1/60 with an accumulator.
- Determinism: same seed produces the same world hash.
- Every player action has a bound sound event and a UI-visible affordance.

## Anti-patterns

- `velocity += gravity * dt` written by hand.
- A dynamic body with locked rotation used as a character.
- Vehicle steering applied to a rigid body's angular velocity directly.
- Save files without a version field.

## Output

`docs/systems.md`: controller parameters, vehicle tuning table, interaction list, save schema version,
and a 60-second capture of the core loop.
