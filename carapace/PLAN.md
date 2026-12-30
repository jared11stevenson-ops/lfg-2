# Plan for 1.4

Written after auditing 1.3.0: every source file read, every screen looked at, and scene cost measured with
`tests/audit.tscn`. Nothing below is a guess about a phone: no phone has run the game yet.

## What the audit found

| # | Finding | Evidence |
|---|---|---|
| 1 | Yielding does nothing for a bug with the Second Heart molt | `_yield` deals 99999 damage, the molt catches it at 10% |
| 2 | Hazard hits on the rival count toward your combo | `"hz"` events share the hit path |
| 3 | A Wi-Fi guest never sees that it is slowed | `mire` is missing from the snapshot |
| 4 | Bots differ between runs with the same seed | the brain uses the global random generator |
| 5 | Your own bug hides the one you are fighting | seen in 3 of 4 fight captures |
| 6 | The hunting field is the weakest screen | flat blue slabs, board cut off at the bottom |
| 7 | All four arenas are one arena in four colours; the Amber one is a single orange | captures |
| 8 | One fight track, no change as a fight turns | three music files in the game |
| 9 | Every champion fights like any other rival | no code path of their own |
| 10 | Strong players end with 3,800 to 10,900 amber and nothing to buy | bot careers |
| 11 | Formaul wins 35% | balance run |
| 12 | Textures pile up from 171 to 273 MB as you travel | audit run |
| 13 | A hunt draws 194,000 to 241,000 triangles, twice a fight | audit run |
| 14 | Equipping gear means comparing numbers from memory | outfit screen |
| 15 | Status effects other than venom and bleed are invisible | fight HUD |

## Work, in order

1. **Correctness** (1-4), each with a rule test that fails on 1.3.0.
2. **Fighting**: over-the-shoulder camera, status chips, champions with a second phase, rival habits you can read and exploit (5, 9, 15).
3. **Hunting**: a readable, good-looking board that fits the screen, tall grass to stalk through, bait, team choice, and rare colour morphs (6).
4. **Places**: each arena gets its own floor and silhouette; Amber gets a second colour (7).
5. **Sound**: fight music in two layers that follow the bout, a theme per region, a voice per species, stings (8).
6. **Den**: works you build with amber, and gear rows that show what would change (10, 14).
7. **Performance**: free what the last region loaded, lighter hunts, shaders warmed before the first fight (12, 13).
8. **Balance and playtest**: species, weapons, molts, champions, careers with den works; every journey on the packaged build (11).

A build and commit after each step. Ship as 1.4.0.

## Outcome

All eight steps shipped in 1.4.0.

- **Memory:** textures stay between 70 and 79 MB in every region (they climbed from 171 to 273 MB). They are ASTC and ETC2 on phones, and the caches let go of the last region.
- **Hunts:** 153,000 to 192,000 triangles, down from 194,000 to 241,000. Still more than a fight (about 118,000).
- **Shader warm-up:** nothing of our own was added. Godot's Mobile renderer builds its pipelines as meshes load, and the next pit's files now load while you are in the den. Whether the first fight stutters can only be seen on a phone.
- **Amber:** a bot career of one circuit ends with 474 to 936 unspent, with 4 to 7 den works built.
- **Found on the way:** fights after the first change of region would have been silent, and a tap on Leave during a catch was dropped. Both fixed and covered by tests.

# 1.5.0 "Menagerie": six species and a place to keep them

## Species

Sixteen species, sixteen keepers: each species now has exactly one keeper who fields it.

| Species | Kind | Trait | Frenzy |
|---|---|---|---|
| Akridon | Desert locust | Spring Heel: heavy blows leap | Three landings, each on top of the foe |
| Scarabast | Sacred scarab | Momentum: keep moving and the next heavy hits harder | A growing ball rolled three times |
| Phasmora | Stick insect | Deadwood: stand still and the next blow hits far harder | Roots erupt under the foe at any range |
| Scolopex | Giant centipede | Hundred Legs: each blow in a chain is faster | Coils round the foe and squeezes |
| Lampyra | Firefly | Afterglow: blocks and parries dazzle the attacker, who hits softer | A flash that dazzles the ring, then burns |
| Odonax | Dragonfly | Slipstream: a clean dodge readies an instant counter | Five strafing passes |

## Habitats

One per region, opened with the region. Bugs you catch can live there: room beyond the den's twelve.
Residents train. A day passes with every bout, hunt or watch, never by the clock, so nobody waits and nobody can cheat it.
Each resident works on one stat; the habitat's station and a species' home ground make it quicker. Points are capped per bug.
Once a day a habitat runs one session you play yourself: a drill (rhythm) or a spar between two residents (no stakes).

## Work, in order

1. Sculpt, bake and voice six species.
2. Traits and Frenzies in the simulation, with rule tests, bots and the Wi-Fi snapshot.
3. Effects, poses, icons, wild lists, keepers, codex.
4. Habitat rules: housing, days, training, sessions, saves, tests.
5. Habitat scenes, stations and screens, with journeys.
6. Balance, careers, audit, packaged playtest, ship.

## Outcome
Built as planned. What the playtests (bots and scripted touches, no people) changed:

