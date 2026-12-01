# Game build log (newest first)

## 2026-12-01 00:50 UTC (session 5): PERFORMANCE
- Plan: measure the real scene's frame cost (AAA checklist: 60 fps) and speed.
- Measured (headless soak, 90 critters, this slow cloud VM, script cost only): the game scene cost ~165 ms per frame (about 6 fps) at 1x. Disabling parts showed: critters' per-frame art redraw (~1.8 ms of script each) dominated; the prop layer (grass sway) and the structure layer (every structure of every civ) redraw every frame too.
- Done: (1) critters outside the camera view (+260 px margin) are hidden and not redrawn; on-screen far-from-centre ones redraw every third frame; (2) prop and structure layers redraw at ~12 Hz or when the camera moved 60 px (their draw margin is 120-140 px, so no popping); tools/soak.gd now prints process ms and wall time per 300 frames. Result: 600 frames in ~9 s wall instead of ~100 s (roughly 10x; about 15 ms/frame average, still spiky: the last-frame sample showed 28 ms). Screenshot looked at: visually unchanged.
- Also measured: at 64x in headless the world advances ~0.75 ticks/s (sim cost ~1.3 s per tick with 13 civs in a Seven Peoples world, CPU-bound), so 1,000 ticks would take ~20+ minutes even at the top speed.
- Not verified: frame rate on real hardware with a GPU; the spiky frames.
- Next: find the 28 ms spikes (sim slice at speed 0 is 2.5 ms, so look at draw spikes/HUD); sim tick cost at 13+ civs (1.3 s/tick) is the real limiter of the civ arc: profile Civ.step for many civs.

## 2026-11-30 23:50 UTC (session 4)
- Plan: soak the real game scene in a scenario run; fix what it shows.
- Finding (important): the world advances ONE TICK PER 45 REAL SECONDS (SEASON_SECONDS). The simulation's civilisation arc (first orbit ~tick 1,300) would take about 12 hours of play: the doctrine/wonder/space layers were unreachable. The headless soak (tools/soak.gd) showed 1 tick per 500 frames.
- Done: world-time speed control: keys [ and ] (also - and =) cycle 1/2/4/8/16/32/64x; season length = 45 s / speed; the simulation slice grows with speed (capped at 8x budget to protect frame rate); HUD "Time xN [ ] to change"; a one-time hint after 90 s of play. Tests (4750 pass) for the hint and the budget. Screenshot looked at (HUD line placement fine).
- Expected pacing (calculation, NOT measured in a windowed run): timer limits ticks to speed/45 per second (8x ~0.18, 64x ~1.4 ticks/s); the sim costs roughly 0.3 s CPU per tick mid-game, so 64x is about CPU-limited; first orbit would take roughly 15-20 minutes at 64x. Needs a real windowed measurement.
- Next: measure real ticks/second at each speed; auto-pause or slow on important events (doctrine offer, rival orbit); tutorial goal chain; death/heir polish.

## 2026-11-30 22:50 UTC (session 3)
- Plan: bridge the tutorial to the new people layer (doctrines, wonders, orbit).
- Done: core/hints.gd (priority: doctrine offer > learn P > wonder goal > orbit goal; offers re-announced per offer), multi-line hint panel, right-hand panel clipped with an ellipsis, short "Doctrine choice waiting: keys 1-3" line; tests/test_hints.gd (4743+ tests pass). Screenshot looked at twice: the first showed the hint text cut off ("Tide-T...") and a clipped right panel, both fixed.
- Not verified: hints during a real long run (staged people only).
- Next: the scripted first-ten-minutes goal chain; then M3 death/heir flow polish.

## 2026-11-30 21:50 UTC (session 2)
- Plan: new-game mode picker; make the three modes real (Scenario).
- Done: core/scenario.gd (origins / head_start / seven: seven distinct species incl. the player's, equal start, nobody else wakes), mode cards on the New World screen, main.gd passes the mode through generation to launch; tests/test_scenario.gd (4735 tests pass). Screenshot looked at: the first one showed a pre-existing bug (24-species grid overflowed 720p and overlapped the history cards and Back), fixed with a scrolling grid (wheel); reshot, clean.
- Not verified: a full real run launched in Seven Peoples mode (only the founding logic is tested); wheel scrolling by hand.
- Next: tutorial goal chain (M2): scripted first-ten-minutes with hints toward found/doctrine/wonder.

## 2026-11-30 20:50 UTC (session 1)
- Plan: make the new depth systems visible: a P "people" panel; keep the zip build reproducible.
- Done: P panel in the HUD (era + progress bar, route(s), power rank/wealth/unrest, orbit blocker, doctrines held and the 1-3 offer, status of all 13 wonders: held by whom / your goal with points / missing craft / age); opaque backdrop fix after the first screenshot showed text bleeding through; tools/make_zip.sh; tools/people_shot.gd. 4726 tests pass. Screenshot captures/people_panel.png looked at.
- Not verified: the panel in a real run (staged people only); key 1-3 chooser on a real offer.
- Next: new-game mode picker (Origins / Seven Peoples / Head Start), tutorial goal chain (M2).

## 2026-11-30 19:50 UTC (session 0, set up by the lead dev)
- Plan: re-frame ASCENDANT as a game (docs/GAME_DESIGN.md), schedule hourly build sessions until 2026-12-02 19:00 UTC, start M1.
- Done: GAME_DESIGN.md (loop, modes, screens, AAA checklist, milestones); core/legacy.gd (objectives, run-end events, legacy score), ui/end_screen.gd, HUD objective tracker, play/main wiring; tests/test_legacy.gd (4726 tests pass); screenshots looked at: captures/hud_objectives.png (fixed an overlap with the vitals panel), captures/end_screen.png.
- Not verified: the end card appearing from a real run (only a staged card was captured); keyboard Enter on the card.
- Next: wonder-race + doctrine panels (keys), new-game mode picker, tutorial goal chain (M2).
