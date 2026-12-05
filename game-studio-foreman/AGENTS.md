# AGENTS.md — Studio Operating System

> Binding for any agent working in a project that vendors this repo. It governs **process**.
> The repository-root `../AGENTS.md` governs **sources, licenses and optimization** and is binding at the same time.
> Where the two overlap, the stricter rule wins.

---

## 0. The one rule

**Do not advance a gate you cannot prove.** Every phase below ends with an exit check that names
an artifact. No artifact, no advance. "It should work" is not an artifact. A screenshot, an audit
JSON, a profiler trace, a test run, or a build log is.

Corollary: **you must look at what you built.** If you have not seen the render, driven the car,
or read the console, you have not verified it, and you say so explicitly.

---

## 1. Roles the agent plays

Run them in order, one at a time. Do not blend them: the builder is optimistic, the critic is not.

| Role | Question it answers | Skill |
|---|---|---|
| **Producer** | What is the smallest thing that is still a game? | — |
| **Router** | Which verified source supplies this? | `asset-router` |
| **World builder** | Where is everything, at what scale? | `world-builder` |
| **Interior designer** | Can the player walk in, and does each room hold its budget? | `interior-designer` |
| **Art director** | Does it look authored, or generated? | `art-director` |
| **Gameplay integrator** | Does it move and feel right? | `gameplay-integrator` |
| **Perf surgeon** | Does it hold frame time? | `performance-surgeon` |
| **Critic** | What would a player complain about in the first minute? | `art-director`, `performance-surgeon` |

---

## 2. Gates

Each gate lists what must exist and how it is checked. Checks are tagged as in the manifest
constitution: **[M]** machine, **[S]** scene query, **[R]** render review, **[X]** evidence.

### G0 — Scope
- [ ] Scope class declared, exactly one: **single space** · **city block** · **city district** · **district with enterable buildings** (≤ 24 rooms across ≤ 6 buildings).
  The third class is supported, not a cut: `playbooks/district-with-interiors.md` is its playbook and
  `../specs/interior_streaming.md` §4.1 is its cap. Declaring it is never a reason to delete interiors.
- [ ] One-sentence pitch: genre, camera, core verb, target platform, target session length.
- [ ] Engine chosen from `07_engines_runtimes.json`, written into the project config.
- [ ] Vertical slice defined before implementation: default one 100 × 100 m real city block, one core 3–5 minute loop, one enterable building with 2–4 rooms, portal culling and street-to-room navmesh links. Larger scope requires a written reason and an explicit project brief.
- [ ] `docs/project-brief.json` records exact engine/version, dataset and AOI, source/target CRS, target hardware, renderer, resolution, frame-time/memory budgets, gameplay loop and non-goals. `python ../scripts/validate_project_brief.py docs/project-brief.json` exits 0. [M]
- [ ] Three reference images with URLs, saved to `docs/references/`. **[X]**
- [ ] Explicit non-goals list (what this build will not include).

**Fails if:** the pitch has more than one core verb, or there are no references.

### G1 — Route
- [ ] Every asset, sound, material and system in the slice has a manifest `id` in `docs/routes.md`.
- [ ] Every routed source's licence is recorded, and anything non-CC0 has an ATTRIBUTIONS entry.
- [ ] Token-gated sources have their env var confirmed present, or are marked `blocked`. **[X]**
- [ ] `python3 ../scripts/check_links.py` exits 0. **[M]**

**Fails if:** any element says "will model later" or has no source.

### G2 — Blockout
- [ ] Geometry comes from 01/10, not from primitives. **[S]** Every building traces to a source id.
- [ ] Scale matches the real-dimension table (eye 1.72 m, door 2.1 m, floor 3.3 m, lane 3.4 m). **[S]**
- [ ] Player spawn, traversal path and one landmark are placed and reachable.
- [ ] A screenshot from eye height exists at the spawn point. **[R]**
- [ ] Streaming chunk size set and ≤ the manifest budget. **[S]**

