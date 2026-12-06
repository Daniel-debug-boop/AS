# World Streaming, LOD and HLOD Contract

The included `ASWorldChunkStreamer` asynchronously loads PackedScenes from a stable-ID JSON manifest. It is intentionally a small scene streamer, not a complete world partitioning system.

## What it does
- Reads stable chunk IDs, scene paths and integer grid coordinates.
- Queues background PackedScene loads through ResourceLoader.
- Polls completion across frames.
- Instantiates chunks around a focus node and unloads chunks beyond a wider radius.
- Emits load/unload/error signals for instrumentation.

## What it does not do
- Generate real roads, buildings, terrain or interiors.
- Rebase a large-world origin.
- Stitch navigation meshes, collision, road splines or portals across chunk seams.
- Build mesh LODs, HLODs, impostors, occlusion data or texture streaming.
- Guarantee no hitching or a memory budget.
- Cancel a resource load that is already in progress.

## Production integration
1. Source and process the real AOI through the GIS and optimization gates.
2. Generate deterministic chunks with stable IDs and explicit local origins.
3. Build LODs/HLODs and collision simplification offline.
4. Configure the chunk manifest from build output; never hand-maintain thousands of entries.
5. Add chunk dependency metadata for roads, portals, navigation and interior cells.
6. Implement project-specific navigation seam links and portal ownership.
7. Test forward/reverse traversal, rapid direction changes, missing chunk references, repeated load/unload and save/restore.
8. Measure memory and frame-time spikes on target hardware. Adjust radii and concurrent loads from evidence.

For Unreal use World Partition + Data Layers + HLOD. For Unity use Addressables/additive scene loading with a project-defined chunk coordinator. The engine adapter guide links the official integration sources.
