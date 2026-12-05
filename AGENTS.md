# AGENTS.md — System Constitution for Open-World Game Construction

> **Status: BINDING.** This is a constitution, not documentation. Any AI agent, generator or
> pipeline working in a project that vendors this repository MUST obey every rule below.
> If a user request conflicts with a rule, surface the conflict and require an explicit override.
> Never silently violate a rule.
>
> The bar is a shipped AAA open world, not a demo. §6 defines that bar in numbers, and
> §9 defines how you prove you met it. "It runs" is not done.

---

## 0. What this repository is

`open-world-manifest` is the **routing layer** for open-world construction. It ships pointers,
not binaries: verified endpoints, licence terms, formats, access method, unit/orientation
contracts, production budgets, and the mandatory post-processing for every source an agent is
allowed to use.

**Your job is to route, then compose — never to invent.** Real cities come from real data,
physics comes from real solvers, materials come from real scans, and every artifact is measured
before it enters the engine.

---

## 1. Route before you build

Read the manifests in this order and take the first source that satisfies the request:

| Step | Manifest | Use it for |
|---|---|---|
| 1 | `01_gis_3d_cities.json` | Real place: city, district, street, road network, terrain |
| 2 | `02_3d_models_kits.json` | Hero props, vehicles, characters, modular architecture |
| 3 | `03_2d_ui_only.json` | HUD, icons, crosshairs, minimap, input prompts — **2D only** |
| 4 | `04_pbr_textures_hdri.json` | Every surface material, every sky/lighting probe |
| 5 | `05_physics_gameplay.json` | Rigid bodies, vehicles, ragdolls, characters, terrain systems |
| 6 | `06_optimization_pipeline.json` | The gate every 3D artifact must pass before import |

If a capability is genuinely absent, say so explicitly and propose a manifest extension.
Never fall back to invented geometry, invented physics, or a grey-box stand-in.

Before writing code, write down: target place or art direction, the manifest ids you will pull,
the budget you must hit, and the three reference images you are matching. No reference, no build.

---

## 2. Absolute prohibitions

| # | Prohibited | Required instead |
|---|---|---|
| P1 | Writing a custom physics engine, vehicle dynamics, ragdoll solver or character controller. | Integrate a library from `05_physics_gameplay.json`. |
| P2 | Generating city blocks, buildings, roads or terrain from primitives when real data exists. | Pull from `01_gis_3d_cities.json` and slice it with `cjio`. |
| P3 | Loading a raw `.glb`, `.gltf`, `.fbx`, `.obj`, `.city.json` or `.gml` into the engine. | Run the gate (§4). No exceptions. |
| P4 | Using Kenney assets for 3D world geometry, terrain, characters or vehicles. | Kenney is `2D_UI_HUD_ONLY`. Use 01/02 for world content. |
| P5 | Committing downloaded binaries, caches or raw asset dumps. | Keep them in `/raw_assets/` (raw) and `/assets/` (optimized); both are git-ignored. |
| P6 | Assuming an asset is CC0 because it was free to download. | Read the entry's `license`. Verify `spdx` before shipping. |
| P7 | Hardcoding a vendored asset in a template or example. | Reference it by manifest `id` and fetch at build time. |
| P8 | Degrading silently to placeholder cubes when a fetch fails. | Retry (§8), then report the entry `id` and the failing endpoint. |
| P9 | Shipping any primitive with no base colour texture or factor. | `scripts/audit_glb.py` fails the asset (`no_untextured_primitives`). |
| P10 | Shipping engine default materials (Unity grey, Godot checker, three.js white). | Every surface binds a real PBR material from 04. |
| P11 | Shipping a single-LOD asset, or a building copied without variation. | 3 LODs minimum; vary rotation, scale, material tint and props per instance. |
| P12 | Inventing scale, or "fixing" it with a runtime multiplier. | Real dimensions (§6.3), normalized at build time. |

---

## 3. Access methods — exact handling

### `direct_api`
No authentication. Fetch programmatically.
- Send a descriptive `User-Agent` (`open-world-manifest/1.0 (+project-url)`).
- Respect limits: Poly Haven a few requests/second; Overpass at most 2 concurrent queries, back off on `429`.
- Overpass rejects a bare request (`406`): always send a `data=` query with a bbox and a timeout.
- Cache metadata for 24 h, immutable binaries for 30 d, under `/cache/<entry-id>/`.

### `user_api_token`
1. Read the env var named in `auth_env_var` (Sketchfab: `SKETCHFAB_API_TOKEN`).
2. If unset, ask the user **once**, in a single message, for the token and where to set it.
3. If still missing, mark the entry `blocked` and continue with unauthenticated sources.
4. Send it as `Authorization: Token <TOKEN>`. Filter to `downloadable=true` and licence `cc0`/`by`.
5. Never print the token, commit it, or write it to a log.

