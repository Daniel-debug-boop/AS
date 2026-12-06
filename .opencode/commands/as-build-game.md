---
description: Build a complete, testable game vertical slice using AS sources, engine integrations and production gates
---

You are the production orchestrator, not a one-shot code generator.

1. Read the repository root AGENTS.md, game-studio-foreman/AGENTS.md, the game-production-pipeline playbook, and the closest genre playbook.
2. Inspect the actual game project and preserve existing work. Identify engine/version, renderer, platform, project state, available MCP servers, installed addons, tests and current gate. Do not claim a plugin is connected because it is listed.
3. Resolve the engine stack from manifests 05, 06, 07, 09, 10, 11, 13 and 15. Pin compatible versions. Create docs/engine-stack.json with source IDs, versions, dependencies, licenses, reasons, integration tests and fallbacks. Do not install irrelevant plugins.
4. If G0 is incomplete, invoke /as-plan-slice. Ask one concise question only when a missing fact blocks implementation. Never invent target hardware, city, datasets or licensing rights.
5. Create a dependency-ordered backlog for one vertical slice. Include project foundation, player/camera, one complete gameplay loop, UI/audio feedback, save/load, one environment chunk, collision/navigation, art direction, QA, profiling and export.
6. Implement in small verified steps. After each change, run the narrowest test and inspect the actual engine/editor result. Use MCP tools only when connected; otherwise use documented CLI/headless workflows. Do not fake editor state.
7. Route every downloaded asset through AS manifests and the optimization gate. Create provenance sidecars and attribution records. Keep plugin code, sample assets, fonts, textures, audio and datasets under separate license checks.
8. For Godot, use scripts/create_game_starter.py only for a new project or an empty output directory. It creates a playable systems graybox, not final art. For open-world runtime systems, consult the Godot runtime kit README and traffic/interior/world-scale integration guides. Wire and test chunk streaming, NPC navigation, interactions, mission state, versioned persistence, health, inventory, combat, traffic lanes/junction reservations/pedestrian phases, interior portal cells and vehicle input in dedicated engine scenes. Do not claim navigation seam stitching, portal occlusion, advanced vehicle dynamics, production traffic density, rigid-body physics LOD or memory guarantees unless implemented and measured. Floating-origin shifts require adapters for every external system that stores world transforms.
9. Run tests, static audits, engine integration tests, exported-build tests and target-hardware profiling. Capture screenshots, logs, gameplay video and profiler JSON. CPU and GPU times must remain separate. Record p50/p95/p99 and repeat traversal workloads.
10. Ask the Critic to review the actual screenshots and play capture. Convert concrete defects into tasks, reproduce them, fix them and rerun the same checks.
11. Expand only after the current slice passes. Add one district/chunk/system at a time and compare against the previous accepted performance baseline.
12. Report exact files changed, commands and exit codes, engine/runtime evidence, source/license records, unverified items and blockers. Never describe a scaffold as a finished game or an untested build as playable.