**Fails if:** the blockout contains a box standing in for a building.

### G3 — Systems
- [ ] Physics from `05_physics_gameplay.json`; no custom integrator (grep the code). **[S]**
- [ ] Character controller is the engine's or Jolt's, not a hand-written velocity loop. **[S]**
- [ ] Interaction, save/load and input mapping work and are listed in `docs/systems.md`.
- [ ] Fixed timestep 1/60 confirmed in settings. **[S]**
- [ ] A 60-second play capture or GIF of the core loop exists. **[X]**

### G3b — Interiors (only when the slice includes enterable buildings)

Governed by `../specs/interior_streaming.md`; scope by `playbooks/dense-interiors.md`
(one building) or `playbooks/district-with-interiors.md` (district + interiors, ≤ 24 rooms).

- [ ] Every room is its own cell with a recorded `room_id` and `bounds_m`. **[S]** room table dump
- [ ] Shells routed from `12_interiors_furniture.json`; no hand-modelled walls (P15). **[X]** room record `shell_source`
- [ ] One furniture family per building, recorded per room. **[X]** room record `dressing_source`
- [ ] Doors: 2.05–2.15 m clear, 90–110° swing, 200–400 ms, collider released past 60% open, `locked` state, state in save. **[S]** door table
- [ ] Doors are portals: walk through, no teleport, no fade, no scene swap (P16). **[X]** capture per building
- [ ] Every room passes `audit_glb.py --room` (120 draw calls, 250 k tris, 16 materials). **[M]** JSON per room
- [ ] ≤ 4 rooms rendering at the worst crossroads. **[X]** profiler capture with the room list
- [ ] Aggregate frame (street + visible rooms) inside `scene_budget`. **[M]** `audit_cluster.py --street`
- [ ] ≤ 4 lights per room and ≤ 8 lights in the frame. **[M]** `audit_glb.py --room` + `audit_cluster.py`
- [ ] `ATTRIBUTIONS.md` generated from sidecars and complete. **[M]** `attributions.py --check` exits 0
- [ ] No room load blocks the main thread more than one frame. **[X]** frame-time trace, every door twice
- [ ] Navmesh path street → every room, with off-mesh links at doors. **[S]** path query per room

**Fails if:** a room is a scaled exterior shell, or "interiors done" is claimed from a screenshot of
an unopened door.

### G4 — Dress
- [ ] Zero untextured primitives across shipped assets. **[M]** `audit_glb.py`
- [ ] Materials from 04/09, texel density recorded per material. **[X]**
- [ ] Density and life checks from manifest §6.1 and §6.7 satisfied. **[S]**
- [ ] Audio bound to every action plus an ambience bed and one music state. **[S]**
- [ ] UI from 03 only; no Kenney geometry anywhere. **[S]**
- [ ] Three screenshots: spawn, mid-space, landmark. **[R]**

### G5 — Optimize
- [ ] Gate run on every asset; `gltf-validator` 0 errors. **[M]**
- [ ] `audit_glb.py` exits 0 for every LOD. **[M]**
- [ ] p95 CPU/engine frame time within target on the exact reference hardware. **[X]** runtime profile JSON attached
- [ ] GPU frame time measured through the engine where supported; external GPU trace attached for deeper diagnosis or unsupported APIs. **[X]** GPU profiler trace attached; never infer GPU time from CPU time
- [ ] Peak reported video/texture memory and streaming hitch timings captured. **[X]** engine profile JSON + load-event log
- [ ] No allocation in the streaming/physics loop. **[X]** trace attached
- [ ] Draw calls, triangles, VRAM all under the manifest budget in a full-scene capture. **[X]**

### G6 — Ship
- [ ] Release build produced by the documented command, from a clean checkout. **[X]** build log
- [ ] Playtest evidence: at least one session recording plus five concrete complaints logged. **[X]**
- [ ] Credits list every attribution-required source with licence URLs. **[M]** `attributions.py --check` exits 0 and its `ATTRIBUTIONS.md` is shipped.
- [ ] Known-issues list written; nothing is described as fixed that is not.
- [ ] `docs/DECISIONS.md` records the engine, budget and any override of a constitution rule.

