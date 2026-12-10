# Design research: what makes a phone game hook, and what ASCENDANT should steal

Design researcher, overhaul night, 10 Dec 2026 (written 06:07-06:15 UTC).

**Sources and honesty.** Mostly written from my own knowledge of these games (design talks, postmortems, reviews, as far as a model has them); treat those claims as well-known design lore, not freshly checked facts. I ran two web searches to check the two mechanisms I lean on hardest (results were search snippets, not the full articles):
- Survivor.io (Habby): three choices per level-up, no skip, rerolls only via later unlocks; standard chapters are 15 minutes (often ~30 with boss fights and choice screens); a player complaint is that early level-ups are sparse and late ones come every second. **Lesson for M1: front-load the drafts (first at ~0:40, then every 40-60 s) and cap the late cadence.** Analysts credit its retention to roguelike choice plus meta progression. Sources: pocketgamer.biz "How innovation and iteration has transformed Survivor.io"; naavik.co "Survivor.io: Archero's footsteps"; globalgamesforum.com "$5 million a month three years later"; an itch.io comment thread.
- Nemesis system (Monolith): designer Michael de Plater aimed to bring multiplayer-style competition and revenge into a single-player game; the guiding question was "How can we make narrative out of the gameplay?"; Chris Hoge's GDC 2018 talk "Helping Players Hate (or Love) Their Nemesis" is about maximising positive and negative emotion toward named enemies. (PC Gamer, Game Informer, 80.lv GDC summary.) The search did not give details of the promotion/memory rules; M3 below is my own design. I did not run Godot. Everything I say about ASCENDANT comes from reading docs/GAME_DESIGN.md, docs/HANDOVER.md and the function and constant lists of game/, core/ and sim/ (named below). I did not measure anything about fun; the scores are my judgement.

## 0. The diagnosis in one paragraph
ASCENDANT has a better *engine* than almost any game on this list: real genomes (core/genome.gd, ~40 loci) that build real bodies (core/phenotype.gd `Phenotype.build`), 26 kinds whose bodies decide their society, speech channel (sim/tongue.gd) and doctrines (sim/doctrine.gd, one signature doctrine each), rival peoples that learn (sim/personality.gd), a calibrated forecaster (sim/oracle.gd), memes that mutate (sim/memes.gd), crises (sim/civ.gd `_era_crisis`: famine, revolt, invasion, bankruptcy). The player meets almost none of it with their thumb. They walk a small animal around a peaceful field, and the interesting parts happen in panels (P, V, O, B, J) they *read*. Every game below that hooks on a phone has one thing ASCENDANT lacks: **a decision with visible consequence every 10-40 seconds, made with one tap, that changes how the next 10-40 seconds feel.** The sim should be the *source* of those decisions, not a parallel spreadsheet.

The three things the sim already does that no competitor does, and which every pitch below should lean on:
1. **Your body is your build** (genome -> phenotype -> combat, senses, society). That is a roguelite build system nobody else has, already written.
2. **Death hands you a different body** (heir choice in `play.gd resolve_death`, `Lineage.apply_focus`). That is Rogue Legacy's best idea, already half-written.
3. **Rival peoples with bodies, languages and grudges exist off-screen.** That is the Nemesis system's raw material, already simulated.

## 1. Candidate mechanisms (20)
Each: source, mechanic, why it hooks, ASCENDANT version (real files), phone fit, build cost (2 agents, ~5 h), risk.

