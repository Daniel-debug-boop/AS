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

## Route and build
- Prefer a manifest entry over invented assets, physics, or services.
- Record source IDs, exact license evidence, and attribution in project sidecars.
- Treat every free download as separately licensed; a catalogue license is not the asset license.
- Do not download or import raw 3D assets into an engine before the documented optimization and audit gates.
- Never silently replace missing assets with primitive/grey-box placeholders.
- Use the selected engine's MCP only when configured and connected. Keep unauthenticated editor bridges on loopback; save backups before destructive scene operations.
- Read state back after editor mutations. A successful tool response alone is not proof that a scene changed correctly.

## Verify
- Run the narrowest relevant check after each change, then the full check suite before calling work complete.
- For AS itself on Windows PowerShell: `./check.ps1 all`. On macOS/Linux/Git Bash: `./check.sh all`. Both run manifest validation, unit tests, link checks, and attribution generation. Use `tests` for only unit tests.
- For GLB assets, run `python3 scripts/audit_glb.py FILE.glb --budget-from MANIFEST.json --json`.
- For interiors, also run the per-room audit and aggregate cluster audit.
- For web builds, use Playwright to capture a screenshot and read browser-console output.
- Report exact commands, exit codes, and missing tools. Never invent test results, frame rates, screenshots, or profiler evidence.

## Output contract
At the end of a task, summarize: files changed, sources/licenses used, checks actually run, evidence observed, and remaining risks. Mark anything not tested as **unverified**.
