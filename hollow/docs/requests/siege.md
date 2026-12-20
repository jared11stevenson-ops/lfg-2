# siege (v0.5 Night Siege rules, AI targeting, HUD, tests) — notes and requests

## What the siege side provides
- `core/siege.gd` (class `Siege`, no autoload). `Siege.current` is the live night (or null). Phases: `dusk -> prep -> wave -> lull -> ... -> dawn -> done`.
  Static helpers: `Siege.state()` (profile.siege with defaults), `Siege.due()`, `Siege.on_road_done(summary)`, `Siege.is_shaken(sid)`,
  `Siege.begin(refuge, main, test=false)`. Instance: `busy()`, `in_prep()`, `is_lit(pos)`, `pick_target(enemy)`, `knock_at(pos)`, `close()`.
- Started from `main.go_refuge()` (not from Refuge itself, so refuge.gd needs no change): when `Siege.due()` it calls `Siege.begin(r, main)` and
  returns early (no intro text). `main._on_run_done` counts roads down. The node is a child of the refuge; its HUD (`ui/siege_hud.gd`,
  class `SiegeHud`) lives on main.ui and is cleaned up by `_clear_world()`.
- Rules data: `data/siege.json` (cadence, phase times, ward costs/radii, creature pools by tier, elites, wave budget, tower, wards' dps,
  infirmary/lull heals, rewards, loss share, fortify, the first-siege and boss-night dialogue lines, dawn lines).
- Targets the night attacks are `SiegeTarget` actors (`actors/siege_target.gd`) on the player's team: one per palisade segment (feeds
  `Segment.set_damage(frac)`), one per survivor at `post_points()` (follows the NPC rig; downed = lies flat, NPC stops wandering;
  infirmary gets them up between waves), the hearth at `hearth_point()`, and an invisible off-team anchor per ward for The Knocker.
- Profile: `profile.siege = {count, wins, marks, next_in, rank, shaken, shaken_roads, knocker}` (Game.ensure_siege() on load; new profiles
  get it in new_profile). The Knocker's kills go to `profile.siege.knocker`, NOT `profile.bosses` (that one feeds the story's "lords" steps).

## Requests
1. (done by nightart) brazier lights freed from `flicker` no longer error in `Refuge._process`.
2. **nightart / Refuge.on_enemy_killed / spawn_creature** — siege creatures with `summon`/`howl` abilities (and the "summoner" elite)
   get `null` from `Refuge.spawn_creature`, so they summon nothing at the refuge. That is fine for now (the pools avoid most summoners).
   If summons are wanted at night: `spawn_creature` could `return Siege.current.spawn(cid, -1)` when a siege is busy (it returns an
   Enemy with siege targeting). Kills/XP are counted by the Siege through the Enemy `died` signal, so `on_enemy_killed` can stay empty.
3. **lead / Siege Marks** — marks are earned (1 per won night, 2 on boss nights) and can be spent in prep on "Bank the hearth"
   (2 marks: +35% hearth life for the night). A proper Siege Mark shop (permanent ward upgrades, gate tiers) would fit v0.6+.
4. **lead / story** — the first siege plays `siege_first` (lines in data/siege.json) through `Story.play_lines`, and the first boss night
   `siege_boss`. If you want a chapter step that mentions sieges, data/story.json is not mine: a step like
   `{"goal": "Hold the refuge through a night", "check": {"type": "siege_wins", "n": 1}}` would need `Story.check` to read
   `Game.profile.siege.wins` — that case is already in core/story.gd (`"siege_wins"`), so only the story.json step is needed.
5. **lead / playtest** — `tools/playtest.gd --siege=N` plays N nights per class; campaign runs also play any siege that falls due.

## Balance (tools/playtest.gd --siege, tier 2, char level 6, wall tier 1, 5 survivors at tier 1 buildings)
- Normal nights (budget 6 + 3/wave, creatures at the player's level, spawn gap 0.9-1.7 s, lull: +25% life and 1 flask):
  12 of 12 won across all 7 callings (s2-s4), 65-675 damage taken, 0-1 flasks, hearth 93-100%.
- Boss nights (5 waves, The Knocker hp 1900 x (1.15 + 0.12 x tier) at level+2, dmg 21): 9 of 10 won after the straggler fix
  (one Shepherd death in wave 4), Knocker killed in 57-240 s, 300-1200 damage taken. Before the fix one night timed out: an imp
  strafing outside the wall never came in (now: creatures outside the wall don't target the player through it, and loiterers are
  drawn in through their gate).
- First tuning (budget 6 + 3.5/wave, no lull refill, spawn gap 0.7-1.4 s) lost 4 of 6 normal nights to player deaths (1000-1500 damage,
  mostly shambler crowds at a breach): too hard. Then -1 level / budget 5 + 2.4 was too easy (34-495 damage). Current values sit between.
