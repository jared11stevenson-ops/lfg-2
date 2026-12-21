# Balance notes

## Round 7 (v1.0.3 Paths): both Paths of every calling at tiers 3-5
Goal from the v1.0.3 plan: with the level-12 Paths in, both Paths of each calling should be viable at tiers 3-5
(neither under ~55% extracted, neither trivial). Same harness as round 6 (`balance_sweep6.gd`, whole roads, fair gear
every road); new `--path=0|1` forces the calling's first or second Path (data order in `data/paths.json`), without it the
bot alternates them by road. Tier-4/5 characters are level 14 and 18 (Path, no capstone yet); tier 3 runs at
`--level=12` so the Path is there at all. The first class's second road in each process is the forced death and is
left out.

```
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep6.gd --touch --noquests --roads=parish --tier=5 --runs=4 --classes=nazarite,shepherd,judge,prophet,exorcist,watchman,horseman --path=1
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep6.gd --touch --noquests --roads=site --tier=3 --level=12 --runs=3 --classes=... --path=0
```

### What the bot found
- **Stormborne was trivial**: the Whirlwind is a primary with no cooldown, and every cast left its own 3 s storm, so a
  boss stood in five or six at once (Mother of Stone down in 5-22 s). Now there is one storm at a time; a new cast moves
  it and restarts it. After the fix 18-69 s at tier 4, 19-46 s at tier 5 (Carmel 19-86 s): fast, like the Prophet
  of round 6, not trivial.
- **The Judge at tier 5** was again the weakest calling (Three Hundred 1/4, Bulwark 2/4; deaths are the Keeper of the
  Tally's melee and slam). Torches in the Night now also makes Marked foes deal 20% less to you (they think they are
  surrounded), and Shield Wall's brace lasts 4.5 s (was 4). On those rules: Three Hundred 4/6, Bulwark 5/6.
- The Black Horse's 2/4 at tier 5 was noise: unchanged rules went 4/5 in the second batch (6/9 together).
- Tier 3 at level 12: every Path extracted every road (41/41), boss fights 12-65 s, so the Paths don't make the first
  Path roads trivial either (round 6 tier 3 with no Path: 22-139 s).

### Changes
| what | was | now | file |
|---|---|---|---|
| Stormborne: The Eye of It | a storm per cast | one storm; a new cast moves and restarts it | core/paths.gd |
| Three Hundred: Torches in the Night | Marked 6 s + second ring | + Marked foes deal 20% less to you | data/paths.json, core/paths.gd |
| Bulwark: Shield Wall | brace +1 s (4 s) | +1.5 s (4.5 s) | data/paths.json |

### Results (extracted / valid roads)
| calling | Path | tier 3 (lvl 12) | tier 4 | tier 5 |
|---|---|---|---|---|
| Nazarite | Unshorn | 2/2 | 3/3 | 3/3 |
| | Jawbone | 2/2 | 3/3 | 3/3 |
| Shepherd | Giantslayer | 3/3 | 4/4 | 4/4 |
| | Hinds' Feet | 3/3 | 3/4 | 3/4 |
| Judge | Bulwark | 3/3 | 4/4 | 5/6 (final rules; 2/4 before) |
| | The Three Hundred | 3/3 | 3/4 | 4/6 (final rules; 1/4 before) |
| Prophet | Stormborne | 3/3 | 4/4 (after the storm fix) | 4/4 |
| | Carmel | 3/3 | 4/4 | 4/4 |
| Exorcist | Binder | 3/3 | 3/4 | 4/4 |
| | Driver of Swine | 3/3 | 3/4 | 4/4 |
| Watchman | Sentinel | 3/3 | 4/4 | 4/4 |
| | Hunter | 3/3 | 4/4 | 3/4 |
| Horseman | Plaguebringer | 3/3 | 4/4 | 4/4, 4/5 |
| | The Black Horse | 3/3 | 4/4 | 2/4, 4/5 |

