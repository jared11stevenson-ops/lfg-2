# Game build log (newest first)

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
