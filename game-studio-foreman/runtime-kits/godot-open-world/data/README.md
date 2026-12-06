# Runtime Data

Copy the example JSON files into the target project's res://data/ directory and rename them to the paths configured in the scripts. Keep stable IDs across releases.

The examples cover chunk references, mission objectives, inventory item catalogs, traffic lane/intersection data and interior room cells/portals. They are deliberately small schema examples, not production city geometry or validated road networks. Referenced PackedScene paths are placeholders that must be supplied by the consuming game project.

These files do not include world meshes, terrain, navmeshes, vehicle scenes, collision geometry, licensed art or sound. Route every real 3D asset through the repository's provenance and optimization gates before engine import.
