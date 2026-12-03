# ASCENDANT: game design (north star)

One sentence: **be one animal in a mortal bloodline, become the founder of a people, and lead it from foraging to the stars before a rival species gets there first.**

The simulation (ecosystem, 26 kinds of societies, doctrines, wonders, power ranks) is the engine. This document defines the *game* on top of it. Everything we build from here on serves the loop below.

## 1. Player fantasy
- You are not a god looking at charts. You are a particular animal with a name, a body and a family. When you die, your heir carries on (permadeath, bloodline).
- Your choices shape a people: what it eats, builds, believes, invents and fights over. Its body (wings, claws, tails, no hands) decides what it can do. Rival species with different bodies race you.
- The ending is yours to earn: reach orbit, transcend, rule the world, or leave a legacy that outlives you.

## 2. The loop (three nested loops)
**Moment (seconds): the creature.** Move, forage, hunt, flee, craft, mate. Abilities per species. Every action has feedback (sound, particles, numbers).
**Generation (minutes): the bloodline.** Raise heirs, pass traits (visible, steerable), meet other animals, found or join a culture. Death is a scene, not a game over: pick an heir.
**Age (tens of minutes): the people.** Each new age offers a *doctrine* choice (keys 1-3). Pick a wonder goal, decide on war/trade/treaties, manage unrest and wealth, push the space programme. Rival peoples act; the world reacts (plague, drought, shocks).

## 3. Modes and win conditions
| Mode | What | Ends when |
|---|---|---|
| Origins | random world, you start as a chosen species | you win, your bloodline ends, or you quit |
| Seven Peoples | seven random species awake at once on equal terms (you lead one) | first to orbit, or tick cap |
| Head Start | one species wakes early, the others later | as Origins |
Win routes (each shown on the HUD as a checklist): **Orbit first**, **Transcend**, **World hegemon**, **Legacy score** (wonders, inventions, years, heirs, species saved). A run always ends with a summary card and a legacy score.

## 4. Screens and flow (every one must exist, look finished, and work with keyboard and mouse)
1. Title: New Game, Continue, Settings, Quit. Music, animated backdrop.
2. New Game: mode, species picker (shows body, strengths, weaknesses, society), seed, difficulty.
3. Tutorial/onboarding: first 10 minutes teach move, forage, craft, mate, heir, found culture, doctrine, wonder.
4. In-game HUD: vitals, objective tracker, people panel (age, orbit blocker, doctrines, wonders), alerts feed (events), minimap/world map.
5. Panels: tech/invention book, doctrine chooser, wonder race, diplomacy, trait evolution, chronicle.
6. Death/heir screen, end-of-run summary with legacy score, pause/settings, save/load.

## 5. AAA checklist (a change is not done until it meets the relevant lines)
- **Stable**: no script errors in tests or on a 30-minute headless soak; saves load; no memory growth.
- **Performance**: 60 fps target on mid hardware in play; sim slices within budget (2.5 ms/frame); loading under 10 s.
- **Feel**: every input has visual + audio feedback; hit-stop, screen shake, particles, animation blends; no dead UI moments.
- **Clarity**: a new player knows what to do next at all times (objective tracker + contextual hints); every number has a tooltip.
- **Readability**: UI scales, readable fonts, colourblind-safe palette, rebindable keys, subtitles for audio cues.
- **Art**: consistent painterly look (docs/ART_CONSTITUTION.md); no 3D model ships without the independent Keeper's approval (subagents only); species are visually distinct.
- **Audio**: music layers by age and danger, per-species sounds, mix levels set.
- **Content depth**: every species has its own doctrines, wonders styles, tools, abilities; no two species play the same.
- **Balance**: measured across many seeds (orbit timing 1,300-1,500 ticks for the leader; no species permanently stuck; no single people hoarding the world).
- **Honesty**: every claim in docs is backed by a test, a measurement or a screenshot that was actually looked at.

