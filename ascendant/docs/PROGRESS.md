# ASCENDANT progress log
Honest status. Only things that were actually run are listed under "Verified".

## Verified (run by keeper, 2026-11-28)
- Test harness: `tools/run_tests.sh` -> 97 checks pass across 4 files (sample math/json, asset gate, registry). Exit code 0; gate CLI exits 1 on failing fixtures.
- Asset quarantine gate (`assets/asset_gate_lib.gd`, `tools/asset_gate.gd`): rejects self-approval (case-insensitive), missing/too-small evidence images, vague evidence, below-floor scores (including when the average would hide them), critical failures, mismatched declared average, runtime generators lacking validated_output_space. 9 fixtures.
- `ApprovedRegistry` returns only gate-valid approved manifests; fraudulent approvals are listed, not served.

## Decisions
- Test base class is referenced by path (`extends "res://tests/test_case.gd"`), not class_name, because headless runs without editor import do not register global classes (a class_name base made the runner hang silently during keeper development; the runner now fails loudly on parse errors).
- Score floor 6/10 per category; evidence >= 40 chars.

## Known failures / gaps
- No real asset manifests exist yet in assets/manifest (only fixtures). Nothing in the game is approved.
- Gate checks that evidence images exist and are loadable; it cannot verify they depict the asset (human/critic review needed).

## Remaining work
See MANDATE_CHECKLIST.md.

## Session log
- 2026-11-28 keeper: harness, gate, registry, fixtures, docs stubs.

## Lead session log — build night 1 (verified by running unless marked)
- VERIFIED: Godot 4.7 headless + software-GL screenshots (tools/shot.sh). `tools/run_tests.sh`: 765 checks pass (genome constraints, ancestry, phenotype validity for all archetypes, sim determinism, silk gating, property-based invention, item legend, save/load round trip incl. post-load determinism).
- VERIFIED (captures): creature lineup (captures/lineup_v2.png), structure gallery (CONSTRUCTED FIXTURE), title screen with live simulated backdrop (ui_title.png), world creation (ui_new.png), crafting workbench (craft_bench.png), real ant civilization from sim output (civ_real_seed12.png).
- VERIFIED (Oracle, docs/oracle/*.json): ecosystem runs 600-1000 seasons at ~100-180 ms/season (1024 regions); sapience emerged in different species per world (ants, rooks, minnows, hares, voles); fixes driven by Oracle: speciation rate limiter, shelter-demand explosion, per-deme civ spam -> merge, fish with no architecture, cognition genes drifting to 1.0 (anatomical manipulator caps + convex brain cost).
- KNOWN FAILURES / NOT DONE: mammal art weak (heads/ears); no multiplayer (NOT implemented — no claim); no tutorial hints yet; player cannot yet interact with civilizations directly (trade/diplomacy/raids as gameplay); ruins have no loot/rediscovery; no bot playstyle suite; audio untested by ear (synth only); mobile perf unmeasured.

## STATUS at consolidation (tick 10) — read this first
ASCENDANT is NOT a finished game. It is a playable, tested foundation of the core loop with real simulation underneath.

VERIFIED BY RUNNING (this session):
- `tools/check.sh` clean; `tools/run_tests.sh`: 791 checks, 0 failures (fails on engine SCRIPT ERRORs).
- Evolution/ecology/civilization simulation, deterministic by seed, survives save/load (test_save_load). Oracle: docs/oracle/t8-t10.json (5 seeds x 500 seasons): civilizations in 5/5 worlds from varied species (rook, hare, reed-gnawer, vole, squirrel, minnow, ant, mole in earlier runs); ecosystem 100-155 ms/season.
- Creature generator: 56/56 deterministic, bounded renders (docs/validation/creature_gen.json); invalid bodies repaired at spawn.
- Player loop: movement, strike/dodge/body-specific ability, grazing/eating, gathering, property-based crafting, heirloom ledger with item history, mate choice + practice inheritance, heirs/permadeath, trade-for-knowledge, ruin search, contextual hints, procedural audio, save/load, title + world creation + settings + pause.
- Multiplayer: authoritative-server PROTOTYPE verified with 3 processes (see docs/MULTIPLAYER.md).
- Bot playtests (docs/playtest/run1-3.json) run clean; predation unit test passes after fixing a real close-range-miss bug.

KNOWN WEAKNESSES (do not treat as done):
- Mammal art still reads as lizards/salamanders (captures/lineup_v3.png). UI text clipping, low-contrast grey biome, boulder density, empty water.
- Only terrain shader is quarantine-approved; creature/structure generators, props, UI kit, mammal plan remain quarantined (assets/manifest).
- Cognition payoffs are hand-tuned numbers (Oracle t8-t10); spiders/frogs/toads/skinks/stoats never reached civilization in tests.
- Bot players are almost never killed (risk too low); combat/permadeath evidence is thin.
- Multiplayer: no graphical client, persistence, PvP laws/safe zones, auth, load test.
- Missing entirely: observer mode UI, branching timelines, performance on mobile, accessibility beyond settings toggles, wars/diplomacy as player gameplay, wide set of structures' gameplay function (they exist as art + sim effects), tutorial beyond hints.

## FINAL STATUS (tick 11, build night 1) — honest summary
Verified by running at this commit: `tools/check.sh` clean; `tools/run_tests.sh` 1717 checks, 0 failures (incl. 926-check 3D model file); real play capture (captures/final_play2.png); Oracle batch seeds 40-42 (docs/oracle/final.json): civilizations emerged in every world around year 40-55 from ash rooks, reed-gnawers, squirrels, voles (species mix varies per world); ecosystem ~100-150 ms/season.
Working: simulation (ecology/evolution/speciation/extinction), emergent intelligence + civilizations with anatomy-driven architecture and ruins, property-based invention, heirloom item histories, player loop (combat, abilities, gathering, crafting, mating/heirs/permadeath, trade-for-knowledge, ruin search), save/load, title/world creation/settings/pause, hints, procedural audio, authoritative multiplayer PROTOTYPE (headless bots only), 2D illustrated art pipeline, and a 3D animal model pipeline (see docs/MODELS3D.md) that is NOT approved for game use.
Not done / not claimed: any approved 3D model (reviewer scored the quadruped 5-7 across ten categories over three rounds; floor is 7); graphical multiplayer client, persistence, PvP laws; GPU frame-time numbers; mobile; observer-mode UI; branching timelines; player-facing diplomacy/war; most structures have art + sim effects but little hands-on gameplay; spiders/frogs/toads/skinks/stoats never became civilizations in tests; bots are rarely killed (risk tuning open); art critique items (mammal 2D look, UI clipping, boulder density) partly open.
