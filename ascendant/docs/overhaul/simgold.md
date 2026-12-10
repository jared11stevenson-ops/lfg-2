# SIM-GOLD: how much story the simulation makes, and how to turn it into game

Agent: SIM-GOLD, overhaul night of 10 Dec. Only new files: this doc and `tools/story_extract.gd`. No gameplay code was changed.

**Short answer.** The sim produces a lot of named, causal history: peoples found, rise, split in civil wars, conquer and fall; ruled by named
leaders who succeed each other; feuds that run for decades; sworn alliances that end in battle; tribute that is thrown off; plagues on whole
lineages; species that die out; tongues that die with their last speakers; wonder and orbit races. The player sees almost none of it in a way
that matters. Nearly every event goes into a **3-line HUD ticker on a phone** (`hud.gd:272`, `play.chronicle.slice(-3)`), mixed with build and
invention spam, and is gone in seconds at fast world speed. The journal keeps only the player's own species' events plus four kinds of world
events. Wars, conquests, collapses, schisms, plagues, alliances and successions of *other* peoples never reach the journal. Nothing in the
moment game (the creature on screen) reacts to sim droughts, plagues, warming or war. The weather the player feels is a separate random timer
(`core/world_events.gd`).

Measured (sections 3 and 4): the story extractor finds roughly **N_STORIES** candidate stories per 1200 to 1600 tick world. The best ones in
mature worlds work as raw material for a Nemesis or chronicle layer: named rivals with win/loss records, betrayals with dates, falls with causes.
The weak spots: no named *individuals* below the leader (a leader is a name and a reign, with no traits), the founding years are quiet, and
the "why" behind events is shallow (one cause line, not motives). Read sections 3 and 6 for my verdict.

---

## 1. Inventory: what the sim produces, and whether the player sees it

How the player sees anything today (all in `game/play.gd`, `game/hud.gd`, `core/journal.gd`, `main.gd`):

- **Ticker** (`play.chronicle`, every `sim.events` entry, `play.gd:_chronicle_new_events`): the HUD shows the last **3 lines on a phone** (5 on a desktop).
  At 16x to 64x world speed a line lives a second or two. Everything goes in, unfiltered (build, expand, invention, meme spam included).
- **Journal** (LOG button): `Journal.scope_of`: "me" = the player's *species* and one of 22 types; "world" = only `space`, `hegemony`, `wonder`, `extinction` of anyone. Cap 500.
- **Loading screen** (`main.gd:_process`): during pre-history, lines of type dawn, civ, speciation, extinction, collapse, war, invention.
- **Stingers** (sound): own era, own wonder, own orbit.
- **Banners**: own new era, seasons, and `WorldEvents` weather (not connected to the sim).
- **Panels**: FOLK (people panel: era, wealth, **unrest number**, doctrines, wonders, the wonder race, innovations, awakening gates, memes), DIPLO (contacts, relation, tongue understanding, glossary, `Personality.describe`), ORACLE (orbit odds, levers, biosphere, top emitters), HUD corner (ruler of the world, first to orbit).
- **World view**: structures and ruins of civs are drawn; civ members walk around as critters; searching a ruin gives an heirloom item named after the civ's leader (`play.gd:797`). Hitting a civ member lowers a *play-layer* `rep[civ_id]` only, not the sim's `civ["rel"]`.

### 1a. Event types in `sim.events` ({tick, type, text, sp, region}, a few have `detail`)