## 6. Milestones (status table; update as you go)
| # | Milestone | Status |
|---|---|---|
| M0 | Simulation engine: ecosystem, civs, doctrines, wonders, space race | done (engine) |
| M1 | **Playable loop**: title -> new game -> play -> objective tracker -> end-of-run summary -> legacy score; clear HUD for people/doctrine/wonders | in progress: objective tracker (13 objectives), run-end detection (orbit first / rival first / transcend / extinct), legacy score + end card DONE and screenshot-verified; P people panel (age progress, doctrines held/offered, 13-wonder race) DONE and screenshot-verified; new-game mode picker (Origins / Head Start / Seven Peoples via core/scenario.gd) DONE and screenshot-verified; species grid now scrolls (it overflowed the screen) |
| M2 | **Onboarding**: scripted first-ten-minutes tutorial with hints and a goal chain | in progress: people-layer hints (P panel, wonder goal, doctrine offer with names, orbit goal) via core/hints.gd DONE and screenshot-verified; creature-level hints already existed; first-steps chain (8 steps: move, graze, strike, ability, gather, craft, mate, P) in the HUD, replaced by the objectives once done, DONE and screenshot-verified; still todo: heir/death hints review, a real-player playtest |
| M3 | Death/heir flow polished + bloodline traits visible and steerable | mostly done: B panel (12 traits vs the founder, risers/fallers, breeding focus pulls the favoured trait toward the better parent each litter), new bloodlines stay in your species; death scene with heir choice (card lists up to 3 living heirs with their biggest trait difference; keys 1-3 / Enter, 20 s auto-pick) DONE and screenshot-verified; todo: death animation/camera, bloodline history screen |
| M4 | Diplomacy, trade, first contact (treaties, embargoes, espionage) as player actions | mostly done: sim/diplomacy.gd + V panel (contacts, relation bars, 5 actions with costs and chances), trade pacts double pair income, embargoes cut income, spying steals crafts; screenshot-verified; todo: AI reacting to treaties beyond relations, war declaration/peace terms, first-contact event |
| M5 | Species depth: unique abilities, doctrines, wonder looks per species; Seven Peoples as a mode | partly done: Seven Peoples mode DONE; 26 signature doctrines (one per kind of animal, always among its three choices, marked with a star: e.g. Colony Algorithm for ants, Silk Network for weavers, Echo Atlas for bats); wonder looks follow anatomy; species special moves existed; todo: species-specific wonders/names, per-species tutorial hints, species voices |
| M6 | Audio: music layers, per-species SFX, mix | in progress: procedural age-layered music + danger layer + 7 stingers wired to game events (tested structurally, never listened to); todo: per-species voices, mix pass by ear, music settings (volume slider exists) |
| M7 | Polish (time speed [ ] 1x-64x DONE; F1 controls overlay DONE; captions for sound cues DONE; colour-blind palette (blue/orange) DONE; key rebinding DONE; gamepad play DONE (menus still mouse/keyboard); still todo: UI scale in-game, gamepad menu navigation/rebinding): juice, accessibility, settings, save/load robustness, perf pass | todo |
| M8 | 3D: Keeper-approved models in play, camera, lineup evidence | todo (0/18 approved) |
| X1 | EXPERIMENT: memetics (cultural DNA), see docs/EXPERIMENTS.md | replicators, spread, conquest, schism drift, exchange action, journal DONE; causal 'why' view and rebalance todo |
| X2 | EXPERIMENT: tongues (channel-shaped language, pidgin ceilings, Study action), see docs/EXPERIMENTS.md | core done: channels, grasp, Study, V panel; incidents and visible pidgin todo |
| X3 | EXPERIMENT: the Oracle (O panel: calibrated orbit odds + levers), see docs/EXPERIMENTS.md | built and cross-validated on 12 seeds; needs more seeds, uncertainty band, end-card use |
| X4 | EXPERIMENT: planetary state (greenhouse, biosphere meter, accords), see docs/EXPERIMENTS.md | built; 2-world measurement; needs more seeds and play-testing |
| X5 | EXPERIMENT: gene-culture coevolution (norms breed traits), see docs/EXPERIMENTS.md | built and unit-tested; paired test detects a small real effect (+0.054 per 700 ticks, t=3.2, n=9) |
| X6 | EXPERIMENT: rival personalities learned from outcomes (V panel sentence), see docs/EXPERIMENTS.md | built and tested; crowding keeps all three ambitions alive (military 41%, research 39%, trade 20%) but overshoots; prior art exists for the core idea |
| M9 | Balance + soak across 20 seeds; final QA; handover | started: tools/balance_report.gd; 4 seeds measured; found only fliers/weavers (4 of 24 kinds) reaching orbit, partial fixes landed (population floor, catch-up, institutional discount, rank slack), non-fliers still rare; need many-seed per-kind fairness harness |

## 7. Rules of work
- Build vertically: each milestone ends with something a person can *play*, verified by a screenshot or scripted playthrough that was looked at.
- The unrelated LFG game at the repo root is never touched.
- Log every session in docs/plans/GAME_LOG.md (planned, done, measured, broken, next).


## Presentation layer (session 53): the "feel" systems
1. **Impact** (core/impact.gd, game/fx_layer.gd): hits throw sparks; the camera shakes when the player hits or is hit (scaled by damage over the victim's health, capped, off under reduced motion); a red edge flash when the player is hurt. Fights between other animals do not shake the screen.
2. **Day, night and season grade** (core/grading.gd, art/shaders/grading.gdshader, game/grading_layer.gd): a 110-second day with warm sunrise and sunset, a darker blue night, and a season tint (Thaw fresh, Bloom rich, Harvest amber, Frost pale and blue). Weaker under reduced motion, weakest under high contrast. Cosmetic only: it does not change sight or the simulation.
3. **Atmosphere** (game/atmosphere.gd): pollen by day in Thaw/Bloom, fireflies at night, falling leaves on Harvest days, snow in Frost; cross-fades when the mode changes; off under reduced motion.
4. **Senses view** (E8) sits on top of these. Layer order: grading (4), senses (5), HUD (10).