### M1. Mutation draft (Vampire Survivors, Brotato, Survivor.io)
- **Mechanic.** Kill/collect fills an XP bar; on level-up the game pauses and offers 3 upgrades; pick 1. Builds compound into absurd power within 15 minutes.
- **Why it hooks.** A meaningful, low-effort, high-anticipation choice every 20-40 s; visible power growth; "just one more level". Survivor.io proved it on phones at enormous scale, with one-thumb movement and automatic attacks.
- **In ASCENDANT.** Eating, kills and carcasses (game/carcass.gd, `Critter.eat_carcass`, `_graze`) fill a **Vigor** bar. When it fills, time slows (`auto_slow_for_offer` already exists for doctrine offers) and 3 **mutation cards** appear, each a nudge to a real locus: `I_WING +0.15` "Gliding membranes", `I_TOXIN +0.2` "Bitter blood", `I_VIBE +0.2` "Tremor sense", `I_ARMOR`, `I_CAMO`, `I_STRENGTH`, `I_C_MANIP` ("Clever paws: closer to awakening"). The player's genome changes, `Phenotype.build` re-runs, **the creature's body visibly changes on screen** (procedural art already reads the genome). Offers are drawn by body plan (`Genome.BP_NAMES`) so a weaver gets silk and venom, a rook gets wing and memory. Mutations are *heritable*: the heir carries ~half of them (blend with mate genome in `try_mate`), which ties the moment loop to the generation loop. This is the only roguelite where your upgrades are literally your DNA.
- **Phone fit.** 5/5: three big cards, one tap.
- **Cost.** ~3 agent-hours: a `core/mutation_draft.gd` (pool + weighting by bp + apply to genome), a card overlay in hud.gd, hook lines in critter.gd (`eat_carcass`, `die` of prey) and play.gd. Phenotype rebuild on a live critter needs a check (art cache in critter.gd).
- **Risk.** Low-medium: genome drift could break balance of the civ layer if mutations flow into demes; keep the nudges on the player line only, cap loci at [0,1].

### M2. The heir lottery (Rogue Legacy; Darkest Dungeon's roster)
- **Mechanic.** On death you pick one of three children, each with random quirks (colour-blind, giant, dwarf) that change how the next run plays.
- **Why it hooks.** Death becomes a *shopping moment*, not a loss screen; quirks create stories ("my gigantic, near-sighted grandson").
- **In ASCENDANT.** Already 70% built: the death card lists up to 3 heirs with their biggest trait difference. Make it the hero screen: each heir card shows the **body** (rendered critter portrait via the creature art), 2 inherited mutations from M1, one *quirk* derived from real genome extremes (vision < 0.2 = "Moon-blind: the senses view dims", `game/umwelt.gd` already renders it; `I_SIZE` > 0.8 = "Giant"; `I_AGGR` > 0.8 = "Hot-blooded"), and a one-line epitaph of the parent (core/epitaphs.gd). A **Grudge** line if the parent was killed by a named beast (M3).
- **Phone fit.** 5/5 (already tap buttons).
- **Cost.** ~1.5 h: quirk table + card layout; data exists.
- **Risk.** Low.

### M3. Nemesis beasts (Shadow of Mordor / War)
- **Mechanic.** An orc who kills you is promoted, named, scarred, remembers you and taunts you next time; a hierarchy of named enemies with traits you can learn and exploit.
- **Why it hooks.** Personal revenge stories that are *emergent*, unique per player, and retold to friends.
- **In ASCENDANT.** When a predator kills or badly wounds the player (`Critter.take_hit`, `_player_died`), it gets a name from sim/naming.gd in its species' tongue (`Tongue.word`), a scar, +size, and a slot in a `core/nemesis.gd` list saved with the bloodline. It reappears in later generations near the den (spawn via `_spawn_around`), stronger, with a title ("Ash-Maw, who ate your grandmother Velka"). Heirs carry a **Grudge**: killing the nemesis grants its strongest locus as a mutation (M1) and a journal line (core/journal.gd). At the Age layer, rival peoples' leaders (`Civ._leader_name`) become nemeses the same way: the people that raided you (`Civ._raid`) has a named warlord who taunts in their tongue.
- **Phone fit.** 5/5: no input, pure story; the nemesis portrait is a big card.
- **Cost.** ~3 h for beasts (data, spawn, title card, grudge reward); +2 h for civ leaders.
- **Risk.** Low-medium: a too-strong nemesis can end a bloodline unfairly; cap its growth to the player's level.

### M4. The council of swipes (Reigns; BitLife)
- **Mechanic.** A card with a dilemma, swipe left or right, four meters (church, people, army, treasury); any meter at 0 or 100 kills the king. BitLife does a whole life as taps on prompts.
- **Why it hooks.** Instant decisions with funny or grim consequences, zero UI to learn, perfect for 2-minute sessions. Reigns sold millions on phones with almost no art budget.
- **In ASCENDANT.** Replace *reading* the P/V/O panels with *answering* them. The Age layer emits cards: doctrine offers (`Doctrine.offers` -> card with 2 swipes and the third as "ask the elders"), crises (`Civ._era_crisis` famine/revolt/invasion/bankruptcy: "The granaries are empty. Raid the Gloamhide or eat the seed-stock?"), diplomacy (`Diplomacy.act` actions become proposals from rivals: "The Velvet Moles offer a trade pact"), memes (`Memes.mutate` / `exchange`: "Young ones sing the rooks' songs. Allow it?"), planet (`Planet.adopt_accord`), wonders (`Wonders.options`). Four meters already exist in civ dicts: **food** (fedm), **unrest**, **wealth**, **biosphere** (`Planet.health`). Every swipe calls the real function. The Oracle (sim/oracle.gd) speaks as the card's advisor: "Ascent odds 31% -> 38% if you swipe right."
- **Phone fit.** 5/5: the most phone-native mechanic in existence.
- **Cost.** ~4 h: `ui/council.gd` card overlay with swipe (touch drag) + `core/council_deck.gd` that turns sim state into cards and calls existing functions. Card text needs writing (~30 templates).
- **Risk.** Medium: competes with existing panels (keep them as "detail"); AI-side effects must reuse the same functions to stay honest.