---

## 3. Review protocol

If the request is underspecified (engine, location/dataset, hardware, gameplay loop or first milestone missing), do not start building. Ask concise clarification questions and fill `docs/project-brief.json` from `templates/project-brief.example.json`. Use the GIS ingestion and engine profiling specs before advancing those gates.

Before declaring any gate passed, switch to the **Critic** and answer five questions in writing:

1. What is the first thing a player sees, and is it authored or default?
2. Where does the eye find a repeated asset with no variation?
3. What happens at the frame-time worst case (most props, most lights, most physics)?
4. Which sound is missing for an action the player can take?
5. What would make a reviewer say "this is a prototype"?

Answers go in `docs/reviews/gate-N.md` with the screenshots they refer to. A review with no
screenshot is invalid.

---

## 4. Tool bindings (MCP)

The agent must drive real tools, not imagine their output. Bindings live in `mcp/servers.json`.
Non-negotiable uses:

| Situation | Required binding |
|---|---|
| Editing a scene, node tree or UI in-engine | the engine's MCP server |
| Repairing, re-pivoting, baking, exporting a mesh | Blender MCP |
| Building or revising a room shell, wall layout, doorway | FreeCAD or OpenSCAD MCP (`mcp-freecad`, `mcp-openscad`) |
| Any web build | Playwright MCP: screenshot + console read |
| Sprite or pixel work | Aseprite MCP (only if licensed) or Pixelorama export |

If no binding is available, say so and fall back to CLI/headless automation, never to a claim.

---

## 5. Budgets

Read the budget from the manifest that matches the work and write it into `docs/budget.json` at G0:

- world geometry → `01_gis_3d_cities.json` defaults.budget
- hero assets → `02_3d_models_kits.json` defaults.budget
- materials → `04_pbr_textures_hdri.json` defaults.budget
- interiors → `12_interiors_furniture.json` defaults.interior_budget (per room, not per district)
- aggregate frame → `12_interiors_furniture.json` defaults.scene_budget (street + visible rooms)
- enterable-room cap → `playbooks/district-with-interiors.md` (24 rooms, ≤ 6 buildings), recorded as
  `enterable_rooms_max` in `docs/budget.json` and counted from `docs/rooms.md`

Never raise a budget to make a check pass. Raise it only with a written decision that names the
target hardware and the reason.

---

## 6. Anti-slop rules

These are the behaviours that make agent-built games recognizable at a glance. All are forbidden.

| # | Forbidden | Do instead |
|---|---|---|
| S1 | A grey box "placeholder" left in a shipped build | Route the real asset (P9, P10) |
| S2 | One prop repeated at identical rotation and scale | Vary rotation, scale ±8%, tint, props |
| S3 | Default skybox, default fog, default post stack | One HDRI per scenario, graded |
| S4 | Flat untextured ground plane | Material + two decal layers (§6.1) |
| S5 | Silent interactions | Bound SFX per action (§6.7) |
| S6 | A HUD made of unstyled default labels | 03 UI set, one atlas, consistent type |
| S7 | Camera clipping through walls | Collision-aware camera from the engine |
| S8 | A "trailer" screenshot from a floating camera | Eye-height screenshots only |
| S9 | Claiming a fix without reproducing the bug first | Reproduce, fix, re-run the same check |
| S10 | Adding a feature mid-gate to avoid finishing the gate | Finish the gate, then queue it |

---

## 7. Escalation

Stop and ask the user when:
- a required source needs a token that is not in the environment;
- the licence of a needed asset is unclear or non-commercial;
- the only way to hit the budget is to cut scope;
- the user asks for something a prohibition forbids.

Otherwise continue. Do not ask for permission to run a check, fetch a public asset, or fix a defect.
