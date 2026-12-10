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

## Life loop: end-to-end QA and balance (WP1, merged with WP2 BetweenLives and WP3 phone HUD)
Walkthrough with real touch events (`tools/ascent_bot.gd mode=life species=stoat secs=340 idle=60 menu=1 shots=...`, xvfb, 2160x1080 `--touch`; `idle=N` stops the
bot after N s so a predator gets it). The sequence:
- New World.
- First life: the first card comes at 24-37 s (mean); the telegraphed stalker at 45 s.
- Death by a predator. The death card names the nemesis, shows the heirs with "inherits X, Y", and the pick taps work.
- BetweenLives (block, summary).
- The heir wakes in the den with "Inherited: ..." and the nemesis banner.
- Second life: MENU drawer, then left-handed, then the drawer again.

The last run had no script errors.
Shots (looked at): `shots/life_{first,death,bl_block,wake,menu,lefty}.png`.

Fixed in this pass:
- **BetweenLives fallback.** It now really closes a hung sequence. At 60 s, a council card that is still open gets two 30 s grace periods. Anything else is `abort()`ed: its pause and hidden layers are restored and its layer is freed. Then the heir wakes. Before, the timer woke the heir under a still-paused overlay.
- **Generation number.** BetweenLives got the heir's generation, so the first death read "Generation 2 rests". `info.gen` is now the generation that ended; `info.heir_gen` is the heir's.
- **MENU in a life.** The run HUD's own pause button collided with the phone MENU button. In a life the run HUD keeps the MENU button and drops its pause button; the XP bar, HP bar and AUTO keep clear of MENU (lefty too). The run HUD hides while the drawer is open (it drew over it). The normal HUD returns while a drawer panel is open.
- **Freed body.** `play._danger_now` did a typed assign of a freed body (a script error when an heir woke and the foes were freed).
- **Life length.** In a life the player takes 30% of incoming damage at birth, rising to 75% by 4:30 (`Ascent.life_dmg_mult`, one meta read in `critter.take_hit`). Heirs get a 45 s den (was 30 s). The life body has an HP floor of 45 before the x2, so a small young heir still fights.

Balance, headless bot, `--fixed-fps 20`, 3 species (stoat, weaver, porcupine), 600 s of life time per session, 3 bots in parallel:

| | before (6 sessions) | pass 1: dmg 0.4-0.85 (9 sessions) | pass 2: dmg 0.3-0.75, den 45 s (5 sessions) |
|---|---|---|---|
| lives | 23 | 24 | 12 |
| median life | 55 s | 155 s | 162 s |
| deaths by old age | 0 | 3 | 1 |
| first card, mean | 26 s | 30 s | 37 s |
| evolutions | 3 (blur, chorus) | 5 (ambush, blur, chorus, night, widow) | 6 (blur, chorus) |
| nemeses per 10-min session | 1,1,3,3,1,1 | 0,1,2,2,1,2,2,0,2 | 1,3,0,1,2 |
| world ticks per BetweenLives block | - | 14-16 | 13-14 |
| frame ms with 15+ foes (CPU shared by 3 bots) | - | median 15-23 | median 19.7, p95 34 |

Pick spread in pass 2: 15 different ids (pack 14, nose 10, echo 7, sprint 6, chorus 5, ...).

Pass 3 (committed values: dmg 0.25-0.65, den 45 s), 3 sessions, one per species:
- 6 lives, median **178 s** (139, 173, 175, 181, 195, 300).
- 1 death by old age; first card mean 40 s.
- Evolutions: fortress, widow. Nemeses per session: 1, 1, 2. 12 different picks.

A solo bot (porcupine, no other bot running) measured a frame cost of **median 16.3 ms, p95 26.9 ms with 15+ foes** (n=764). That is at the 16 ms target, not under it.
The small samples (6 and 2 lives) make the median only indicative.

Still wrong:
- **Median life is borderline.** Pass 2 measured 2:40 (n=12); pass 3 measured 2:58 (n=6, too small to call it 3-5 min). The short lives are mostly nemesis repeats on heirs: Sun Kestrel and Dragon Snake heirs die at 34-70 s. The next knob is the nemesis's damage to an heir in its first minute.
- **First card is later.** The first card moved from about 26-30 s to 37-57 s mean, with XP rules unchanged. The bot kills less while it is tougher? Not investigated.
- **No people dawns for these species.** Measured with `tools/dawn_probe.gd`, 8 lives of BetweenLives feed at 12-15 ticks each:
  - The stoat's ratchet is 8 of 70 by tick 148.
  - The weaver and porcupine stay at ci 0.05-0.17 (the gate is 0.3), with a ratchet of 0.
  - BetweenLives' "+6 culture" is gone within about 4 ticks: the ratchet decays 1.5/tick whenever the per-tick gate fails.
  - A bigger block cannot fix this: 24 ticks x 6 lives gives roughly 30 gate ticks at +0.2 each.
  - It needs a sim/WP2 change: a culture floor that does not decay, or a lower ratchet gate for the player's line.
- **Frame cost is at the target, not under it.** A solo run measured 16.3 ms median with 15+ foes (the pre-merge Ascent run measured 10.8 ms). Not profiled; the first thing to try is the life-mode foe cap, now 5 + t/25 up to 24.
- **Bot timeouts.** In 2 parallel sessions, the second New World did not start within the bot's 180 s wait (CPU contention); this was not a life-loop failure.
- **Nemesis banner.** The banner in game/nemesis_layer.gd truncates long names ("SONAR BANE OF THE LINE OF FA") and its subtitle runs past the box.
- **Council card not seen.** A fresh New World has no people, so this walkthrough never reached the council card. WP2's `tools/between_lives_bot.gd world=mature` covers it.
