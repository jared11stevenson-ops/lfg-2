# Requests from the qa helper (round 3: playtest, bugs, balance, combat feel)

The playtest bot (`tools/playtest.gd`, see docs/BALANCE.md for how to run it) played 80+ full roads
headless and a screenshot pass at 2340x1080. Everything below is outside the files qa owns; each item has
the exact place and a drop-in fix. Ordered by player impact.

## Bugs

1. **Numbers show as "3.0" after Continue** - core/game.gd `load_game()` (line ~115). JSON turns every int
   into a float, so after a reload the HUD draws `str(c.level)` as "3.0" (ui/hud.gd:204), skill points as
   "1.0" (hud.gd:222), silver as "120.0" (hud.gd:425), and `profile.tier_max`/`cycle`/`buildings` are floats
   too. Fix: normalise right after `profile = p`:
   ```gdscript
   for k in ["version", "silver", "tier_max", "cycle", "road_seed", "deaths", "runs", "total_kills"]:
       if profile.has(k): profile[k] = int(profile[k])
   for d in [profile.mats, profile.buildings, profile.bosses]:
       for k in d: d[k] = int(d[k])
   for m in profile.meals: m.roads = int(m.roads)
   var c = profile.char
   if not c.is_empty():
       for k in ["level", "xp", "points", "respecs", "kills", "unspent_stats"]:
           if c.has(k): c[k] = int(c[k])
       for it in c.bag + c.equip.values() + profile.stash:
           for k in ["ilvl", "q", "req", "hands", "value"]:
               if it.has(k): it[k] = int(it[k])
   ```
   (The bot's save/load round trip is otherwise clean: same profile before and after, the refuge rebuilds
   from it and the next road plays normally.)

2. **First road can roll the hardest tier-1 boss** - core/game.gd `gen_roads()` (line ~318). Tier-1 roads
   pick pines or crypt at random; crypt's Pale Count is the strongest tier-1 boss (vessels + leech) and was
   the #1 killer of new characters in every batch. Make the very first road a pines road:
   ```gdscript
   var biome: String = avail[r.randi() % avail.size()]
   if profile.runs == 0 and i == 0: biome = "pines"
   ```

3. **Ambush rooms are a tier-1 death trap** - world/dungeon.gd:722 `"ambush": _spawn_pack(r, 1.5); _spawn_pack(r, 1.0)`.
   In pines that is up to ~12 Hollow Wolves at once on a level-1 character (a bot Judge died in 20 s, 2 kills).
   Scale with tier:
   ```gdscript
   "ambush": _spawn_pack(r, 1.0 + 0.1 * mini(tier, 5)); _spawn_pack(r, 0.6 + 0.08 * mini(tier, 5))
   ```

4. **Kill credit lost when a revive fails** - world/dungeon.gd is fine, but `Enemy._try_revive()` calls
   `Game.world.on_enemy_killed(self)` without `on_kill` for the player. Fixed in actors/enemy.gd by qa (no
   action needed) - listed so the lead knows the flask-charge/XP path changed there.

5. **FSR warning on every launch** - core/game.gd:47 `apply_settings()`: FSR1 is Forward+-only, the project
   runs the Mobile renderer, so Godot prints "FSR1 3D scaling is only available when using the Forward+
   renderer" and silently falls back to bilinear. Use bilinear on Mobile:
   ```gdscript
   var fsr_ok = ProjectSettings.get_setting("rendering/renderer/rendering_method", "") == "forward_plus"
   vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (q < 2 and fsr_ok) else Viewport.SCALING_3D_MODE_BILINEAR
   ```

6b. **Boss-room exit stone can spawn in a wall** - world/dungeon.gd:999
   `Interactable.new().setup("altar_exit", pos + Vector3(0, 0, 4), {})` uses the boss's death position + 4 m
   with no floor check. When the boss dies near the arena edge the altar lands in/behind the wall; the bot
   could not get closer than 2.7 m in 2 of 28 roads (a human may get the prompt at 3.5 m, or may not) and had
   to walk back to the start stone. Fix:
   ```gdscript
   var apos = clamp_to_floor(pos + Vector3(0, 0, 4))
   if apos.distance_to(boss_room_center) > 9.0: apos = clamp_to_floor(boss_room_center.lerp(pos, 0.5))
   var ex = Interactable.new().setup("altar_exit", apos, {})
   ```

## First-hour design asks (recommended, not bugs)

6. **Death wipes every early upgrade** - core/game.gd `end_run_death()` (line ~377). New characters die a
   few times in the first hour; each death deletes all unsecured run items, so the classes that die most
   never get the gear that would stop them dying (the bot's Watchman/Shepherd stayed in starting gear for
   4 roads before the balance pass). Suggest: the first 3 runs of a character keep their items
   (`if profile.runs <= 3:` treat every run item as secured), or auto-secure the best item found.

7. **Area level jumps 4 per tier** - core/data.gd `area_level()`. A character who beats tier 1 at level 4
   faces area 5 (boss level 7) next; it works because gear spikes, but a +3 step would smooth it.
   (Not changed: affects every number in the game.)

## Look (seen in the 2340x1080 screenshot pass, /tmp/qa/shots_*.png, /tmp/qa/gshots_*.png)

8. **`Fx.ring` is a filled, emissive disc** - core/fx.gd `ring()` (CylinderMesh, alpha 0.55, emission 2.0).
   Every buff cast, slam, nova and stagger draws a solid bright plate that blooms to white under the hero
   (gshots_04/11/18/24). A thin band reads as a shockwave and costs less fill: use a `TorusMesh`
   (`inner_radius = 0.86, outer_radius = 1.0, rings = 24, ring_segments = 4`) scaled flat
   (`m.scale = Vector3(r, 0.15, r)`), emission 1.2. qa already shrank/darkened the two rings it owns
   (buff cast in core/skills.gd, boss stagger in actors/enemy.gd).
9. **Note/codex text panel is mostly empty** - main.gd `show_text()`: 1240x500 rich text for a two-line
   postcard (shots_05). Let it size to content (`fit_content = true`, min height ~200).
10. **Camera vs boss-ring pillars** - in a few boss shots a ring pillar fills the right third of the screen
   (flash_on.png). The spring arm already collides with layer 16, but `cam.h_offset = 0.7` shifts the view
   sideways after the arm test; a pillar just right of the arm is not caught. Either test the arm with a
   0.7 m wider shape, or fade props between camera and hero (lead/world).

## Wiring (nothing required)

- New combat feel lives entirely in actors/ (input buffer, touch aim assist, swing timing, stagger, tell
  flash). Nothing to wire. Touch aim assist only runs when `Game.touch` is true.
- `tools/playtest.gd`, `tools/playtest_revive.gd` are standalone `--tool=` scripts.
