# ASCENDANT handover (kept current by every build session)

## How to play
Unzip `dist/ASCENDANT_build.zip` (rebuild with `tools/make_zip.sh`), open the `ascendant` folder in Godot 4.7 (Import -> project.godot), press F5.

## Controls
WASD move, mouse aim, LMB strike, Shift dodge, Q special move, E graze/eat, G gather, C craft/invent, I items, R mate, Z cycle mate, T interact with a people, X search ruins, P people panel (age, doctrines, wonder race), J journal (your story / the world), B bloodline panel (your traits vs the founder's, Enter favours a trait in your young), V diplomacy panel (up/down choose a people, 1-8: trade pact, alliance, gift, embargo, spy, study speech, clean-works accord, cultural exchange), O oracle and living-world panel (orbit odds, biosphere), 1/2/3 choose a doctrine when offered (or an heir on the death card), [ and ] world time 1x-64x, Tab observer, F1 help overlay, Esc pause (Resume / Save / Settings: volume, hints, captions, colour-blind palette, reduce motion / Save & return to title). Title > Settings > Controls: rebind 23 keys (click an action, press a key; a used key swaps; saved). Title > Settings: volume sliders, interface size, hints, damage numbers, reduce motion, high contrast, captions for sound cues, colour-blind palette.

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

**New evidence (session 47).** I added an off-by-default switch `EcoSim.aquatic_awaken` that lifts the manipulator rule for aquatic kinds, and ran 4 worlds to tick 2000 (tools/aquatic_report.gd): zero aquatic peoples founded, so the manipulator is not the main blocker. The neuron budget is: the awakening gate needs a cognition index above 0.30, and the best index each body plan can reach under its caps is: fish 0.304 (marginally over the cognition gate; NOTE the later finding in EXPERIMENTS.md E7 addendum: the hands gate was often open by luck through random silk/burrowing, so the real blocker for fish is the mind, cognition about 0.12 of 0.30; corrected in session 61), jellyfish 0.04, sea horse 0.15, snapping turtle 0.21, deep crab 0.32 (only with every cognition gene at its cap, and deep-sea only); for comparison quadruped 0.95, bird 0.71, bat 0.52, reptile 0.54, amphibian 0.45, arachnid 0.42, insect and land crab 0.32 (barely above the gate). So letting aquatic animals awaken means raising their cognition caps (real precedents: dolphins, octopuses, which this game does not model as separate body plans), not flipping a switch. Options: (a) leave as is and say so in the species picker; (b) raise FISH and SEAHORSE caps and the manipulator caps for a 'tentacle/fin-grip' route; (c) add a cephalopod body plan. Needs your call.

## Not verified / known issues
- No windowed run on real GPU hardware; frame times only measured as script cost headless on a slow VM (about 15 ms average, 20 ms worst simulation slice).
- (Update, session 49: one real-scene run did reach orbit and fired the end-card event, Seven Peoples mode, seed 9, tick 1232, see docs/plans/GAME_LOG.md.) Older note: no run had reached orbit INSIDE THE REAL SCENE (the pure simulation from a tick-1,500 checkpoint now shows a contested space race: first orbit tick 1,664, four peoples in orbit by tick 2,100), so the end card from real play is unseen (only a staged card). Background processes do NOT survive between turns in this environment: run long soaks within a turn.
- 3D models: 0 of 18 approved by the independent Keeper; the game is the 2D painterly version.
- Wonder art reuses existing structure styles; some societies (jellyfish) build very little.
- Seven Peoples: the stoat lineage is fragile; very large realms often sit at maximum unrest.
- Audio: procedural music exists (core/music.gd: age-specific key/tempo/chords, layers pad/bass/pulse/arp/choir/tension, built on a worker thread in ~0.6-1.5 s, crossfaded; stingers for era, doctrine offer, wonder, orbit, treaty, defeat) but NOBODY HAS LISTENED to it: only structure (length, range, seam, sum level) is tested. Mix levels are guesses.

## Next (see docs/GAME_DESIGN.md milestone table)
Death/heir polish + visible trait evolution (M3), diplomacy/trade as player actions (M4), species depth (M5), audio (M6), settings/accessibility/perf (M7), Keeper-approved 3D (M8), balance soak (M9).


## Experimental systems (all flagged EXPERIMENTAL in play; design notes, prior art and measurements in docs/EXPERIMENTS.md)
| System | What the player sees and does | Toggle / tool | Status |
|---|---|---|---|
| E1 Memetics | P panel: cultural norms with the recorded cause of each; V [8] Cultural exchange; journal lines | `Memes.enabled`; tools/meme_report.gd | built; effect on orbit timing small (about 2% earlier with norms), not proven |
| E2 Tongues | V panel: '% grasp' per cross-species people, a sentence on channels and limit, a pidgin glossary; V [6] Study their speech; misunderstanding incidents | no separate tool (tongue effects show in tools/meme_report.gd runs) | built; no balance effect; words are decorative |
| E3 Oracle | O panel: calibrated odds of who reaches orbit first, levers holding your people back; end card shows your odds | tools/oracle_calib.gd + tools/oracle_fit.py (constants in sim/oracle.gd) | cross-validated on 20 worlds; Brier 0.145 vs 0.708 uniform; default Origins worlds only |
| E4 Planetary state | O panel 'living world': biosphere, warming, biggest emitters; V [7] Clean-works accord; AI accords | `Planet.enabled`; tools/planet_report.gd (3000 ticks takes about 15 min) | built and re-tuned; AI accords appear in 3 of 4 worlds; no measurable effect on the race |
| E5 Gene-culture | P panel: each norm 'breeds toward' traits; norms nudge the genomes of a people's animals | `Memes.shaping`; tools/gene_culture_controlled.gd | built and unit-tested; paired test detects a small real effect (+0.054 per 700 ticks, t=3.2, n=9); too small to see by eye in one run |
| E6 Rival personalities | V panel: what each rival seeks, how often it changed course, its last lesson | `Personality.enabled`; tools/personality_report.gd | built; crowding keeps war alive (41% military, 39% research, 20% trade at tick 2000) but overshoots; core idea has prior art |
| E8 Umwelt view | The screen shows the world as your body senses it: short sight dims the rim; bats get echo pings, scent-led kinds plumes, tremor-led kinds ripples; N toggles (saved), off under reduced motion; HUD label | `Settings.sense_view`; tools/umwelt_shot.gd arch=<id> | built; screenshots seen for bat, mole, cockroach; thresholds are guesses; never seen on real hardware |

V panel actions: [1] trade pact, [2] alliance, [3] gift, [4] embargo, [5] spy, [6] study speech, [7] clean-works accord, [8] cultural exchange. O key opens the Oracle and living-world panel.

Species: 26 kinds (Coconut Crab on the new LANDCRAB body plan, Hearth Cockroach added). A new body plan must extend every per-plan table (grep for arrays of 14-15 numbers: COG_CAP, MANIP_CAP, GRIP_CAP, GRIP_ORGAN, BP_NAMES, MASS_BP, BASE_LEN, SPEED_MUL) and Society.BP_FALLBACK.

Working notes for the next session: tools/check.sh does not compile the files in tools/, so run a new tool once before launching a long batch. Long sims: `nohup setsid ... &` then poll inside the same turn; with 4 cores, keep to 4 parallel sims. Open owner question (aquatic awakening) is still unanswered.

Aquatic evolution (E7) and the improvements ledger (docs/IMPROVEMENTS.md, target 700) were added in session 52: see EXPERIMENTS.md E7. The aquatic-awakening question is answered by design: aquatic kinds can now evolve toward minds through slow, conditional routes (People panel shows progress); jellyfish remain a dead end.

## Mobile (5 Dec 2026; the owner plays on a phone only; NOTHING here has run on a real phone)
- Delivery: debug APK `ascendant/release/ASCENDANT-debug.apk` (arm64, Android 7+, landscape), downloaded from GitHub while signed in. Google Drive caps uploads at 10 MB so it cannot carry it. Rebuild: `$GODOT --headless --path . --export-debug Android dist/android/ASCENDANT.apk` (SDK at /root/Android/Sdk; licences accepted with the owner's approval; ETC2/ASTC import is on).
- Crash on the owner's phone: UNREPRODUCED, cause unknown. Layers: safe mode default; boot ladder (core/touch.gd: levels 0 normal, 1 no live backdrop, 2 no audio; +1 after an unstable launch, -1 after 3 stable); frame-sliced mobile boot (main.gd `_boot_mobile`); on-screen text of the last failed run's log; MSAA off on phones; app pause saves and drops the crash flag.
- Touch: floating stick, hold buttons (strike/dodge/special/eat/gather), tap rows (mate, craft, trade, search, journal, folk, diplo, oracle, blood, time -/+, help, pause), panel pad (< > up down 1-5 tab OK close), heir/doctrine pick buttons, auto-aim while striking, haptics, touch wording (`Touch.say`), safe-area insets, phone view 1024x576 (1.25x), working Interface size slider.
- Tools: tools/touch_ladder_sweep.sh (levels 0-2 start a run on Linux, `-- --touch`), tools/touch_shot.gd / touch_shot2.gd (screenshots). Plan and backlog: docs/plans/MOBILE_PLAN.md.
- Open: quality tier from measured fps; end-screen touch targets; the owner's on-screen crash report or diag report (see the Phone diagnostics section).

## Phone diagnostics app (6 Dec 2026): ascendant/release/ASCENDANT-diag.apk
A SECOND app (package com.ascendant.diag, installs next to the game) for finding the phone crash without a computer. Same project, same engine, same export settings; the preset `AndroidDiag` carries the custom feature `diag` and project.godot has `run/main_scene.diag="res://diag/diag.tscn"`, so only that build opens the diagnostics screen first. The game's own boot path is untouched. Rebuild: `$GODOT --headless --path . --export-debug AndroidDiag dist/android/ASCENDANT-diag.apk`.
- The screen (diag/diag.gd) shows device/GPU/audio/memory info and runs the real start-up in ten isolated steps: engine, frame pacing, textures, game scripts (compiles each one, marker = file name), sound generation, sound output (a tone, then the game's sound bank), world simulation, title backdrop, title screen, a run with touch controls. Before each step it writes "running" and a marker to user://diag_state.cfg / diag_progress.txt; if the app dies, the next launch reports the step as CRASHED with its last marker and continues with the next step (RUN ALL keeps itself going after restarts). Leaving the app (home button) is not counted as a crash. COPY REPORT puts the whole text on the clipboard so the owner can paste it into a message. START GAME opens the real game inside the same app; if it dies, the next diag launch prints the game's last log lines and boot stage.
- Game classes are loaded through load(path) only, so one broken script fails one step, not the screen.
- Computer-side checks: `tools/shot.sh res://tools/diag_run.gd out.png` runs every step and prints the report; `tools/diag_crash_shot.gd` renders the crashed state; the exported Linux build (`LinuxDiag` preset) was run with `-- --diag-auto` (all ten steps ok, the script scan finds 106 scripts through the .remap names an export uses) and was killed with SIGKILL in the last step: the relaunch reported it CRASHED with marker "run: frames" and carried on. tests/test_diag.gd (49 checks).
- Not verified: anything on a phone. If the diag itself shows nothing / closes at once, the failure is in the engine or the phone's graphics driver, before any game code (that is itself the answer to give next).
- Export size: the 50 evidence screenshots in assets/evidence (17 MB, not used by the game) are now excluded from every preset, which cut the APK from 40 MB to 29 MB.
- Repo note: .git is ~600 MB because every APK rebuild was committed (each ~40 MB). Do not commit a rebuilt APK unless the game itself changed.

## AAA 30 (5 Dec 2026): see docs/plans/AAA_30.md
New modules: core/feel.gd, status, markers, context_action, run_stats, achievements, trials, meta, bestiary, difficulty, world_events, toasts, photo, perf_tier, touch_tutorial, daily, hall, profile (cross-run file user://profile.dat) and game/aaa_layer.gd. Hooks in game/critter.gd (take_hit, _do_lunge, die, tick drain, max_speed) and game/play.gd (`_init_aaa`, `_aaa_process`, `_aaa_slow`, `take_photo`). Nothing runs at boot; everything is CPU-drawn. Continue-from-save now also gets touch controls (it had none before).
