# Prototype: ASCENT (the run loop) — step 1 of BLOODLINE

Scout ASCENT-RUN, 10 Dec. Nothing here has run on a phone. Numbers are from a headless touch bot and from xvfb screenshots I looked at.

## What it is
A 10-minute survival run of one real animal of the world (title: **ASCENT - 10 min run**, the button below cycles the animal). Waves of real Critters of other species of this world hunt you; kills, forage and surviving give XP; a level-up pauses and offers 3 MUTATION cards weighted by your body's real phenotype / genome (a spider sees "Silk Snare — your body is built for this"); cards stack to 5 and pairs evolve into named evolutions (gold card). A storyteller sends a telegraphed real predator every 40-90 s; elites, two apex bosses and four weather shocks (frost, bloom, drought, thunderstorm) are on a fixed clock. Ends in FALLEN / ASCENDED with time, kills, level, score, marks (Hall currency, buys Meta perks).

## Files (additive; hooks are 1-3 lines each)
- `core/mutations.gd` — 15 mutations, 8 evolutions, trait weighting, offer / take, XP curve. Pure.
- `core/ascent_rules.gd` — the run clock: spawn rate, foe cap (40), foe toughness / bite ramps, timed events, shocks, score, marks. Pure.
- `game/ascent.gd` — the run node (spawning, steering foes and pack allies, pickups, mutation effects in Critter terms: bite, armor, speed, hp, stun, take_hit; venom spit, thorns, echo pulse, silk, gust, burrow burst, regen, frenzy), storyteller, drawing of orbs / spit / telegraphs / rings.
- `ui/ascent_hud.gd` — XP bar, HP + stamina, clock, kills, AUTO/MANUAL toggle (112x56), cards (300x330, taps ignored for 0.45 s), result card (230x64 buttons).
- Hooks: `game/play.gd` (`ascent` var, `start_ascent(arch, life_mode)`, kill + death forwarding), `main.gd` (launch, AGAIN/TITLE, never writes the sandbox autosave in a run), `ui/title.gd` (2 buttons), `game/touch_controls.gd` (only STRIKE / DODGE / SPECIAL / pause in a run), `game/aaa_layer.gd` (no minimap / tutorial ring in a run).
- `tests/test_ascent.gd` (9 tests), `tools/ascent_bot.gd` (touch-only bot).

## Hooks for BLOODLINE (a life = a run in the normal game)
`Ascent.life_mode = true` (or `play.start_ascent(arch, true)`): the clock is `LIFE_LEN` = 300 s and ends the life as "old age"; no boss events (shocks and the storyteller stay). Signals: `life_ended(info)` with `cause` ("killed" / "old age" / "triumph" / "died"), `killer` {sp, name, tier, critter_id} (for the Nemesis), `picks`, `owned`, `evolved` (heir inheritance), `score`, `xp_total`, `level`, `t`; `mutation_picked(id, kind, stack)`; `level_up(level, t)`; `threat_telegraphed({sp, name, dir, lands_in})`. NOT yet wired into the normal game: that is build step 1's merge work.

## Storyteller
Every 40-90 s (first at 45 s): a land carnivore of this world at least 70% of your mass (real predator) is announced (banner "A Sun Kestrel is stalking you!", danger sting, 40 ms buzz), a dark shadow + red ring marks its landing spot and a red arrow at your body points at it for 2.5 s; then it rushes in a straight line at 2.2x your speed (sidestep or DODGE through it). Its bite is scaled down to 45% before minute 2. Ambient wildlife is told to stop hunting you (the storyteller owns danger).