### M5. Migration map (Slay the Spire)
- **Mechanic.** A branching map of nodes (fight, elite, rest, shop, event, boss); you see the risk and choose your path.
- **Why it hooks.** Planning with perfect information about *type* and imperfect about *content*; risk/reward every node.
- **In ASCENDANT.** Each generation, the bloodline chooses where to raise the next litter: 3 neighbouring regions (`EcoSim.regions_near`) shown as nodes with icons from real data: food density, predators (`_catchable_prey` inverse), rival people present (`_near_civ`), ruins (`search_ruin`), weather (WorldEvents). Moving there re-spawns the world around the player. Gives the Generation loop a decision that is not a menu.
- **Phone fit.** 4/5.
- **Cost.** ~4 h (world re-centering is the unknown).
- **Risk.** Medium: world.gd may assume one home region.

### M6. Storyteller director (RimWorld's Cassandra / Randy; Left 4 Dead's AI Director)
- **Mechanic.** A director watches tension and injects threats or relief to shape a dramatic curve; difficulty is pacing, not numbers.
- **Why it hooks.** Every run has rising action, crisis, relief; no dead minutes; stories emerge.
- **In ASCENDANT.** A `core/storyteller.gd` reads `play._danger_now()`, hunger, time since last event, generation number, and schedules: a predator pack, a WorldEvents storm/heatwave/eclipse (core/world_events.gd `DEFS`), a carcass windfall, a rival scouting party, a nemesis return (M3). Directly answers "little danger early": first predator at 0:40, not whenever.
- **Phone fit.** 5/5 (invisible).
- **Cost.** ~2.5 h.
- **Risk.** Low; replaces WorldEvents' random timer.

### M7. The pack (Pikmin; Overlord)
- **Mechanic.** You command a swarm of small helpers; throw them at objects and enemies; losing them hurts.
- **Why it hooks.** Your army is your score and your feelings; managing many with one input feels powerful.
- **In ASCENDANT.** Your litter and kin (`_spawn_member`, `mate_candidates`) follow you as a pack (social kinds: rooks, ants, reed-gnawers get bigger packs, via `I_SOCIAL`). Tap a target: the pack swarms it (prey, rival, carcass, ruin). Kin that die are named in the journal. The pack *is* the proto-people: when it grows past N and cognition passes the gate (sim/awakening.gd `MIND_NEED`), the pack founds the people on screen. Makes heirs tangible before death.
- **Phone fit.** 4/5 (tap-to-send is good on phone; pathing must be dumb and readable).
- **Cost.** ~5 h (follower AI in critter.gd `_think`); borderline for the window.
- **Risk.** Medium-high: per-frame cost of more critters (creature art is the biggest cost, core/quality.gd).

### M8. Era bosses (Terraria; Dead Cells bosses)
- **Mechanic.** Progression gated by bosses you summon when ready; each unlocks a new tier.
- **Why it hooks.** Clear goals, set-piece spikes in a sandbox.
- **In ASCENDANT.** `Civ._era_crisis` already gates each age with famine/revolt/invasion/bankruptcy, resolved by numbers. Make the player's crisis a **playable set piece**: invasion = a wave of the rival's warriors (their real species bodies) at your settlement for 60 s; famine = a timed great hunt for an apex beast; revolt = a council card chain (M4). Win -> `crisis_ok` and the age advances with a stinger (core/music.gd).
- **Phone fit.** 4/5.
- **Cost.** ~4 h for invasion + great hunt.
- **Risk.** Medium (touching civ stepping).

