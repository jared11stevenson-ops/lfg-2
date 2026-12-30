# Adding content

All content is data. The game loads `data/*.json`, then every folder in `content_updates/` (and `user://updates/`) that has a `pack.json` with `"enabled": true`, in `order`.

## Make an update in five steps
1. Copy `content_updates/ExampleUpdate` to a new folder.
2. Edit `pack.json`: new `id`, `name`, `order`.
3. Add only the files you need. File names match the tables in `data/`.
4. Add a version to `changelog.json`. The highest version becomes the game version and triggers the What's New screen.
5. Run the checks (below), raise `version/code` in `export_presets.cfg`, export.

**Merge rules:** a new id is added. An existing id is merged key by key. A key ending in `+` appends to a list, for example `{"pines": {"fodder+": ["husk"]}}`.

`ExampleUpdate` adds one enemy (Lantern Husk), one item (The Wickkeeper's Lantern) and one lore entry, and is live in this build.

## Tables
| File | Adds | Main fields |
|---|---|---|
| `enemies.json` | Fodder, elites | `tier`, `model`, `hp`, `dmg`, `speed`, `behavior` (chase, swarm, ranged, charge, burst), `heavy`, `loot`, `drop`; elites use `attacks` |
| `bosses.json` | Bosses | `phases`: three lists of attacks, `music`, `unique`, `arena` (flock, stones, pillars, hush, tide, dark). List the id in a biome's `bosses` |
| `omens.json` | Run powers | `stats` per rank, or `act` for a behaviour in `combat/omens.gd`; `need` two ids for a fusion, `wager` for a trade-off |
| `town_events.json` | Daily decisions | `when` (conditions), `opts` with `fx`. Effects are listed in `town/town_events.gd`. Use {a}, {b}, {r}, {l} for names |
| `barks.json` | Things people say | Keyed by state or flaw |
| `biomes.json` | Forests | palette, `fodder`, `elites`, `boss`, `trees`, `nodes`, `town` (level that unlocks it) |
| `items.json` | Named items | `slot`, `rarity` 0 to 5, `stats`, `traits`, `drop_from`, `drop_rate`, optional `base` for weapons |
| `weapons.json`, `armor.json`, `sets.json`, `traits.json` | Gear | A trait is a `stat` plus `min` and `max` |
| `classes.json`, `skills.json`, `trees.json` | Classes | See below |
| `survivor_skills.json`, `flaws.json`, `secrets.json`, `names.json` | Survivors | Flaw keys: `food`, `work`, `safety`, `steal`, `sanity`, `town`, `fight`, `cult`, `sick`, `rogue` |
| `buildings.json`, `jobs.json` | Town | A new building appears on a spare plot automatically. A new *effect* needs a line in `town_sim.gd` |
| `lore.json` | Codex | `cat`, `text`, `src` (relic, boss, secret, rival, cult, siege, lamp, fall) |
| `defenses.json` | Things built on the siege field | `cost`, `hp`, `block` (stops a lane), `man` (what a person there adds), `model`. A new kind also needs a branch in `world/siege.gd` `_work` |
| `duties.json` | Daily duties | `where` (building, square, gate, walls), `when` (as town events), `need`, `done` and `miss` effects, `prio`, `warn` |

**Mini bosses** are `enemies.json` entries with `mini`: 1, `title`, `tint`, `attacks` and `attacks2` (used below half health). List them in a biome's `minis`. Lore with `src` `hollow` is found inside hollow trees.

**Tree nodes** take `ranks`, `lv` (level for the first rank), `step` (extra levels per rank), `req` (needs one rank of), `no` (excludes), `icon`, `x`, `y` and `stats` per rank.

**Skill pictures:** add the skill to `tools/make_glyphs.js`, or put any 176 px `sk_<skill id>.png` in `assets/glyph`. A new weapon also needs `a_w_<name>.png` for the attack button.

**Pictures:** a weapon, building, resource or class needs a picture in `assets/icons`. Add it to `tests/icons.gd` and run that scene.

**Boss and elite attack kinds:** sweep, slam, charge, volley, ring, teleport, pools, summon. All take `tele` (warning time), `dmg`, `cd`.

**Skill kinds:** dash, nova, arc, spin, shot, rain, pool, summon, turret, trap, mark, sentence, judgment, banish, possess, wave, riders, buff, call (bring in any model to fight), chain, mend, rush, pull. Any skill can also carry `burn`, `freeze`, `bleed`, `stun`, `mark`.

**Skills that take time** are in `tools/skill_text.py`, four per class: `S(id, name, icon, kind, cooldown, cost, animation, sound, color, description, 3 lesson names, G(...), form A, form B, numbers)`. Their kinds run in `combat/arts.gd`: `cast` begins one, `_step` runs each frame, `_end` finishes. Kinds: tether, leap, dare, critters, fence, muster, ward, counter, store, herd, totem, share, doom, orbit, plague, ray, stages, swap, jar, door, wall, barrage, circuit, boomer, trail, bait, tide, echo, double, veil, nail. `fx.cord(a, b, width, color)` draws a rope or beam for one frame. Test with `MORE=1 godot --headless res://tests/arena.tscn -- forms <class>` and look with `tests/shots.tscn -- <folder> run:<class>:marsh:14:arts`.

**Fighting styles** are in `tools/style_text.py`: `ST(name, icon, blurb, stance, description, sty(...), 4 lessons)`. `sty` takes `heavy` (casts that replace the held attack), `all` / `last` (bends every combo step / the finisher), `shot` (bends its missiles), `stats` and one `rule`. Extra rule events: `swing`, `hit`, `finish`, `heavy`. A rule with `need` spends that much of the class resource.

**Skill trees** are written class by class in `tools/tree_text.py` and played by `combat/craft.gd`. A node can carry:
- `stats`: plain numbers, added per rank.
- `mod`: a form. It rewrites the skill's own data: `x` multiplies a value, `p` adds to it, `s` sets it. `s` can also hold `and` (more casts that follow, with a delay `t`), `end` (a cast where a shot, trap or patch of ground finishes), `kill` (what each kill gives), `aura` (stats while you stand in it), `roam`, `walk`, `follow`, `mend`, `big` (against elites and lords) and `exec`.
- `rule`: either `on` an event (`kill`, `finish`, `dodge`, `perfect`, `elite`, `hurt`, `struck`, `low`, `skill`, `s1` to `s4`, `fade`) `do` a cast, with `every` and `cd`; or stats `when` something holds, or `per` something counted, up to `max`.
- `no`: the node it shuts off. `path`: 1 or 2, the Path it needs.

Run `tests/arena.tscn -- forms <class>` and `-- crafts` after any change: they cast every form and fire every rule.

**A new class** needs a `classes`, four `skills` and a `trees` entry. `mech` picks an existing resource behaviour (vow, flock, verdict, fervor, faith, vigil, charge). A brand new behaviour is one `match` branch in `combat/hero.gd`.

**Weapon strings:** each `combo` step takes `t`, `anim`, `mult`, `kb` and either `r` with `ang` or a thrust (`r` with `line`). `launch` lifts, `quake` cracks the ground. Animations: atk1, atk2, atk3, stab, stab2, upper, smash, spin, heavy, cast, shoot.

**Music layers:** add `m_name_2.ogg` and `m_name_3.ogg` of the same length and they fade in as the fight heats up.

Added in 1.7: `aids.json` (what each trade does on the road, keyed by job), `beasts.json` (tameable beasts; each needs an enemy entry named in `foe` with `"beast": "<id>"`), `house.json` (house stages, furniture, trophies, visits). A new piece of furniture needs only a line in `items` and a model; its `stats` use the same keys as traits.

### Quests (`quests.json`)
`kind` is bury, vigil, find (needs 3 `clues` and `ring`), revenge, keep or face (needs `foe`). `prop` is any model. Write `{a}` for whoever asks and `{o}` for whoever it is about. Always two `ends`, each with a `gift`: `road` (merged into their companion skill), `hero` (your stats), `day` (resources a day), `mood`, `safety`, `grudge`. `kin: 1` brings `{o}` home as a survivor. Codex pages with `src` "quest" and "road" unlock from promises and the long road.

### Leaders (`seats.json`, `tempers.json`, `twists.json`, `replies.json`, `council.json`)
Written in `tools/town_text.py`. A seat has `ways`, one per temper, each with `say`, `eff` (daily effects) and two `acts`. A new flaw needs a line in `tempers.json`. A new argument names two seats, a line for each, and two options with `fx` and a `later` that turns out well or badly. `fx` uses the same keys as town events.

### Special gear (`boons.json`)
`name`, `slot`, `base` (weapons only), `col`, `desc`, and `on`: a list of `[model, bone, x, y, z, scale]` worn on the hero. Wearing it sets the flag `boon_<id>`; what it does lives in `combat/boons.gd`.

### People with stories (`souls.json`, written in `tools/souls_text.py`)
`skill`, `flaw`, `day` (first day they can arrive), `thing` (`caller`, `grey`, `counter` or empty), `come`, `sit`, `bark`, `held` (three stages of being haunted), `scenes` (with `opts` and `fx`), `fate`, `bury` (three choices), `after` (what is said 1, 3, 7 and 14 days later) and a letter. Add a painted face as `assets/story/f_<id>.webp`. Keep the rules in section 7 of the game bible.

### Scenes (`scenes.json`, written in `tools/scene_text.py`)
A list of `pic`, `move` (in, out, left, right, up, down), `who` and `text`; `|` is a pause. Paint `assets/story/<pic>.webp`, record with `tools/voice.py`, then call `await Story.once(ui, "<id>")`.

### Named places (`places.json`, written in `tools/place_text.py`)
A name, a prompt, one line for what happens, spoils and a Codex page. The layout and the event are a branch each in `build` and `_stir` in `world/places.gd`. Models are in `tools/props_places.py`. A forest picks 5 of its own each run. See one with `PLACE=<id>`, or `godot res://tests/places.tscn -- <folder> <id>`.

### The game bible
`GAME_BIBLE.md` is built. Edit `tools/bible.md` and run `python3 tools/make_bible.py` after `tools/gen_data.py`.

### Words
Codex pages, barks, lords' lines, secrets, flaws and forest descriptions live in `tools/lore_text.py`. Read the rules for writers in `LORE_BIBLE.md` first. A secret's text must stay true to its `eff` in `secrets.json`, and `%s` is replaced by the person's name everywhere it appears.

### Weather
A biome may set `weather` to clear, rain, fog, leaves, ash or embers. Without it, `Air.WEATHER` decides.

## Surfaces
A biome sets `ground` (pines, marsh, ashen, town), `ferns` (0 to 1), `leaf`, `bough` and `stone` (colour washes), `dry` (0 green, 1 grey) and `mote` (firefly colour). For a new ground, add three textures to `G` in `tools/make_textures.py`.

Your own GLB keeps its own materials. To use the shared ones, name the material `ashwick_vc` and set the second UV as described at the top of `shaders/prop.gdshader`.

## Swapping models
Replace any file in `assets/models/` with a GLB of the same name. No code changes.
- Heroes, elites, bosses: skeleton with a `handR` bone (weapon), animations `idle run atk1 atk2 atk3 heavy cast shoot ult dodge hit death` (villagers also `work`). Missing ones fall back to `atk1`. Lower-body bones should start with one of the prefixes in `core/actor.gd` (`LOW`), so running and attacking can blend.
- Face +Z, feet at the origin, about 1.8 m tall.
- A GLB keeps its own materials unless its material is named `ashwick_vc`.
- Flames are drawn by `shaders/flame.gdshader`; add a prop to `FIRES` in `core/models.gd` to give it one.
- Fodder is one mesh under 1,000 triangles with no skeleton. UV1 = (signed swing, pivot height), UV2 = (pivot depth, 0 leg, 1 arm, 2 wing).

The shipped models, sounds and tables are generated by `tools/make_models.py`, `make_props.py`, `make_audio.py`, `make_icon.py` and `gen_data.py`.

## Saves
Never rename or reuse an id. To change the save shape, raise `V` in `core/game.gd` and add one step to `migrate()`. Unknown keys are kept, and tree nodes that no longer exist are refunded.

## Checks before shipping
```
godot --headless res://tests/logic.tscn                      # rules, content counts, saves, town
godot --headless res://tests/flow.tscn                       # every screen, touch input, loot rules
godot --headless res://tests/bot.tscn -- judge ashen forest 14   # full run by a bot, with timing
godot --headless res://tests/places.tscn -- check             # walks into every named place
python3 tools/lint.py                                        # one-line if/else traps
```

## Building with one stone
`world/massif.gd` raises a hill round any zone: make one, add it to the forest, call `setup(forest, centre)` before loot is placed, and set `forest.hill`. Only one per forest for now. Colour comes from the biome keys `hill` (stone) and `path` (earth at the foot). Moss is off where the biome has embers. To change the stone, run `tools/make_hill.py`. Check with `res://tests/hill.tscn -- check`.
