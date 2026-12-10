# Loop audit (10 Dec, 06:06-06:55 UTC): what the game actually is when you play it

Auditor: the loop auditor of the overhaul team. Gameplay code untouched. One new measuring tool: `tools/loop_audit.gd`.

## How this was measured (and what it cannot tell you)
- **tools/loop_audit.gd** (new, headless): a plain "sensible human" bot (flee any carnivore >= 0.6x your mass within 360 px and dodge under 110 px; eat when Fed < 0.55: hunt small prey if a meat eater, else a carcass, else graze in place; mate whenever a mate is offered; gather when idle). Once per game second it logs: a threat appearing (the game's own `_danger_now() > 0.35`), prey in reach, a mate on offer, an HP drop, a new hint, a doctrine offer, the death card, Fed, the player's people. 9 runs: vole/stoat/rook x seeds 41 and 7 for 600 s at x1; weaver and vole seed 13 for 900 s at x8; rook seed 41 for 900 s at x64 (results below if it finished in time).
- **tools/phone_first_minutes.gd** at 2160x1080 `--touch` (Meadow Vole, synthetic touches only): 7 frames from arrival to 75 s. LOOKED AT frames 1, 4 and 7.
- **tools/phone_civ_shot.gd** at 2160x1080 `--touch` (a constructed people with a doctrine offer): LOOKED AT the doctrine offer, the People panel and the Bloodline panel.
- **tools/playtest.gd** (the existing bots, 600 s, seed 41): only 2 of 16 runs finished before I stopped it to free a CPU slot (vole hunter: 2 deaths by Salt Skink + 1 old age; vole cautious: 2 by Sun Kestrel).
- Second batch (bot fixed to register "move"/"graze"/"mate"/"gather" like button presses, so the game's gated hints can fire; and a no-flee variant): see "Second batch" below.
- Code reading: game/play.gd, critter.gd, hud.gd, touch_controls.gd, core/hints.gd, core/legacy.gd, sim/doctrine.gd, sim/civ.gd, docs/oracle/final.json.
- **Limits.** A bot is not a person: "fun" was not measured. My bot sees everything within 360 px (a person sees a 1152x576 view with arrows), so it flees better than a person and its death counts are a floor. It grazes where it stands (no foraging trips), so its hunger numbers are a ceiling. **It never calls `note_action("move")`, and the game gates every creature hint after the first ("move") and every situational hint on that flag, so the hint counts below are lower than a real player would see (the 5 hints that did show are the ungated species/speed ones).** "HP drop" counts include starvation and old-age damage, not only bites. Nothing ran on a phone.

## Raw numbers (bot, per run)
| run | ticks advanced | first food | first threat | first death | threats appearing | prey in reach | seconds in danger | seconds Fed<0.4 | heir picks | deaths and causes |
|---|---|---|---|---|---|---|---|---|---|---|
| vole 41, 600 s x1 | 13 | 21 s | 50 s | 484 s | 1 | 0 | 2 | 99 (16%) | 1 | old age |
| vole 7, 600 s x1 | 13 | 29 s | never | 287 s | 0 | 0 | 0 | 189 (31%) | 2 | 2x old age |
| stoat 41, 600 s x1 | 13 | 169 s | never | none | 0 | 0 | 0 | 0 | 0 | none |
| stoat 7, 600 s x1 | 13 | 155 s (kill 203 s) | never | 129 s | 0 | 4 | 0 | 164 (27%) | 1 | old age |
| rook 41, 600 s x1 | 13 | 27 s | never | 304 s | 0 | 0 | 0 | 166 (28%) | 1 | old age |
| rook 7, 600 s x1 | 13 | 34 s | never | 476 s | 0 | 0 | 0 | 29 (5%) | 1 | old age |
| weaver 13, 900 s x8 | 159 | 244 s | 32 s | 244 s | 2 | 10 | 5 | 741 (82%) | 6 | 4x old age variants, 1 "torn down by a Dew Weaver" |
| vole 13, 900 s x8 | 159 | 2 s | never | 134 s | 0 | 0 | 0 | 685 (76%) | 6 | 6x old age variants, line extinct and restarted |
| rook 41, 900 s x64 | 398 | 2 s | 393 s | 316 s | 2 | 5 | 5 | 660 (73%) | 7 | 7x old age variants, line extinct twice |

Totals over 105 bot-minutes (6 x 10 min + 3 x 15 min): **12 seconds of danger in all**, **5 threat appearances**, **25 deaths of the player's animal, 24 of them old age in its various wordings (96%)**, 1 to a predator (a Dew Weaver, i.e. possibly its own kind). At x1 and x8 no run founded a people (0 doctrine offers) even after 15 minutes at x8 (world tick 60 -> 219).

**The Age layer at x64 (rook 41, the only run that reached it):** the player's people was founded at 212 s (tick ~370), the first doctrine offer came at 256 s (era 1, tick ~400). The game then auto-slowed to x4 for the choice (`auto_slow_for_offer`); my bot did not pick, so the world stayed at x4 (about 5 ticks per minute) for the remaining 10 minutes, waiting on the 60-tick elders' auto-pick, i.e. ~11 more minutes. **One Age decision in 15 minutes even at maximum speed**, and an unanswered offer silently stalls the world. Meanwhile the creature was Fed < 0.4 for 73% of the run and the line died out twice (7 deaths, all old age): at x64 the animal is a starving cursor. The journal gained 21 "me" lines (people events) in that run: the Age layer talks to the player through the log.

Hints (every run, identical timing): 1 s move, 35 s species tip, 119 s "speed up time", 183 s species threat tip, 337 s "how your people rises". Then nothing new for the rest of the run (see the limit above: gated hints did not fire for the bot).

Time scale (from code + docs/oracle/final.json): a world tick is one season = 45 s at x1 (`SEASON_SECONDS`). The first people anywhere dawns at tick 155-207 (oracle seeds 40-42); play starts at tick 60-120. **At x1 the first people in the world appears after ~70 minutes of play, and it need not be yours. Orbit at tick ~1300 is ~15 hours at x1, ~21 minutes at x64.** Creature life runs on real seconds (`age_s += dt`), so at x64 one creature lifetime spans hundreds of world ticks.

## 1. Genuinely good, keep
1. **The premise and the engine.** Species whose bodies and senses decide their society (26 kinds), emergent rival peoples, a real ecosystem with speciation and extinction ("Venom Salt Skink diverges from Salt Skink" in the log at 75 s). Nobody else has this. It is the reason to exist.
2. **Procedural creatures.** In the renders every animal reads as a distinct body (rook, frogs, weavers, the vole). This is the strongest visual asset.
3. **The bloodline panel** (looked at): 12 traits, founder tick on each bar, tap-to-favour, rising/falling lines. Clear, thumb-sized, honest. The mate card ("climb -40%, burrow +39%, aqua +34%") is the best decision UI in the game: a concrete trade-off, in your face, at the moment it matters.
4. **The death card with heir choice** (structurally): death as a scene, an epitaph, up to 3 heirs with their biggest trait difference, 20 s auto-pick. Right idea.
5. **Phone hardening and touch plumbing**: numbered 1-2-3 buttons appear on their own for a doctrine or heir choice (no panel needed), the contextual ACT button ("ACT: Pair with a mate"), panel touch ownership, keyboard wording rewritten. Months of careful work; keep all of it.
6. **Hunger as a clock.** Fed falls from 0.63 to 0.15 in 75 s of a vole doing little (filmstrip). It is the only pressure that reliably exists, and it works.

## 2. Dead weight (for a phone player, now)
- **ORACLE, SNAP, HALL, MAP, LOG, DIPLO on the always-visible play screen.** 16 round buttons fill the right half of the screen plus 5 action buttons and ACT: 22 buttons at once (counted in frame 1). ORACLE and DIPLO do nothing until a people exists, which is ~70 min at x1.
- **TRADE and SEARCH as permanent buttons**: they need a civ member within 160 px or a ruin; the contextual ACT button already covers "something to do here".
- **The world chronicle box** at the bottom left ("Y30: Venom Hearth Cockroach diverges from Hearth Cockroach"): three lines of other species' news, unrelated to the player, on a 576 px tall view.
- **Cultural norms (experimental), memetics, tongues, planetary accords, oracle odds** as player-facing systems: each is a panel of numbers with no creature-level consequence. Keep them in the sim, take them off the phone surface.
- **"Lighter drawing: this phone ran slowly last time" / "Still slow: lightest drawing"** toasts sitting in the middle of the play view in 3 of 3 frames I looked at (a dev message in the player's face; may be an artefact of the software renderer here).
- **The 13-item objective list**: 12 of 13 objectives are people-level ("Lead your people to the X age", "Reach orbit"); none can be done by the animal you control in its lifetime.

## 3. Top 12 problems, ranked
1. **The animal you play cannot change the Age layer.** No code path carries the player's crafts, kills, hunting or genome into the civ or the deme: `interact_civ` flows knowledge *from* the civ *to* you; the only feedback is litter size added to the deme count (`try_mate`) and a reputation hit for striking a civ member. Doctrines, wonders and orbit are an AI simulation the player watches. Evidence: grep of sim/civ.gd and sim/ecosim.gd for anything the player does (only `player_sp` / `player_civ_hint` for offers and accords); wonder goals are chosen by `Wonders` AI code (sim/wonders.gd:71).
2. **No danger.** 12 seconds of danger and 5 threat appearances in 105 bot-minutes; 24 of 25 deaths were old age. A fleeing player basically cannot die to the world. (The existing playtest bot that does not flee died 2x to skinks/kestrels in 10 min: danger exists only if you walk into it.)
3. **The game's goal is ~70 minutes (x1) away.** No people formed in any x1 or x8 run, even 15 minutes at x8; at x64 the rook's people formed at 212 s and gave one doctrine offer in 15 minutes. The first meaningful age choice (a doctrine) cannot come before your people exists; at x1 that is an hour-plus and not guaranteed to be your species.
4. **The time scale is split in two.** The creature lives in real seconds, the world in 45-second seasons. To see the Age layer you must press + to x16-x64, at which point the creature is a cursor that ages and starves while the world flies by (vole at x8: Fed < 0.4 for 76% of 15 minutes, 6 generations, line extinct; rook at x64: Fed < 0.4 for 73%, line extinct twice). And an unanswered doctrine offer drops the world to x4 until the elders decide 60 ticks later (~11 minutes): the fast-forward the player chose is silently taken away. There is no speed at which both loops are playable at once.
5. **Few real decisions.** Counting threat, prey, heir and doctrine moments: 0-5 per 10 minutes at x1 (per run: 2, 2, 0, 5, 1, 1; median 1.5); at x8 4 and 12, mostly heir picks forced by old age. The rest is "eat when the bar is low, mate when the card appears". A mate is on offer within 1-6 s of spawning in 7 of 8 runs and costs nothing you notice.
6. **The screen is a dashboard, not a world.** 22 buttons, a 4-bar vitals box, a 3-line "first steps" box, a minimap, a hint box, the chronicle box, a time label and toasts: the animal occupies a small patch in the middle (frames 1, 4, 7). On a 6-inch phone the right half is buttons.
7. **Panels you read instead of things you do.** Doctrine consequences are only flavour sentences in the People panel ("Every river a road: the realm grows along its crossings"); the real effects (+20% expand, +10% trade) are not shown anywhere (looked at the doctrine offer and People panel). You cannot see what your choice did, ever, from the creature view.
8. **The heir/trait loop is invisible in play.** Trait steering changes your next body by a few percent (14% of genes mutate per young, sd 0.05; the focus pulls one trait toward the better parent). Nothing in the moment loop responds visibly to Speed +4% or Sight +3%. The bloodline never touches the species or the people (genomes are not written back to the deme).
9. **Old age is the main cause of death and it is a timer, not a story.** Lifetimes observed: 129-484 s at x1 (start at 45% of life). Death by old age arrives regardless of play; the heir card then auto-picks.
10. **Carnivores starve slowly and boringly.** Stoat: first food at 155-169 s, prey in reach 0 and 4 times in 10 min. The hunter fantasy (stalk, pounce, kill) happens once in 10 minutes.
11. **The teaching stalls after ~6 minutes, and starts wrong.** Every run: 5 hints by 337 s, nothing new after (for the bot; see limits). The very first tutorial step for a herbivore vole is "Hold the STRIKE button" with nothing to strike (frame 4); "Use your body's special move" on a vole. The species tips are good writing but are prose, not prompts.
12. **No session shape for a phone.** No "this run / this life" goal you can finish in 3-5 minutes; no clear end of a sitting; pause-resume exists but nothing pulls you back (no daily, no per-life score).

## 4. The five changes that would increase fun most
1. **Make the animal the engine of the people (wire the loops).** What you do as a creature feeds the civ directly: food you bring home = population, materials you gather = build points for the next structure/wonder, crafts you invent = the people's knowledge (write `known` into `civ["know"]`), your bloodline's genome = the deme's genome each generation. Then the 70-minute wait becomes "your life's work founds your people" and every action has an Age consequence. Cost: medium (hook lines in play.gd + sim/civ.gd). Biggest single gain.
2. **Compress time into "one life = one age step".** Tie world ticks to generations instead of a 45 s season: each death/heir advances the world 10-40 ticks with a 10-second "while you slept" montage (what your people built, who rose, what died). The player never presses +; the Age layer arrives on the death card. Run length ~10-15 lives = 30-60 min to orbit.
3. **Put the danger back, on purpose.** A predator director: every 40-90 s something hunts *you* (chosen by your species' real predators), telegraphed (shadow, sound, arrow), escapable by the body's special move. Target: 4-8 threats per 10 min, 30-50% of lives ending in a predator, not old age. Pair with kills that matter for carnivores (prey director, too).
4. **Strip the phone screen to the animal.** Thumb stick + 3 context buttons (STRIKE/EAT-or-ACT/SPECIAL) + one menu button; a single goal line on top ("Bring 3 food to the den", "Raise a litter before frost"); everything else behind the menu. Doctrine and heir choices as full-screen cards with numbers and a one-line "what changes for you".
5. **Per-life goals with visible consequence.** Each life gets 1-3 short goals derived from the people's state ("your people starves: bring meat", "the river folk raid: defend the den", "a rival nears a wonder: steal its plans"), each completed goal shows its effect on the people instantly (+pop, wonder bar moves). That turns the Age layer into things you do.

## 5. Weakest of the three loops
**The Age loop is the weakest**, and it is weakest for the phone player in particular: it is (a) unreachable at x1 for ~70 minutes, (b) not driven by anything the player does except 1-in-3 doctrine picks every few hundred ticks (with a 60-tick auto-pick if ignored), (c) invisible in its consequences (flavour text only), and (d) shown through six panels of numbers (People, Diplomacy, Oracle, Journal, norms, planet). It is the system the docs call the heart of the game, and on a phone it is a spectator sport. The Moment loop is thin (little danger, few decisions) but at least responsive; the Generation loop is the most promising (mate card, heir card, trait bars are good UI) but currently feeds nothing.

## 6. Why would a phone player still be playing at minute 30? (one page)
Honest answer today: **they mostly would not.** Walk the 30 minutes at x1 with the evidence above:
- **0-2 min**: a big painterly animal, a lot of buttons, a hint to drag and one to hold STRIKE with nothing to strike. Hunger starts biting at ~60-75 s. First food at 20-30 s (herbivore) or 2.5-3 min (carnivore). This part is OK: the world looks alive.
- **2-6 min**: eat, wander, a mate card appears (already at second 1-6), MATE, "3 young!". Species tips explain the fantasy in prose. Usually no threat at all (5 of 6 x1 runs: zero).
- **5-8 min**: the animal dies of old age (129-484 s). The heir card: pick one of up to 3 with "Speed +4%". The new body feels the same.
- **8-30 min**: the same loop again, two or three lives more. The world advanced 13 ticks per 10 minutes: no people has formed (first dawn needs tick ~155-207; you are at ~100). Objectives box: "Awaken your people", which you cannot do anything about. If the player found "+" (hint at 119 s) and pushed to x16-x64, the creature starves and ages in fast-forward while the world log scrolls; a doctrine card may appear (three names and a sentence each), and nothing in your view changes after you pick one.

What could hold them at minute 30, and what exists for each:
| reason to keep playing | exists today? |
|---|---|
| fear: something can kill me if I'm careless | barely (12 s of danger in 105 bot-min) |
| mastery: I'm getting better at hunting/fleeing | thin: few hunts, few threats |
| progression I can feel: my line gets stronger/different | numbers move a few %, not felt in play |
| ownership: my people exists because of what I did | no: the people is an AI sim the player watches |
| a goal finishable in this sitting | no: all goals are people-level, hours away at x1 |
| curiosity: what will the world do next | yes, this is real (speciation, rival peoples), but it is read in a log |
| collection / bestiary / hall | exists (Hall), behind a button |

So the one genuine pull at minute 30 is curiosity about the simulated world, and it is delivered as text. To make minute 30 work the game needs: a life that ends in a story (predator, famine, rival) instead of a timer, a people that exists *because* of the player's lives, and an Age step at every death so that minute 30 = generation 6 = "my warren just became a village and the rook-folk across the river noticed". Changes 1 and 2 above are what turn the three loops into one.