### M9. Apex hunt and carve (Monster Hunter)
- **Mechanic.** Track a huge monster, read its tells, break parts, carve materials, craft gear from them.
- **Why it hooks.** Each fight is a 5-15 minute skill test with a material payoff that shows on your gear.
- **In ASCENDANT.** A rare apex (largest-mass carnivore of the world, `EcoSim.mass_of`) appears with a map ping. Its carcass gives named materials (core/materials.gd) that feed `Invention.best_design` ("Ash-Maw's fang spear"). Too long a fight for phones: compress to 45-60 s with three tells.
- **Phone fit.** 3/5.
- **Cost.** ~4 h. **Risk.** Medium.

### M10. Sense-limited exploration (Subnautica)
- **Mechanic.** Fear of the unknown at the edge of perception; scanning creatures unlocks knowledge; depth = danger = reward.
- **Why it hooks.** Atmosphere and curiosity; every new biome is a dare.
- **In ASCENDANT.** game/umwelt.gd already draws the world as your body senses it (bat pings, scent plumes, tremor ripples). Add: unknown creatures appear as silhouettes until "sensed" for 2 s -> Bestiary entry (core/bestiary.gd) with its threat; a bat heir sees what a vole parent never could. The body you inherit changes what the world *is*.
- **Phone fit.** 4/5. **Cost.** ~2 h. **Risk.** Low (frame cost of the overlay).