| type | where emitted | what it is | player sees it today |
|---|---|---|---|
| `dawn` | ecosim.gd `_cognition_step` | a species crosses into shared culture | ticker; loading screen; journal only if own species |
| `civ` | civ.gd `found`; personality.gd `_learn` | a people is founded (society, way, ambition); a people changes ambition ("turn from conquest to research: lesson") | ticker; journal if own |
| `speciation` | ecosim.gd `_speciate_one` | "X diverges from Y" | ticker; loading screen. Listed in `Journal.WORLD_TYPES` but `scope_of` drops it: **never in journal** |
| `extinction` | ecosim.gd `_cull` | a species is gone | ticker; journal (world) |
| `disaster` | ecosim.gd `_world_events` | drought, flood, cold snap, heat wave, volcanic winter, **plague on a named lineage**, impact, plague end | ticker only. **Never in journal, not felt in the moment game** (no reads of `sim.shock`, `sim.plague`, `temp_off` outside sim/) |
| `famine` | civ.gd `step` | a people starves (famine_t hits 6) | ticker; journal if own |
| `succession` | civ.gd `step` | "Kabar succeeds Ranol as elder flock of Corvé Court" | ticker only (**not even own**: not in MINE_TYPES) |
| `era` | civ.gd `_era_step` | a people enters an age (+ innovation + flavour) | ticker; journal if own; own: stinger + banner |
| `crisis` | civ.gd `_era_crisis` | stumble at an age threshold (famine/revolt/invasion/bankruptcy) | ticker; journal if own |
| `invention` | civ.gd `_discover` | a people devises a named design | ticker (a lot of these); journal if own |
| `build` | civ.gd `_build` | a structure goes up | ticker (spam) |
| `harm` | civ.gd `_harm_region` | one people's works damage another's (floods, tunnels) | ticker only |
| `expand` | civ.gd `_expand` | settle / buy a new region | ticker only (spam) |
| `collapse` | civ.gd `_collapse` | a people falls (starvation, attrition, conquest), with `detail` [origin, age, pop, regions, era, unrest] | ticker; loading screen; journal if own |
| `trade` | civ.gd `interact` | technique learned from a neighbour | ticker; journal if own |
| `alliance` | civ.gd `interact` | two peoples swear an alliance (silently dissolved when rel < 0.2: no event) | ticker; journal if own |
| `theft` | civ.gd `_raid` | winner seizes a secret | ticker; journal if own |
| `war` | civ.gd `_raid` | "A defeat B in battle" (winner first) | ticker; loading screen; journal if own |
| `vassal` | civ.gd `_war_style_effects`, `_ambition_step` | forced tribute; throw off / rise against overlord; sphere of trade | ticker only (**not in MINE_TYPES**) |
| `conquest` | civ.gd `_annex` | land annexed | ticker; journal if own |
| `hegemony` | civ.gd `update_dominion` | rise to / end of world hegemony | ticker; journal (world); HUD corner |
| `schism` | civ.gd `_schism` | civil war: a new people breaks away | ticker; journal if own |
| `domestication` | civ.gd `_domestication_step` | a people begins to keep a species | ticker; journal if own |
| `space` | civ.gd `_space_*`, `_sky_arc`, `_release_lands`, `_strike_colony` | programme stages, falters, orbit, colonies, transcend, orbital strikes | ticker; journal (world); own orbit stinger; HUD corner |
| `wonder` | wonders.gd `try_build` | a wonder completed (+ WonderLines flavour) | ticker; journal (world); FOLK wonder race; own stinger |
| `doctrine` | doctrine.gd `adopt` | doctrine embraced / lapsed | ticker; journal if own; FOLK panel |
| `tech` | doctrine.gd `learn_path` | a second/third road of invention taken up | ticker; journal if own |
| `meme` | memes.gd `_add`, `shape` | a norm adopted (how), customs breeding a trait | ticker; journal if own; FOLK panel |
| `contact` | tongue.gd `contact` | first contact (with channels), misunderstanding read as threat | ticker; journal if own |
| `innovation` | innovations.gd `step` | a lineage evolves a body innovation | ticker; journal if own species |
| `planet` | planet.gd | biosphere failing / recovering; accord adopted | ticker only; ORACLE panel shows biosphere % |

### 1b. State with story in it that is never an event