## Measured (10 runs, headless, `--fixed-fps 20`, real touch events only, auto-attack on, 3 species)
| | value |
|---|---|
| runs / triumphs | 10 / 1 (Dew Weaver, 600 s, 221 kills) |
| end times (s, sorted) | 24, 27, 63, 74, 105, 114, 186, 203, 292, 600 (median ~110) |
| by species | stoat 74 / 105 / 203 / 292; weaver 24 / 63 / 600 WIN; porcupine 27 / 114 / 186 |
| first level-up | 18-38 s, mean 26 s (8 runs; 2 died before it, at 24 and 27 s) |
| level-ups per minute | ~1.5 mean; level-ups by 90 s: 5,1,2,2,0,0,5,2,4,2 |
| kills | mean 69, min 5, max 221 |
| picks (all) | Keen Nose 13, Sprinter 5, Silk 5, Thick Hide 5, Burrow 4, Pack 3, Echo 2, Lungs 2, Fangs 1, Thorns 1, Heart 1, Venom 1 |
| evolutions / apex kills | 0 / 0 in 10 runs |
| frame cost, headless (script + engine, no GPU; box shared with ~12 agents) | all frames median 12-20 ms, p95 28-39 ms; with 25+ foes median 26 ms, p95 45 ms |
| rendered (xvfb, llvmpipe software GL) | ~125 ms median: software rendering, says nothing about a phone |

Bot: kites away from crowds, charges when fewer than 4 foes are near and HP > 35%, takes evolutions, else 60% stacks something it owns. Card / result / title taps are real touch events at the HUD's own rectangles (one NOTE fallback fired in an earlier batch when a stale crash report overlay blocked the title; none in the measured 10).

## Screenshots (looked at; 2160x1080 --touch, halved)
`shots/ascent_mid.png` (HUD mid-wave, an elite with its bar), `shots/ascent_cards.png` (level 3 card pick, Dew Weaver: two "built for this" cards), `shots/ascent_result.png` (ASCENDED card). The screenshot run used `tough=1` (HP floored at 40% for 4 min so it reaches a busy wave); never in the measured runs.

## What works
- The loop runs end to end from the title on touch only; cards, result, AGAIN / TITLE, pause.
- First card at ~26 s, power visible by 90 s (2-5 cards); species-flavoured offers (silk for the spider, quills / hide for the porcupine).
- Cards and result card are readable at phone size.

## What does not (yet)
- Too lethal / too swingy for the bot: median life ~110 s against a 10-min target; 2 of 10 died before 30 s to fodder. A human who dodges should do better, but tune: foe bite ramp, fodder count before 90 s.
- Zero evolutions and zero apex kills in 10 runs: the evolution needs 3 stacks across a pair; with 15 cards that pairing rarely happens. Offer the second half of a pair more often once one half is owned.
- Keen Nose dominates picks (bot policy + its 1.6-weight base): fine for XP, dull as a choice.
- Leaks from the sandbox HUD: the "ACT: Pair with a mate" prompt and the floating pause button; the player animal is hard to find among large foes (needs a ground ring / outline).
- Mutations change the phenotype the art reads (quills, toxin, wing, glow), but I did not verify the redraw is visible on the body.
- Card icons are plain colour discs; "Legacy score" value overlaps its label on the result card.
- Frame cost: 26 ms median script with 25+ foes on a contended desktop core is already over a 60 fps budget; a phone will be slower. Cap foes lower (25?) or batch foe AI before merging.

## Charter score (my judgement, 1-5)
| Hook 60 s | Decisions/min | Juice | Replay | Uses sim strength | Phone fit | Cost (6 h) | Risk | Total |
|---|---|---|---|---|---|---|---|---|
| 4 | 3 | 3 | 4 | 3 | 4 | 4 | 4 | 29/40 |

## Next (6-hour build-out, in BLOODLINE order)
1. Wire `life_mode` into the normal play scene: every life is a run; old age at 300 s; `life_ended` feeds the death card (killer -> Nemesis, 1 picked mutation -> heir).
2. Tuning pass with the bot (target median life 3-4 min, first card 30-40 s, an evolution in 1 run of 3).
3. Evolution pacing, card icons, player ground ring, hide the remaining sandbox prompts, real rival waves (competitor species, not only predators).
4. Foe AI cost: tick foe steering every 0.1 s, cap 25-30 on Quality tier 1+.

How to run: title -> ASCENT. Bot: `tools/gslot.sh $GODOT --headless --path . --fixed-fps 20 -s tools/ascent_bot.gd -- --touch runs=5 species=stoat,weaver,porcupine` (add `shots=/tmp/x/asc tough=1` under xvfb for screenshots).
Full suite (gslot, 09:39 UTC): TOTAL passed=11720 failed=0 files=86 (85 existing + test_ascent.gd); no existing test changed.
