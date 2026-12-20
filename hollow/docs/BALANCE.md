# Balance notes (QA, round 3)

Goal for the first hour on a phone: the first road is winnable by every class without perfect play, the
first boss is a real but fair test, and loot upgrades arrive often.

## How the numbers were measured

`tools/playtest.gd` plays the real game flow headless (`--fixed-fps 60`, ~6x real time) with touch
controls on: new character per class -> refuge -> milepost -> road -> rooms by the dungeon AStar -> fights
with the class kit, flasks, loot, chests, cages, notes, shrines -> boss -> extraction (or death) -> refuge,
where it equips upgrades (by actually equipping and measuring damage x effective life), allocates passives,
upgrades buildings, eats a meal, salvages junk and does a save/load round trip -> next road.

The bot is deliberately mediocre: it dodges a telegraphed attack 55% of the time, steps out of a ground
circle ~70% of the time, looks away from a gaze 70% of the time, drinks at 42% life, never kites with
dashes, and always takes the highest-tier road offered. Batch = 7 classes x 4 roads; road 2 of the first
class in each process is a forced "abandon the road" death to test the death flow (excluded below).

```
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest.gd --touch --runs=4 --tag=x --classes=nazarite,shepherd
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest.gd --touch --gauntlet=pale_count,maw_of_many --classes=judge
xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 --fixed-fps 30 -- --tool=res://tools/playtest.gd --touch --shots ...
```
Output: `QA ...` lines, `/tmp/qa/<tag>.json` (every run, per-room damage, damage by source creature,
time-to-kill per creature, boss fights, stuck events, save/load checks), screenshots in `/tmp/qa/`.
`tools/playtest_feel.gd` and `tools/playtest_revive.gd` are fast pass/fail checks.

## Results by batch

| batch | change | roads extracted | first road won (of 7 classes) | tier-1 boss TTK | tier-2+ boss TTK |
|---|---|---|---|---|---|
| c1 | baseline | 10 / 27 (37%) | 1 | 32 s | 12 s |
| c2 | balance v1 | 17 / 26 (65%) | 4 | 40 s | 21 s |
| c3 | v2 + bot steps out of circles | 19 / 26 (73%) | 2 | 33 s | 24 s |
| c4 | v3 tier scaling | 20 / 26 (77%) | 5 | 24 s | 26 s |
| c5 | v4 coffins 70 hp, drain range -1 | 21 / 27 (78%) | 4 | 48 s | 35 s |
| c6 | v5 Moon Alpha bites slower (3 roads per class) | 17 / 20 (85%) | 4 | 56 s | 53 s |
| c7 | + boss entrance-move fix, immune-target fix | 21 / 26 (81%) | 5 | 26 s | 38 s |
| c8 | + frail-calling start life (Prophet, Exorcist, Shepherd, Watchman only) | 12 / 14 (86%) | 2 of 4 (casters still lose road 1 to the boss) | 30 s | 17 s |

Baseline problems the bot found:
- Shepherd and Watchman (attack-based ranged kits) won 0 of 8 roads: ~31-38 damage/s at level 1 against
  85-97 for Prophet/Exorcist, the lowest life in the game, and no ranged weapon upgrades early (only 2 of
  the 18 weapon bases are ranged below item level 6, and weapons drop for any class).
- The Pale Count (crypt, offered on the very first road) killed 9 characters: 100% life-leech on his bite and
  drain, coffins that heal him 1.2%/s, 14-18 bolt rings. Moon Alpha's 0.3-0.4 s leaps killed casters.