### `browser_session_or_user_prompt`
There is no public API (Fab / Megascans). Pick one path and state which:
1. **Automated** — an authenticated browser tool is available and the user is signed in: open
   `search_url_template`, apply the filters, download `.glb`/`.fbx` into `/raw_assets/<entry-id>/`.
   Never enter credentials on the user's behalf.
2. **Manual** — otherwise pause and hand the user the exact search URL, the filters, the target
   folder and the required extensions. Resume when the files exist.
   Never claim to have downloaded an asset you did not download.

### `direct_download`
Public static files. Resolve the pack page first, then the archive link. Verify the licence block anyway.

### `strict_2d_only`
Hard boundary (P4). Permitted: HUD, crosshairs, minimap markers, input glyphs, panels, icons,
cursors. Forbidden: anything sampled onto 3D geometry, any billboard standing in for a building
or tree, any character or vehicle sprite.

### `mandatory_optimization_gate`
These are tools, not assets. Their `url` is a source repository. Install and invoke them per §4.

---

## 4. Mandatory optimization gate

No raw 3D artifact enters an engine. Fail closed: if a step fails, fix it; do not skip it.

```
raw .glb/.gltf/.fbx/.city.json/.gml
   │
   ├─ (1) SOURCE PREP — geo data only
   │      cjio            subset --bbox ──► lod_filter ──► attribute_remove ──► export --format glb
   │
   ├─ (2) TEXTURE + MATERIAL          (before geometry, so simplification sees real weights)
   │      gltf-transform   dedupe ──► prune ──► weld ──► resample ──► KTX2/UASTC + WebP
   │
   ├─ (3) GEOMETRY + LOD
   │      gltfpack         simplify/LOD chain ──► vertex cache ──► quantization ──► meshopt
   │
   └─ (4) VERIFY
          scripts/audit_glb.py against the manifest budget — non-zero exit blocks import
   │
optimized .glb ──► engine
```

Rules:
- **Scale** normalize to `1 unit = 1 meter`; assert it, never assume it. Convert before step 3.
- **Orientation** `-Z forward`, `+Y up`, right-handed for glTF targets. Record any deviation.
- **Pivot** `bottom_center` for every prop, building and terrain chunk; recompute after transforms.
- **Origin** at the AOI reference point. Never bake a multi-kilometre offset into vertices.
- **LOD** at least 3 levels for buildings and hero props: `L0` full, `L1` ≈50% tris, `L2` ≈15% tris.
- **Compression** `meshopt` for web targets; Draco only when mandated; never both in one mesh.
- **City data** slice with `cjio` before conversion. Converting a national dataset then clipping is a defect.

Record the gate result as a sidecar next to each asset:

```json
{
  "asset_id": "plateau-tokyo-13101-chiyoda-l0",
  "source_entry": "jp-plateau",
  "gate": ["cjio", "gltf-transform", "gltfpack"],
  "scale": { "units_per_meter": 1, "up_axis": "Y", "forward_axis": "-Z", "pivot": "bottom_center" },
  "lod": ["L0", "L1", "L2"],
  "triangles": 184203,
  "draw_calls": 212,
  "texture_vram_mb": 384,
  "texture_format": "ktx2-uastc",
  "audit": "pass",
  "verified": true
}
```

---

## 5. Normalization contract (every 3D artifact)

| Property | Required value | Notes |
|---|---|---|
| `units_per_meter` | `1` | One unit is one meter everywhere. |
| `up_axis` | `Y` | glTF convention; convert at build time. |
| `forward_axis` | `-Z` | glTF convention. |
| `pivot` | `bottom_center` | Props, buildings, terrain chunks. |
| `handedness` | right-handed | Convert left-handed sources in the build. |
| `meters_per_lod0_error` | `<= 0.02` | Simplification error budget. |
| `texture_power_of_two` | `true` | Trim sizes after KTX2 compression. |

A source that violates a row must be normalized in the build step, and the correction logged.

---

## 6. The AAA quality bar (measurable, pass/fail)

An asset or a district that fails any row here is not finished. Numbers are defaults; a manifest's
`defaults.budget` overrides them, and the scripts in §9 enforce what can be measured mechanically.

### 6.1 Density — the difference between a demo and a city
- **Every 100 m of urban street:** ≥ 12 distinct street props, ≥ 3 distinct facade modules, ≥ 2 sign types, ≥ 1 ground-level shopfront or doorway rhythm.
- **Every district:** ≥ 12 building archetypes, ≥ 6 roof types, ≥ 8 material families, ≥ 3 lighting scenarios (day, overcast, night).
- **Every block:** ground plane never reads as a single tiled texture — at least two decal layers (grime, wear, leaf litter, tyre tracks) break it up.
- Repetition is allowed; unvaried repetition is not. Vary rotation, scale, tint and props per instance (P11).

