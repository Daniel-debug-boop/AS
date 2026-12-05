---
name: asset-router
description: Find the correct verified, licensed source for any asset request instead of inventing or guessing. Use whenever a task needs models, textures, terrain, audio, UI, physics, tooling or MCP bindings.
---

# asset-router

Every request maps to a manifest entry. If it does not, that is a finding, not a licence to improvise.

## Method

1. **Classify the request** into one category:
   city/terrain/roads → 01 · props/characters/vehicles → 02 · HUD/UI → 03 · materials/sky → 04 ·
   physics/vehicles/terrain systems → 05 · audio → 08 · DCC/repair/paint/atlas → 09 ·
   noise/geodata/routing/levels → 10 · engine/tool automation → 07/11 · compression/LOD → 06.
2. **Read the entry's `agent_instructions` first**, not its `url`. That field is the operational contract.
3. **Check `access_method` and act mechanically:**
   - `direct_api` → fetch, send a descriptive User-Agent, cache, respect limits.
   - `user_api_token` → read `auth_env_var`; if unset ask once, then mark `blocked` and continue.
   - `browser_session_or_user_prompt` → pick automation or a precise human hand-off; never fake a download.
   - `strict_2d_only` → UI layer only, no exceptions.
4. **Verify the licence before the download finishes.** CC0 → ship. CC-BY/ODbL → ATTRIBUTIONS row.
   CC BY-NC → forbidden in commercial builds. GPL assets → never inside a proprietary build.
5. **Run the gate** on anything 3D: cjio → gltf-transform → gltfpack → validator → audit.
6. **Record the route** in `docs/routes.md`: request, entry id, URL, licence, gate result.

## Rules that are checked

- No entry in a shipped build without a manifest `id`.
- No CC BY-NC and no GPL asset in a commercial build.
- No token in a file, a log or a commit.
- `../scripts/check_links.py` must still exit 0 after you touch a manifest.

## When nothing fits

State the gap in one sentence, propose the entry shape (category, access method, licence, formats),
and use the nearest honest substitute — labelled as a substitute. Never silently swap.

## Anti-patterns

- Downloading a 4k texture set for a background wall.
- Using a Sketchfab "editorial" model because it looked right.
- Routing a building request to Kenney.
- Treating a search result as a licence.
