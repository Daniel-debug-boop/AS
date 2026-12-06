# AS — Open-World Game Development Toolkit

A **Universal Free Asset / Physics / Dataset Router** for AI game-building agents.

Agents waste enormous effort inventing physics solvers, extruding grey boxes into "cities", and
guessing at asset URLs. This repository replaces that guesswork with a small, machine-readable
index of verified free sources, the contracts that keep their output usable in an engine, and the
scripts that enforce both.

It ships **pointers, not binaries**. The rules that bind an agent live in [`AGENTS.md`](AGENTS.md) —
read that first.

## Repository license

No repository-level `LICENSE` file has been selected yet. Until the owner chooses and adds one,
the AS source code should be treated as all-rights-reserved; this is separate from the individual
licenses recorded for assets, tools, datasets, and linked resources in the manifests.

## OpenCode integration

AS includes a native OpenCode skill, `/as-plan-slice` and `/as-audit` commands, and a project MCP configuration.
Open this repository as your OpenCode workspace; the skills and commands are discovered from
`.opencode/`. Use `/as-plan-slice` to scope a milestone and `/as-build-game` to orchestrate implementation, QA and profiling. The included config enables the optional 3DAssets.dev remote MCP. Disable it in
`opencode.json` if you do not need asset search.

For an existing game project, copy `.opencode/skills/as-game-production/` and
`.opencode/commands/as-audit.md` and `.opencode/commands/as-build-game.md` into that project's `.opencode/` directory, then add the
AS repository's root `AGENTS.md` to your project instructions. Merge the `mcp` object from
`opencode.json` into your existing OpenCode config rather than replacing your config.

```bash
git clone https://github.com/Daniel-debug-boop/AS.git
cd AS
opencode
```

On Windows PowerShell, run `.\check.ps1 all`; on macOS/Linux/Git Bash, run `./check.sh all`. Both runners use the pinned `requirements-dev.txt` inside a project-local virtual environment.

Inside OpenCode, run `/as-plan-slice` to define and validate the first milestone before implementation, then `/as-audit` to execute the repository validation workflow. Check MCP status
with `opencode mcp list`. Only enable editor MCPs for the engine actually used; see
`game-studio-foreman/mcp/servers.json` for the catalogue and loopback/security notes.

---

## Layout

```
AS/
├── AGENTS.md                        # Binding constitution: prohibitions, gate, AAA quality bar
├── specs/interior_streaming.md      # Doors, room cells, portal culling, per-room budget
├── specs/gis_asset_ingestion.md     # CRS, scale, geometry, UV and material repair
├── specs/engine_profiling.md        # Runtime profile evidence contract
├── addons/as_profiler/as_profiler.gd # Godot 4.4+ runtime capture helper
├── templates/project-brief.example.json
├── schemas/project-brief.schema.json
├── schemas/asset-provenance.schema.json
├── templates/asset-provenance.example.json
├── schema/manifest.schema.json      # JSON Schema (draft 2020-12), incl. production + per-room budgets
├── manifests/
│   ├── 01_gis_3d_cities.json        # PLATEAU, German CityGML, 3D BAG, Overture, OSM Overpass
│   ├── 02_3d_models_kits.json       # Sketchfab (token), Fab/Megascans (session), Quaternius
│   ├── 12_interiors_furniture.json  # IFC/floorplan/parametric shells, CC0+CC BY furniture, navmesh
│   ├── 03_2d_ui_only.json           # Kenney — 2D UI/HUD only, hard boundary
│   ├── 04_pbr_textures_hdri.json    # Poly Haven, ambientCG
│   ├── 05_physics_gameplay.json     # Jolt, Godot Jolt, JoltPhysics.js, Terrain3D
│   ├── 06_optimization_pipeline.json# cjio, glTF-Transform, gltfpack
│   ├── 07_engines_runtimes.json     # Godot, Bevy, three.js, Babylon.js, PlayCanvas, raylib, O3DE
│   ├── 08_audio_sfx_music.json      # Freesound (token), OpenGameArt, jsfxr, Audacity, LMMS, Ardour
│   ├── 09_art_authoring_tools.json  # Blender, Material Maker, ArmorPaint, Krita, Pixelorama, glTF-Validator
│   ├── 10_procedural_and_level_tools.json # GDAL, PDAL, OSRM, FastNoiseLite, BlenderGIS, Tiled, LDtk
│   ├── 11_mcp_servers.json          # Blender/Godot/Unity/Unreal/Playwright + asset search/license MCPs
│   ├── 13_agent_skills.json         # reusable Godot/Blender/multi-engine agent skills
│   └── 14_free_resource_catalogs.json # asset discovery + geospatial MCP directories
├── check.sh                         # POSIX / Git Bash validation runner
├── check.ps1                        # native Windows PowerShell validation runner
├── Makefile                         # make check | manifests | links | attributions | room | cluster
├── game-studio-foreman/              # production gates, genre playbooks, loadable agent skills and MCP bindings
│   ├── runtime-kits/godot-open-world/ # chunk streaming, NPC, mission, interaction, save, vehicle and health modules
│   ├── runtime-kits/engine-adapters.md # Unreal and Unity integration contracts
│   ├── AGENTS.md
│   ├── mcp/servers.json
│   ├── skills/
│   └── playbooks/
└── scripts/
    ├── create_game_starter.py      # generate a playable Godot 4 systems graybox starter
    ├── validate_manifests.py        # schema + cross-manifest invariants + budget presence
    ├── check_links.py               # resolves every URL in the manifests
    ├── audit_glb.py                 # asset budget, and --room for a single interior cell
    ├── audit_cluster.py             # aggregate frame: street + visible rooms, incl. lights
    ├── validate_project_brief.py    # G0 scope/hardware/dataset readiness
    ├── validate_asset_sidecar.py    # provenance + manifest-route validation
    ├── validate_engine_profile.py   # runtime evidence vs target budget
    └── attributions.py              # ATTRIBUTIONS.md from sidecars; --check fails a missing credit
```

