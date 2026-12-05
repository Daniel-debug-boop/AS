---
name: world-builder
description: Lay out terrain, districts, streets and streaming chunks for a game world from real data. Use when building or extending a playable space, placing buildings and props, or deciding how a world streams.
---

# world-builder

Build the place before you decorate it. The place comes from data; the decoration comes later.

## Method

1. **Pin the AOI.** Name the real location, its bounding box in WGS84, and the local metric CRS you
   will work in (UTM zone). Write both into `docs/world.md`. Everything downstream uses meters.
2. **Fetch the richest source that exists**, in this order:
   `jp-plateau` → `de-citygml-lod2-lod3` → `nl-3dbag` → `overture-maps` → `osm-overpass`.
   National CityGML/LoD2 beats footprints with heights; footprints beat invented geometry.
3. **Slice before converting.** `cjio subset --bbox … lod_filter … export --format glb aoi.glb`.
   A whole-city conversion is a defect, not a shortcut.
4. **Rebase the origin** to the AOI centroid after the slice. Never ship a 40 km offset in vertices.
5. **Decide the chunk grid.** Use the manifest `streaming_chunk_m` (500 m for city, 250 m for
   hero spaces). Cut the AOI on that grid so each chunk is independently streamable.
6. **Lay the street network** from the OSM graph (`osm-overpass`) or Overture transportation:
   centreline splines first, then widths from `lanes`, then sidewalks from `width`/`sidewalk`.
7. **Place buildings on the footprint polygons**, keeping their source id as an attribute so
   gameplay can map geometry back to address data.
8. **Block traversal before detail**: spawn, one landmark visible from spawn, one loop back.

## Rules that are checked

- Every building traces to a manifest `id` — no primitives (P2).
- Real dimensions: lane 3.2–3.5 m, sidewalk 1.5–4.0 m, curb 0.12–0.15 m, floor 3.0–3.6 m.
- Streaming chunk ≤ manifest budget; collision one LOD below render.
- 3 LODs per building before it counts as finished.

## Anti-patterns

- Extruding a GeoJSON footprint to a guessed height and calling it a building.
- One 4 km mesh instead of a chunk grid.
- Placing props with `Math.random()` and no recorded seed.
- Modelling a landmark by hand when the city dataset already contains it.

## Output

`docs/world.md` (AOI, CRS, sources, chunk grid, seed) plus the chunked, gated `.glb` set and a
spawn screenshot at eye height.
