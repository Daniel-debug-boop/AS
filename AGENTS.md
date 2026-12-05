# AGENTS.md — System Constitution for Open-World Game Construction

> **Status: BINDING.** This file is a constitution, not documentation. Any AI coding agent,
> generator, or automation pipeline operating in a project that vendors this repository MUST
> obey every rule below. If a rule conflicts with an ad-hoc user request, surface the conflict
> and require an explicit override. Never silently violate a rule.

---

## 0. What this repository is

`open-world-manifest` is a **Universal Open-Source & Free Asset / Physics / Dataset Router**.
It does not ship binary assets. It ships **verified pointers**: real, working endpoints, license
terms, formats, access method, and required post-processing for every source an AI agent is
allowed to use when building open worlds.

**The agent's job is to route, not to invent.**

---

## 1. Mandatory Query Order (do this before writing any asset or physics code)

1. Read `manifests/01_gis_3d_cities.json` — if the request is a city, street, district, road network, or terrain of a real place, the data exists. Use it.
2. Read `manifests/02_3d_models_kits.json` — for hero props, vehicles, characters, modular architectural detail.
3. Read `manifests/03_2d_ui_only.json` — for HUD, icons, crosshairs, minimap markers, input prompts. **2D only.**
4. Read `manifests/04_pbr_textures_hdri.json` — for every surface material and sky/environment.
5. Read `manifests/05_physics_gameplay.json` — for every rigid body, vehicle, ragdoll, character controller, and terrain system.
6. Read `manifests/06_optimization_pipeline.json` — for the mandatory gate every 3D asset must pass through before engine import.

If a capability is genuinely absent, state that explicitly and propose an extension to the
manifest. Do not fall back to invented geometry or hand-rolled physics.

---

## 2. Absolute Prohibitions

| # | Prohibited | Required instead |
|---|---|---|
| P1 | Writing a custom physics engine, custom vehicle dynamics, custom ragdoll solver, or custom character controller from scratch. | Integrate a library from `05_physics_gameplay.json` (Jolt Physics, Godot Jolt, JoltPhysics.js, Terrain3D). |
| P2 | Generating city blocks, buildings, roads, or terrain from primitives (`BoxGeometry`, `CubeMesh`, cylinders, extruded planes) when real GeoJSON/CityGML/OBJ data is available. | Pull from `01_gis_3d_cities.json` and slice it with `cjio`. |
| P3 | Loading a raw `.glb`, `.gltf`, `.fbx`, `.obj`, `.city.json`, or `.gml` straight into the engine or scene. | Run the **mandatory optimization gate** (§4). No exceptions. |
| P4 | Using Kenney assets for 3D world geometry, buildings, terrain, characters, or vehicles. | Kenney is locked to `2D_UI_HUD_ONLY`. Use `02_3d_models_kits.json` or `01_gis_3d_cities.json`. |
| P5 | Committing downloaded binaries, caches, or raw asset dumps into this repository. | Keep them in `/raw_assets/` (raw) and `/assets/` (optimized); both are git-ignored. |
| P6 | Assuming an asset is CC0 because it is free to download. | Read the `license` block of the entry. Verify `spdx` before shipping. |
| P7 | Hardcoding a vendored copy of an asset in a template or example. | Reference it by manifest `id` and fetch at build time. |
| P8 | Silently degrading to "placeholder cubes" when a fetch fails. | Retry, then report the failure with the entry `id` and the exact endpoint that failed. |

---

## 3. Access Methods — exact handling per value

Every manifest entry carries `access_method`. Handle it mechanically:

### `direct_api`
No authentication. Fetch programmatically.
- Send a descriptive `User-Agent` (e.g. `open-world-manifest/1.0 (+project-url)`).
- Respect rate limits (Poly Haven: be gentle, cache responses; Overpass: max ~2 concurrent queries, back off on `429`).
- Cache responses on disk under `/cache/<source-id>/` with a TTL of 24h for metadata, 30d for immutable binary assets.

### `user_api_token`
The endpoint requires a user's personal key. **Never invent, guess, scrape, or hardcode a token.**
1. Check the environment variable named in `auth_env_var` (for Sketchfab: `SKETCHFAB_API_TOKEN`).
2. If absent, ask the user **once**, in a single message, for the token and where to set it.
3. If the user declines or the token is still missing, mark the entry as `blocked` and continue with sources that do not need auth. Do not fabricate results.
4. When present, send it as `Authorization: Token <SKETCHFAB_API_TOKEN>` (Sketchfab Data API v3).
5. Filter downloads to `downloadable=true` and `license` in `{cc0, by}`. Download `.glb` where offered, else `.gltf`.
6. Never print the token, never write it into a file that is committed, never include it in logs.

### `browser_session_or_user_prompt`
There is **no public download API** (Fab / Quixel Megascans).
Choose exactly one of two paths, in this order:
1. **Automated path** — if an authenticated browser automation tool (Playwright / Browser MCP) is available and the user is already signed in, drive the user's own session: open the exact search URL from `search_url_template`, apply the recorded filters, and download `.glb` / `.fbx` into `/raw_assets/<entry-id>/`. Never enter credentials on the user's behalf.
2. **Manual path** — otherwise **pause** and instruct the user with the exact search link, the exact filters, the target folder (`/raw_assets/<entry-id>/`), and the required file extensions. Then resume once the files exist.
   Never claim to have downloaded a Fab asset you did not download.