| Manifest | Use it when you need | Access |
|---|---|---|
| `01_gis_3d_cities` | A real city: buildings, roofs, roads, street props | Open, no auth |
| `02_3d_models_kits` | Hero vehicles, props, characters, modular detail | Token / browser session / direct |
| `12_interiors_furniture` | Rooms, doors, furniture, shells, interior navmesh | Open + CC BY (mandatory attribution) |
| `03_2d_ui_only` | Crosshairs, HUD icons, minimap markers | Direct — **2D only** |
| `04_pbr_textures_hdri` | Surfaces and sky lighting | Open, no auth |
| `05_physics_gameplay` | Rigid bodies, vehicles, ragdolls, terrain | Open source |
| `06_optimization_pipeline` | Making any of the above shippable | Open source |
| `07_engines_runtimes` | Choosing what you ship on | Open source |
| `08_audio_sfx_music` | SFX, ambience, music | Open + token (Freesound) |
| `09_art_authoring_tools` | Repairing, baking, painting, atlasing, validating | Open source |
| `10_procedural_and_level_tools` | Terrain math, geodata, routing, tile levels | Open source |
| `11_mcp_servers` | Letting an agent drive the engine, DCC, asset search and license checks | Local open-source + optional hosted |
| `13_agent_skills` | Reusable task skills for game design, Godot, Blender and CC0 asset discovery | Open source; inspect each skill license |
| `14_free_resource_catalogs` | Discovering additional free assets and geospatial MCP servers | Mixed; check every linked source |

---

## Start with a real vertical slice

Do not ask an agent to generate a whole AAA city in one prompt. AS now defines a repeatable first milestone: one real 100 × 100 m block, 3–8 exterior shells, one enterable building with 2–4 rooms, portal culling, street-to-room navigation and one 3–5 minute gameplay loop. The project brief forces the engine, dataset/AOI, CRS, target hardware, renderer, frame budget and non-goals to be explicit before code is generated.

- [Open-world vertical-slice playbook](game-studio-foreman/playbooks/open-world-city.md)
- OpenCode command: `/as-plan-slice` (scope first, build second)
- [Project brief template](templates/project-brief.example.json) and [schema](schemas/project-brief.schema.json)
- [GIS/3D ingestion and repair contract](specs/gis_asset_ingestion.md)
- [Runtime profiling contract](specs/engine_profiling.md)
- [Godot Open-World Runtime Kit](game-studio-foreman/runtime-kits/godot-open-world/README.md)
- [Godot Visual Quality Kit](game-studio-foreman/runtime-kits/godot-open-world/docs/VISUAL-QUALITY.md)

