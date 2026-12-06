# Visual Quality Kit — Godot 4.4+

This is a reusable visual foundation for AS projects, not a finished art pack and not a guarantee of photorealism. It provides a small set of color-grade profiles and shader templates that must be connected to properly sourced, authored and optimized assets.

## Scope and source route

- **Engine:** `godot-engine` from manifest `07_engines_runtimes`; target Godot 4.4+.
- **Materials and skies:** `polyhaven-api` and `ambientcg-api` from manifest `04_pbr_textures_hdri` (both CC0 according to their manifest entries).
- **Material authoring:** `material-maker` and Blender from manifest `09_art_authoring_tools`.
- **Visual direction:** grounded urban exteriors with natural daylight, restrained contrast, believable wet road response and gently moving foliage. Avoid extreme teal/orange grading or permanently wet surfaces.

The shader files contain code only. They do not bundle or claim rights to any texture, HDRI, mesh or foliage asset. Bind matched real PBR maps and preserve their provenance/attribution. For manifest 04, prefer 1K background textures, 2K mid-ground textures and 4K hero textures; avoid 8K in web/low-memory targets. Run the normal texture/asset optimization gate before shipping assets.

## Three visual references

These are visual-direction references only; none of the referenced images are redistributed in this repository.

- Rainy urban street atmosphere: https://toppng.com/uploads/preview/city-street-fog-movement-architecture-11570131922gpvjqxgzaf.jpg
- Wet asphalt surface detail: https://www.construction.org.za/uploads/why-buildings-need-waterproofing-in-rainy-seasons.jpg
- Natural tree canopy on an urban street: https://sakaihigashi.clare.jp/assets/img/index/img_east.webp

## Color grading

Copy `scripts/visual_profile.gd` into the project. Add one `WorldEnvironment` node and apply a profile:

```gdscript
const VisualProfile = preload("res://scripts/visual_profile.gd")

func _ready() -> void:
	var world_environment := $WorldEnvironment as WorldEnvironment
	VisualProfile.apply(world_environment, &"natural_day", &"balanced")
```

Available grades:

| Grade | Intended use |
|---|---|
| `natural_day` | Neutral default daylight |
| `overcast` | Muted, slightly lower-saturation cloudy scenes |
| `golden_hour` | Warm-hour scenes; the sun/sky must provide the actual warm lighting |
| `cinematic_night` | Restrained night grade; actual darkness, exposure and practical lights still need authoring |

The helper uses ACES tonemapping and post-tonemap brightness/contrast/saturation adjustments. An optional imported `Texture` can be supplied as a 1D gradient or a correctly imported 3D LUT. A LUT is project art direction, not a replacement for correct exposure, lighting or material response.

Quality tiers are `low`, `balanced` and `high`. Glow is disabled in low and subtly enabled in the other tiers. The optional `enable_forward_plus_screen_space_effects` argument is opt-in; it enables SSR and SSAO only when the active renderer is Forward+. It does not silently switch renderers or change the project's renderer setting.

## Shader library

| Shader | Use | Required inputs / limitations |
|---|---|---|
| `terrain_triplanar.gdshader` | Large terrain, cliffs and irregular surfaces where UV seams are visible | Albedo and roughness maps; three projections per map, so use selectively |
| `wet_pbr_surface.gdshader` | Wet asphalt, concrete and stone | Albedo, tangent-space normal, roughness and optional puddle mask |
| `foliage_wind.gdshader` | Alpha-cutout foliage with simple world-phase wind | Leaf albedo/normal maps and enough mesh vertices for bending; wind is vertex animation, not a simulation |
| `water_surface.gdshader` | Lightweight moving water surface | Two tiling normal maps; transparent sorting and reflection limits still apply |

Assign the matching textures in the material Inspector. Use sRGB/source-color imports for albedo, linear data for roughness/masks and normal-map import mode for tangent-space normals. Do not use a blank white texture as a shipped material.

### Renderer compatibility

Godot 4.4 supports tonemapping, environment adjustments and glow in Compatibility, Mobile and Forward+. Fog is also available across the three renderers. SSR, SSAO, SSIL, SDFGI and volumetric fog are Forward+-only; FSR2 and TAA are also Forward+-only. The provided core shaders intentionally avoid screen/depth texture dependencies and compute shaders.

Wet roughness makes a surface more reflective, but does not create missing reflections by itself. In Compatibility and Mobile, use a suitable sky and ReflectionProbe for environmental reflections. Forward+ SSR can add screen-space detail, but only for visible opaque geometry and with the usual screen-space limitations. The water template does not implement refraction, depth-based shoreline foam or planar reflections.

## Performance and quality gates

Manifest 04's published material defaults are a 60 FPS target, 500 draw calls, 750,000 visible triangles, 2,048 MB texture-memory target, at most 8 materials per asset and at least 3 LODs for buildings/hero props. These are project planning limits, not verified performance results for a particular GPU.

- Prefer standard UV-mapped PBR materials where possible; triplanar mapping increases texture sampling.
- Keep foliage meshes reasonably low-poly and author LODs. The wind shader does not reduce draw calls or geometry.
- Keep water surfaces limited in area and count; transparent surfaces can be fill-rate and sorting heavy.
- Warm shaders and inspect compilation hitches before measuring a release-like build.
- Capture CPU and GPU time separately on the declared target hardware. The existing profiler/engine evidence contract remains authoritative.

## Integration status and limits

The color-profile helper and shader resources are covered by the Godot headless visual smoke job. That proves the resources load/parse in Godot 4.4.1; it does not prove the materials look photorealistic, that every imported texture is correct, or that the effects meet a target frame budget. Review actual renders in the editor and profile the real vertical slice before calling the art or performance gate complete.
