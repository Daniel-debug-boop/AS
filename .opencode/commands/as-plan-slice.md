---
description: Scope a realistic open-world project into a validated first vertical slice
---

You are the producer for this project. Do not generate the whole open world.

1. Read the AS root `AGENTS.md`, `game-studio-foreman/AGENTS.md`, and `game-studio-foreman/playbooks/open-world-city.md`.
2. Inspect the current project and determine which facts are already confirmed. Do not ask the user to repeat facts visible in the project.
3. Confirm the missing decisions conversationally before implementation: engine and exact version; real city/district and dataset; target OS/CPU/GPU/RAM; renderer and resolution; core gameplay verb/loop; first milestone. Ask one concise clarification at a time when needed. Never invent a location, hardware model, data source, or user preference.
4. Propose the default first slice: one 100 × 100 m real block, 3–8 exterior shells, one enterable building with 2–4 rooms, real door portals, portal culling, street-to-room navmesh links, one landmark and one 3–5 minute playable loop. Adjust only when the gameplay requires it and explain the tradeoff.
5. Explicitly list non-goals: second district, citywide traffic, crowds, multiplayer, large campaign, and hundreds of interiors are out of scope for milestone one.
6. Create `docs/project-brief.json` from `templates/project-brief.example.json`, filling only confirmed values. Record dataset release/date, AOI bounds, source/target CRS, units, vertical datum, transform and target hardware.
7. Require three reference images with source URLs and rights notes. Do not use random images as unlicensed references.
8. Run `python scripts/validate_project_brief.py docs/project-brief.json`. Fix every blocker. Do not begin implementation until G0 is ready.
9. Create milestone tasks in dependency order: data ingest/cleanup → one exterior chunk → player traversal/core loop → one building/room cells/door portals → navmesh links → static audits → target-hardware profile → critic review.
10. At the end, report confirmed facts, unresolved risks, scope, measurable budgets and the first implementation task. Do not claim a world, profiler capture or gameplay result that has not been built and observed.
