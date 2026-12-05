# GIS and 3D Asset Ingestion Contract

Upstream GIS and 3D data are inputs, not engine-ready assets. Preserve provenance and repair the derived copy; never overwrite raw source data.

## Provenance sidecar

Every converted chunk/asset must record source manifest and entry IDs, source URL, dataset release/date, exact query or AOI bounds, source CRS, target projected CRS, vertical datum, units, axis mapping, origin-rebase offset, tool versions and exact transform commands, license/attribution, repairs and validation results. Unknown CRS, units or license blocks release.

## Coordinate and scale pipeline

1. Read horizontal CRS, axis order, units and vertical datum from source metadata. Do not infer these from appearance.
2. Reproject lon/lat to a suitable local projected CRS in metres before calculating dimensions, road widths, physics, chunk bounds or navmesh.
3. Convert vertical units/datum deliberately. Mark elevations approximate when no trustworthy datum exists.
4. Rebase coordinates near the AOI origin to reduce floating-point error; preserve stable source feature IDs and record the removed offset.
5. Convert axis conventions exactly once at the pipeline boundary. glTF is right-handed, +Y up. Do not apply the same rotation/scale in GIS, Blender and runtime.
6. Verify five known dimensions: lane width, door height, floor height, building footprint and landmark distance.

## Geometry repair in Blender/GIS tools

- Preserve raw input; repair only derived copies.
- Detect duplicate vertices, degenerate/zero-area faces, non-manifold edges, self-intersections, inverted normals and unapplied transforms.
- Recalculate normals consistently and inspect backface visibility.
- Keep render and collision meshes separate; simplify collision geometry deliberately.
- Generate LODs from the same source and inspect silhouettes at intended distances.
- Split deterministically; neighboring chunks must share CRS, origin and grid rules, with no duplicated faces or gaps.
- Keep source IDs attached through conversion so each repair can be traced.

## UV and material validation

- Every textured material must reference a UV set that exists on its primitive. Check UV coordinates for NaN/Inf, zero-area islands and severe stretch.
- Use a separate lightmap UV set when required; do not overwrite source UVs.
- Record texture dimensions, format, color space, mipmap policy and compression target.
- Estimate decoded/mipmapped memory separately from compressed file size.
- Verify tangent basis and normal-map color space in the target engine.
- If UVs are absent, unwrap in Blender or deliberately use a supported triplanar material. Never count an image reference alone as proof of valid texturing.

## Navigation and collision

- Remove tiny disconnected walkable islands and invalid slopes from navmesh input.
- Bake room/cell navigation independently where streaming requires it.
- Add explicit door/off-mesh links between cells and test both directions.
- Test spawn → street → every room → return. Keep navigation geometry independent of high-detail render meshes.

## Required evidence before import

| Check | Evidence |
|---|---|
| CRS/units/datum | Sidecar with exact transform |
| Origin/axis | Sidecar plus scene inspection |
| Geometry | Blender cleanup report |
| Scale | Five measured dimensions |
| UVs | UV inspection + missing-UV audit |
| Materials | No missing images; correct color/normal settings |
| LODs | Distance screenshots + per-LOD static audit |
| Collision | In-engine collision inspection |
| Navigation | Street-to-room path report |
| License | Manifest ID, exact license and attribution |

## Repair decision tree

- Wrong scale/CRS: return to source conversion; never compensate with arbitrary runtime scale.
- Wrong axis: fix once at export boundary and document it.
- Missing UV: unwrap or intentionally use triplanar mapping.
- Broken normals/non-manifold: repair and inspect in Blender.
- Missing textures: re-fetch from a licensed source or route a replacement; never silently use engine defaults.
- Bad GIS geometry: isolate feature ID, preserve raw data, repair derived copy and record it.
- Chunk seam: regenerate both neighbors using the same transform/grid and rerun seam inspection.

Validate every sidecar with `python scripts/validate_asset_sidecar.py path/to/asset.sidecar.json`. The validator checks the sidecar schema and confirms that the recorded manifest/entry pair exists in the AS manifests. An asset advances only when provenance, cleanup, static checks and target-engine inspection agree.