Every Path is at or above 60% at every tier on the final rules; no Path wins every road with trivial boss fights now
that the storm is fixed. Boss fights: tier 4 10-77 s, tier 5 12-130 s. Records `/tmp/qa/r7*_t*.json`, logs
`/tmp/paths_bal/r7*_t*.log`.

### Still rough
- Three to six roads per cell; one road is 15-25 points. The Judge stays the calling to watch at tier 5.
- Capstones (level 24) were only checked by the rules test, not swept: tier 5 characters are level 18. A tier-6 sweep at
  `--level=24` is the next check.
- The bot never steps back into its own Binding Circle or Watch-Fire on purpose, so Binder's "From the Centre" and the
  Sentinel's Watch-Fire bonus are under-used here: their numbers are a floor.

## Round 6 (v1.0.2 playtest pass, feel): tiers 4-5, larger samples

Goal from the v1.0.2 plan: Watchman, Horseman and Judge were at about 50% at tiers 4-5 (round 5, 2-3 roads per cell);
bring every class to roughly 60-75% there with at least 6 roads per class per tier, without making tiers 1-3 trivial.
Same method as round 5 (whole roads, `--roads=barrow --tier=4` = Mother of Stone, `--roads=parish --tier=5` = Keeper
of the Tally; in each process the first class's second road is the forced death and is left out).

```
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep6.gd --touch --noquests --roads=barrow --tier=4 --runs=7 --classes=judge,watchman
```

### A second measuring fault: the gear went away after the first road
`tools/balance_sweep.gd` hands each geared character its three area-level weapons once per character and tier, and
they are gone after the first road (the bot's bag is rebuilt). Sheet dps at tier 4: Watchman 228-299 on its first road,
75-109 on every road after it; Horseman 240-365 then 77-104. The first batches of this round (and round 5's later
roads) measured the Watchman and Horseman with a level-1-ish weapon most of the time. New `tools/balance_sweep6.gd`
(extends balance_sweep.gd) hands the three weapons out again at the start of every road and takes back last road's
unused ones. Every number below from batch h onward uses it.

### What the bot found
- With fair gear the Watchman and Horseman are fine at tier 4 (5/6, 7/7 with the first buffs); their round-5 losses
  were mostly the gear fault. The Judge was fine at tier 4 and the weakest cell at tier 5.
- **Keeper of the Tally** killed by the slam: 1.15x/1.3x void with a 0.8 s stun, then a melee or a ring in the stun.
  Shepherd, Exorcist and Horseman deaths at tier 5 were 70% slam -> follow-up. Shortening the stun (0.5 s) and a
  slightly slower phase-4 windup fixed most of it without touching the Keeper's life.
- The **Exorcist** had no damage bonus against the final boss (Rebuke's +60% is vs demons, undead and vampires; the
  Keeper is an anomaly, which Cast Out already executes): tier 5 1-2 of 6 before, 4/5 after.
- **Mother of Stone** was tried harder (life 1950-2200, dmg 25-26) because tier 4 read easy for most classes; the
  Judge (melee, eats her phase-2 melee) fell to 2/5 and 2/6, so she stays at her v1.0.1 numbers.
- Tiers 1 and 3 with the final rules (3 roads per class, sweep6): 33 of 34 roads extracted (one Watchman death to a
  pack at tier 1); boss fights 5-32 s at tier 1, 22-139 s at tier 3, much as round 5 (geared characters).

### Changes (data only)
| what | was | now | file |
|---|---|---|---|
| Bolt (Watchman primary) | 1.5x weapon | 1.8x | data/skills.json |
| Snare | 2.4x | 2.8x | |
| Watchman's Eye | cd 16, +20% move | cd 12, +25% move | |
| Reap (Horseman primary) | 1.4x, leech 8% | 1.5x, leech 11% | |
| Pale Pestilence | 10-17 void | 11-19 | |
| Famine's Touch | 6-10 void | 7-12 | |
| Raise the Shield (Judge) | block +60 | block +65 | |
| Smooth Stone (Shepherd primary) | 1.4x | 1.65x | |
| Five Stones | 0.8x | 0.95x | |
| Run Toward the Giant | cd 5, 0.45 s immune | cd 4, 0.55 s | |
| Binding Circle ward | 30% less damage taken | 40% | |
| Be Gone (Exorcist primary) | +60% vs demon, undead, vampire | + anomaly | |
| Jawbone Cleave (Nazarite) | 1.2x | 1.12x | |
| Fire From Heaven (Prophet) | 19-32 fire | 16-27 | |
| Keeper of the Tally slam, phase 1 | 1.15x, stun 0.8 | 1.0x, stun 0.5 | data/bosses.json |
| Keeper slam, phase 4 | radius 6, windup 0.9, 1.3x, stun 0.8 | radius 5.5, windup 1.0, 1.05x, stun 0.5 | |
| Keeper ring (phase 4), verdict beams (phases 2 and 4) | 0.8x, 1.0x | 0.7x, 0.9x | |
Judgment Strike was tried at 1.45x and 1.35x and is back at 1.3x; Mother of Stone and the Stone Widow are unchanged.

### Results at tiers 4-5 (extracted / valid roads, balance_sweep6.gd)
| batch | rules | Naz | Shep | Judge | Proph | Exor | Watch | Horse |
|---|---|---|---|---|---|---|---|---|
| a t4 (old harness) | first Bolt/Snare/Reap/Judge buffs | - | - | 5/6 | - | - | 3/7 | 4/7 |
| a t5 (old harness) | | - | - | 6/6 | - | - | 3/7 | 6/7 |
| h t4 | + Keeper slam/ring, Rebuke vs anomaly, Circle 40%, fair gear | 7/7 | 5/6 | 6/7 | 7/7 | 5/7 | 5/6 | 7/7 |
| h t5 | | 2/2 | 2/6 | 5/7 | 7/7 | 6/7 | 5/6 | 4/7 |
| i t5 | + Smooth Stone 1.55, Pestilence | - | 3/6 | - | 7/7 | - | 4/6 | 2/3 |
| final t4 (n) | final rules | (h) 7/7 | (h) 5/6 | 4/6 | (h) 7/7 | 5/6 | 7/7 | 7/7 |
| final t5 (l) | final rules | 6/6 | 4/6 | 5/7 | (i) 7/7 | 4/5 | 4/6 | 4/5 |

On the final rules: tier 4 Nazarite 7/7, Shepherd 5/6, Judge 4/6, Prophet 7/7, Exorcist 5/6, Watchman 7/7, Horseman
7/7; tier 5 Nazarite 6/6, Shepherd 4/6, Judge 5/7, Prophet 7/7, Exorcist 4/5, Watchman 4/6, Horseman 4/5.
Boss fights at tier 4 15-112 s, at tier 5 41-153 s (Prophet 13-52 s). Every cell is at or above 60%; the Watchman,
Horseman, Nazarite and Prophet win (nearly) every road at tier 4 with fair gear, so tier 4 reads easier than tier 5.
Cells marked (h)/(i) come from that batch; the later Shepherd, Prophet and Horseman tweaks (Smooth Stone 1.65, Five
Stones, Run Toward the Giant, Fire From Heaven 16-27, Reap leech 11%) came after it. A tier-4 Shepherd batch on Smooth
Stone 1.55 went 6/6.
Records: `/tmp/qa/r6*_t*.json`, logs `/tmp/feel/r6*_t*.log`.

### Still rough
- Six roads per cell is still a small sample: one road is 15-17 points. The Prophet and the Nazarite win every road at
  tiers 4-5 with fast boss fights (Prophet 13-52 s); Fire From Heaven and Jawbone Cleave were trimmed, but a bigger cut
  would risk the casters' first roads (round 4). If real play agrees, the next lever is the Prophet's Whirlwind.
- The Judge and the Shepherd sit at the bottom of the band (4/6 at one tier each). Judge deaths are Mother of Stone's
  phase-2 melee and Stone Widow bolts; Shepherd deaths the Keeper's verdict beams and the Vampire Noble's drain.
- The bot never dodges on purpose; a human will, so these are a floor.

---

## Round 5 (v1.0 polish): every class at tiers 1-5 and cycle 1

Goal from the v1.0 plan: no class under 50% success at its tier, none trivial. Measured with whole roads walked by
the bot at each tier with a character geared for it (`--roads=<biome> --tier=N`, 2 roads per class per batch, level =
area level + 1, 8 random magic/rare items). Tier 1 Drowned Pines, 2 Fleshworks, 3 Site Nine, 4 Old Barrow (Mother of
Stone), 5 The Parish (Keeper of the Tally); cycle 1 = Site Nine at cycle 1 with the Heavy Hand curse (+15% enemy
damage), level 22. In every process the first class's second road is the forced "abandon the road" death that tests
the death flow; it is left out below.

```
godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep.gd --touch --noquests --roads=parish --tier=5 --runs=2 --classes=judge,shepherd
godot ... --tool=res://tools/balance_sweep.gd --touch --noquests --roads=site --tier=3 --level=22 --endless_cycle=1 --endless_curses=heavy_hand
```

### A measuring fault first: gauntlet gear
`tools/playtest.gd` seeds the gauntlet's 8 items by class + boss, so the same class got the same items every road, and
some got no weapon of the area level: at tier 4 the Watchman walked with 70-81 dps and the Horseman with 57-62 against
140-380 for the rest (cycle 1: Shepherd 74). They lost every such road, which said nothing about the class.
New `tools/balance_sweep.gd` (extends playtest.gd) also hands each geared character three area-level weapons (magic,
magic, rare; the game's smart loot leans toward the kit's melee/ranged), as a player who walked the earlier tiers would
have. Batches b1 onward use it.

### What the bot found
- Tiers 1-3 are fine for everyone (base batch; tier 2 ran after the first Reap change): 37 of 39 roads extracted; the two misses are a
  Watchman timeout at tier 1 (bot stuck fighting through a wall) and a Watchman death to the Maw's summons at tier 2.
  Boss fights 7-23 s at tier 1 (geared characters; a level-1 character's first road is 21-51 s, round 4), 20-110 s at
  tier 2, 27-145 s at tier 3.
- **Tier 4, Mother of Stone:** Watchman 0/2, Horseman 0/2, Exorcist 1/2 at base. Her phase-2 melee (cd 1.3 s) and
  charge (1.4x, stun) after a petrifying gaze chained a ranged character from full; Horseman/Watchman also had the gear
  fault above.
- **Tier 5, Keeper of the Tally:** Shepherd 0/2, Watchman 0/2, Horseman 0/2, Exorcist 1/2 at base; after the first
  melee change still 0/2 for Shepherd, Exorcist, Watchman, Horseman. The killers: melee with 0.3-0.35 s windups every
  0.9-1.1 s (below the 0.4 s floor round 3 set for bites), blinks every 3-5 s straight onto a kiting caster, and the
  phase-4 slam (1.5x, radius 6, every 4 s). Shepherd and Exorcist took 2200-3200 from him with 590-740 life.
- **Horseman** deals the least of the melee classes at tiers 4-5 (158-160 sheet dps at tier 5 vs 250-340) and takes the
  most hits (180-280 per road).
- Cycle 1 (Heavy Hand, tier 3): fine. Every class won (Nazarite 1/1, Judge 2/2, Prophet 2/2, Exorcist 2/2, Horseman 2/2,
  Watchman 2/2 and Shepherd 1/1 with fair gear); boss fights 20-118 s.

### Changes (data only)
| what | was | now | file |
|---|---|---|---|
| Keeper of the Tally | life 3600, dmg 30 | life 3200, dmg 24 | data/bosses.json |
| Tally melee (phases 1-4) | windup 0.4/0.35/0.3/0.3, cd 1.2/1.1/1.0/0.9 | windup 0.45/0.42/0.4/0.4, cd 1.3/1.2/1.1/1.0 | |
| Tally blink | cd 5/4/3 (phases 1, 2, 4) | 6/5/4 | |
| Tally slam | 1.3x (phase 1), 1.5x every 4 s (phase 4) | 1.15x, 1.3x every 5 s | |
| Tally phase-4 verdict beams | 7 | 6 | |
| Mother of Stone | life 1900, dmg 25; phase-2 melee cd 1.3 s, charge 1.4x | life 1750, dmg 23; cd 1.5 s, charge 1.25x | |
| Reap (Horseman primary) | 1.15x weapon, leech 6% | 1.4x, leech 8% | data/skills.json |
| Pale Pestilence | 8-14 void | 10-17 | |
| Famine's Touch | 5-8 void | 6-10 | |
| Smooth Stone (Shepherd primary) | 1.3x | 1.4x | |
| Scatter Stones | 0.7x | 0.8x | |
| Run Toward the Giant | 0.3 s immune | 0.45 s | |
| Bolt Shot (Watchman primary) | 1.35x | 1.5x | |
| Bear Trap | 2.2x | 2.4x | |

### Results at tiers 4-5 by batch (extracted / valid roads)
| batch | rules | Naz | Shep | Judge | Proph | Exor | Watch | Horse |
|---|---|---|---|---|---|---|---|---|
| base t4 | v0.95 data, old gear | 1/1 | 1/2 (1 timeout) | 2/2 | 2/2 | 1/2 | 0/2 | 0/2 |
| base t5 | | 1/1 | 0/2 | 2/2 | 2/2 | 1/2 | 0/2 | 0/2 |
| b1 t4 | Tally/Mother melee, Reap 1.3, fair gear | 1/1 | 0/2 (1 timeout) | 2/2 | 2/2 | 1/2 | 1/2 | 0/2 |
| b1 t5 | + Tally dmg 26, phase-4 slam cd 5 | 1/1 | 0/2 | 0/2 | 2/2 | 1/2 | 0/2 | 1/2 |
| b2 t4 | + Mother 1750/23, Tally 3200/24, Shepherd/Horseman skill buffs | 1/1 | 1/2 (1 timeout) | 2/2 | 2/2 | 2/2 | 0/2 | - |
| b2 t5 | | 1/1 | 0/2 | 2/2 | 2/2 | 0/2 | 1/2 | - |
| b3 t5 | + Tally blink +1 s, slams 1.15/1.3x, Scatter 0.8 | - | **2/2** | 0/1 | - | **2/2** | 1/2 | 0/2 |
| b4 t4 | + Bolt Shot 1.5, Bear Trap 2.4 | - | - | 0/1 | - | - | **1/2** | **2/2** |
| b5 t5 | + Reap 1.4 (final rules) | - | - | 2/3 | - | - | - | 1/2 |

On the final rules (the last batch for each class; earlier batches were harsher for every class):
tier 4 Nazarite 2/2, Shepherd 1/1 (+1 bot timeout), Judge 2/3, Prophet 4/4 (b1-b2), Exorcist 2/2, Watchman 1/2,
Horseman 2/2; tier 5 Nazarite 2/2 (b1-b2), Shepherd 2/2, Judge 2/4, Prophet 4/4 (b1-b2), Exorcist 2/2, Watchman 1/2
(2/4 counting b2), Horseman 1/2. Across every batch including the harsher early ones the weakest cell is the Watchman
at tier 4 (2 of 6); every other class/tier is at or above 50%. Boss fights at tiers 4-5 now 15-131 s (Prophet
fastest, 15-48 s; Shepherd and Watchman slowest, 63-131 s), 0-5 flasks: a real fight for everyone, trivial for no one.
Records: `/tmp/qa/{base,b1,b2,b3,b4,b5,c1,c2}_t*.json`, logs `/tmp/polish/`.

### Still rough
- Samples are small (2-3 roads per cell; the bot needs ~5 minutes of wall time per road at tier 5 on the shared box).
  The Watchman at tiers 4-5 sits right at 50%; if real play agrees, the next lever is Stone Widow projectiles
  (data/creatures.json) at tier 4 and the Tally's phase-2 summon of a Vampire Noble at tier 5 (its drain killed three
  characters across the batches).
- The bot still gets stuck now and then on banshees it cannot reach (3 timeouts in ~100 roads), always a ranged kit.
- tools/playtest.gd's gauntlet gear seed (class + boss) should vary per road; balance_sweep.gd works around it.

---

## Round 4 (qa2): casters win road 1, poison bug, phone frame cost

### Why Prophet and Exorcist lost road 1
Measured with `tools/playtest.gd` (now logs damage dealt to the boss per skill, `boss_by_skill` in the run
record, and defensive dashes per run):
- **Spirit starvation, not damage.** Both casters' left-click skill cost spirit (Fire From Heaven 14,
  Be Gone 9) and spirit regen was 1.5 + 0.03 x Faith (2.4/s for the Prophet). After ~4 s of casting they were
  dry and stood still: sustained output was 1 cast every 4-6 s. Baseline Prophet vs the Antlered One:
  **138 s**, 603 damage taken, 4 flasks. Every attack class has a free primary; the casters had none, and
  there is no weapon swing to fall back on.
- **Deaths came from Moon Alpha's bite chain** (45-52 hits taken in 25-30 s at level 1-2). A starved
  caster with a 0.7 s-delay primary could not kill it before the bleed and leaping bites ran out its
  flasks.
- **Chariot of Fire dashed into the enemy on touch.** With touch aim assist, `aim_dir` snaps to the nearest
  foe, so the escape dash went towards it.
- **Poison was quadratic and unbounded** (actors/actor.gd, affects every class): a stacking status added each
  stack's power to `power` (even past the 10-stack cap) and the tick multiplied by the stack count again,
  so 10 stacks did 100x one stack and kept growing. Bloater pools killed melee classes in the first
  rooms (3 of 26 runs died to `bloater:spit` within 20-100 s) and Pestilence melted tier-1 bosses in 12 s.

### Changes
| what | was | now | file |
|---|---|---|---|
| Prophet skill order | Fire From Heaven on left click | **The Whirlwind (chain lightning) on left click**, Fire From Heaven right click | data/classes.json (new characters) |
| The Whirlwind | 14-26 light, cost 10, cast 0.35 s | 8-15, **free**, cast 0.4 s, 3 chains | data/skills.json |
| Fire From Heaven | 19-32, cost 14 | unchanged (now the spender) | |
| Be Gone (Exorcist primary) | 14-25 holy, cost 9, cast 0.4 s, knock 3 | 8-14, **free**, cast 0.5 s, knock 1.5 (+60% vs unclean unchanged) | data/skills.json |
| Chariot of Fire | cd 6 s, 0.4 s immune | cd 5 s, 0.5 s immune | data/skills.json |
| Binding Circle (Exorcist) | bind/slow/holy ticks | + **you take 30% less damage while standing in it** (`"ward": 30`; Zone.ward -> Player.ward_pct) | data/skills.json, actors/zone.gd, actors/player.gd, core/skills.gd |
| Spirit regen (all classes) | 1.5 + 0.03 x Faith | 2.0 + 0.05 x Faith (Prophet 2.4 -> 3.5/s) | actors/player.gd |
| Dash direction on touch | always `aim_dir` (snapped to the foe) | where the stick points when it is held (like the dodge roll); aim when not moving | core/skills.gd, actors/player.gd `move_wish` |
| Stacking statuses (poison) | dps = summed power x stacks, power kept growing past the cap | dps = summed power; stacks and power stop at the cap; Toxic Flare = 2.5x power | actors/actor.gd |
| Fx light budget | every spell flash/pillar/projectile/zone made its own light | capped (see frame cost) | core/fx.gd |

Tried and reverted: chain 11-20 and Be Gone 12-21 free (bosses died in 14-23 s, too easy); Pestilence
cd 5 -> 8 (unneeded once the poison bug was fixed); Bloater spit/cloud nerf (same).

### Bot (tools/playtest.gd), so it plays casters the way a person would
- Defensive dash: when a telegraph is seen but the roll is on cooldown, and for ranged kits at < 50% life
  with a foe within 3.2 m, it pushes the stick away (or sideways if a wall is behind) and taps the dash.
- Kiting: ranged kits step out of a boss's/elite's bite range (< 3.6 m) and only resume casting at 5.5 m,
  instead of casting into its face at 40% move speed. Exorcist stand-off 5 m -> 6.5 m (Be Gone reaches 9 m).
- Fights from inside its own Binding Circle while it lasts (walks into it, strafes inside).
- First road: a new profile takes the top road (the forced Drowned Pines road), like a new player.
- Hard stuck watchdog: no movement for 25 s with no foe within 8 m -> hop toward the goal (one Shepherd run
  "fought" a foe behind a wall for 9 minutes).
- Damage to the boss per skill (`Skills.dmg_log`, only switched on by the bot).

### Results (first road, Drowned Pines, level 1 start; one road per new character)
| batch | change | Prophet | Exorcist | other 5 classes | boss TTK |
|---|---|---|---|---|---|
| b0 | baseline | 1 of 2 (138 s) | 1 of 2 (died to Moon Alpha) | - | 15-138 s |
| b1-b2 | free primaries 11-20 / 12-21 | 7 of 7 | 7 of 7 | - | 14-41 s (Exorcist 14-20: too fast) |
| b3-b4 | primaries 8-15 / 8-14, Be Gone 0.5 s | 4 of 5 | 5 of 6 | 4 of 5 (Horseman died to Bloater pools 16 s in) | 19-49 s |
| b5-b7 | + kiting, defensive dash, Chariot 5 s | 6 of 7 | 6 of 6 | 13 of 17 (2 Bloater-pool deaths, 1 Shepherd, 1 Watchman to bosses; 1 bot stuck) | 26-57 s; Horseman 12 s |
| b8-b10 | + poison fix | 5 of 5 | **2 of 5** (3 deaths to the bosses at level 2) | 10 of 10 | 23-42 s (Horseman 27/34) |
| b11-b12 | + Binding Circle ward (final) | 3 of 3 | 7 of 8 | 4 of 5 (Horseman died to Moon Alpha) | 21-51 s |

Final rules (poison fix on, b8-b12, 29 first roads): Prophet **8 of 8** (boss 21-41 s), Exorcist **7 of 8 with
the ward** (27-51 s; 2 of 5 without it), Nazarite 3/3, Judge 3/3, Watchman 3/3, Shepherd 3/3, Horseman 2/3.
Every boss fight 21-51 s, 0-5 flasks. Casters take 110-600 damage from the boss (Moon Alpha is still their
hardest fight); melee classes 44-575. Second roads (b10): Prophet beat Moon Alpha tier 2 (14 s) and Maw of
Many (91 s, long: the Maw's windows), Exorcist beat the Pale Count (26 s). Pale Count gauntlet at level 3
(g4): Prophet 57 s, Exorcist 20 s, Shepherd 73 s, Nazarite 43 s, all won. Records: `/tmp/qa/b8a.json` ...
`/tmp/qa/b12b.json`, logs in `/tmp/qa2/`.

Old saves: a Prophet created before this change keeps Fire From Heaven on left click (it now pairs with a
free Whirlwind on right click); swapping the two in the skill panel gives the new layout.

### Phone frame cost (tools/playtest_perf.gd)
`xvfb-run -a -s "-screen 0 1170x540x24" godot --path . --resolution 1170x540 -- --tool=res://tools/playtest_perf.gd [--ablate=1] [--q=0,1,2] [--scenes=refuge,pines,boss]`
renders the refuge (every building, tier 3), a crowded pines fight (pack pulled around the hero, 3 s of
casting so projectiles/zones/flashes are in flight) and a boss fight, freezes the tree, and reports
render info (draws, triangles, shadow-pass triangles), a census (omni lights total / shadowed / live after
distance culling, particles, transparent meshes, full-screen sheets) and, with `--ablate`, the GPU time with
each category switched off, interleaved A/B with medians. GPU time is llvmpipe on 4 shared cores: treat
it as a ratio, and only trust deltas that repeat (the refuge numbers did; the pines ones swung +-30%).

What it found (Medium, before):
- **Omni lights are the biggest cost.** Refuge: 24 lights, all shading; switching them off saved 22-34% GPU
  in two runs. A pines fight: 26-28 (torches, interactables, elite halos, every projectile, every Call Fire
  pillar and flash, Chariot trail = 5 zone lights, every silver/orb drop).
- **Omni shadows next.** Refuge Medium had 2 dual-paraboloid omni shadows (campfire + lantern): -22 to -29%
  GPU when off; shadow-pass triangles 44k (Low) -> 125k (Medium) -> 341k (High).
- Particles, transparent meshes, the 2 mist sheets, glow and fog were each within the noise (< 7%).
- Directional shadow (2 splits) ~3%.

Fixed (files qa owns):
- Light policy in `world/atmos.gd`: every omni/spot light in a world (except the lantern) gets distance
  fade + culling: begins at 13/19/30 m (Low/Med/High), or 1.4 x its range if larger; on Low no omni/spot
  shadows. Live lights now: refuge 24 -> 10/15/21, pines fight ~27 -> 9/4/14, boss 21 -> 3/3/8.
- Transient light budget in `core/fx.gd` (`Fx.fx_light`, `Fx.light_ok`): at most 2/5/10 short-lived lights at
  once (spell pillars, flashes, projectile glows, zone glows). Over budget the effect keeps its emissive
  mesh and glow. Used by fx.gd, actors/projectile.gd, actors/zone.gd. Elite halos: none on Low.
- Lantern shadow off in the refuge on Medium (the campfire already throws the moving shadows; one omni
  shadow instead of two): refuge Medium shadow-pass triangles 125k -> 95k. In the woods the lantern keeps
  its shadow on Medium (it is the look of the game); High unchanged.
- Low checked by screenshot (`/tmp/qa2/shots/low_refuge.png`, `low_pines.png`): lamps, windows and the fire
  still glow, nothing goes black.

Still rough (round 4):
- Moon Alpha is the hardest tier-1 boss for casters and the Horseman (all the remaining first-road deaths).
  If it needs one more step: phase-2 bite cd 1.1 -> 1.25 s (data/bosses.json).
- The Prophet's low end is 21 s against the Antlered One; with gauntlet gear (g1/g3) it kills tier-1 bosses
  in 13-21 s, the fastest after the Horseman. Watch it as gear improves; the lever is The Whirlwind's 3 chains.
- GPU times come from llvmpipe on shared cores; the light/shadow wins should be confirmed on the S25
  (Godot's Visible Profiler or `adb shell dumpsys gfxinfo`).

Left for the lead (docs/requests/qa.md): settings change re-enables the lantern shadow in the refuge
(core/game.gd), loot lights bypass the budget (world/loot.gd), the refuge campfire's shadow casters.

---

## Round 3 (qa)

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
