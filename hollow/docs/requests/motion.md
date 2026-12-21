# motion helper (v1.0.3): requests / notes for the lead

Everything below is wired inside motion's files (actors/rig.gd, core/models.gd rig hooks, world/loot.gd shard look,
tools/blender/gen_props.py, art/props/shard.glb + ws_marker.glb, tools/shot_motion.gd). No gameplay timing changed:
`Rig.play(kind, dur, windup_frac)` keeps the caller's duration and wind-up split exactly; hit frames, cast times and
dodge i-frames live in skills.gd / enemy.gd / player.gd and were not touched.

## Required from the lead (one small wiring change I could not make)
1. **Wayside marker prop.** `art/props/ws_marker.glb` (a weathered post with a roofed candle niche, a tied rag and
   stones at its foot, 540 tris) exists but is not placed: `ui/wayside_ui.gd` is not mine. In
   `WaysideUi.build_scene()`, add one line to the three scenes that have no prop of their own:
   - `"pilgrims"`: `_p(root, "ws_marker", Vector3(1.6, 0, -0.9), 0.4)`
   - `"chandler"`: `_p(root, "ws_marker", Vector3(-1.4, 0, -0.5), -0.3)`
   - `"dogs"`: `_p(root, "ws_marker", Vector3(0.0, 0, -1.5), 0.2)`
   (`fire` has the campfire, the others their own ws_* prop.)

## What changed in the rig (for reference)
- **Gaits picked by body** on the first tick (`Rig.configure(speed, boss, creature)`, or `def.gait` in a model def to force one):
  humanoids walk / shamble (limp, lurch, lolling head: shambler, drowned_one, averted_face) / lope (hunched runner,
  arms swept back at speed: runner, thrall, werewolf, wendigo, picker, moon_alpha) / heavy (stomp that drops at
  foot-plant: bloater, gravedigger, draugr, hellbrute, bosses); quads trot / gallop (bounding: wolves, pale_rider) /
  skitter (carrion_rat) / slither (eel_mother) / heavy four-beat walk (antlered_one); floaters drift (pulse) or glide
  (wing-synced lift: harpy); bat swarms flutter. Player, companions and NPCs always "walk". Big bodies stride slower
  (phase rate / sqrt(scale)).
- **Humanoid locomotion:** breathing and a slow weight shift at idle; pelvis yaw/roll, counter-rotating shoulders,
  bob twice a stride, forward lean with speed, a lean into turns (from the rig's yaw rate), head steadied against the
  shoulders, wrists lagging. A held weapon/shield swings less.
- **Attack shapes** (`Rig.shape`, chosen in `play()`): the player's shape comes from the skill being cast
  (`Data.skills[slot].kind/arc/tags`) and `weapon_tags()`: slash/backslash alternate, thrust (narrow arc, light
  weapon), overhead (narrow arc or heavy weapon), sweep (scythe/sickle or arc >= 150), slam, grapple (heave over the
  shoulder), throw (sling), draw (bow), aim / aim_heavy with recoil (crossbow, pistol, musket), hurl (spell
  projectile), invoke (buff/summon/zone), point (other spells), nova, plant (traps). Enemies: claw for unarmed /
  arms-out creatures, slash/backslash/overhead for armed ones, invoke/point casts, lunge for bite/leap. Each shape has
  anticipation (fills exactly the caller's wind-up), a fast strike with overshoot, follow-through, and steps/sinks into
  the blow. Bosses (`heavy`): slower coil that holds and trembles at the top, harder strike, longer follow-through.
- **Flinch** away from the hit (`Rig.flinch(push_world)`, called from `flash()` using the owner's `last_hit_by` and
  `knock`); smaller on bosses.
- **Dodge roll:** a tucked roll around the hips with a dip, opening into a low landing (root position offset is
  restored to zero at the end).
- **Deaths:** humanoids fall back (stagger, sit down hard, flat on the back, arms flung out), forward (fold, pitch
  face-down) or aside, picked from where the killing blow came from; quads stumble nose-first then roll onto a side and
  kick; floaters spin, swell and sink; blobs deflate with a wobble. After 1.8 s the rig stops writing its root y, so
  enemy.gd's corpse sink (`rig.position.y -= dt * 0.3`) now actually sinks (it was being overwritten every frame).
  Revived enemies / companions ease out of whatever pose they lay in.
- **Low quality** (`Props.quality == 0`): no turn lean, wrist lag, head counter-yaw, floater pulse, swarm jitter or
  flinch flail.
- Cost: ~8 us per rig tick on desktop (40 mixed rigs, attacks firing): pivot math only, no allocations except one
  small pose table per attack.

## Shards
Relic shards on the ground now use `art/props/shard.glb` (a bent glowing splinter in a broken iron cap with bound
cord, 280 tris) with its glowing surface tinted by `Forge.shard_color(id)`; the label, halo and beam take the same
colour. Everything else still drops as before.

## Tools
`tools/shot_motion.gd --set=hero|attacks|attacks2|deaths|creatures|creatures2|bosses|props [--frames=N] [--low]`
renders contact sheets (rows = motions, columns = evenly spaced frames) to `/tmp/motion_<set>.png`, printing the
row labels. Regenerate the two props: `cd tools/blender && blender -b -P gen_props.py -- notex only=shard,ws_marker`.