Run `python scripts/validate_project_brief.py docs/project-brief.json` at G0. A sample brief is a template, not confirmation of your location or hardware.

## Production operating layer

The `game-studio-foreman/` directory contains the production process that complements the source manifests: G0–G6 gates, critic review protocol, reusable skills for world building, asset routing, interiors, art, gameplay and performance, plus genre playbooks and editor MCP bindings.

Start here: [Game Studio Foreman guide](game-studio-foreman/README.md) · [Studio rules](game-studio-foreman/AGENTS.md) · [MCP bindings](game-studio-foreman/mcp/servers.json) · [Playbooks](game-studio-foreman/playbooks/) · [Skills](game-studio-foreman/skills/).

## Generate a playable systems starter

For a new Godot 4.4+ project, generate an original third-person graybox with movement, mouse-look, sprint, jump, pickup objective, pause, JSON save/load, a natural-day color grade and reusable visual shader templates:

```bash
python scripts/create_game_starter.py --name "My Game" --output ../MyGame
```

Open the generated project in Godot and run it. The starter applies a lightweight color grade by default and copies the optional shader templates into the project. Bind licensed PBR textures before assigning those materials. This is a systems scaffold, not finished art; it is not marked runtime-tested until you open and test it in the engine.

Use `/as-build-game` in OpenCode to orchestrate the full vertical-slice workflow.

## Quickstart

```bash
./check.sh            # interactive menu (POSIX / Git Bash)
./check.sh all        # every check, in order
# Windows PowerShell: .\\check.ps1 all
make check            # same thing from a Makefile
```

Both runners create a project-local `.venv` and install the pinned dependencies from
`requirements-dev.txt`; they never install packages into the system Python. Individually:

```bash
python3 scripts/validate_manifests.py
python3 scripts/check_links.py
python3 scripts/attributions.py --sidecars assets --check
```

Expected:

```
  01_gis_3d_cities.json            entries= 5  manifest_id=01_gis_3d_cities  version=1.1.0
  ...
  files checked: 14   unique entry ids: 82

OK: all manifests are valid, unique, and internally consistent.
OK: no dead URLs.
```

Inspect one source:

```bash
python3 - <<'PY'
import json, pathlib
m = json.loads(pathlib.Path("manifests/04_pbr_textures_hdri.json").read_text())
for e in m["entries"]:
    print(e["id"], e["access_method"], e["url"])
PY
```

Fetch a texture set from an open API:

```bash
curl -s 'https://api.polyhaven.com/files/asphalt_02' | head -c 400
curl -s 'https://ambientcg.com/api/v3/assets?type=material&limit=5&include=downloads' | head -c 400
```

---

## Agent skills and MCP integrations

`13_agent_skills.json` indexes reusable skills rather than forcing an agent to improvise every workflow. `15_engine_addons.json` routes engine-native plugins and frameworks after the engine is selected; it is not a command to install every plugin.
Start with the multi-engine router, then load only the focused Godot, Blender or game-design skill needed.
For 3D asset discovery, the 3DAssets.dev skill pairs with the CC0 source in manifest 02 and its MCP in manifest 11.

Install a skill with the documented Skills CLI, for example:

```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills
npx skills add setcodes/gamedev-skills
npx skills add EL4CTEO/blender-skills
npx skills add 3dassets-dev/3dassets
```

`11_mcp_servers.json` contains editor bridges and the hosted 3DAssets.dev MCP endpoint (`https://3dassets.dev/mcp`).
Connect only the server needed for the current task. Keep editor bridges bound to localhost where possible,
review permissions before enabling filesystem or scene-write tools, and save backups before destructive operations.

`14_free_resource_catalogs.json` adds meta-catalogues for discovering sources that do not yet have a dedicated
AS entry. A catalogue license applies to the index itself—not to every linked asset.

`15_engine_addons.json` adds engine-specific systems. Select by the active engine, verify its supported
engine version and renderer, install only the minimum compatible set, and run a tiny integration scene
before using it in a production slice. Plugin code, demo assets, textures and sample-project content can
carry different licenses; preserve each one independently.

---

## The gate, and the audit that enforces it