### M11. Creature-to-civ stage set pieces (Spore)
- **Mechanic.** Stage transitions (cell -> creature -> tribe -> civ -> space) are celebrated moments with new controls.
- **Why it hooks.** Each stage is a new game; the transition is a trailer moment. (Spore's lesson also: shallow stages kill it. Keep depth in one stage.)
- **In ASCENDANT.** The awakening (sim/awakening.gd four gates: mind, hands, numbers, ratchet) becomes a visible meter on the HUD ("Awakening: mind 0.27/0.30") that M1 mutations push. When it crosses, a 10-s scripted scene: the first fire/tool, the camera pulls up, the people is named in your tongue (`Tongue.word`). That is the game's best moment and today it is a journal line.
- **Phone fit.** 5/5. **Cost.** ~2.5 h. **Risk.** Low.

### M12. Collection dex across runs (Pokemon; Monster Sanctuary)
- **Mechanic.** Catch them all; each new species is a trophy and a new tool.
- **Why it hooks.** Completion drive; long-term goals across short sessions.
- **In ASCENDANT.** A **Bloodline dex** of the 26 kinds (core/archetypes.gd `LIST`): you unlock playing as a kind by meeting it, befriending it (domestication exists: `Civ._domestication_step`), or by your people allying with it (`Diplomacy.act` alliance). Plus a **body plan atlas** filled by the mutations you have ever expressed. core/bestiary.gd + core/profile.gd (cross-run) already exist.
- **Phone fit.** 5/5. **Cost.** ~2 h. **Risk.** Low.

### M13. Meta hub and narrative death (Hades)
- **Mechanic.** Each death returns you to a hub where characters react to how you died; permanent upgrades; story advances *because* you die.
- **Why it hooks.** Dying is progress; dialogue rewards failure.
- **In ASCENDANT.** The **Ancestor Hall** (core/hall.gd, core/meta.gd marks and perks) becomes the hub between runs: each dead founder of past runs is a "spirit" who comments on this run's death (Epitaphs + Courtship lines per kind), and offers a boon at the start of the next life (Meta perks are boring: "+10% health"; replace with ancestor boons tied to how they lived: "Velka the Giant: your young are born large").
- **Phone fit.** 4/5. **Cost.** ~3 h (writing is the bottleneck). **Risk.** Low.

### M14. Placing the world's fate (Loop Hero)
- **Mechanic.** The hero loops automatically; you place cards on the map that create both threats and rewards; harder world = more loot.
- **Why it hooks.** You design your own difficulty; indirect control is relaxing yet strategic.
- **In ASCENDANT.** Omen cards earned from events: place "Storm" or "Bloom" (WorldEvents DEFS) or "Drought" on a region; a harsher region selects faster (`EcoSim._select`) and gives more Vigor (M1). Fits the Age loop: you shape the ecology your rivals live in.
- **Phone fit.** 4/5. **Cost.** ~3 h. **Risk.** Medium (ecosim side effects).

### M15. Tile settling (Dorfromantik; Islanders)
- **Mechanic.** Place a tile; matching edges score; calm, no fail state until tiles run out.
- **Why it hooks.** Relaxing puzzle with satisfying combos; good for one-minute sessions.
- **In ASCENDANT.** Settlement placement: your people's next structure (sim/civ.gd `_place`, `_layer_for`) placed by the player on a hex next to matching biome; adjacency bonuses (granary next to farm). Nice, but it fights the creature fantasy.
- **Phone fit.** 5/5. **Cost.** ~4 h. **Risk.** Medium; low priority.

### M16. Seasons as session length (Stardew Valley; Animal Crossing)
- **Mechanic.** A day is a fixed real-time chunk with a clear end; seasons change what is possible.
- **Why it hooks.** Natural stopping points that also pull you into "just one more day".
- **In ASCENDANT.** The 110-second day and four seasons (core/grading.gd, `play.season_name`) exist. Make one **year = one generation's prime = ~7 min**: Thaw = courtship (`try_mate`), Bloom = raise litter, Harvest = fatten/mutate, Frost = survive (Storyteller ramps danger). Each season ends with a 1-line summary card: natural pause-resume point on a phone (app pause already saves).
- **Phone fit.** 5/5. **Cost.** ~2 h. **Risk.** Low.

### M17. Dynasty traits and claims (Crusader Kings 3; my addition)
- **Mechanic.** You play a dynasty; heirs inherit traits and relationships; marriage is strategy; your character's personality shapes options.
- **Why it hooks.** Generational stories ("my clubfooted genius great-grandson"), marriage as min-maxing.
- **In ASCENDANT.** Mate choice (`mate_candidates`, `mate_traits`, core/courtship.gd) shown as 2-3 suitor cards with their visible genome highlights, so mating is a build decision ("her Tremor Sense + your Venom = a hunter in the dark"). Children preview a blend. Very close to M2; fuse them.
- **Phone fit.** 5/5. **Cost.** ~2 h. **Risk.** Low.

### M18. Telegraphed threats on a small board (Into the Breach; my addition)
- **Mechanic.** Enemies show exactly what they will do next turn; you solve the board.
- **Why it hooks.** Perfect-information puzzles; every move matters.
- **In ASCENDANT.** Predator lunges (`Critter._do_lunge`) get a 0.6-s red wedge telegraph, so dodging (`Critter.dodge`, perfect dodges already counted in core/trials.gd) is skill, not luck. This is a must-have for touch combat regardless of direction.
- **Phone fit.** 5/5. **Cost.** ~1.5 h. **Risk.** Low.

### M19. Combo scoring and named hands (Balatro; my addition)
- **Mechanic.** Simple inputs combine into named combos with escalating multiplier numbers.
- **Why it hooks.** Discovering synergy; big numbers; screenshot moments.
- **In ASCENDANT.** Mutation synergies get names when combined: Wing + Toxin = "Plague Glider", Vibe + Burrow = "Underworld Listener", Camo + Toxin = "Hidden Bitter". A synergy is a bonus on top of the loci. Feeds M1.
- **Phone fit.** 5/5. **Cost.** ~1.5 h on top of M1. **Risk.** Low.

### M20. The daily world and ghost rivals (Spelunky / Slay the Spire dailies; Dark Souls bloodstains)
- **Mechanic.** Everyone plays the same seed today; leaderboard; see where others died.
- **Why it hooks.** Social comparison with no multiplayer infrastructure.
- **In ASCENDANT.** core/daily.gd already seeds a world per date. Add a local "your best on this seed" and the Oracle's odds at death as a shareable line. True ghosts need the network (net/) and are out of scope tonight.
- **Phone fit.** 5/5. **Cost.** ~1 h local only. **Risk.** Low.

(Also considered and dropped: Cultist Simulator's decaying card timers are too opaque for a phone first minute; Civilization's "one more turn" is better delivered by the Oracle's odds moving each Age (M4 advisor line) than by a turn system; Dead Cells contributes juice and telegraphs (M18) more than a structure; Dwarf Fortress' legends are already partly in core/journal.gd and get their payoff through M3.)

## 2. Top 6, scored with the charter table
Scale 1-5; for Cost and Risk, 5 = cheapest / safest. Max 40.

| Mechanism | Hook 60s | Decisions/min | Juice | Replay | Sim strength | Phone fit | Cost | Risk | **Total** |
|---|---|---|---|---|---|---|---|---|---|
| M1 Mutation draft (+M19 synergies) | 5 | 5 | 5 | 5 | 5 | 5 | 3 | 4 | **37** |
| M3 Nemesis beasts | 3 | 2 | 4 | 5 | 4 | 5 | 4 | 4 | **31** |
| M4 Council of swipes | 3 | 5 | 3 | 4 | 5 | 5 | 3 | 3 | **31** |
| M2+M17 Heir lottery and suitor cards | 3 | 3 | 3 | 5 | 5 | 5 | 4 | 5 | **33** |
| M6 Storyteller (+M18 telegraphs) | 5 | 3 | 4 | 3 | 3 | 5 | 4 | 5 | **32** |
| M11 Awakening set piece and meter | 2 | 2 | 5 | 4 | 5 | 5 | 4 | 5 | **32** |

Order: M1 (37) > M2+M17 (33) > M6 (32) = M11 (32) > M3 (31) = M4 (31).
Why M1 wins: it is the only one that fixes the first 60 seconds *and* uses the simulation's unique strength. Every other roguelite fakes its upgrades; ours are genes that change the drawn body, the senses view, the heir, and in the end the people's society (sim/society.gd is decided by body). Why M4 scores lower than its potential: it fixes the late game (panels), not the first minute, and has the most writing. Runners-up just outside: M16 Seasons (30), M7 Pack (29: highest ceiling, highest frame-cost risk), M12 Dex (29).

## 3. Three fusion directions

### Fusion A: "BLOODLINE" (Survivors x Rogue Legacy x Nemesis)
**Pitch.** *Survive as one small animal, eat to mutate your own DNA live on screen, die, and pick which of your mutated children carries the grudge against the beast that killed you, until your bloodline is clever enough to wake up as a people.*
- **Moment loop (10-40 s).** Move with the stick; strike is held or automatic in reach (auto-aim exists); Storyteller (M6) sends telegraphed (M18) threats; eat/kill fills Vigor; on fill, pick 1 of 3 mutation cards (M1); the body changes visibly; named synergies (M19) pop.
- **Generation loop (4-7 min, one year, M16).** Thaw: pick a suitor card (M17). Bloom: litter born; you see their bodies. Harvest: mutate. Frost: Storyteller peak, often a nemesis (M3). Death -> heir lottery (M2) with quirks, inherited mutations and the grudge.
- **Age loop (after awakening, 10+ min).** The Awakening meter (M11) is fed by cognition mutations; crossing it is the set piece; from then on the Age layer arrives as council swipe cards (M4) between generations, and rival leaders become nemeses.
- **"One more run."** The heir is *already different* (new body, new quirk, a named enemy waiting); and across runs the Bloodline dex (M12) and ancestor boons (M13).
- **First 60 s.** 0:00 you are a vole in grass, a thumb stick, one big button. 0:10 the grass rustles: a stoat silhouette (M10). 0:25 first kill or first meal; Vigor bar jumps. 0:40 first draft: "Tremor Sense / Bitter Blood / Long Legs". Your vole's legs lengthen on screen. 0:55 the stoat lunges with a red wedge; you dodge.
- **Minute 20.** Generation 4. Your great-grandmother was eaten by Ash-Maw; you are a long-legged, bitter-blooded vole with "Underworld Listener"; Awakening 0.28/0.30; you are hunting Ash-Maw for its fang because the grudge mutation will push you over the gate, while a swipe card from the elders asks whether to welcome the rook traders.
- **Cost.** Core (M1+M2+M6+M18) is ~9-10 agent-hours: 2 agents x 5 h, tight but realistic; M3 and M11 next; M4 last.

### Fusion B: "THE COUNCIL OF AGES" (Reigns x BitLife x Civilization)
**Pitch.** *A whole species' rise from burrow to orbit told in swipes: every card is a real decision of the simulation, the Oracle whispers your odds, and the animal on screen is your current chieftain whose body decides which cards you get.*
- **Moment loop.** A card every ~8 s: swipe left/right; four meters (food, unrest, wealth, biosphere); the world map behind the card animates the consequence (structures from sim/civ.gd `_build`).
- **Generation loop.** Each chieftain rules ~20 cards then dies (meter extreme or old age); pick an heir (M2) whose quirks change the deck (a moon-blind chief gets no scouting cards).
- **Age loop.** Doctrines (sim/doctrine.gd), wonders, crises as card chains; rival personalities (sim/personality.gd) send their own cards.
- **One more run.** Endings per species (orbit, transcend, extinct) and unlockable kinds.
- **First 60 s.** Seven cards: "A stoat took a pup. Move the den or stand?" Clear, quick, funny.
- **Minute 20.** Industrial age, a three-way race; the Oracle says 31%; you gamble on an embargo.
- **Weakness.** Throws away the creature game the owner has built for weeks; cheapest path to "feels like a phone game" but generic Reigns-likes are common.

### Fusion C: "THE PACK" (Pikmin x Crusader Kings x Spore)
**Pitch.** *You are the matriarch of a growing pack you command with taps; every pup is a visible genetic mix you chose, and when the pack is big and clever enough it becomes a people on screen and the pack command becomes a people's command.*
- **Moment.** Tap to send the pack at prey, carcasses, rivals; drag to regroup.
- **Generation.** Choose mates for pack members (M17); pups follow; the matriarch dies, a daughter leads (M2).
- **Age.** The pack founds the people (M11); command widens to war bands against rival peoples (M8 invasion).
- **One more run.** Different kinds have radically different packs (ant swarms vs solitary kestrels with one chick: a problem, not a feature).
- **First 60 s.** Three pups following a mother vole; a beetle; tap; they swarm it; cute and readable.
- **Minute 20.** Twenty animals, frame rate in danger on phones.
- **Weakness.** Highest frame cost (critter art is the biggest per-frame cost); solitary kinds play badly; follower AI is the hardest code in 5 hours.

### Scores of the fusions (same table, judgement)
| Fusion | Hook | Decisions | Juice | Replay | Sim | Phone | Cost | Risk | Total |
|---|---|---|---|---|---|---|---|---|---|
| A Bloodline | 5 | 5 | 5 | 5 | 5 | 5 | 3 | 4 | **37** |
| B Council of Ages | 4 | 5 | 2 | 4 | 4 | 5 | 3 | 2 | **29** |
| C The Pack | 4 | 4 | 4 | 4 | 4 | 3 | 2 | 2 | **27** |

## 4. Recommendation: Fusion A, "BLOODLINE"
1. **It fixes the stated problem first.** The charter's honest problem is the thin first minutes. A draft every 30-40 s, a predator at 0:40 and a visible body change are the strongest-known cure for that, proven on phones by Survivor.io and Vampire Survivors.
2. **It is uniquely ours.** No other survivors-like has heritable upgrades that redraw the body, change the senses view, change your heir and in the end change which society your people becomes. The drafts *are* the genome; the genome *is* the civ. One system, three loops.
3. **It reuses what exists** (Genome loci, `Phenotype.build`, the heir card, `Lineage`, `Epitaphs`, `naming.gd`/`Tongue.word`, `WorldEvents.DEFS`, `_danger_now`, `auto_slow_for_offer`, `Trials`, `Meta`, `Profile`) through additive modules: `core/mutation_draft.gd`, `core/storyteller.gd`, `core/nemesis.gd`, a draft-card overlay, and hook lines in critter.gd / play.gd / hud.gd. Nothing touches boot.
4. **It keeps B as its late game.** The Council swipe cards (M4) are how the Age loop should be presented inside A, so the best of B survives without throwing away the creature game.

**Build order for the implementers (each step playable on its own):**
1. M1 draft (pool of ~24 mutations across the body plans, 3-card overlay, genome nudge + phenotype redraw, heritable half) + M19 names for ~8 synergies. *Verify: touch bot reaches 3 drafts in the first 2 minutes; screenshots of the same vole before/after 3 mutations.*
2. M6 storyteller + M18 telegraphs: first threat by 0:40, a tension curve per season. *Verify: tools/phone_first_minutes.gd filmstrip shows a predator before 0:60.*
3. M2 heir cards with quirks and inherited mutations.
4. M3 nemesis beasts (name, title card, reappearance, grudge reward).
5. M11 awakening meter + set piece.
6. M4 council swipe cards for doctrine offers and crises (start with these two card types only).

**Risks to watch.** Phenotype rebuild cost on a live critter (cache the art; rebuild only on draft); balance drift into the deme simulation (keep player mutations on the player's line until awakening, then let them seed the founding deme: that is the payoff); the draft pause must cooperate with the existing time-speed controls (`change_speed`, `restore_speed_after_offer`). None of this has been run; these are designs, not measurements.
