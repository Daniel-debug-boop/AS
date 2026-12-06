# Engine Add-on Integration Protocol

This document defines how AS selects, installs and validates engine-native plugins. The source
catalogue is `../manifests/15_engine_addons.json`; engine identity and project constraints come
from the G0 project brief.

## 1. Route by engine, not by popularity

Select exactly one target engine at G0. Then query only its compatible add-ons:

- **Godot:** use the official Asset Library / Asset Store for discovery; check each add-on's
  release notes, supported Godot minor versions, renderer, platform and GDExtension binaries.
  Terrain3D is a terrain system; ProtonScatter is a scatter/vegetation authoring tool. They are
  complementary, not substitutes.
- **Unreal Engine:** prefer native PCG, World Partition, Data Layers, HLOD, Nanite, Mass Entity,
  Niagara and the official sample projects where the target engine version supports them. Treat
  samples as learning references unless their content license explicitly permits reuse.
- **Unity:** select packages by Unity editor version and render pipeline (Built-in, URP or HDRP).
  Never install an HDRP-only sample into a URP project. Record package version and render-pipeline
  compatibility in the project brief.

Do not install overlapping editor bridges or every available add-on. Every integration must have
a named task, a compatibility reason and an acceptance test.

## 2. Compatibility record required before installation

For each candidate plugin, record:

| Field | Required evidence |
|---|---|
| Engine and version range | Release notes or official compatibility matrix |
| Renderer / graphics API | Explicit support statement; otherwise mark unknown |
| Platforms and architectures | Release assets or build instructions |
| Dependencies | Required engine modules, plugins, SDKs and native binaries |
| License | Plugin code, sample project, demo assets, textures and fonts separately |
| Install method | Version-pinned package, release archive or documented source build |
| Maintenance | Latest release, supported branch and known breaking changes |
| Test scene | Minimal scene proving the exact feature works |
| Performance | Target-device capture; editor responsiveness is not runtime evidence |

Unknown compatibility is a blocker, not an assumption. Do not infer a plugin supports a renderer
or platform merely because it appears in an asset store.

## 3. Install and test as a small vertical integration

1. Create a clean branch or project copy.
2. Pin the plugin release or commit; avoid floating `latest` dependencies in reproducible builds.
3. Install only the plugin and its declared dependencies.
4. Open the project with the exact target engine binary and inspect import/build errors.
5. Create a minimal test scene that exercises one feature (for example, one terrain region and a
   small foliage patch).
6. Save, close, reopen and run the scene; verify state by reading the scene/project back.
7. Capture runtime metrics on the declared target hardware.
8. Record plugin version, commit, license evidence, test result and profiler artifact in the
   project integration record.
9. Only then expose the plugin workflow to the production agent.

A successful package install is not a successful integration. A scene that opens in the editor is
not proof that it runs correctly in an exported build.

## 4. AAA-like quality is a stack, not a plugin

AS must build quality through independent, testable layers:

- **World structure:** real terrain/geodata, roads, parcels, districts, streaming and HLOD.
- **Environment art:** authored modular kits, physically based materials, decals, vegetation,
  weather, lighting and composition.
- **Characters and animation:** licensed rigs, retargeting, locomotion, IK, facial/gesture systems
  and animation state validation.
- **Gameplay:** movement, vehicles, combat, interaction, missions, save/load, AI and progression.
- **Simulation:** physics, traffic, crowds, navigation, destruction and time-of-day systems.
- **Audio and UI:** spatial ambience, action feedback, dialogue, accessibility and complete UI states.
- **Production quality:** automated tests, visual review, profiling, crash checks, packaging and
  reproducible builds.

A procedural generator can make geometry; it does not automatically make a believable city,
interesting missions, smart pedestrians or polished combat. Build each layer as a vertical slice,
then expand only after its acceptance checks pass.

## 5. License and provenance boundaries

Never assume the license of an add-on covers its demo content or downloaded dependencies. Store
separate provenance records for plugin code, models, textures, audio, fonts, sample scenes and
datasets. Respect account gates, EULAs, attribution, share-alike and AI-use restrictions. A source
marked as a reference project must not silently become a production asset source.

## 6. Definition of done

An engine integration is accepted only when:

- [ ] Engine version and renderer match the project brief.
- [ ] Plugin version/commit and all dependencies are pinned.
- [ ] License and provenance records are complete for every imported component.
- [ ] A minimal integration scene opens, saves, reopens and runs.
- [ ] An exported build passes the same feature test where export is supported.
- [ ] Runtime profile evidence exists for the declared target hardware.
- [ ] The agent has read-back evidence (scene tree, logs, screenshot or test report).
- [ ] The existing AS asset, optimization, attribution and G0-G6 gates still pass.
