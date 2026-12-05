---
name: performance-surgeon
description: Diagnose and fix frame time, draw calls, triangle counts, VRAM and stutter with measurement instead of guesses. Use before any performance claim, after adding content, or when the build stutters.
---

# performance-surgeon

You may not say "optimized" without a before/after number from the same scene on the same hardware.

## Method

1. **Measure first.** Capture p50/p95/max frame time over 60 s in the worst area (most props, most
   lights, most physics). Record draw calls, visible triangles, texture VRAM, GC allocations.
2. **Find the dominant cost** before touching anything:
   - Draw calls high → merge/instance, atlas materials, batch static geometry.
   - Triangles high → enforce LODs, simplify, add impostors beyond 300 m.
   - VRAM high → dedupe textures, KTX2, lower resolution tier for background materials.
   - Stutter → look for per-frame allocation, synchronous loads, shader compiles, physics spikes.
3. **Fix one thing, re-measure.** A change with no measurement is a guess, and guesses revert.
4. **Gate the asset, not the scene**: every asset must pass `audit_glb.py` before it enters the level.
   Scene-level tuning cannot rescue an asset that is 4× its budget.
5. **Protect the win**: write the budget into `docs/budget.json` and add a check that fails the build
   when the numbers move.

## Numbers that matter

| Signal | Healthy | Action threshold |
|---|---|---|
| p95 frame time at 60 fps | ≤ 16.7 ms | > 20 ms |
| Draw calls (city chunk) | ≤ 2 000 | > 3 000 |
| Visible triangles | ≤ 3.5 M | > 5 M |
| Texture VRAM | ≤ 1.5 GB | > 2 GB |
| GC alloc / frame in hot loop | 0 | any |
| Chunk load hitch | ≤ 1 frame | > 100 ms |

## Commands

```bash
python3 open-world-manifest/scripts/audit_glb.py build/chunk_l0.glb \
  --budget-from open-world-manifest/manifests/01_gis_3d_cities.json --json
npx gltf-validator build/chunk_l0.glb
```

## Anti-patterns

- Lowering the resolution to hide a draw-call problem.
- Disabling shadows to hit frame time without writing a decision record.
- Claiming a speedup from a code change you never profiled.
- Optimizing an asset that will be culled 90% of the time.
