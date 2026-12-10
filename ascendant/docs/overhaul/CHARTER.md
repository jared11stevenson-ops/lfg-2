# ASCENDANT overhaul charter (10 Dec, overnight, until the owner's noon)

The owner plays ONLY on a phone and has said: be highly ambitious, highly experimental, "fully playable, near triple-A, as close as you can get", relearn the gameplay loop, test it against better / cooler / more fun ideas, pick a direction, shoot for the stars. They are asleep: nobody answers questions. Make safe decisions and write them down.

## The game today (read docs/GAME_DESIGN.md, docs/HANDOVER.md, docs/plans/GAME_LOG.md tail, docs/plans/MOBILE_PLAN.md)
Godot 4.7, GDScript, 2D top-down, painterly look, procedural creature art, gl_compatibility renderer, Android arm64. You are one animal in a mortal bloodline in an evolving ecosystem; animals become sapient, found peoples (26 kinds of society decided by body and senses), pick doctrines, race for wonders and orbit against rival peoples. Three nested loops: Moment (move, forage, fight, flee, craft, mate), Generation (heirs, traits, permadeath), Age (doctrines, wonders, diplomacy, space race). 11,000 lines under game/ core/ sim/ ui/, 85 test files, ~10,950 checks, all green at 1a345fd.
THE HONEST PROBLEM: lots of simulation and UI, but the moment-to-moment game is thin: little danger early, little to decide, panels you read instead of things you do, no strong hook in the first minutes. Nothing has ever been run on a real phone and the owner's phone crashes on launch (cause unknown, hardening layers must stay: safe mode default, boot ladder, last-run report, sentinel flag; never make the boot path heavier).

## Hard rules
1. Never touch anything outside `ascendant/` (the repo root holds an unrelated game).
2. Work ONLY in your own git worktree (the harness gives you one). Commit there, on your worktree branch, often. DO NOT push. DO NOT open PRs. The lead merges. Commit trailers, always:
   `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01MtzpsvCRrvDaex5uFunqCW`. Never put a model name anywhere else.
3. First thing in a fresh worktree: `cd <worktree>/ascendant && tools/prep_worktree.sh` (copies the import cache; 25 s).
4. EVERY Godot run (tests, check, renders, bots, sims) goes through the slot wrapper: `tools/gslot.sh <cmd>`. The box has 4 cores for ~12 agents; the wrapper waits for a free slot and gives you a private Godot user dir. Examples:
   `tools/gslot.sh tools/run_tests.sh <filter>` (always use a filter while iterating; the full suite takes ~3 min and is for milestones only)
   `tools/gslot.sh tools/check.sh`  (compile check; prints `check-done`)
   `mkdir -p /tmp/<you>; tools/gslot.sh xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/X.gd -- --touch /tmp/<you>/prefix`  (phone view = 1152x576 content; `source tools/get_godot.sh` sets $GODOT)
   Keep your own scratch files in /tmp/<you>/ and your notes in docs/overhaul/<you>_*.md. Never leave stray PNGs/logs in the repo (screenshots you cite go to docs/overhaul/shots/<you>_*.png, small, only the ones that matter).
5. Godot gotchas: typed locals from Variant need an explicit type (`var x: float = d["a"]`); `trait` is a reserved word; after adding a `class_name` run `tools/gslot.sh $GODOT --headless --path . --import`; new test files extend `res://tests/test_case.gd` (use `check(cond, msg)`; test scenes are not in a live tree: guard `is_inside_tree()`); tools/check.sh does not cover tools/ (use `$GODOT --headless --path . --check-only --script res://tools/x.gd`); `.uid` files of new scripts are tracked: commit them.
6. Phone first. Target view 1152x576 (tall phones 2160x1080+), touch only (`-- --touch` flag emulates the phone path; `Touch.active`), thumbs: controls >= 48 px, no keyboard-only function (core/touch.gd `Touch.say` rewrites keyboard wording). Keep per-frame cost low (the creature art is the biggest cost; check core/quality.gd tiers) and do not add boot-time work.
7. Honesty above all. Nothing here has ever run on a phone. "Fun" cannot be measured here: say what you measured (bot runs, timings, counts, screenshots you LOOKED at with the Read tool) and what is your judgement. Never claim a test you did not run. Mark limits. Correct your own mistakes openly. A prototype that does not work is a valid result if you say so.
8. Be ambitious and experimental, but ship something that RUNS: a working vertical slice beats a grand design. Do not break the existing 85 test files (run the full suite once at the end through gslot and report the totals; if a test breaks because you changed a design on purpose, update the test and say why).
9. Prefer additive modules (new files under game/ core/ sim/ ui/ plus a few hook lines in play.gd / hud.gd / touch_controls.gd / critter.gd) so the lead can merge several branches. Do not reformat or reorganize existing files; do not rename things others depend on.
10. Timebox: obey the minutes in your assignment. Commit your last state at the deadline even if rough. Your final message is your report: what you built (file list), how to run it, numbers, what you looked at, what failed, what you recommend, branch name and last commit hash.

## Useful tools already in tools/
touch_bot.gd (synthetic-touch play-through), touch_bot_menus.gd, phone_first_minutes.gd (filmstrip of the first minutes), playtest.gd (bots), oracle.gd / balance_report.gd (headless sim runs), mem_probe.gd, phone_*_shot.gd (every panel), shot.sh. Read a tool's header comment before use.

## Evaluation of ideas (use this when you pitch or are judged)
Score 1-5 each: Hook in the first 60 s on a phone / Decisions per minute that matter / Feedback juice / Replay (why a 2nd run) / Uses the simulation's unique strength (species bodies and senses decide culture, language, technology; emergent rival peoples) / Phone fit (one-thumb, short sessions, pause-resume) / Cost to build in ~6 h by a few agents / Risk to the existing game. Total them and show your numbers.