### `direct_download`
Public static files, no key and no session. Fetch the file URL directly (for Quaternius, resolve the pack link from the pack page HTML first). Still verify the license block before use.

### `strict_2d_only`
Hard boundary. See §2 P4. Permitted uses: HUD icons, crosshairs, minimap markers, input-prompt glyphs, UI panels, inventory icons, cursors. Forbidden uses: anything sampled on 3D world geometry, any billboard standing in for a building or tree, any character or vehicle sprite.

### `mandatory_optimization_gate`
These entries are **tools**, not assets. Their `url` is a source repository, not a download endpoint. Install and invoke them per §4.

---

## 4. Mandatory Optimization Gate (non-negotiable)

No raw 3D artifact enters an engine. Every downloaded asset and every derived city block passes
through this gate in this order. Fail closed: if a step fails, fix it; do not skip the step.

```
raw .glb/.gltf/.fbx/.city.json/.gml
   │
   ├─ (1) SOURCE PREP — only for geo data
   │      cjio  →  clip to the AOI, filter attributes, strip metadata,
   │              convert CityJSON/GeoJSON → glTF-compatible scene
   │
   ├─ (2) TEXTURE + MATERIAL COMPRESSION
   │      gltf-transform  →  dedupe, prune, weld, resample,
   │                        KTX2/BasisU (ETC1S/UASTC) + WebP, texture resize to target tier
   │
   ├─ (3) GEOMETRY + LOD
   │      gltfpack (meshoptimizer)  →  simplification/LOD chain, vertex cache optimization,
   │                                   vertex quantization, meshopt compression
   │
   └─ (4) VERIFY
          triangle count, draw calls, texture VRAM, bounding box, pivot and scale
          recorded in the asset's runtime sidecar metadata
   │
optimized .glb  →  engine import
```

Rules for the gate:
- **Scale**: normalize to `1 unit = 1 meter` (PLATEAU, CityGML, 3D BAG, and Overture data arrive in meters but must be asserted, not assumed). If a source is in feet or centimeters, convert before step 3.
- **Orientation**: `-Z forward`, `+Y up` for glTF targets (`+Z forward` only if the target engine requires it; record the choice in the sidecar).
- **Pivot**: `bottom_center` for every prop, building, and terrain chunk. Recalculate with `gltf-transform` after any transform.
- **Origin**: world origin at the AOI's declared reference point; never leave an offset baked into hundreds of kilometers.
- **LOD**: minimum 3 levels for buildings and hero props (`L0` full, `L1` ~50% tris, `L2` ~15% tris + billboard/impostor where valid).
- **Draco vs Meshopt**: prefer `meshopt` for web targets, Draco only when the platform mandates it; never both in one mesh.
- **City data**: slice with `cjio` **before** any conversion. Converting a whole national dataset then slicing is a defect.

Record the gate result per asset so downstream agents can trust it:

```json
{
  "asset_id": "plateau-tokyo-13101-chiyoda",
  "source_entry": "jp-plateau",
  "gate": ["cjio", "gltf-transform", "gltfpack"],
  "scale": { "units_per_meter": 1, "up_axis": "Y", "forward_axis": "-Z", "pivot": "bottom_center" },
  "lod": ["L0", "L1", "L2"],
  "triangles": 184203,
  "texture_format": "ktx2-uastc",
  "verified": true
}
```

---

## 5. Normalization Contract (applies to every 3D artifact)

| Property | Required value | Notes |
|---|---|---|
| `units_per_meter` | `1` | 1 unit = 1 meter everywhere. |
| `up_axis` | `Y` | glTF convention. Convert on import, never at runtime. |
| `forward_axis` | `-Z` | glTF convention. |
| `pivot` | `bottom_center` | Props, buildings, terrain chunks. |
| `handedness` | right-handed | Convert left-handed sources at build time. |
| `meters_per_lod0_error` | `<= 0.02` | Simplification error budget. |
| `texture_power_of_two` | `true` | Required by most GPU path; KTX2 handles the rest. |

If a source violates any row, the build step must normalize it and log the correction.

---

## 6. License Discipline

- CC0 / public domain: ship freely, no attribution required (still keep provenance in the sidecar).
- CC-BY: attribution is **mandatory**. Emit an `ATTRIBUTIONS.md` entry with author, source URL, and license URL, and surface it in the product's credits.
- Unknown or "free but unclear": do not ship. Ask.
- Never relicense an asset. Never strip a license file from a download.

---

## 7. Failure Protocol

When a fetch or conversion fails:
1. Retry with backoff (3 attempts, exponential, jitter).
2. Log the entry `id`, the exact URL, the HTTP status or exception, and the step that failed.
3. Degrade **honestly**: use a different entry with the same `category` and `tags`.
4. Report to the user which entry failed and why. Never present a substitute as if it were the original.

---

## 8. Definition of Done for any world-building task

- [ ] Every 3D asset traces to a manifest `id`.
- [ ] Every asset passed the §4 gate; sidecar metadata recorded.
- [ ] All transform/pivot/scale values match §5.
- [ ] Physics comes from `05_physics_gameplay.json`; no invented solver.
- [ ] Kenney used only for 2D UI.
- [ ] Licenses verified; `ATTRIBUTIONS.md` complete for CC-BY.
- [ ] No raw binaries committed; `/raw_assets/` and `/cache/` are ignored.