- Ambush rooms near the start: one Judge died 20 s into the road with 2 kills (see docs/requests/qa.md #3).
- Once a character had a few rares, tier-2/3 bosses died in 10-17 s.
- Deaths delete run loot, so classes that die never get the gear that would stop them dying
  (request #6).

## Changes

### Player (actors/player.gd)
| what | was | now | why |
|---|---|---|---|
| base life | 70 + 13/level | 92 + 14/level | level-1 life was 128-168; one boss combo took half of it |
| life flask | 45% | 50% | a flask should undo one mistake |
| class start node (core/passives.gd) | +20 life | +20 life, +2.5 per Might below 18 (Prophet +45, Shepherd/Watchman +35, Exorcist +30) | casters died to the first boss's first combo |

### Skills (data/skills.json)
| skill | was | now |
|---|---|---|
| Smooth Stone (Shepherd) | 1.0x weapon | 1.3x |
| Scatter Stones | 0.6x | 0.7x |
| Bolt Shot (Watchman) | 1.1x | 1.35x |
| Jawbone Cleave (Nazarite) | 1.1x | 1.2x |
| Judgment Strike (Judge) | 1.2x | 1.3x |
| Reap (Horseman) | 1.0x | 1.15x |
| Call Fire (Prophet) | 22-38 fire | 19-32 |
| Rebuke (Exorcist) | 16-28 holy | 14-25 |

### Starting weapons (data/items.json bases)
Jawbone 7-12 -> 8-14, Hide Sling 5-9 -> 8-13, Arming Sword 8-13 -> 9-14, Hand Crossbow 6-11 -> 9-15,
Reaper's Scythe 10-17 -> 11-19 (spell classes start at ~85-97 dps, attack classes were at 31-47).

### Loot (core/items.gd)
Smart loot: a dropped weapon rolls from bases that match the wielder's melee/ranged kit 55% of the time
(otherwise any base, as before). Ranged characters now find usable weapon upgrades in the first hour.

### Creatures (data/creatures.json)
| creature | was | now |
|---|---|---|
| Hollow Wolf | 8 dmg | 7 |
| Bloater death burst | 4.0 m, 1.6x | 3.2 m, 1.2x |
| Wendigo | 18 dmg, leap windup 0.4 s | 15 dmg, 0.5 s |

### Bosses (data/bosses.json, actors/boss.gd)
| boss | changes |
|---|---|
| Pale Count | life 1700 -> 1300, dmg 24 -> 21, bite leech 1.0 -> 0.5, drain leech x0.55, dps x0.8, range -1 m, bolt rings 0.7 -> 0.55, phase-2 thralls 2 -> 1, coffin regen 0.4% -> 0.25%/s each, Blood Coffin life 90 -> 70 |
| Antlered One | life 1500 -> 1400, dmg 22 -> 20 |
| Moon Alpha | life 1300 -> 1250, dmg 24 -> 21, speed 4.8 -> 4.4, leap windups +0.15 s (0.6/0.4 -> 0.75/0.55), bites cd 1.0/0.8 -> 1.3/1.1 with windup >= 0.4 s, bleed chance -0.2, phase-2 bite leech 1.0 -> 0.5 |
| Maw of Many | life 2100 -> 1900, dmg 24 -> 21 |
| Keeper of the Tally | life 4200 -> 3600 |
| tier scaling (boss.gd `TIER_HP`/`TIER_DMG`) | tier 1: life x0.82, dmg x0.86; tier 2: life x1.2; tier 3: x1.35; tier 4+: x1.45 |

## Combat feel (actors/)
- Touch input: skills now fire on touch regardless of mouse capture (`Player._pressed` required a captured
  mouse - on a phone that is not guaranteed and every skill button could do nothing).
- Input buffer (0.35 s): a skill tapped during a swing, dodge or dash fires the moment it ends.
- Melee swings connect at 42% of the cast instead of 50%; moving cancels the last 30% of the recovery once
  the hit is out (only when no skill is held, so it is not an attack-speed exploit).
- Touch aim assist: casts snap to the best foe in a 60 degree cone around the camera's facing (anything
  within 2.6 m counts from any side), range 7.5 m for melee kits and the skill range for ranged ones, sticky
  on the last target. The player already auto-faces the aim direction on cast.
- Heavy hits (>= 22% of a creature's life, or a crit >= 12%) stagger: the windup is cancelled, a 0.3-0.6 s
  recovery, and a shove scaled by the hit and the creature's size. Light hits do not interrupt.
- Bosses break poise every 12% of their life taken: the attack they are winding up is cancelled
  ("Staggered!", gold ring), except a phase's entrance move.
- Heal numbers on the hero only show heals of at least 3 (or 1.5% life); leech/regen "+1" spam is gone.
- Telegraph "tell": melee/leap/charge windups flash hot orange at the half-way point, so 0.3 s bites read
  on a small screen.

## Bugs found by the bot and fixed (files qa owns)
- **Boss phase entrance moves repeated all phase** (actors/boss.gd `_enter_phase`): the one-time "enter" move
  was added to the rotation with its JSON `cd: 0`, so the Antlered One re-howled wolves, the Pale Count
  re-summoned bats, Mother of Stone re-summoned widows and the Tally Keeper re-summoned statues/nobles for
  the whole phase (5 bat swarms around the Count at once). Now a one-shot.
- **Projectile auto-target pulled shots onto an immune boss** (core/skills.gd `best_target`, player aim
  assist): while the Pale Count's coffins stood (boss takes x0.08) bolts snapped to him instead of the
  coffin being aimed at; Watchman fights lasted 150-260 s. Immune targets are now deprioritised; the same
  fight takes ~40 s.
- **Touch skills could do nothing** (actors/player.gd `_pressed`): required a captured mouse.
- **Enemies walked into prop colliders** (actors/enemy.gd `_steer_to`): the "path is clear" ray ignored
  layer 16 (crates, boss-ring pillars) although enemies collide with it; also no path when either end
  stood on a wall-edge cell. Ray now tests 1|16, path falls back to floor-clamped ends, and an enemy that
  stays stuck sidesteps for 0.7 s.
- **Script error on enemy death** (actors/enemy.gd/boss.gd `_on_death`): `last_hit_by`/owner could be a freed
  ally -> "Left operand of 'is' is a previously freed instance". Guarded; `foes()` filters freed nodes.
- **Grapple threw creatures into props** (core/skills.gd Wrestle): throw ray now tests props too and the
  landing spot is clamped to the floor.
- **Kill credit on a failed revive** (actors/enemy.gd `_try_revive`): now calls `on_kill` too.
- **Hit flash turned bodies into white cut-outs** (actors/rig.gd): opaque unshaded overlay; now an additive
  tint (alpha 0.38, bosses 0.22) so the model stays readable while being hit several times a second.

Checked and fine: revive/dissolve (tools/playtest_revive.gd: phys kills revive with their own materials,
burned ones never revive and dissolve, kill credit once), death flow (abandon/death -> summary -> refuge,
unsecured items and run silver lost), extraction (start stone and boss altar), save/load round trip after
every road (identical profile apart from int->float, see request #1), Custodian breakers, coffins, maw
windows, gaze, Tallyman at dread 100.

## Still rough
- Prophet is the most fragile class (lowest life, low might); deaths are mostly to Moon Alpha's bite combo
  and Pale Count. The bot never uses Chariot Dash defensively; a human will.
- Tallyman (dread 100) arrives in long runs (stalled boss fights); 53 dmg melee at area 5 - intended pressure
  but brutal for a level-5 character.
- Mother of Stone (tier 4) and the Keeper of the Tally were only tested in the gauntlet with generated gear:
  2 of 3 classes died to each.