| Found | Changed |
|---|---|
| Training took 34 days to finish, longer than a circuit, and was worth a fifth of what it should be. Bots parked bugs and never fetched them. | Faster days, bigger points, quicker catching up. Twelve points now take about 22 days on home ground and are worth about three levels. |
| Scarabast and Phasmora lost seven bouts in ten: their stored blow almost never came off. | Charges fill twice as fast and drain slower. |
| All eighteen new body textures and the stations were stored uncompressed, 142 MB in one habitat. | Compressed, under 100 MB, and a rule test that fails if it happens again. |
| One Wi-Fi playthrough crashed: closing the connection inside a network callback. Reproduced by dropping links on purpose. | Events are handed on after the engine finishes reading. 200 drops, no crash; kept as `tests/lanstress.gd`. |
| The selected bug's panel pushed the bottom row off the screen. | Two columns, checked at 20:9 and 4:3. |

Twelve matched bot careers each way: 10.6 lost bouts a circuit with habitats, 12.8 without. All nine two-circuit careers finish, each with a fully trained champion.

# 1.6.0 "Kinship": get it into hands, and give the whole den a job

## Ideas weighed
| Idea | Verdict |
|---|---|
| **Play in a phone browser** from a private link, and a much smaller APK. Nobody has held this game yet; the 161 MB file would not download. | First. Nothing else matters as much. |
| **Partners.** Pokken fighters bring support. A second bug waits at the gate and leaps in once its horn is full; each species helps in its own way. | Build. Makes the den a team, not a queue. |
| **Broods.** Two residents of a habitat lay an egg. It inherits a parent's body, points of training and sometimes a trait of the other. | Build. Gives habitats a long game and softens permadeath. |
| **Titans.** One colossal wild bug per region, fought in parts. | Next pass. Wants its own rig, camera and arena. |
| Tag duels, three against three | Later, once partners prove the controls have room. |
| Online play beyond Wi-Fi | Needs a server; out of scope. |

## Work, in order
1. Browser build: compatibility renderer, light textures, packed engine, touch, saves. Same light textures for a small APK.
2. Partners in the simulation, then the button, the leap, the bots and rivals, and the choice in the den.
3. Broods: rules, the nest, hatching.
4. Bots, balance, playtests, ship.

## Outcome of 1.6
- Browser build: runs in Chromium, 54 MB to load, saves survive closing the page. Eight scripted playthroughs pass inside the browser. The app download went from 161 to 77 MB by halving model textures.
- Partners: on the shipped numbers (84 bot fights each) snare wins 62%, mend 55%, shield 51%, strike 50%, and nobody 32%. Snare is a little strong and is the first thing to trim. Carrying one against a rival without one is a real edge, so rivals match you.
- Broods: 0 to 3 eggs in a bot's first circuit, 4 to 11 over two. They made no measurable difference to how often bots lose.
- Careers: all nine finish one circuit and all nine finish two. Worst wall 7, down from 8.
- Found on the way: partners did nothing on landing (an `else` bound to the wrong `if`), and the first clean rules run had not included the partner tests. The checker now catches that shape. The den's bug row fell off the screen for a bug with four molts, which predates this version.
- Next: titans (one colossal bug a region, fought by three of yours in turn), 3 v 3 duels, and whatever a real phone says.


# 1.7.0 "Titans": one colossal bug a region
**What it is.** Beat a region's champion and its titan wakes. Three of your bugs go into its lair, one at a time. It is about four times their height, so the duel changes: you fight a place, not a face.

| | Grumhold | Ossivor | Noctivane | Imperatrix |
|---|---|---|---|---|
| Region | Rotwood | Ossuary | Gloamcap | Amber Throne |
| Body | weevil under a rotten stump | antlion | whip spider | termite queen |
| Own trick | charge | burrows, erupts under you | puts the lights out, long whips | calls her brood, resin pools |

- **Legs, then heart.** All six legs can be broken. Every second one brings it down and opens its heart for six and a half seconds. With all six gone it can no longer rise.
- **Same hands.** Its swings come from three sides and are blocked and parried like any other. Stomps, charges and eruptions cannot be blocked: dodge or leave.
- **Tagging.** The horn button sends in the next bug, which arrives with its partner trick. If one falls, the next goes in.
- **Stakes.** Bring it down and everyone who fell is carried out alive. Fail, or leave, and it keeps the first that fell. Written to disk as it happens.
- **Reward.** The first kill gives a weapon cut from the body, found nowhere else. It wakes again after some days, for amber and gear.
- **Order of work.** 1 bodies, 2 rules with tests, 3 view and lairs, 4 screens, saves and rewards, 5 relic weapons and sound, 6 balance, playtests, ship.

## Outcome of 1.7
- Bot win rates against each titan (45 fights a cell, trio raised to its level), weak / middling / good player: Grumhold 71 / 73 / 84%, Ossivor 56 / 64 / 87%, Noctivane 51 / 64 / 82%, Imperatrix 44 / 62 / 71%. Fights last about 90 to 150 seconds.
- Careers: all nine finish one circuit with titans in. Middling and good bots lost one titan fight in 24; newcomers lost 10 of 21 and still brought down 11. All nine finish two circuits as well. Second-circuit titans were too soft (bots won 32 of 32) and were made stronger; newcomers now lose there too, middling and good bots still rarely do.
- Lairs: 142-160 thousand triangles and about 70 draw calls in the opening view, less than a hunt. Full-size textures peak at 111 MB.
- Found on the way: every hit on the open heart was being scored as a hit on a leg, because the blow stunned the titan an instant before the damage was counted. Fights ran five minutes until that was fixed.
