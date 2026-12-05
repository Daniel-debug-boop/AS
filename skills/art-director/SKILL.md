---
name: art-director
description: Make a scene read as authored rather than generated — palette, materials, texel density, lighting, decals, signage and UI consistency. Use when dressing a blockout, reviewing screenshots, or when a scene "looks like a prototype".
---

# art-director

Art direction is a small number of decisions applied consistently. Pick them once, write them down,
then enforce them everywhere.

## Method

1. **Write the style sheet** in `docs/art.md` before dressing anything:
   - 6 hex colours: 3 dominant (sky, ground, structure), 2 accent (signage, vehicles), 1 warning/UI.
   - One palette discipline: real-world photographic, or a locked stylized palette. Never both.
   - Surface rule: which material family owns asphalt, concrete, brick, plaster, metal, glass, wood.
2. **Lock texel density per distance tier**: 256–512 px/m background, 512–1024 px/m hero. Record the
   computed value per material in the asset sidecar.
3. **Light it once**: one HDRI per scenario (day, overcast, night), one sun angle, one exposure.
   Grading is a single LUT; no per-object colour correction.
4. **Break the repetition** deliberately: vary building tint ±8%, rotate props, add 2 decal layers
   (grime, wear, litter, tyre tracks) on ground and kerb.
5. **Signage carries the world**: shopfront signs, street names, wayfinding. Blank ground-floor
   units are the single clearest tell of generated content.
6. **UI is a set, not a font**: one atlas (Free Texture Packer), one type scale, one icon family
   from 03. HUD elements align to a grid.

## Review, not vibes

When asked "does it look good", answer with the checks:
- Count distinct building archetypes in view (≥ 12 per district).
- Count distinct facade modules per 100 m (≥ 3).
- Name the material and texel density of the closest surface.
- Point at the wear decal nearest the camera.
- Identify the lighting scenario from the HDRI filename, and confirm only one is active.
If you cannot answer one, the scene is not dressed yet.

## Anti-patterns

- Default skybox or default fog left on.
- Every building the same colour and height.
- 4k textures on a 2 m prop next to a 512 px/m brick wall.
- Emissive signage with no bounce or bloom budget.
- UI in a different typeface from the rest of the game.

## Output

`docs/art.md` (palette, materials, densities, lighting), plus three screenshots: spawn, mid-space,
landmark — all at eye height.
