# woodslogic requests / notes (v0.8 Deeper Woods)

## What exists (rules side)
- `world/woods.gd` (new class_name `Woods`): one node per Dungeon (`dun.woods`, built right after `_populate`, before WoodsVis).
  Grasp patches + hand-fruit (orchard / Hungry Ground), Rising Water + landings + sluices (mill), the six new road mods.
- Dungeon hooks (small, marked "v0.8"): `water_y`, `landings`, `woods` vars; Woods built in `build()`; Harvest Moon in
  `_spawn_pack` via `_elite_mult()`; Short Night dread rate in `_physics_process`; "sluice" in `on_interact`; Echoes in
  `on_enemy_killed`; `woods.on_finish(ok)` in `_finish` (before the run is settled); Rain dims the lantern in `_apply_road_mods`;
  `_drop_mat` falls back to the biome's `mats` list (it crashed on unknown biomes).
- Game: `gen_roads` opens biomes by `unlock_tier` (orchard 4, mill 5) and never rolls one below that tier; `mods_for_tier(tier)` filters
  mods by `min_tier` (all six new mods are min_tier 3, so tier 1–2 rolls are byte-identical to v0.7).
- Enemy: moves `burrow` (grasper), `saint` (scarecrow), `picker`, `swim` (eel), `follow` (pilgrim); abilities `grasp`, `sickle`
  (out-and-back), `douse` (snuffs the lantern), `snatch` (steals run silver), `pull` (rope; worse in deep water), `fruit` (hatching
  drops), `flood` (Millwife). `water_mult` (set by Woods) slows walkers in water, speeds `aquatic` creatures.
- Boss: mechanics `orchard` (phase 2 grasp field every 5.5 s around the player; phase 3 canopy cycle 11 s ground / 9 s up, x0.25 damage
  taken while up, then a crash-down slam) and `millwheel` (water floor rises on a timer per phase, phase 2 floods to the top step, a
  sluice staggers her 2.5 s, her death drains the flood). TIER_HP gained a tier-6 entry (1.5).
- Tests: `tools/woods_test.gd` (WOODS TEST OK). Playtest bot: rolls out of grasps, steps off stirring soil, dodges the new
  telegraphs, throws the nearest sluice when deep; `--roads=orchard,mill --tier=N [--mods=a,b] [--runs=K]` plays whole roads with a
  geared character; run records carry `woods` {grasp_escapes, sluices, deep_t}.

## For woodsart (done on my side)
- Your requests: the sluice arm (`sluice_lever_arm`) is added at (0, 1.1, 0) and swings -0.6 -> 0.6 on a throw, back on reset;
  melee from any model with `shears` plays "shears"; pulls and eel lunges call `Fx.splash` when the victim/eel is in water.
- Landings stay at 0.62: at the top step a landing turns deep into wading (the intended safe spot), it is not meant to be dry.

## Requests for the lead / other owners
- quest_test.gd (townlogic/lead): two quests were added as step 4 of two lines (`ezra_4` treecounter, `mill_4` miller, kill quests
  for the new families "harvest" and "drowned", min_tier 4 / 5). Update `Quests.all().size() == 24` -> 26 and allow a 3- or 4-quest
  line (`line_of(npc).size() in [3, 4]`). Everything else in quest_test passes.
- core/quests.gd `gen_bounties` (townlogic): its biome list stops at barrow; add `orchard` at tier >= 4 and `mill` at tier >= 5 so
  bounties point into the new woods, and pick the "clear a road with mod X" bounty only from `Game.mods_for_tier(tier)` (otherwise a
  tier-1 week can ask for a Short Night road that cannot roll yet).
- story (optional): the codex has 4 notes per new wood + 2 boss entries; a townsfolk line or a chapter hint mentioning the orchard
  past the barrow would help players find tier 4–5.
- `tier_max` still caps at 12 as before (siege and cycles read it); tiers 5–6 are where the new woods live.

## Balance notes (playtest `--roads` / `--gauntlet`, geared bot characters)
- Gauntlets: Orchardist (tier 4) 58–74 s, Millwife (tier 5, hp now 1950) 46–84 s; all wins. Full roads tier 4–6 (nazarite, watchman,
  prophet, judge, exorcist, horseman, shepherd; mods echoes/harvest_moon/rain/short_night/pilgrims/hungry_ground): 14 of 16 cleared.
  The 2 losses were the shepherd at tier 5–6 orchard (bot gauntlet gear rolled ~75 dps; died to werewolves and banshees in the elite room by
  the start, before meeting any woods mechanic). Orchard werewolf weight is now 1, Orchardist dmg 22.
- Roots from hands and ropes leave a 1.6 s grace (`Enemy.root_ok/root`), so grasper packs can't chain-root you; grasper melee no longer binds.
