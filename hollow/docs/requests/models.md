# models helper: requests / notes for the lead

No call-site changes are required: `Models.build(def)` finds the authored mesh itself.
- creatures/bosses: matched by `def.hash()` against `Data.creatures[*].model` / `Data.bosses[*].model` (Enemy/Boss pass a deep copy, same hash).
- survivors (refuge.gd, interactable.gd): matched by skin `#c8a888` + cloth == survivor colour -> `npc_<sid>`.
- shrine statue (dungeon.gd): stone + skin `#8a8a86` -> `shrine_statue`.
- player: `player_rig()` passes `id = "class_<class>"`.
- weapons / off-hands: `weapon()` / `offhand()` load `wp_<vis>` / `oh_<vis>` when present (enemies too).
- armour: `dress()` loads `eq_<slot>_<fam>` overlays tinted by item colour (class head gear hides while a helm is worn).

Optional (nice to have, not required):
1. If a call site ever builds a model def that is edited at runtime (e.g. elite recolour written into `def.model`), pass `"id": "<creature id>"` in the def so the lookup still hits.
2. The player's lantern OmniLight sits just above the head, so the top of the head/hood is the brightest thing on screen. Moving it to the off-hand side (~0.5 m left, 1.3 m up) would light the face/torso instead.
3. `Models.use_authored = false` flips everything back to primitives (handy for A/B or low-end fallback).
4. Regenerate art: `blender -b -P tools/blender/gen_creatures.py -- all` (~15 s), then `godot --headless --path . --import`.

## Round 2 (models2): character polish
No call-site changes required. Everything below is already wired inside the files models2 owns.
- Lantern (actors/player.gd): now off-hand side, hip-high, slightly ahead (`Vector3(-0.55, 1.25, -0.3)` rotated with the rig's yaw every frame in the flicker block). `shadow_caster_mask` excludes `Models.HERO_LAYER` (layer 20), so the hero never throws a giant self-shadow from their own lantern; walls/trees still cast lantern shadows.
- Hero readability: `Models.dress()` ends with `_heroize(rig)`: every player mesh goes on `HERO_LAYER` and gets a duplicated character material with a cool top-biased moon rim, camera-side fill and a small cool lift (params in `_heroize`). Enemies/NPCs keep the base look. If any code ever adds meshes to the player rig outside `dress()`, call `Models._heroize(rig)` afterwards (or set `layers = Models.HERO_LAYER`).
- Player heads are scaled 1.08 on the head pivot (gear/helmets scale with it).
- Split skirts: authored humanoids now export `skirtF` / `skirtB` nodes; `attach_authored` hangs them on a waist pivot (torso-local (0, .15, 0)) and `Rig._tick_skirt()` swings front/back with the leading/trailing thigh (also during death). Primitive fallback unaffected.
- Enemy HP bars (actors/enemy.gd, hp_bar code only): one billboard quad + `shaders/character_hpbar.gdshader` (gold rim, dark backing, blood fill, white lag bar, quarter ticks) using instance uniforms; elites get a brighter rim, a wider bar and a gold Label3D name plate, and show even at full HP within 30 m (normal enemies: damaged and within 22 m).
- Shot tool: `--close` (head-and-shoulders row), `--face` (portrait), `--group=game ... --hpbars` (makes one nearby enemy elite and damages a few).
- Budgets after the pass: classes 6.8-7.8k tris, creatures <= 6.2k (spore_choir 6.4k, unchanged body), bosses <= 9k (maw_of_many 8.9k).