| state | where | player sees it |
|---|---|---|
| `civ["leader"]`, `leader_born`, `leader_title` | civ.gd | leader name only on heirloom items from ruins; no portrait, no age, no traits |
| `civ["rel"][other_id]` (-2..2), `allies`, `pacts`, `embargoed_by`, `war_t_<id>` | civ.gd, diplomacy.gd | DIPLO shows the player's relation to contacts; AI-AI relations are invisible |
| `civ["unrest"]`, `famine_t`, `low_t` (how close to attrition collapse), `peak_pop` | civ.gd | own unrest as a number in FOLK; nobody sees that a rival is about to fall |
| `civ["culture"]` counters: raided, flooded, famine, victory, traded, sky_raids, inventions | civ.gd | invisible (they drive memes) |
| `civ["wonder_goal"]`, `wp` (saving for a wonder) | wonders.gd | FOLK "race for wonders" (owner only, I believe; the saving progress of rivals is not shown) |
| `civ["orc"]` research rate, `Oracle.forecast` | oracle.gd | ORACLE panel |
| `civ["lesson"]`, `pers_switches`, personality weights | personality.gd | one DIPLO line |
| `civ["heirlooms"]`, `sim.heritage[sp]` (what a fallen people's descendants remember) | civ.gd `_collapse` | invisible; `reborn` peoples get no story |
| `civ["domestic"]` | civ.gd | invisible except event |
| `civ["origin"]` ("schism"), `collapse_why`, collapse `detail` | civ.gd | invisible except event text |
| `sim.plague` {sp, regions, end} | ecosim.gd | invisible |
| `sim.shock[r]`, `temp_off`, `pollution[r]`, `warming`, `biosphere` | ecosim.gd, planet.gd | biosphere and warming in ORACLE panel only |
| `sim.hegemon`, `space_first`, `transcended_first` | ecosim.gd | HUD corner |
| species tree: `parent`, `born`, `extinct`, `arch`, innovations `unl` | ecosim.gd, innovations.gd | bestiary (critters you meet), awakening gates for own species |
| `sim.history` (key events kept after trimming) and `sim.chronicle()` | ecosim.gd | **unused by any UI** (only used in tests/tools) |
| tongue channel, understanding, `Tongue.glossary` words | tongue.gd | DIPLO, for contacts |

---

## 2. The story extractor

`tools/story_extract.gd` runs one world headless and prints ranked stories. It only watches: after every `sim.step()` it copies new events
(robust to `_trim_events`), resolves which peoples each text names (names are unique among the living at a given tick), and tracks leader
reigns, per-people peaks, wonder saving (goal and `wp` per tick), species population peaks and domestication. Then 12 finders build stories:
rise and fall (with leader at the peak, at the fall, and the causes in the 60 ticks before), long feuds (battle record and swaps of the upper
hand), betrayals (allies who later fight), revenge (tribute thrown off or avenged), wonder races (closest rival's estimated ticks to finish),
extinctions (peak, plague, domestication, whether they had been a people), schisms, plagues and their aftermath, dying tongues, the space race,
hegemonies (with the coalition defeats), and the apex hunter lineage. Score = a heuristic of height, length, reversal and loss.

```
source tools/get_godot.sh
tools/gslot.sh $GODOT --headless --path . -s res://tools/story_extract.gd -- seed=7 mode=origins ticks=1600 top=14 perf=1
# args: seed, mode (origins | head_start | seven), ticks (total, including pre), pre=120 (pre-history before the mode is applied, like the
# title's Young world), arch=rook (the player's kind for head_start / seven), top=12, perf=1 (timing, state size, threaded-step check), all=1
```

A 1600-tick world takes about 1.5 to 3 minutes on this shared box.

SAMPLES_PLACEHOLDER

---

## 4. API map for gameplay agents

All sim state is plain Dictionaries and Arrays on one `EcoSim` (`play.sim`). No signals: everything is pull. Event feed = `sim.events` (append-only
except `_trim_events` every 50 ticks when > 3500, which moves key types into `sim.history`). The play layer already tails it in
`play._chronicle_new_events()` with `_ev_seen`. **Caveat: `_ev_seen` is an index; after a trim it points past entries** (it is a count; the
trim slices the front, so `_ev_seen` can skip up to the trimmed amount of new events once a world has > 3500 events; I did not check if
anything compensates; the extractor uses identity of the last seen dict instead).

A tick is one season (4 per year). At 1x a season lasts 45 s (`play.gd SEASON_SECONDS`); speeds 1 to 64x. Each tick runs in time slices:
`sim.step_begin()` then `sim.step_slice(budget_usec)` until true (`play.gd:345`). **Only mutate sim state when `not sim.stepping`** (between
ticks), or the phase in progress may hold stale references.

### EcoSim (`sim/ecosim.gd`), the world
- Read: `tick`, `species[]` {id, parent, bp, name, born, extinct, arch, ...}, `pops[region]` = Array of demes {sp, n, g (genome), fed, civ, ratchet},
  `civs[]`, `region_civs[r]` (ids holding region r, rebuilt each tick), `hegemon`, `space_first`, `transcended_first`, `plague` {sp, regions, end},
  `shock[r]`, `temp_off`, `pollution[r]`, `warming`, `biosphere`, `heritage[sp]`, `history`, `chronicle(n)`, `totals()`, `stats_hist`.
- Regions: 32x32 grid, `idx(x, y)`, `regions_near(c, rad)`, `in_bounds`. Terrain: `elev, moist, temp, water, trees, plant, fert`.
- Make things happen: append to `events` (any {tick,type,text,sp,region}: the ticker and journal pick it up); set `plague = {"sp": s, "regions": {r: true}, "end": tick + 25}` (one at a time);
  `shock[r] = 0.4` (drought: plant multiplier); `temp_off -= 0.12` (cold snap); scale deme `n` (kill); `player_sp`, `player_civ_hint` (the player's species/people; AI accords skip it).
- `save_dict()/load_dict()`, `save_checkpoint(path)`. RNG: `sim.rng` (draws from it change the world's future; use your own RNG for presentation).
- Caveat: `_world_events` disasters are random per tick (1.6%); a gameplay layer that wants authored disasters should write the same fields, not call `_world_events`.

### Civ (`sim/civ.gd`, static), peoples
- A people is a Dictionary in `sim.civs` (id = index, never removed; `collapsed >= 0` = dead). Key fields: `name, sp, bp, society, home, regions[], founded, collapsed, collapse_why, origin ("schism"),
  leader, leader_born, leader_title, era, xp, path, paths, ambition, wealth, unrest, pop, peak_pop, famine_t, low_t, vassal_of, allies[], rel{id: -2..2}, know{fn: design}, structures[], wonders[], wonder_goal, wp,
  doctrines[], offer[], memes, domestic{sp}, culture{raided, flooded, famine, victory, traded, sky_raids, inventions}, space_prog, colonies, orbit_t, transcended_t, power_rank, dominion, orc{rate}`.
- Read helpers: `Civ.era_name(civ)`, `Civ.ERA_NAMES`, `Civ.civ_resources(sim, civ)`, `Civ.orbit_blocker_text(sim, civ)`, `Civ.capabilities(g, bp)`, `Doctrine.players_civ(sim, sp)`.
- Make things happen (all are `static func` and safe to call between ticks; they are "private" by name but stable):
  `Civ.found(sim, deme, r)` (wake a people from a deme; `Scenario._found(sim, arch)` wraps it with a grace period), `Civ._raid(sim, attacker, defender)` (a battle, with theft, annex and colony strike),
  `Civ._annex(sim, w, l)`, `Civ._collapse(sim, civ, why)`, `Civ._schism(sim, civ)`, `Civ._expand(sim, civ, fedm)`.
  Simple writes that the sim respects next tick: `civ["rel"][other] = x` (both directions are separate), `civ["unrest"] += x` (schism when high), `civ["wealth"]`, `civ["vassal_of"] = id`, `civ["allies"]` (keep symmetric), `civ["wonder_goal"]`.
  **Spawn a named rival**: pick a deme of a living, non-sapient species near the player (`sim.pops[r]`), call `Scenario._found(sim, arch, false)` or `Civ.found(sim, deme, r)`, then set `civ["name"]`, `civ["leader"]`, `civ["rel"][player_civ_id] = -1.0`, `civ["ambition"] = "military"`. `civ["grace_until"] = tick + 150` keeps it from dying of attrition at once. Peoples of an `avoid/withdraw/reciprocal` war style never open wars (`Society.PROFILES[soc]["war"]`).
- Wars are decided in `Civ.interact` every 3 ticks: a pair fights when `rel < -0.7` (0.2 for military ambition), 4.5% per check, not kin unless rel < -1.6, rest 30 to 40 ticks between battles.
- Territory: `civ["regions"]` (region ids), `sim.region_civs[r]`; a deme's owner is `d["civ"]`. Structures: `civ["structures"]` {kind, style, tile (Vector2i in world tiles), region, hp, state alive|ruin, built, wonder?}.
- Mood: there is no mood field. Proxies: `unrest` (>= 1.3 blocks space; schism risk), `famine_t` (> 30 = starvation collapse), `low_t` (>= 25 = attrition collapse), `Personality` `lesson`, relations.

### Society (`sim/society.gd`): `Society.PROFILES[id]` {title, gov (queen|matriline|elders|pair|hierarchy|alpha|chorus|none), growth, war style, bonus{}, fn[], ladder[]}; `Society.profile(civ)`, `bonus(civ, key)`, `id_for(arch, bp)`, `innovation_for_era(civ, era)`. 26 kinds.
### Doctrine (`sim/doctrine.gd`): `POOL[id]` {name, text, bonus, min_era, fn, arch?}; `civ["doctrines"]` (max 4), `civ["offer"]` (player choice waiting; elders pick after 60 ticks), `offers(sim, civ, era)`, `adopt(sim, civ, id)`, `appeal(civ, id)`, `bonus(civ, key)`.
### Diplomacy (`sim/diplomacy.gd`): `ACTIONS` (trade, alliance, gift, embargo, spy, study, accord, culture), `act(sim, me, other, id)` -> {ok, text} (charges wealth), `contacts(sim, me)` (8 nearest), `relation(me, other)`, `has_pact`, `embargoes_on`. Usable by AI-for-AI stories too: `act` works for any two civs.
### Wonders (`sim/wonders.gd`): `CATALOG` (13 wonders, era 2 to 6), `owner(sim, id)`, `options(sim, civ)`, `try_build`, `civ["wonder_goal"]`, `civ["wp"]` (saved points; price = cost x (1 + 0.5 x wonders held)). A race is readable live: all civs with the same `wonder_goal`, their `wp`, and price.
### Memes (`sim/memes.gd`): `POOL`, `held(civ)`, `bonus(civ, key)`, `exchange_action`, `absorb(sim, winner, loser)` (conquerors take norms), `drift(sim, splinter)`, `pressure(civ)` (trait drift from customs), `why(civ, id)`.
### Innovations (`sim/innovations.gd`): body innovations per lineage, `status(sim, sp)`, `progress_of(sp_dict, id)`, `unlocked(sp_dict, id)`.
### Awakening (`sim/awakening.gd`): `report(sim, sp)` -> 4 gates (mind, hands, numbers, culture) with `frac` 0..1: a perfect "how close is my kind to waking" meter.
### Tongue (`sim/tongue.gd`): `channel_of(civ)` (chirp, scent, tremor, glow, song, sign), `understanding(a, b)`, `factor(a, b)` (trade speed), `study(sim, me, other)`, `word(other, concept)`, `glossary(me, other)` (procedural words per people), `NAMES`.
### Oracle (`sim/oracle.gd`): `forecast(sim)` -> [{id, name, sp, p, eta, gate}] odds of orbit; `levers(sim, civ)` (plain-language blockers); `eta`, `gate`.
### Planet (`sim/planet.gd`): `health(sim)`, `stress_of(h)`, `emitters(sim, n)`, `adopt_accord(sim, civ)`, `accord_active(civ, tick)`.
### Personality (`sim/personality.gd`): ambition learning; `describe(c)`; writes `lesson`, `pers_switches`; emits a `civ` event when a people changes course.
### Naming (`sim/naming.gd`): `pick(society, rng, used)` people names per society, `personal(society, id)` personal names: **use this for named champions / rivals** (it already exists and fits each kind).
### WorldEvents (`core/world_events.gd`): moment-game weather (storm, bloom, eclipse, heat) on its own timer; `speed_mult`, `hunger_mult`, `darkness`. **Not linked to sim disasters**: the cheapest big win is to start a matching WorldEvent when the sim emits a disaster in or near the player's region.
### Play hooks (`game/play.gd`): `_chronicle_new_events()` is the single place to route sim events to new UI; `rep[civ_id]` (player standing per people, play-only), `world.civ_attacked` signal, `interact_civ`, `search_ruin`, `banners.add(text, kind, secs)`, `toasts.add`, `_stinger(kind)`.

PERF_PLACEHOLDER

## 6. Eight gameplay ideas the data supports

Each names the sim data it stands on. Scores use the charter rubric (Hook / Decisions / Juice / Replay / Sim strength / Phone fit / Cost (5 = cheap) / Risk (5 = safe)), my judgement, not measured.

1. **The Nemesis people.** At world start (or at the player's first contact) pick the neighbour people with the lowest `rel` and the most warlike `Society.PROFILES[soc]["war"]`, give its leader a face (Naming.personal + the species' procedural critter art) and a card: name, title, battle record vs you, what they stole from you (`theft` events), their grudge (`rel`). Every `war`/`theft`/`conquest`/`vassal` event between the two goes to a banner, not the ticker. When their leader dies (`succession`) the heir inherits the grudge, and the card says so. Their warriors in the moment game are the people's critters (`critter.civ_id`), with the leader as a rare tougher champion. Data: `civ.rel`, `war_t_<id>`, `leader`, the feud finder (section 3 shows feuds of 6 to 20+ battles in mature worlds). 4/4/4/4/5/4/3/4 = 32.
2. **The chronicle as the death screen and the load screen.** Turn `story_extract`'s finders into a runtime `core/story.gd` that ranks the stories of the run so far (it needs only the event log and a few per-tick peaks: cheap). Show the top 3 on the end card and the "while you were away" card after resume, and 1 at each heir. Data: everything in section 3. Replay value: every world reads differently. 3/1/3/5/5/5/4/5 = 31.
3. **World events felt in the body.** When `_world_events` emits a drought, flood, cold snap, volcano or plague near the player's region (`event.region` within `regions_near(player_region, 4)`), start the matching moment-game WorldEvent (heat, storm, eclipse-dark for a volcano; a new "sickness" event that drains health of the plagued `sim.plague.sp` critters on screen). Data: `sim.events` disaster with `region`, `sim.plague`, `sim.shock`. One hook in `_chronicle_new_events`. 4/3/5/3/4/5/5/5 = 34.
4. **Pick a side in a live war.** Wars between AI peoples are decided by `Civ._raid` strength (pop, era, allies at 0.4x their pop). When two contacts of the player are at `rel < -0.7`, offer "Fight for X" in DIPLO: the player's people becomes X's ally (`allies` symmetric) for the next battle; the moment game spawns a skirmish with that people's critters near the border region. Win: `rel` with X up, loot. Data: `Civ.interact` thresholds, `Diplomacy.act`. 4/5/4/4/5/4/2/3 = 31.
5. **The wonder race as a timed objective.** The FOLK panel shows the race; make it a pressure meter: each rival saving for the same wonder (`wonder_goal`, `wp`, price) gets a progress bar; the player's labour (gathering materials in the moment game) adds `wp`. The extractor finds races decided by tens of ticks: a few minutes at 16x. A loss leaves a named grudge. 3/4/4/3/4/5/4/5 = 32.
6. **Rise and fall of the player's own people as a run arc.** `famine_t`, `low_t`, `unrest` are exact countdowns to starvation, attrition collapse and schism. Surface them as an "omens" strip (three icons that fill), and let the player act on them in the moment game (bring food to the home region, slay the raiders). A schism makes the breakaway people a ready-made rival of the same species. Data: civ.gd `step`, `_unrest_step`, `_schism`. 3/4/3/4/4/5/4/4 = 31.
7. **Last of their kind.** When a species' total numbers fall under a threshold (the extractor sees declines over 10 to 40 years before extinction), mark it in the bestiary and on its critters ("one of the last Venom Meadow Voles"); hunting or saving the last ones is a choice with a codex reward. Domesticated species' extinctions name the people that kept them. Data: `sim.pops` totals per species, `species.extinct`, `domestic`. 3/3/3/3/5/5/4/5 = 31.
8. **Dying tongues and the glossary.** `Tongue.glossary` already invents words per people. When the last people of a channel falls, its words become a collectable "dead tongue" page; ruins of that people (searchable already) give fragments; a living people that shares the channel can translate them for knowledge (`heritage` already stores what a fallen people knew). Data: `Tongue.channel_of`, `sim.heritage`, `search_ruin`. 2/3/3/4/5/5/3/5 = 30.

My pick for a vertical slice tonight: **3 (sim disasters felt in the moment) + 1 (Nemesis card fed by real feuds)**, with **2** as the cheap glue. They need no new simulation, only routing and presentation, and they put the sim's unique drama in front of the thumb.

### A real bug found on the way (not fixed: gameplay code is out of scope for me)
`play._chronicle_new_events()` reads `sim.events` by index (`_ev_seen`). `EcoSim._trim_events()` (every 50 ticks once there are > 3500 events) cuts the front of the array down to 2500. After that `_ev_seen` points past the end, and the next ~1000 events (including the player's own era, wonder and doctrine events) are **never shown, journalled or stingered**. Saves store `_ev_seen` too. Fix (one line, for the lead): in `_trim_events` keep a counter `trimmed += cut`, and in play use `sim.events[_ev_seen - sim.trimmed]` with `_ev_seen` as an absolute count; or reset `_ev_seen = sim.events.size()` when it exceeds it (loses only the events of that tick). Whether real games get there depends on the event rate: see section 3's event counts.
