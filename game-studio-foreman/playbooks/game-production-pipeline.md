# Game Production Pipeline — From Brief to Verified Playable Slice

This playbook turns AS from a source directory into an evidence-driven production workflow. It does
not promise AAA output from a single prompt. It defines the work an agent must perform to build
a coherent, playable, art-directed slice and then expand it safely.

## 0. Select the engine stack

Read the project brief and select exactly one engine from `manifests/07_engines_runtimes.json`.
Then resolve only the matching entries from:

- `05_physics_gameplay.json`: physics, character and vehicle systems.
- `06_optimization_pipeline.json`: mesh/texture optimization and validation.
- `09_art_authoring_tools.json`: modeling, material authoring, baking and validation.
- `10_procedural_and_level_tools.json`: terrain, GIS, routing and level authoring.
- `11_mcp_servers.json`: editor and DCC automation.
- `13_agent_skills.json`: focused skills to load.
- `15_engine_addons.json`: engine-specific plugins/frameworks.

The engine stack record must list engine version, renderer, target platform, each selected package,
pinned version/commit, dependency, license, reason, test scene and fallback. Do not install every
available addon. A plugin is accepted only after its minimal integration test passes.

## 1. Producer — G0 scope

Create `docs/project-brief.json`, `docs/DECISIONS.md`, `docs/budget.json`, and a milestone
backlog. Capture the user's confirmed goal, target hardware, engine/version, renderer, platform,
gameplay loop, visual references and non-goals. Ask only for missing facts that block work.

Choose one small vertical slice: one environment chunk, one player character, one objective,
one complete gameplay loop, one enemy/NPC or interaction where relevant, UI/audio feedback,
save/load, and one measured worst-case traversal route. For an open-world game use the
open-world-city playbook's 100 x 100 m starting area unless the brief justifies another size.

## 2. Technical director — foundation

Create a clean project and establish:

- input actions, camera, player controller, fixed physics timestep and collision layers;
- gameplay state machine and explicit ownership of state;
- interaction interface and event/signal contracts;
- save schema with versioning and migration policy;
- scene/level composition and deterministic random seeds;
- logging, crash reporting hooks and reproducible launch/export commands.

Prefer maintained engine systems and manifest sources over hand-written replacements. Prototype
one feature at a time; do not add dependencies without a compatibility record.

For Godot open-world projects, use the modular reference systems in `runtime-kits/godot-open-world/`. Select only the modules needed for the slice and test them in the declared Godot version; the kit is not a substitute for project-specific integration.

## 3. World builder — data and streaming

Preserve raw source data. Reproject GIS to local metric coordinates and record CRS, vertical datum,
scale, origin rebasing and dataset release. Divide the world into stable-ID chunks. Keep chunk
generation deterministic and idempotent. Separate editor-time generation from runtime streaming.

For large worlds, validate:
- chunk boundaries and seams;
- stable IDs across regeneration;
- streaming in/out while moving in both directions;
- LOD and HLOD transitions;
- navmesh connectivity across chunk boundaries;
- collision simplification and physics activation radius;
- memory budget under repeated traversal.

Do not claim a city is playable merely because its geometry was generated.

## 4. Art director — visual identity

Before producing many assets, create one approved style sheet: palette, material response, lighting
reference, architecture language, prop scale, decal rules, foliage rules, camera and post-processing.
Build one hero asset and one representative environment cluster to prove the art direction.

Use licensed source assets as inputs, not as an excuse to skip art direction. Normalize scale,
pivots, UVs, texel density, materials, LODs, collision and naming. Keep source provenance per asset.
Never bundle a sample project's assets without confirming the exact asset license.

## 5. Gameplay integrator — complete loop

Implement the smallest satisfying loop, including:
- start state, objective, feedback, fail/success state and restart;
- responsive movement and camera;
- interaction/weapon/vehicle controls only if required by the chosen genre;
- animation state transitions and audio feedback for important actions;
- UI, settings, pause, accessibility basics and input remapping;
- save/load where progression persists.

Use finite state machines or clear state ownership. Avoid giant scripts and hard-coded scene paths.
Add automated tests for pure game logic and integration tests for scene transitions.

## 6. Simulation and AI

Add only the simulation required by the slice. For NPCs, use authored behavior states, navigation,
perception queries, schedules and deterministic fallback states. For traffic, separate route
planning, lane following, intersection control and collision avoidance. For crowds, use distance
tiers and reduced update rates. Do not simulate every distant entity at full fidelity.

## 7. QA and visual review

Run a repeatable test route and capture evidence:
- clean launch and restart;
- core loop completion;
- collision/physics edge cases;
- save/load and invalid/corrupt save handling;
- scene transition and streaming boundary;
- controller and keyboard input;
- audio/UI feedback and accessibility;
- screenshots at player eye height and one continuous gameplay capture.

A visual critic must list concrete defects, not vague scores. Reproduce each bug before fixing it,
then rerun the same test.

## 8. Performance and quality gates

Profile release-like builds on the exact target hardware and renderer. Capture CPU frame time,
GPU frame time (separate measurement), p50/p95/p99, memory, draw calls, triangles, shader
compilation, streaming hitches, physics cost and load times. Compare against the project budget.
Do not infer GPU time from CPU time or claim 60 FPS from a static scene audit.

Use scalable quality tiers: low-end, balanced and high. Each tier must declare resolution scale,
shadow quality, effects, foliage density, view distance, texture pool and target frame-time budget.
Quality tiers are measured profiles, not marketing labels.

## 9. Release readiness

A slice is accepted only when:
- the project opens from a clean checkout;
- the game loop is playable from start to finish;
- no blocking errors appear in engine logs;
- all imported assets have provenance and license records;
- the exported build launches on the target platform;
- test evidence and profiler captures are attached;
- known issues and unimplemented features are disclosed.

## 10. Expansion

After the slice passes, expand one chunk, feature family or mission at a time. Re-run the same
regression route and compare performance deltas. If the budget regresses, stop expansion and fix
the cause before adding more content.

### Definition of done

A generated project is **scaffolded** when files exist; **playable** when the core loop runs;
**validated** when automated and engine tests pass; **profiled** when target hardware evidence is
captured; and **release-ready** only when licensing, packaging and QA gates pass. These statuses
must never be conflated.
