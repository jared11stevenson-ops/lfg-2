# Prototype: the COUNCIL (scout COUNCIL-AGE)

The age layer as dealt cards. A crisis or opportunity the simulation really has (drought, plague, a rival's ultimatum, a wonder race a few points apart, a heresy, a splitting tongue, the space race, a doctrine offer...) becomes one big card written from the live state and the people's body and senses, with 2-3 choices whose effects are previewed as icon chips with numbers. The previews ARE the applied numbers (one function computes both). Some effects land at once, some N ticks later ("Consequence: ..." in the chronicle), some deal a follow-up card (defy an ultimatum -> "The reckoning"; exile heretics -> "The exiles return"; let a tongue split -> "A new tongue is born"). For BLOODLINE, 8 card types also carry a NEXT-LIFE modifier.

## Files
- `sim/council.gd` (new): deck, 20 card types (17 dealt from state + 3 follow-ups), body/sense lens, effect resolver, chronicle, between-lives API.
- `ui/council_cards.gd` (new): phone card (tap a tile, swipe left/right = first/last, thumb on the text holds the timer, 5 s "let it ride" bar, keys 1-3 / Enter on desktop), chronicle strip after a choice.
- Hooks (3 lines + 6-line helper): `sim/ecosim.gd` phase 6 calls `Council.step` only if `planet_flags["council"]`; `game/play.gd` `_council_attach(layer)` in both start paths. Off by default: AI-only runs and old tests are untouched.
- `tests/test_council.gd` (8 tests, 627 checks), `tools/council_ab.gd` (A/B), `tools/council_shot.gd` (phone screenshots).

## API for the between-lives screen (BLOODLINE)
```
var card := Council.deal_between_lives(sim)     # {} if nothing calls for one; cooldowns respected, the gap ignored
Council.preview(sim, Council.people(sim), card["choices"][i])  # numbers to show
Council.apply(sim, card, i)                      # i = -1 lets it ride; returns exactly the preview
Council.life_modifiers(sim)                      # what the next life will feel (copy)
Council.consume_life_modifiers(sim)              # call when the heir starts: returns and clears
```
Life modifier keys: `food` (fraction, -0.2 = 20% scarcer forage), `raiders` (extra hostile bands at the heir), `heir_vigor` (fraction of heir health/energy), `helpers` (friendly kin), `shelter` (safe dens). Cards that set them: drought (ration: food -20%; take grain: +1 raider), plague (close borders / scatter: heir vigour -5% / -12%), ultimatum (defy: +2 raiders), reckoning (fight: +3 raiders), bounty (feast: food +25%), refugees (take in: +2 helpers), fouling (burn on: food -15%, vigour -5%), border clash (strike back: +1 raider; walls: +1 safe den). NOT YET READ by the life loop: the life side (spawning raiders, scaling forage) is the integrator's 1-2 h job.
The doctrine key flow is kept: an offer deals the "age turns" card; choosing calls `Doctrine.adopt`; keys 1-3 / people panel / elders still work and the card is dropped if the offer is taken another way (tested).

## Evidence
- Tests: `tools/gslot.sh tools/run_tests.sh council` -> 627 passed, 0 failed. Covers: >= 15 types build from live state with 2-3 choices; body (flier / burrower / swimmer) and sense (echo vs scent) change the cards; deck priority, cooldown, no repeat; preview == applied for every choice of every type (wealth, unrest, lore, folk, relation, wonder, rival wonder, sky; including an empty purse); delayed consequence lands on its tick; follow-up card dealt and names the rival; doctrine flow kept; let it ride; next-life modifiers set/consumed; >= 6 types carry one (8). doctrine 980/0, civ_play 6/0. Full suite (before the one-line between-lives flag): 11,575 passed, 0 failed, 86 files.
- A/B (`tools/council_ab.gd`, mature world = 320 ticks of history, player kind founded Head Start style, saved once, then 300 ticks per arm; 6 seeds, 24 runs). Player people after 300 ticks:

| seed/kind | arm | age | lore (xp) | folk | wealth | unrest | mean rel | cards |
|---|---|---|---|---|---|---|---|---|
| 1 mole | off / ride / first / last | 1/1/1/**2** | 73/86/75/93 | 64/**1**/40/83 | 1025/1647/267/909 | .08/.02/.08/0 | .05/.18/**-.46**/.01 | 0/10/5/15 |
| 2 weaver | off / ride / first / last | 2/2/2/2 | 173/166/155/150 | 2040/2590/**4607**/2071 | 14.5k/15k/28k/10k | .24/.30/.21/.26 | .01/.02/.06/.01 | 0/10/15/16 |
| 3 frog | off / ride / first / last | 1/1/1/1 | 65/76/70/81 | 317/1650/1546/1529 | 2.9k/14.6k/12.4k/26.5k | .24/.28/.25/.35 | .01/-.05/.19/.02 | 0/10/11/17 |
| 4 squirrel | off / ride / first / last | 2/2/2/**1** | 99/94/96/103 | 1451/**148**/575/390 | 16.4k/39/7.8k/6.0k | .27/.30/.45/**1.49** | .05/-.18/.40/-.09 | 0/10/14/18 |
| 5 nightbat | off / ride / first / last | 2/2/2/2 | 102/94/120/130 | 3537/225/1930/2590 | 36k/18k/64k/40k | .57/.08/.23/.21 | .02/-.15/.02/.01 | 0/10/15/17 |
| 6 ant | off / ride / first / last | 1/1/1/1 | 33/37/43/41 | 9061/8972/**25577**/14974 | 43k/51k/68k/52k | 0/.24/1.06/.25 | -.40/-.83/0/-1.15 | 0/10/10/13 |

  What it shows: choices change outcomes a lot (age reached differs in 2 of 6 worlds, folk by 3-10x, relations by up to 0.9). What it does NOT show: the sim is chaotic, so part of each spread is a butterfly effect of any perturbation, not the choice's designed effect; 300 ticks is far short of orbit (~1,300+), so orbit timing was NOT measured. Some arms look harmful (mole "ride": folk 64 -> 1; squirrel "last": unrest 1.49) and need balance. The A/B ran before the body-lens fix below (the mole was then read as a swimmer) and before the next-life keys (which do not touch the sim).
- Screenshots (2160x1080, --touch, LOOKED at): `docs/overhaul/shots/council_rook_ultimatum.jpg` (flier; third choice "Fly over their councils"), `council_mole_drought.jpg` (burrower; "Dig for the deep water", galleries text), `council_ant_wonder_race.jpg` (the seahorse was asked for but is not in seed 11's world, so the game fell back to the Quarry Ant: burrower + scent, "Tunnel under their site"). Seen and fixed: a mole was classed a swimmer (gene order), long rival names cut off, text touching the emblem (rook shot is from before that fix). Two of the three shots are both burrowers: a swimmer shot is still owed.

## What works / what does not
- Works: cards from real state with real names, moods and numbers; previews truthful by construction and by test; chronicle + delayed consequences + follow-ups; body/sense variants; one-thumb card readable at phone size; doctrine choice now a card.
- Not done / weak: the next-life modifiers are not read by the life loop yet; card prose is template-y (2-3 variants per type, mostly by body; sense mostly flavours the gather line and some third choices); numbers unbalanced (see mole/squirrel); no sound/animation on deal or choice; the card covers the screen and blocks play while up (fine between lives, intrusive mid-life); not run on a phone.

## Charter score (my judgement, 1-5)
| Hook 60 s | Decisions/min | Juice | Replay | Sim strength | Phone fit | Cost (5 = cheap) | Risk (5 = safe) | Total |
|---|---|---|---|---|---|---|---|---|
| 2 (comes later than 60 s) | 4 (between lives: 1 big decision per death) | 2 | 4 | 5 | 5 | 4 | 5 | **31/40** |

## 6-hour build-out
1. Life loop reads `consume_life_modifiers` at heir start: raiders via the storyteller, food scales forage, vigour scales heir hp, helpers spawn kin (1.5 h).
2. Show the card in the "while you slept" block after the death card; set `planet_flags["council_between_lives_only"] = true` (already supported) so nothing is dealt mid-life (0.5 h).
3. Balance pass with `tools/council_ab.gd` over 12 seeds at 1,500 ticks; clamp the pop-loss cards (1.5 h).
4. Deal/flip animation, stinger per card type, chip pop on apply (1 h).
5. More prose variants per sense (a blind people never "sees"), swimmer screenshot, rival portrait (procedural creature head) on the card (1.5 h).