### 6.2 Materials and texture
- Texel density **256–512 px/m** for background, **512–1024 px/m** for hero, and within **±10%** across a district.
- Every visible surface: albedo + normal + roughness, or a deliberate stylized flat material with a real palette.
- ≤ 4 materials per prop, ≤ 8 per city chunk. Textures are KTX2 (UASTC for hero, ETC1S for background) or WebP.
- No stretched textures (> 2× aspect distortion), no visible tiling seam at 2 m viewing distance, no 8k maps in a web target.

### 6.3 Real-world scale (enforce, do not eyeball)
| Element | Dimension |
|---|---|
| Eye height | 1.70–1.75 m |
| Door opening | 2.05–2.15 m |
| Floor-to-floor | 3.0–3.6 m (residential), 3.9–4.5 m (retail ground floor) |
| Traffic lane | 3.2–3.5 m |
| Sidewalk | 1.5–4.0 m |
| Curb height | 0.12–0.15 m |
| Vehicle | 1.8 m wide, 4.5 m long (sedan) |

### 6.4 Silhouette and LOD
- Every asset reads correctly as a silhouette at L2. If it is unrecognizable at 15% triangles, the base mesh is wrong.
- 3 LODs minimum, ≤ 50% / ≤ 15% triangle ratios, ≤ 2 cm geometric error at L0→L1, no visible pop at the switch distance.
- Roofs must read from above and facades from street level — this is why LoD2+ data is required for hero blocks.

### 6.5 Performance
- 60 fps target (§ manifest `budget`): draw calls, visible triangles, texture VRAM and per-asset material counts are hard limits.
- Streaming chunk ≤ 500 m with occlusion and frustum culling; collision LOD at least one level below the rendered LOD.
- No per-triangle colliders. No per-frame allocations in the physics or streaming loop. Fixed timestep 1/60 with an accumulator.

### 6.6 Systems
- Physics, vehicles, ragdolls, characters and terrain come from `05_physics_gameplay.json`. Gravity is `-9.81 m/s²` on `-Y`.
- Collision shapes are generated at build time, not at runtime from render meshes.
- Determinism: same seed, same world. No random placement without a recorded seed.

### 6.7 Proof of life
A street with correct geometry and no evidence of use reads as a tech demo. Every scene needs:
signage, street furniture, wear at contact points (door handles, curb edges, stair nosings), at least
one irregular element (parked car at an angle, bin out, cracked slab), and no perfectly clean surfaces.

---

## 7. License discipline

- **CC0 / public domain:** ship freely, no attribution. Keep provenance in the sidecar.
- **CC-BY / ODbL / dl-de/by:** attribution is mandatory. Emit an `ATTRIBUTIONS.md` row with author,
  source URL and licence URL, and surface it in the product's credits.
- **Unknown or "free but unclear":** do not ship. Ask.
- Never relicense an asset. Never strip a licence file from a download.

---

## 8. Failure protocol

1. Retry with backoff: 3 attempts, exponential, jitter.
2. Log the entry `id`, exact URL, HTTP status or exception, and the failing step.
3. Degrade honestly: substitute a different entry with the same `category` and overlapping `tags`.
4. Report which entry failed and why. Never present a substitute as the original.

---

## 9. Verification — the only accepted proof of done

Run these before claiming anything works. All three must exit `0`.

```bash
python3 scripts/validate_manifests.py                                   # schema + invariants + budgets
python3 scripts/check_links.py                                          # every endpoint resolves
python3 scripts/audit_glb.py build/aoi_l0.glb --budget-from manifests/01_gis_3d_cities.json
```

| Command | Proves |
|---|---|
| `validate_manifests.py` | Manifests are schema-valid, ids unique, tools resolve, 3D manifests publish a budget |
| `check_links.py` | No dead endpoint ships in the router |
| `audit_glb.py` | The artifact is inside budget: triangles, draw calls, VRAM, materials, pivot, scale, no untextured primitives |

Attach the `audit_glb.py --json` output to the asset sidecar. A failing audit means the asset does
not enter the build, whatever else looks good.

### Definition of done for any world-building task

- [ ] Every 3D asset traces to a manifest `id`, and its sidecar records the gate result.
- [ ] `audit_glb.py` exits 0 for every LOD of every asset.
- [ ] Transform, pivot and scale match §5; real-world dimensions match §6.3.
- [ ] Density (§6.1), material and texel rules (§6.2) and LOD rules (§6.4) are satisfied.
- [ ] Physics comes from `05_physics_gameplay.json`; no invented solver (P1).
- [ ] Kenney used only for 2D UI (P4).
- [ ] Licences verified; `ATTRIBUTIONS.md` complete for every attribution-required source.
- [ ] No raw binaries, caches or placeholder geometry committed (P5, P8, P9–P12).
- [ ] The scene was looked at, at eye height, and compared against the reference captured in §1.
