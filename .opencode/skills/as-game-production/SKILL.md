---
name: as-game-production
description: Route game-development work through AS manifests, licenses, optimization gates, studio playbooks, and evidence-based validation. Use when building or reviewing Godot, Unity, Unreal, Blender, web 3D, world, interior, asset, or gameplay work.
---

# AS game-production workflow

Use this skill whenever the user asks to build, extend, optimize, or review a game project.

## Bootstrap
1. Find the AS toolkit root. If this skill is installed from the AS repository, use the repository root. If it was copied into another project, use the configured AS path or ask the user where AS is checked out; never assume relative paths resolve.
2. Read the AS root `AGENTS.md` for source, license, and optimization rules.
3. For production planning, read `game-studio-foreman/AGENTS.md` and the closest playbook in `game-studio-foreman/playbooks/`.
4. Read only the relevant manifests. Choose one engine from `manifests/07_engines_runtimes.json` before implementation.
5. Check whether the selected tools actually exist locally. Do not claim an MCP is connected merely because it appears in a catalogue.

## Scope before implementation
- When starting a new open-world project, invoke the `/as-plan-slice` command before implementation.
- Treat “make a realistic open world” as an underspecified goal, not an implementation ticket. Ask for engine/version, real location/dataset, target hardware/GPU/RAM, renderer/resolution, gameplay loop and first milestone if absent.
- Start with one 100 × 100 m city block (adjust only with a written reason), 3–8 exterior shells, one enterable building with 2–4 rooms, portal culling, a street-to-room navmesh route and one 3–5 minute loop.
- Create `docs/project-brief.json` from `templates/project-brief.example.json`; run `python scripts/validate_project_brief.py docs/project-brief.json`. Do not invent the user's hardware or dataset.
- Expand one adjacent chunk at a time only after the current slice has passed runtime profiling and critic review.

## Route and build
- Prefer a manifest entry over invented assets, physics, or services.
- Record source IDs, exact license evidence, and attribution in project sidecars.
- Treat every free download as separately licensed; a catalogue license is not the asset license.
- Do not download or import raw 3D assets into an engine before the documented optimization and audit gates.
- Never silently replace missing assets with primitive/grey-box placeholders.
- Use the selected engine's MCP only when configured and connected. Keep unauthenticated editor bridges on loopback; save backups before destructive scene operations.
- Read state back after editor mutations. A successful tool response alone is not proof that a scene changed correctly.

## Data cleanup
- Follow `specs/gis_asset_ingestion.md`: preserve raw data and provenance; reproject to local metric CRS; record datum, units and origin rebase; validate axes/scale; repair geometry/normals/UVs/materials in Blender; test chunk seams and navigation links.
- A textured primitive without its referenced UV set is a failed asset. A successful export alone is not a cleanup pass. Attach a provenance sidecar from `templates/asset-provenance.example.json` and validate it with `python scripts/validate_asset_sidecar.py SIDECAR.json` so the source route resolves to a real AS manifest entry.

## Verify
- Run the narrowest relevant check after each change, then the full check suite before calling work complete.
- For AS itself on Windows PowerShell: `.\check.ps1 all`. On macOS/Linux/Git Bash: `./check.sh all`. Both run manifest validation, unit tests, link checks, and attribution generation. Use `tests` for only unit tests.
- For GLB assets, run `python3 scripts/audit_glb.py FILE.glb --budget-from MANIFEST.json --json`.
- For interiors, also run the per-room audit and aggregate cluster audit.
- Static audits are not engine profiling. Follow `specs/engine_profiling.md`, capture on the exact target hardware with `addons/as_profiler/as_profiler.gd` for Godot 4.4+, and validate with `python scripts/validate_engine_profile.py PROFILE.json --budget docs/project-brief.json`. CPU frame time is not GPU frame time; missing metrics remain unverified.
- For web builds, use Playwright to capture a screenshot and read browser-console output.
- Report exact commands, exit codes, and missing tools. Never invent test results, frame rates, screenshots, or profiler evidence.

## Output contract
At the end of a task, summarize: files changed, sources/licenses used, checks actually run, evidence observed, and remaining risks. Mark anything not tested as **unverified**.
