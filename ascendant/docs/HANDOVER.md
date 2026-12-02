# ASCENDANT handover (kept current by every build session)

## How to play
Unzip `dist/ASCENDANT_build.zip` (rebuild with `tools/make_zip.sh`), open the `ascendant` folder in Godot 4.7 (Import -> project.godot), press F5.

## Controls
WASD move, mouse aim, LMB strike, Shift dodge, Q special move, E graze/eat, G gather, C craft/invent, I items, R mate, Z cycle mate, T interact with a people, X search ruins, P people panel (age, doctrines, wonder race), J journal (your story / the world), B bloodline panel (your traits vs the founder's, Enter favours a trait in your young), V diplomacy panel (up/down choose a people, 1-5: trade pact, alliance, gift, embargo, spy), 1/2/3 choose a doctrine when offered (or an heir on the death card), [ and ] world time 1x-64x, Tab observer, F1 help overlay, Esc pause (Resume / Save / Settings: volume, hints, captions, colour-blind palette, reduce motion / Save & return to title). Title > Settings > Controls: rebind 23 keys (click an action, press a key; a used key swaps; saved). Title > Settings: volume sliders, interface size, hints, damage numbers, reduce motion, high contrast, captions for sound cues, colour-blind palette.

## What is playable
Title -> New World (mode: Origins / Head Start / Seven Peoples; species grid with wheel scrolling; seed; history depth) -> play as one animal in a mortal bloodline -> your species may found a people that climbs 7 ages, picks doctrines, raises wonders, and races rivals to orbit (gated by world-power rank, order and a funded programme) -> end-of-run card with legacy score (first to orbit / rival first / transcend / extinct). HUD: vitals, first-steps chain then 13 objectives, people summary, P panel, time speed. Autosave every 90 s (world, bloodline, journal, tutorial progress, founder genome, breeding focus, speed; ~50 ms hitch late game); Pause > 'Save to a slot...' writes Slot 1-3; Title > Continue lists autosave + slots (Delete for manual slots).

## Verified
Tests: 5804 checks (flow verified with tools/flow_shot.gd through the real Main scene) pass (tools/run_tests.sh). Screenshots looked at: HUD, objectives/first steps, end card, P panel, new-world screen, doctrine hint. Soak of the real scene (tools/soak.gd) in Seven Peoples: ~570 ticks in 9 minutes at 64x, no script errors, player's people reached the Electric age.

## Performance (measured, headless script cost on a slow VM)
Simulation: ~190 ms/tick at 5k demes, ~580 ms/tick at 10k demes (linear in demes). Frames: ~15-27 ms with a big city in view after the structure level-of-detail. World time at 64x: ~1 tick/s late game.

## Balance (tools/balance_report.gd on natural-origin worlds, 3-4 seeds, ticks 2600-4100)
First orbit tick 1,315-1,567 (always a rook); 7-9 peoples in orbit by tick 4,100; 3-7 transcend; all 13 wonders claimed. KNOWN FAIRNESS PROBLEM (improved, not solved): after the survival fix, kin-confederation bonus and raid limits 7 of 14 kinds (4 worlds, tick 2,800) that found peoples reach orbit within ~2,800 ticks (rook dominates: 10 of ~15 orbiters; weaver, squirrel, nightbat, kestrel, frog follow); vole/mole/reed-gnawer reach age 5, hare/skink age 4, stoat age 3, porcupine age 2. Use tools/kind_report.gd on checkpoints made with tools/make_checkpoint.gd.

## Design question for the owner
Aquatic animals (minnow, pike, jelly, crab, oarfish, sea horse) are alive in natural worlds but never awaken (their bodies lack a manipulator: grip x0.9 < 0.28, and grip is only selected once a mind exists). They can be chosen in Seven Peoples mode. Should fish be able to awaken in Origins mode (e.g. lower the threshold for aquatic bodies)?

## Not verified / known issues
- No windowed run on real GPU hardware; frame times only measured as script cost headless on a slow VM (about 15 ms average, 20 ms worst simulation slice).
- No run has yet reached orbit INSIDE THE REAL SCENE (the pure simulation from a tick-1,500 checkpoint now shows a contested space race: first orbit tick 1,664, four peoples in orbit by tick 2,100), so the end card from real play is unseen (only a staged card). Background processes do NOT survive between turns in this environment: run long soaks within a turn.
- 3D models: 0 of 18 approved by the independent Keeper; the game is the 2D painterly version.
- Wonder art reuses existing structure styles; some societies (jellyfish) build very little.
- Seven Peoples: the stoat lineage is fragile; very large realms often sit at maximum unrest.
- Audio: procedural music exists (core/music.gd: age-specific key/tempo/chords, layers pad/bass/pulse/arp/choir/tension, built on a worker thread in ~0.6-1.5 s, crossfaded; stingers for era, doctrine offer, wonder, orbit, treaty, defeat) but NOBODY HAS LISTENED to it: only structure (length, range, seam, sum level) is tested. Mix levels are guesses.

## Next (see docs/GAME_DESIGN.md milestone table)
Death/heir polish + visible trait evolution (M3), diplomacy/trade as player actions (M4), species depth (M5), audio (M6), settings/accessibility/perf (M7), Keeper-approved 3D (M8), balance soak (M9).


## Experimental systems
Memetics (E1): norms spread between peoples; see docs/EXPERIMENTS.md. Toggle with `Memes.enabled`; measure with tools/meme_report.gd.

Tongues (E2): V panel now has 7 actions ([6] Study their speech, [7] Cultural exchange). Each cross-species row shows '% grasp'. See docs/EXPERIMENTS.md.

Oracle (E3): key O opens calibrated orbit odds and what holds your people back. Refit with tools/oracle_calib.gd (several seeds, output to /tmp/oc_<seed>.txt) and tools/oracle_fit.py; constants live in sim/oracle.gd.

Species: 26 kinds now (added Coconut Crab on the new LANDCRAB body plan, and Hearth Cockroach). New body plans must extend every per-plan table (grep for arrays of 14 numbers, e.g. COG_CAP, MANIP_CAP, GRIP_CAP, GRIP_ORGAN, BP_NAMES, MASS_BP, BASE_LEN, SPEED_MUL) and Society.BP_FALLBACK.

Planetary state (E4): O panel now has 'The living world' (biosphere, warming, emitters). V panel has 8 actions: [6] Study speech, [7] Clean-works accord, [8] Cultural exchange. Toggle with Planet.enabled; measure with tools/planet_report.gd (run in background; 3000 ticks takes ~15 minutes).
