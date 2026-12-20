# woodsart notes / requests (v0.8 Deeper Woods)

## What exists (for woodslogic and the lead)
- `Dungeon.set_water_level(y, dur)` tweens the flood sheet (WoodsVis) to y; `Dungeon.water_surface_at(p)` returns the visual level
  (flat sheet). Surfaces below the line darken and gloss, a tide band marks the highest the water reached (`Props.set_flood`,
  global shader param `world_flood`, reset at every world build).
- `Fx.grasp_patch(pos, radius, dur) -> Node3D` (churned-soil disc with a pale rim and stirring fingers; dur <= 0 lives until freed),
  `Fx.hand_burst(pos)` (forearms erupt and drag back, plays "grasp"), and `Fx.splash(pos, size)` (spray ring) if you want it on
  eel lunges / bodies falling into deep water.
- Landings: WoodsVis frees each `LandingVis` child and adds prop `landing` (cobbled ramps, timber deck, bollard) sized to your frustum
  (base 3.3, top 1.6, top 0.62). Props `sluice_lever` and `sluice_lever_arm` (arm pivot at origin, rotate about local X to throw it).
- Pickup prop `hand_fruit` exists (your HandFruit node uses it).
- Sounds: grasp, splash, wade_step (footsteps switch to it automatically when `water_y > 0.08`), sluice, wheel_groan, shears,
  creature voices harvest_rasp (family "harvest") and drowned_gurgle (family "drowned"); music mus_orchard / mus_mill (+ dread
  stems), boss themes mus_orchardist / mus_millwife (Sfx plays `mus_<boss cid>` when that file exists), ambiences amb_orchard / amb_mill.
- Visible road mods: Rain (rain streaks outdoors, wetter stone, more puddles), Harvest Moon (orange moon) in `Dungeon._mod_vis`.

## Requests
- woodslogic: on a sluice throw, if you want the lever to animate, add `Props.add(it, "sluice_lever_arm", Vector3(0, 1.1, 0))` in
  add_sluice and tween its `rotation.x` from -0.6 to 0.6 when used (the base model has no arm).
- woodslogic: the orchardist "shears" attack could play `Sfx.play_at("shears", pos)`; drowned pulls `Fx.splash` at the victim.
- woodslogic: landings top out at 0.62 m but the top flood step is 1.1 m, so a landing is under water at the last step (it
  still reads, just wet). If landings are meant to be dry at every step, LANDING_TOP ~1.2 would need a ramp; your call.
- lead: `world/woods_vis.gd` is a new class_name script (run `--import` once after pulling).
