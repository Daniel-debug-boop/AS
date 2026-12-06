# NPC AI Integration: NavigationAgent3D + Optional LimboAI

The runtime kit's `npc_navigation_brain.gd` is a small reference controller for patrol/chase/return. For production projects with branching decisions, use an explicit behavior architecture rather than growing one large script.

## Native navigation layer

Use Godot's `NavigationAgent3D` for pathfinding/path following and optional avoidance. The parent actor remains responsible for applying movement through the engine's CharacterBody3D API. Wait for navigation map synchronization before querying paths, tune agent radius/height and test seams between streamed navigation regions.

Official guide: https://docs.godotengine.org/en/4.4/tutorials/navigation/navigation_using_navigationagents.html

## Optional behavior-tree layer

AS indexes [LimboAI](https://github.com/limbonaut/limboai) as `godot-limboai` in `manifests/15_engine_addons.json`.

- Godot 4.4: pin a compatible stable release such as the 1.6.x line; verify the exact release notes before install.
- Do not install the 1.8.x line into Godot 4.4; upstream lists that line for Godot 4.6+.
- Use behavior trees for branching tasks (investigate sound, search, pursue, attack, flee, return), and state machines for mutually exclusive high-level modes.
- Use a blackboard with typed, documented keys. Avoid hidden global state.
- Use the visual debugger to capture a real NPC decision trace.
- The plugin source is MIT. The upstream demo project's art assets are separately CC BY 4.0; do not bundle them without attribution.

Official sources:
- https://godotengine.org/asset-library/asset/3787
- https://limboai.readthedocs.io/
- https://github.com/limbonaut/limboai

## Population scaling

Do not tick every NPC at full fidelity. Define measurable tiers, for example:
- Near: full navigation, perception, animation and interaction.
- Mid: lower-frequency decisions, simplified animation and reduced perception.
- Far: schedule/route simulation at a low update rate, no full physics actor.
- Dormant: serialized state only; instantiate when a player approaches.

These are architecture tiers, not baked-in frame rates. Profile CPU, memory, navigation updates and visible animation on the target hardware before choosing distances or update rates.

## Vehicle physics warning

Godot's built-in VehicleBody3D/VehicleWheel3D is a useful integration baseline, but the official class reference explicitly notes known issues and says it is not designed for realistic 3D vehicle physics. Do not market it as high-fidelity or GTA-grade handling. If vehicle feel is a core feature, select a dedicated, version-compatible vehicle solution, create a handling test track, and compare braking, steering, suspension, grip, rollover and network behavior before adoption.

Official references:
- https://docs.godotengine.org/en/4.4/classes/class_vehiclebody3d.html
- https://docs.godotengine.org/en/4.4/classes/class_vehiclewheel3d.html
