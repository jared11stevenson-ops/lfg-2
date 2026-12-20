# Requests from the world helpers (round 1 "world", round 2 "world2")

Nothing blocking: everything below already works without lead changes. Items are ordered by value.

## Round 2 (world2): performance knob, collision, look

1. **Quality setting (new).** `Props.quality` (0 low, 1 medium, 2 high) is read at every world build
   (`Props.refresh_quality()`, called from `Atmos.build`) from `Game.settings.quality` if `Game` has a
   `settings` Dictionary (or object) with a `quality` key; otherwise 1 (medium, the phone default).
   To expose it: add `var settings := {"quality": 1}` to `core/game.gd` (persist it with the profile if you
   like) and a Low/Medium/High option in the pause/settings menu; the change applies on the next refuge/run
   load. `Props.force_quality` pins a level for tools/tests (`tools/shot_world.gd --q=0`).
   It scales: clutter density (0.4/0.7/1.0), first/second-row tree counts and far-forest cards, real lights
   (wall sconces 10/18/26, braziers 10/16/22), moon shadow distance (24/34/50 m, 1 split on low), shadow
   proxies (low/med), small-rock shadows (high only), mist layers (1/2/3), particle counts (0.4/0.7/1.0),
   draw distances (x0.75/1/1.3), mesh LOD threshold (4/2/1 px), campfire shadow (off/dual-paraboloid/cube),
   refuge grass count.
2. **Prop collision layer.** Solid props (wall decor such as crates/lockers/tombs/stones, boulders, braziers,
   boss-ring pieces) collide on physics layer value **16** (`Dungeon.PROP_LAYER`), so the camera spring arm and
   line-of-sight rays (mask 1) pass through them. `Dungeon` adds bit 16 to the player, every creature spawned
   through `Dungeon.spawn_creature` (all summons go through it) and the boss. Cleaner long-term: add `| 16` to
   `collision_mask` in `Actor._ready_actor()` (actors/actor.gd). Cells crowded by a prop get AStar weight 12 so
   chase paths route around them.
3. **Player lantern shadow** (actors/player.gd, not mine): an omni shadow is the costliest light on Mobile
   (~130k shadow triangles per frame in the refuge). Suggest
   `lantern.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID` and `lantern.shadow_enabled = Props.quality > 0`.
4. **Particles casting shadows** (core/fx.gd emitters near lines 66/164/226, not mine): `CPUParticles3D` casts
   shadows by default. Set `p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF` on every emitter.
   In the refuge the campfire sparks (default 64x32 SphereMesh, shadow on) were 2/3 of all shadow triangles;
   fixing that in world/refuge.gd cut refuge shadow triangles from ~690k to ~96k.
5. **Character draw calls** (core/models.gd / actors, not mine): in combat shots about half of all draw calls are
   creature rig parts (20-40 MeshInstances per creature, plus outline passes). Merging each rig's static parts
   per pivot, or skinning, is the biggest remaining draw-call win.
6. **Far-forest cards** are baked from the Blender pines into `art/props/tex/tree_cards.png` by
   `godot --path . -- --tool=res://tools/shot_world.gd --w=bake_cards` (rerun after changing pine meshes,
   then `--import`). Sizes live in `Props.CARD_SIZE`.

## Round 1 (world)

1. README (lead-owned): the art pipeline line is out of date. Suggested text:
   "World props are authored in Blender by `tools/blender/gen_props.py`
   (`blender -b -P tools/blender/gen_props.py -- [only=name,name] [notex]`) and written to
   `art/props/*.glb` plus tileable textures in `art/props/tex/`. The script writes GLB itself
   (Blender's glTF add-on needs numpy, which the system Blender lacks); it re-runs itself under
   python3 + numpy for the textures. Run `godot --headless --path . --import` afterwards."
2. Global shader uniforms `world_moss`, `world_wet`, `world_wind` are registered at runtime by
   `Props.ensure_globals()` (called by Atmos/any world shader material). No project.godot change
   is needed; if another system wants to reuse world_* shaders before a world is built, call
   `Props.ensure_globals()` first.
