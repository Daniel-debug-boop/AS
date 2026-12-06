# Game Studio Foreman — AS production layer

The **operating layer** for an AI that ships games instead of prototypes.

AS's root manifests and source pipeline answers *where do correct assets, physics, audio, engines and
tools come from*. This integrated production layer answers the harder question: **how does an agent run a production** —
choosing scope, sequencing work, driving the editor over MCP, reviewing its own output, and
refusing to declare something done that it has not seen with its own tools.

It is not a prompt pack. Every file here is a gate, a checklist, or a tool binding that either
passes or fails.

```
game-studio-foreman/
├── AGENTS.md                  # The studio operating system: phases, gates, review protocol
├── external-toolkits.md       # Verified external MCP servers / skill packs worth merging
├── playbooks/game-production-pipeline.md # End-to-end scope-to-release workflow
├── engine-addon-integration.md # Engine plugin compatibility, installation and validation protocol
├── engine-stack-selection.md  # Godot/Unreal/Unity/web stack tradeoffs
├── runtime-kits/               # Reusable runtime modules and cross-engine contracts
│   ├── godot-open-world/        # Godot 4.4+ reference runtime kit
│   └── engine-adapters.md       # Unreal/Unity integration contracts
├── mcp/servers.json           # Verified MCP bindings (engine, DCC, CAD, browser, art tools)
├── skills/                    # Loadable agent skills, one craft each
│   ├── world-builder/
│   ├── asset-router/
│   ├── interior-designer/
│   ├── art-director/
│   ├── gameplay-integrator/
│   ├── performance-surgeon/
│   └── production-orchestrator/
└── playbooks/                 # Genre production plans with acceptance tests
    ├── open-world-city.md
    ├── district-with-interiors.md   # city + enterable buildings, ≤ 24 rooms (composite scope)
    ├── dense-interiors.md
    ├── multiplayer-shooter.md
    ├── arcade-racing.md
    ├── survival-horror.md
    ├── 2d-metroidvania.md
    └── game-production-pipeline.md
```

---

## What this actually changes

Scope is declared at G0 as one of three classes — a single space, a city district, or a district with
enterable buildings (≤ 24 rooms across ≤ 6 buildings). The third one used to deadlock the cut list;
it now has `playbooks/district-with-interiors.md` and a number in `../specs/interior_streaming.md` §4.1.

An agent with a good model and no process produces the same failure every time: a grey blockout,
a hand-rolled character controller, borrowed art with no licence, no audio, and a claim that "it
works" with no evidence. Five specific failures, five specific counters:

| Failure | Counter here |
|---|---|
| Builds from primitives because routing is work | `skills/asset-router` + manifest query order |
| Invents physics and movement | `AGENTS.md` P1 + `05_physics_gameplay` |
| Ships prototype art | `skills/art-director` + the §6 checks in the manifest repo |
| Skips audio, UI polish, game feel | Phase gates G3–G5, each with a checklist |
| Says "done" without looking | `skills/performance-surgeon` + Playwright MCP evidence rule |

The honest claim: this raises an AI from "impressive prototype" to "shippable small commercial
title" reproducibly. Beating a 200-person AAA studio on scope, art volume and content density is
not a matter of better prompts — it is a matter of budget, and no repo changes that. What it can
do is make every hour of agent time converge toward a shipping bar instead of a demo.

---

## Install

1. Use this integrated directory inside the AS repository.
2. Give the agent `game-studio-foreman/AGENTS.md` for production process and the repository-root `AGENTS.md` for source, license and optimization rules.
3. Register the MCP servers in `game-studio-foreman/mcp/servers.json` for the engine and DCC you picked.
4. For Godot open-world projects, the reference modules live in `runtime-kits/godot-open-world/`; they are parser-tested but still require project-level integration and target-hardware profiling. Start with a playbook, not with code. Use `/as-build-game` to coordinate the full implementation and verification loop.

```bash
# One repository now contains both the resource manifests and studio workflows.
git clone https://github.com/Daniel-debug-boop/AS.git
cd AS
```

---

## The loop

```
G0 SCOPE      one sentence, one engine, one vertical slice, three reference images
G1 ROUTE      manifest ids chosen; every asset, sound and system has a source
G2 BLOCKOUT   real data, real scale, untextured but correct — no inventing geometry
G3 SYSTEMS    physics, movement, interaction, save/load from libraries, not hand-rolled
G3b INTERIORS rooms as cells, doors as portals, per-room and aggregate budget — ≤ 24 rooms per slice
G4 DRESS      materials, LODs, decals, signage, props, audio, UI
G5 OPTIMIZE   gate + budgets + profiler evidence
G6 SHIP       build, playtest evidence, credits, licences, known-issues list
```

Every gate has an exit checklist in `AGENTS.md`. A gate that is not satisfied stops the next one.
G2 with hand-modelled buildings fails as surely as G5 with a 4M-triangle chunk.

---

## Skills

| Skill | Use when |
|---|---|
| `world-builder` | Laying out terrain, districts, streets, streaming chunks |
| `asset-router` | Choosing and fetching sources for any asset request |
| `interior-designer` | Enterable buildings: room cells, working doors, portal culling, per-room budget |
| `art-director` | Materials, palette, lighting, density, decals, UI consistency |
| `gameplay-integrator` | Physics, vehicles, characters, interaction, save systems |
| `performance-surgeon` | Draw calls, triangles, VRAM, streaming, stutter |
| `production-orchestrator` | Coordinates bounded implementation, QA, profiling and release evidence |

Load the one that matches the task; they cross-reference rather than duplicate.
