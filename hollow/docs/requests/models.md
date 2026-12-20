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

## Round 4 (models3): surface detail, hands, faces, one draw per character
Everything below is wired inside models3's files; nothing is required from the lead. Optional hooks at the end.
- **One skinned draw per rig.** `Models.build()` now collapses every authored mesh of a rig (all pivots + enemy weapons)
  into ONE `MeshInstance3D` ("body_merged") under a `Skeleton3D` ("skel") that mirrors the pivot hierarchy (one rigid
  bone per pivot). Surface 0 = body/cloth/metal/etc. with ONE shared material, surface 1 = glow (eyes, lanterns) only
  where the model has glow. `Rig._process` (priority 100) copies pivot transforms into bone poses, so all pivot animation,
  skirts, capes and death poses work unchanged. Kept separate on purpose: `head_gear` (toggled when a helm is worn),
  player equipment from `dress()`, swarm bats. Merged mesh + Skin are cached per model, LODs generated once
  (meshoptimizer), `lod_bias 0.5` for non-player rigs, `visibility_range_end` 70 m (x scale).
  `Models.merge_rigs = false` restores the per-pivot meshes (A/B, or if anything misbehaves on device).
- **Draw cost** (same scene + camera, `--group=crowd`: hero + 14 creatures + 3 survivors): mesh instances 130 -> 21,
  material passes (surfaces incl. outline next_pass) 273 -> 55, engine-reported draws 130 -> 21, primitives 153k -> 119k.
  (The very first measurement, with the round-3 assets before any change, was 130 draws / 283 passes / 146k prims.)
  In a real run (`--group=game --ids=judge,1`, seeded): Viewport draws 469 -> 308, primitives 68k -> 57k (world included).
- **Material zones.** Every vertex carries a zone id in UV.x (skin, cloth, leather, metal, hair/fur, bone/horn, smooth
  [eyes], wood/stone) and a baked cavity value in UV.y (convex edge <.5, crease >.5). The generator assigns zones from the
  model's palette (mklib `zreg`/`ZC`), and `shaders/character.gdshader` adds cheap per-zone procedural detail in
  rest-pose object space (CUSTOM0 on merged rigs, so it doesn't swim): skin pores + mottling + warm terminator, woven
  cloth + fibre + grazing fuzz, leather grain/creases/rubbed edges, brushed metal + polished edges + dirty recesses, fur
  strands, bone growth ridges, wood grain. Bump is a screen-derivative (Mikkelsen) normal perturbation: no tangents, no
  textures, ~2 value-noise samples per pixel, anti-aliased by pixel footprint and faded out past 9 m.
  Debug: `--zones` on tools/shot_models.gd colours by zone.
- **Hands:** palm + four curled fingers + thumb on every humanoid without claws (weapon hand grips tighter);
  armour gloves (`eq_hands_*`) are fingered too. **Faces:** shallower sockets, flatter lips/muzzle, soft brows, eye whites
  + iris + pupil + upper lid with a dark lash line + lower lid, painted hair-coloured eyebrows, thin moustaches;
  soft bake on faces (no grime/cavity blotches), 6 smoothing passes.
  **Survivors:** blacksmith in a dark work shirt with rolled sleeves under a leather bib apron; tan-coloured survivors
  (carpenter, cook, quartermaster) get real fabric colours (the cook a linen apron); all survivors get collar, cuffs,
  button placket and seams. (Identity colour in data is untouched; resolve_id still matches on it.)
- Budgets after the pass: classes 7.0-8.0k, creatures <= 6.1k (spore_choir 6.4k unchanged), bosses <= 9k (maw 8.9k).
- Shot tool: `--group=crowd` (draw-cost scene, prints CROWD ...), `--group=game` now prints GAME draws and is seeded,
  `--hands` (waist-high detail), `--zones`, `--nomerge`, `--nolod`.

Optional (nice to have):
1. Graphics quality Low: `Models.set_detail(0.0)` (flat shading, skips the noise); Medium 0.6; High 1.0.
2. `Models.prewarm(["shambler", ...])` while a fade/loading screen is up: the first build of each model type pays a
   one-time merge + LOD cost (~15 ms desktop, more on phone); later spawns of that type are ~0.2 ms.
3. core/fx.gd `afterimage()`: it copies `mi.mesh` with the rig's transform, so for merged rigs the ghost shows the rest
   pose instead of the current pose. Fix: for a MeshInstance3D with `mi.skin != null`, duplicate its Skeleton3D parent
   (`var sk = mi.get_parent().duplicate()`; it carries the current bone poses and the mesh child) into the holder at
   `mi.get_parent().global_transform` and set the material_override on `sk.get_node("body_merged")`.
4. Anything that adds meshes to a rig after `build()` keeps working (they hang on the pivots as before).