```
raw .glb / .fbx / CityGML
        │
        ├── cjio            slice to the AOI, one LoD, strip attributes
        ├── gltf-transform  dedupe + prune + weld, KTX2/WebP textures
        ├── gltfpack        LOD chain, vertex cache, quantization, meshopt
        └── audit_glb.py    triangles, draw calls, embedded texture payload, pivot, scale — exit 0 or it does not ship
        │
   optimized .glb ──► engine
```

```bash
python3 scripts/audit_glb.py build/aoi_l0.glb --budget-from manifests/01_gis_3d_cities.json

# a single interior room, against its own caps (120 draw calls, 250 k tris, 16 materials)
python3 scripts/audit_glb.py build/rooms/lobby_l0.glb --room \
  --budget-from manifests/12_interiors_furniture.json
```

`audit_glb.py` has no dependencies: it reads static GLB container metrics. It does not measure actual GPU VRAM, shader cost, physics cost or runtime frame time. Run the target engine profiler separately; static success is not a runtime pass. `--json` emits a report designed to be
attached to the asset sidecar.

---

## Interiors

Enterable buildings are specified, not improvised. [`specs/interior_streaming.md`](specs/interior_streaming.md)
defines the door contract (2.05–2.15 m clear, 90–110° swing, 200–400 ms, collider released past
60% open), the room-as-cell rule, portal culling, and the per-room budget that
`12_interiors_furniture.json` publishes in `defaults.interior_budget`:

| Per room | Cap |
|---|---|
| Draw calls | 120 |
| Triangles | 250 000 |
| Texture target | 256 MB (actual VRAM requires engine profiling) |
| Materials | 16 |
| Portals | 2 |
| Visible rooms at once | 4 |
| Furniture items / distinct | ≥ 8 / ≥ 5 |
| Lights | 4 |
| Room-load hitch | ≤ 1 frame |

**Aggregate frame** (`defaults.scene_budget`, enforced by `audit_cluster.py --street`): the street
chunk plus every room visible through open doors — 2 480 draw calls, 4.5 M triangles, 1 536 MB
texture target, 8 lights (2 casting shadows), 4 rooms. A room that passes its own audit can still blow the
frame; that is exactly what the cluster check exists for.

Shells come from `ifcopenshell`, `sweethome3d`, `freecad` or `openscad`; furniture from
`polyhaven-models`, `quaternius-furniture`, `poly-pizza` or `google-scanned-objects`; interior
navmesh with door links from `recastnavigation`. Never a grey box room.

---

## Entry anatomy

```json
{
  "id": "ambientcg-api",
  "name": "ambientCG API v3 (Materials)",
  "category": "pbr_texture_source",
  "access_method": "direct_api",
  "url": "https://ambientcg.com/api/v3/assets",
  "api_docs_url": "https://docs.ambientcg.com/api/v3/assets",
  "formats": ["png", "jpg", "webp", "zip", "exr"],
  "license": { "spdx": "CC0-1.0", "attribution_required": false, "url": "…", "name": "…" },
  "tags": ["cc0", "pbr", "materials"],
  "agent_instructions": "Query …?type=material&include=downloads …",
  "endpoints": ["…"],
  "requires_optimization_gate": true,
  "optimization_steps": [{ "tool": "gltf-transform", "entry": "gltf-transform", "command": "…" }]
}
```

`agent_instructions` is the field an agent actually reads before acting, so it is imperative and
specific. `optimization_steps[].entry` resolves to a tool id in `06_optimization_pipeline.json`;
the validator enforces that. 3D manifests also publish `defaults.budget`, which
`audit_glb.py` reads.

---

## Adding a source

1. Add one object to the right manifest with all ten required fields.
2. Use a globally unique kebab-case `id`; `https://` only.
3. Run `scripts/validate_manifests.py` and `scripts/check_links.py` — both must exit 0.
4. If the source is 3D, set `requires_optimization_gate: true` and list its gate steps.

---

## Licensing

Every entry declares an SPDX licence plus `attribution_required`. Most sources are CC0; PLATEAU,
3D BAG, OSM and much of the German data are attribution-required or share-alike. Emit
`ATTRIBUTIONS.md` for anything CC-BY or ODbL.

> **Memory measurement boundary:** the GLB auditors count embedded image payload bytes only. They do not calculate decoded texture allocation, mipmaps, external image files, GPU residency, or actual VRAM. Texture memory budgets are planning targets; verify real memory in the target engine/profiler before shipping.
