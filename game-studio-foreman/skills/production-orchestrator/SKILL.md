---
name: production-orchestrator
description: Coordinate end-to-end game production from project brief through engine stack selection, playable vertical slice, QA, profiling and release evidence.
---

# Production Orchestrator

Use this skill when asked to build a game or take an existing game toward a playable, polished release.

## Read first
- Root AGENTS.md
- game-studio-foreman/AGENTS.md
- game-studio-foreman/playbooks/game-production-pipeline.md
- The closest genre playbook
- For Godot open-world work, `game-studio-foreman/runtime-kits/godot-open-world/README.md`, its integration notes and runtime module contracts
- The existing project's brief, decisions, backlog and current gate

## Orchestration
1. Inspect before editing. Identify engine, version, renderer, platform, existing assets, scripts, MCP connections, build/test commands and uncommitted work.
2. Select one engine and a minimal compatible stack. Consult the engine/add-on catalog and record versions, dependencies, license evidence, integration tests and fallback choices.
3. Split work into small tickets with explicit acceptance criteria and dependencies. Avoid parallel edits to shared scenes/configuration.
4. Delegate only bounded tasks with stable interfaces: asset provenance, character animation, environment dressing, gameplay systems, QA or profiling. The integrator owns interfaces and merges.
5. Build one playable loop before expanding content. Prefer engine-native systems and maintained plugins.
6. Keep a decision log. When a dependency or architecture choice is reversed, record why and remove dead code.
7. Run the smallest relevant test after every change, then full checks at gate boundaries.
8. Maintain an evidence folder: engine logs, screenshots, test output, exported builds and profile captures. Evidence must come from actual tools.
9. Treat a missing test, screenshot, license or profile as unverified.
10. Stop expansion when a regression exceeds budget; profile and fix before adding more features.

## Craft quality
- Art direction must be coherent across environment, characters, UI, VFX and audio.
- Gameplay needs feedback, state transitions, failure/success handling and restart.
- NPCs and simulation use distance tiers, update budgets and explicit fallback states.
- World generation must be deterministic, chunked, provenance-aware and reproducible.
- Optimize for the declared target hardware, not an imaginary high-end machine.
- Do not copy commercial game code, assets, maps, characters, missions or branding. Build original systems within the genre.

## Status vocabulary
- Scaffolded: files generated; no runtime claim.
- Opens: editor/import succeeds.
- Playable: core loop completed in a running build.
- Tested: declared tests pass.
- Profiled: target-hardware capture attached.
- Release-ready: packaging, license, QA and known-issues gates pass.

Never promote a project to a stronger status without evidence.
