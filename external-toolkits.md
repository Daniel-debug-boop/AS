# External toolkits worth merging

Verified on 2026-12-05 via the GitHub API (licence, last push, archived flag). These are **not
vendored** into this repo — copy a workflow or a tool binding in, keep the licence and the
attribution, and never paste a whole pack in unreviewed.

| Repo | Licence | Last push | What to take | What to ignore |
|---|---|---|---|---|
| [`Donchitos/Claude-Code-Game-Studios`](https://github.com/Donchitos/Claude-Code-Game-Studios) | MIT | 2026-11-09 | Role split and coordination pattern (designer/programmer/QA) — compare with our G0–G6 gate order | Its agent count; more roles than gates dilutes the exit checks |
| [`htdt/godogen`](https://github.com/htdt/godogen) | MIT | 2026-11-21 | Godot export/build recipes and headless build commands | Engine-specific conventions that conflict with §5 normalization |
| [`arjun988/blender-skills`](https://github.com/arjun988/blender-skills) | MIT | 2026-11-06 | Blender operator sequences for blockout → retopo → bake → export | Anything that bypasses `06_optimization_pipeline.json` |
| [`aldegad/sprite-gen`](https://github.com/aldegad/sprite-gen) | Apache-2.0 | 2026-12-01 | Sprite sheet + atlas pipeline (state rows, alpha cleanup) for 2D slices | Nothing — this is orthogonal to 3D |
| [`instruktlabs/kiln`](https://github.com/instruktlabs/kiln) | MIT | 2026-12-01 | Procedural 3D asset build/revision via MCP — useful for parametric room shells | Its asset style; route real furniture instead |
| [`neka-nat/freecad-mcp`](https://github.com/neka-nat/freecad-mcp) | MIT | 2026-11-29 | Parametric room shells, wall/doorway booleans, STEP/IFC round-trip | — |
| [`RobertCoop/openscad-mcp`](https://github.com/RobertCoop/openscad-mcp) | MIT | 2026-09-10 | Scripted modular shells with door openings, export to STL/3MF/CSG | — |
| [`ahujasid/mcp-for-blender`](https://github.com/ahujasid/mcp-for-blender) | MIT | active | Already bound as `mcp-blender` in `mcp/servers.json` | — |

## Merge rules

1. **A toolkit is not a source.** Taking a workflow never satisfies a routing requirement; the asset
   still has to trace to a manifest `id` (P7).
2. **Licence travels with the file.** MIT/Apache-2.0 code keeps its header; a skill or prompt file
   keeps its author line in `ATTRIBUTIONS.md`.
3. **Gates outrank packs.** If an external workflow says "export and import", the gate in
   `open-world-manifest/AGENTS.md` §4 still runs first.
4. **No duplication.** If a repo is already bound here (`mcp-blender`, `mcp-godot`, `mcp-unreal`,
   `mcp-unity`, `mcp-playwright`), do not add a second server for the same editor.

## How to evaluate a new one

```bash
curl -s -H "Accept: application/vnd.github+json" https://api.github.com/repos/OWNER/REPO \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['full_name'], d['stargazers_count'], (d.get('license') or {}).get('spdx_id'), d['pushed_at'][:10], d['archived'])"
```

Reject it when: no licence, archived, last push older than 12 months, or it duplicates a binding.
