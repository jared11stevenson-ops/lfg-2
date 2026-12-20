# relicart (v0.6): relic and mastery visuals, VFX, sound

## Done, no wiring needed
- **Relic set looks** `art/models/eq_<slot>_<set>.glb` for all 7 sets x 4 slots (s_nazarite lion pelt + lion-head crown,
  s_watch slate greatcoat + cocked wide-brim hat, s_horse ragged shroud + skull-mask hood + bone ribs, s_shepherd fleece
  mantle + ram horns, s_judge black plate + crimson tabard + crest helm, s_prophet camel-hair mantle + peaked hood with an
  ember crown, s_exorcist cassock + surplice + violet stole + saturno hat). Real colours, attached untinted.
  `Models.dress()` uses them automatically for any armour item with `set` (falls back to the family overlay).
  Coat tails / tabards / stoles hang on the rig's `skirtF`/`skirtB` pivots so they swing with the legs.
- **Relic weapons / off-hands** `wp_<vis>` / `oh_<vis>` for all 14 new uniques (vis = unique id). Grip pose and
  primitive fallback follow the base item's vis via `Models.vis_base(vis)` (reads Data.items.uniques), so a new unique
  with a `vis` and no mesh still shows its base weapon.
- **Appearance (Workshop)**: `Models.dress(rig, class_id, equip, looks := {})` and `Models.player_rig(class_id, equip, looks := {})`.
  `looks[slot]` may be a String (unique id, base id, set-piece id, set id like `"s_judge"`, armour family like `"plate"`, or
  a raw vis id) or a Dictionary with any of `{vis, fam, set, color}`. Only the look changes; rarity glow/stats stay.
  `Models.look_item(item, look)` returns the display copy if the UI wants a preview.
- **Sounds** (`Sfx.play(id)` / `Sfx.play_at(id, pos)`): `mastery_rank`, `branch_pick`, `relic_equip` (dry/UI bus),
  `fissure` (x2), `echo` (x2), `orbit`, `arc` (x2) (World bus). Generator: `tools/audio/relic_defs.py`
  (`python3 tools/audio/gen_audio.py mastery_rank branch_pick relic_equip fissure echo orbit arc`).

## Fx API (core/fx.gd, all static; one or two draws each, one budgeted fx_light max, particles by Props.quality)
- `Fx.fissure(a, b, color, dur := 1.2) -> Node3D` ground crack a->b: tears open in 0.16 s, glowing core + scorched rim +
  a low glow curtain + embers; cools over `dur`.
- `Fx.orbit(node, count, radius, color, dur := 4.0) -> Node3D` stones at chest height (+1.15 m) around `node`, with a faint
  path ring. The returned holder spins; its MeshInstance children after the first are the stones. `dur <= 0`: caller frees.
- `Fx.echo(rig_or_node, delay := 0.0, color := pale blue)` ghost of the current pose (merged skinned rigs snapshot via
  their Skeleton3D), drifts 0.6 m forward and fades in 0.5 s, small ring at the feet.
- `Fx.arc(a, b, color)` jagged bolt that re-forks twice in ~0.2 s + spark pop at b.
- `Fx.fan_trail(pos, dir, spread_deg, count, color, length := 5.0)` fan of streaks (not called yet: good for Five Stones /
  fanned shots).
- `Fx.rank_up(pos, color)` gilt column, rising motes, ground ring, sparks, light flash (also fine for branch chosen).

## For the lead / mastery
1. `Fx.has_method(...)` does not work on a static class in Godot 4 (parse error); mastery already calls through
   `Mastery.fx(name, args)` - fine. The functions now exist, so direct `Fx.x()` calls are fine too.
2. `Sfx.play("echo")` / `Sfx.play_at("orbit", pos)` / `"arc"` are not called yet (skills.gd plays "fissure" only).
   Suggested: echo strike -> `Sfx.play_at("echo", pos, -4)`, orbit start -> `Sfx.play("orbit", -6)`, chain hop -> `Sfx.play_at("arc", pos, -6)`.
3. Screenshots under xvfb need `--fixed-fps 30` for the fx part (software rendering makes real-time tweens finish
   before the frame is captured): `... godot --path . --resolution 2340x1080 --fixed-fps 30 -- --tool=res://tools/shot_relics.gd --part=fx`.

## Tools
- `tools/shot_relics.gd --part=sets|weapons|fx|all [--close] [--back]` -> /tmp/relics_<part>.png
- `blender -b -P tools/blender/gen_creatures.py -- relics relic_items` regenerates the 28 set overlays + 14 relic items (~5 s).
- Budgets: set chest 2.0-3.2k tris, head 0.9-1.7k, hands 1.4-1.9k, feet 0.6-1.3k; relic items 0.3-1.5k.
