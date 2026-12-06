# Engine Stack Selection Guide

Choose one engine from the AS engine manifest, then add only systems that solve a named problem.
The best engine is the one that fits the project's team, target hardware, shipping platform and
content pipeline—not the engine with the longest feature list.

## Recommended starting stacks

| Goal | Engine baseline | Add-on/framework choices | Main trade-off |
|---|---|---|---|
| Open-source solo production; broad hardware support | Godot 4.x, Compatibility or Mobile renderer | Godot Jolt for physics; Terrain3D for large heightfields; ProtonScatter for authored vegetation; Blender + glTF optimization | Light footprint and accessible workflow; fewer integrated AAA-scale authoring systems |
| High-end open-world PC/console production | Unreal Engine 5.x | PCG + World Partition + Data Layers/HLOD; Mass Entity for dense populations; Niagara for VFX; Control Rig for procedural rigging | Rich integrated toolchain; heavier editor/builds and higher hardware/content demands |
| Cross-platform production with configurable render pipeline | Unity 6 | URP for broad hardware; HDRP for high-end; Terrain Tools; Entities Graphics only when measured; Cinemachine; Addressables; Input System | Flexible package ecosystem; version and render-pipeline compatibility must be pinned carefully |
| Browser 3D | Babylon.js or Three.js | JoltPhysics.js where needed; KTX2/meshopt asset pipeline; Playwright QA | Browser constraints, custom streaming and editor workflow |

These are starting recommendations, not universal winners. Check exact engine and package releases
against the current project before installing. The AS catalog lists sources; it does not claim that
all packages have been tested together.

## Godot path

- Use the Compatibility renderer for the broadest low-end reach; Mobile for a more modern feature
  set where supported; Forward+ for desktop features when the target GPU budget permits.
- Use Godot Jolt only after verifying the installed extension build matches the exact Godot version
  and platform.
- Use Terrain3D for large heightfield terrain. It has clipmap LOD and region workflows; do not
  replace it with one giant hand-built mesh.
- Use ProtonScatter for editor-authored vegetation/prop distribution. It is not a replacement for
  terrain generation or runtime streaming.
- Keep high-cost visual effects optional and tier them by hardware. Validate the exported build,
  not just the editor viewport.

## Unreal path

- Use PCG for procedural asset placement and world composition; pair it with World Partition,
  Data Layers and HLOD for large-world organization.
- Use Mass Entity when measured population simulation cost justifies an ECS/data-oriented approach.
  It does not automatically provide believable pedestrian or traffic behavior.
- Use Niagara for VFX with scalability tiers, fixed bounds and particle budgets.
- Use Control Rig for rig controls and procedural animation authoring, alongside properly authored
  rigs and animation clips.
- Treat Epic sample projects as references until each content license and AI-use restriction is
  checked. Do not copy sample content into model-training datasets or redistribute it outside its
  terms.

## Unity path

- Choose URP for broad device reach; choose HDRP only when the declared target hardware and visual
  requirements justify it. Do not mix pipeline-specific assets without conversion and review.
- Use Terrain Tools for editor terrain authoring, not as a runtime world-streaming solution.
- Evaluate Entities Graphics on a representative dense scene before migrating architecture to DOTS.
- Use Cinemachine for camera rigs, Addressables for explicit asset lifetime/delivery, and Input
  System for action maps and rebinding. These solve separate problems.
- Pin package versions in Packages/manifest.json and preserve package lock files.

## Plugin integration checklist

Before production adoption, record:
1. Engine version, renderer, OS and architecture compatibility.
2. Package version or commit, release date and dependency tree.
3. Code license and separate sample/demo-content licenses.
4. Install procedure and clean removal/rollback procedure.
5. Minimal integration scene and expected result.
6. Editor, runtime and exported-build tests.
7. CPU/GPU/memory/frame-time profile on target hardware.
8. Maintenance status, known limitations and fallback path.

Do not install a plugin because it sounds impressive. Install it because it measurably improves a
specific production bottleneck.
