# open-world-manifest

A **Universal Open-Source & Free Asset / Physics / Dataset Router** for AI game-building agents.

Agents waste enormous effort inventing physics solvers, extruding grey boxes into "cities", and
guessing at asset URLs. This repository replaces that guesswork with a small, machine-readable
index of verified, free, working sources — plus the rules that keep their output usable in an
engine.

It ships **pointers, not binaries**.

---

## What is in here

```
open-world-manifest/
├── AGENTS.md                        # Binding constitution for any AI agent using this repo
├── README.md
├── schema/
│   └── manifest.schema.json         # JSON Schema (draft 2020-12) for every manifest entry
├── manifests/
│   ├── 01_gis_3d_cities.json        # PLATEAU, German CityGML, 3D BAG, Overture, OSM Overpass
│   ├── 02_3d_models_kits.json       # Sketchfab (token), Fab/Megascans (session), Quaternius
│   ├── 03_2d_ui_only.json           # Kenney — 2D UI/HUD only, hard boundary
│   ├── 04_pbr_textures_hdri.json    # Poly Haven, ambientCG
│   ├── 05_physics_gameplay.json     # Jolt, Godot Jolt, JoltPhysics.js, Terrain3D
│   └── 06_optimization_pipeline.json# gltfpack/meshoptimizer, glTF-Transform, cjio
└── scripts/
    └── validate_manifests.py        # jsonschema validation + cross-manifest invariants
```

| Manifest | Use it when you need | Access |
|---|---|---|
| `01_gis_3d_cities` | A real city: buildings, roofs, roads, street props | Open, no auth |
| `02_3d_models_kits` | Hero vehicles, props, characters, modular detail | Token / browser session / direct |
| `03_2d_ui_only` | Crosshairs, HUD icons, minimap markers | Direct — **2D only** |
| `04_pbr_textures_hdri` | Surfaces and sky lighting | Open, no auth |
| `05_physics_gameplay` | Rigid bodies, vehicles, ragdolls, terrain | Open source |
| `06_optimization_pipeline` | Making any of the above shippable | Open source |

---

## Quickstart

Validate the manifests (requires Python 3.9+):

```bash
pip install jsonschema
python3 scripts/validate_manifests.py
```

Expected output:

```
  01_gis_3d_cities.json            entries= 5  manifest_id=01_gis_3d_cities  version=1.0.0
  ...
  files checked: 6   unique entry ids: 18

OK: all manifests are valid, unique, and internally consistent.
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
```

---

## Access methods at a glance

| `access_method` | Meaning | Agent behaviour |
|---|---|---|
| `direct_api` | No auth; documented endpoint | Fetch programmatically, cache, respect rate limits |
| `user_api_token` | Needs the user's key (`SKETCHFAB_API_TOKEN`) | Check env; ask the user once; never hardcode |
| `browser_session_or_user_prompt` | No public API (Fab) | Authenticated browser automation, or pause and hand the user a link |
| `direct_download` | Public static files (Quaternius, Kenney) | Fetch the file directly |
| `strict_2d_only` | Hard boundary (`2D_UI_HUD_ONLY`) | UI layer only; never world geometry |
| `mandatory_optimization_gate` | Tool, not an asset | Run it on everything else |

Full handling rules, failure protocol and prohibitions live in [`AGENTS.md`](AGENTS.md).

---

## The one rule that matters most

```
raw .glb / .fbx / CityGML
        │
        ├── cjio            slice geo data to the AOI, single LoD, strip attributes
        ├── gltf-transform  dedupe + prune + weld, KTX2/WebP texture compression
        └── gltfpack        LOD chain, vertex cache, quantization, meshopt compression
        │
   optimized .glb ──► engine
```

Raw files are **never** loaded directly. Normalize to `1 unit = 1 meter`, `-Z forward`, `+Y up`,
`bottom_center` pivot, right-handed — before step 3, not at runtime.

---

## Entry anatomy

```json
{
  "id": "jp-plateau",
  "name": "Japan Project PLATEAU",
  "category": "gis_city_data",
  "access_method": "direct_api",
  "url": "https://www.mlit.go.jp/plateau/",
  "api_docs_url": "https://github.com/Project-PLATEAU",
  "formats": ["citygml", "cityjson", "glb"],
  "license": { "spdx": "CC-BY-4.0", "attribution_required": true, "...": "..." },
  "tags": ["japan", "plateau", "lod2", "buildings"],
  "agent_instructions": "Pick the municipality code, slice with cjio, then ...",
  "requires_optimization_gate": true,
  "optimization_steps": [{ "tool": "cjio", "entry": "cjio", "command": "..." }]
}
```

`agent_instructions` is deliberately imperative and specific — it is the field an agent actually
reads before acting. `optimization_steps[].entry` always resolves to a tool `id` in
`06_optimization_pipeline.json`; the validator enforces that.

---

## Licensing

Every entry declares an SPDX licence plus `attribution_required`. Most sources here are CC0;
PLATEAU, 3D BAG, OSM and much of the German data are attribution-required or share-alike. Read
the `license` block before shipping, and emit `ATTRIBUTIONS.md` for anything CC-BY or ODbL.

---

## Adding a source

1. Add one object to the right manifest. All ten required fields must be present.
2. Use a globally unique kebab-case `id`.
3. `https://` only. No `http://`, no dead links, no "TODO".
4. Run `python3 scripts/validate_manifests.py` — it must exit 0.
5. If the source is 3D, set `requires_optimization_gate: true` and list its gate steps.
