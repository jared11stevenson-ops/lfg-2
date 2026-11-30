# Night log (overnight sessions, hard stop 10:00 US Pacific = 18:00 UTC on 2026-11-29)
Schedule: hourly at :59 UTC (trigger trig_017PJapMTiBFQxDGkU6BrCt6). Each session: plan (docs/plans/*.md) -> enact -> verify -> commit/push -> log here.

## 07:00 UTC (manual first session)
Planned: docs/plans/2026-11-29-0700.md (10 problems, 10 candidates).
Chosen: A post-orbit space arc, B checkpoint/resume, F collapse-reason accounting.
Done: (A) post-orbit sky arc: colonies (cost wealth, 100-tick spacing, up to 8, counted in dominion, can be struck by rivals), transcendence terminal state (6 colonies + mind core + 400 ticks after settling), tech-lead hegemony now separated by sky works; tests added. (B) checkpoint/resume for long runs (save_checkpoint/load_checkpoint, tools/sentient_world.gd checkpoint=path resume=1), test proves resumed == uninterrupted. (F) collapse reason recorded per civ and printed per checkpoint.
Measured: unit tests only so far; the long all-sentient run (pre-change build) shows the plateau that motivated (A). Not yet measured: effect of the sky arc on a long run.
Open for next session: D coarse stepping for dormant demes, E hegemon coalition/fatigue, I recalibrate normal-start pacing, C per-society outcome report, G HUD, H late-era art.

## 08:00-09:30 UTC (scheduled session 1; the 08:01 launch failed silently, relaunched 09:00 after a parse-error fix)
Planned: docs/plans/2026-11-29-0800.md, 0900.md (critical self-assessment, lost-hour note).
Done: pollution accounting with recovery and per-region base capacity; resource geography gating processed materials; checkpoint_report.gd; smoke_long.sh; performance (deme mass/upkeep cache, O(n) speciation neighbours, speciation every 12 ticks).
Measured: ~100 -> ~84 ms/tick at ~3100 demes (noisy; other jobs ran concurrently). Experiment (new build) at year 312: 55 live civs, 6 settled sky, 30 colonies, fertility 1.7x start, pollution mean 0.013 (max 0.8).
Tried and dropped: equilibrium-skip selection (never triggers), doubled-mobility migration (doubles demes), neighbour cache in migration (no gain).
Open: hegemon dynamics, knowledge loss, HUD, late-era art, calibration of normal-start pacing, per-society analysis of the running experiment (use checkpoint_report.gd on sent.ckpt).

## 09:59-10:15 UTC (scheduled session 3, run continuously)
Planned: docs/plans/2026-11-29-1000.md (found a real bug: collapse left demes tagged to the dead civ so lineages could never re-found).
Done: collapse frees demes with partial heritage (era-2, older crafts); dawn accepts any manipulator; secretion as a fabrication route (limbless secretors can build); transcended peoples release their lands; hegemon fatigue + coalition; trophic population floor; late-era structure art (kiln, mill, signal net, launch spire, mind vault); HUD civilisation panel.
Measured: experiment on new build to year 437 showed the space race broadening (hares 7 civs in orbit, voles 6, rooks 6 all transcended, kestrels 2); land fertility 1.96x start, pollution mean 0.019 (no ecological collapse in this build). Fresh 300-year run on the heritage build in progress (sent_e.out), resumed long run in progress (sent_d.out).
Open: verify heritage run restores one-shot lineages (checkpoint_report on sent_e.ckpt), era-by-society fairness harness, aquatic lag re-measure after secretion change, knowledge loss/archives, disease on trade routes, HUD polish.

## 10:59-11:10 UTC (scheduled session 4)
Planned: docs/plans/2026-11-29-1100.md. Key finding: the world ruler could not fall (ant empire, 82 -> 109 regions, 29% of land, unrest at max 2.0 for 400+ years) because schism was gated by the live-civ cap; fixed (empires >= 2x cohesion fragment regardless of cap; test).
Done: hegemon fix; soil exhaustion (farms cap 1.8x base, wear beyond 3 fields, fallow recovery); run_long.sh watchdog (two long runs died silently ~13 min in; cause unknown); checkpoint_report now prints ruler and transcendence blockers (all settled civs were only waiting on colonies/time, not on the mind core); calibration runs (civ_curve with sky stats) started for seeds 21 and 22; independent Keeper review of all 3D models launched (docs/KEEPER_REVIEW_2026-11-29.md when it lands).
Measured: tests 4441 pass. Natural worlds at tick 600: first dawn tick 188 (seed 21) / 296 (seed 22), top era Industrial, 12 live civs, ambitions 9-10 economic of 12 (watch).
Open: calibration results at 1500 ticks, Keeper verdicts, per-society fairness, knowledge loss, disease on trade routes, player influence.

## 12:00 UTC
- RESEARCH_PACE=0.72 in sim/civ.gd: seed 21 first orbit tick 908 -> 1195 (target 1300-1500; consider 0.65 if other seeds stay early). First dawn unchanged (188).
- Schism ceiling (3x limit, hard cap MAX_LIVE_CIVS+60) verified: seed 5, 300 years, live civs peaked 75 (was 267 pre-fix); hegemon fell naturally (collapses 94).
- Long runs previously died silently; chunk runs + checkpoints remain the mitigation.

## 13:00 UTC
- Ambition rebalance (sim/civ.gd choose_ambition divisors). t700 seeds 21/22/23 eco/mil/tech: 2/3/9, 6/6/6, 16/4/5 (was ~80% economic). Seed 21 now tech-heavy; small sample.
- Open: rook/hare civ-count dominance, Keeper 3D remediation.

## 14:00 UTC
- Superlinear dawn crowd penalty (ecosim.gd). society_report t900: seed 21 rook civs 11 (was 37 alive-ish counts earlier), seed 22 rook 4 / hare 4 (was hare 33). Earlier counts used the pre-ceiling build too, so part of the drop is the schism ceiling, not only this change.
- Per-society ambition is near-uniform (rooks 11/11 technological): society priors dominate; revisit if variety within a society is wanted.
- Tests 4441 pass.

## 15:00 UTC
- Gallop suspension phase (animal3d.gd root bob +0.05*gallop). Tests pass (4441); no new render evidence, so the Keeper blocker is addressed but unverified.

## 16:00 UTC
- RESEARCH_PACE retuned to 0.48 (measured at 0.72/0.58/0.45; 0.48 is interpolated, unmeasured). Next session: confirm first-orbit ticks at 0.48.
- Lesson: read civ_curve output only after the process exits; two of my early reads were of unfinished runs.

## 17:00 UTC
- Confirmed pace 0.48: first orbit 1180/1309/1244 on seeds 21/22/23 (target 1300-1500; within ~10%). No code change.

## 18:00 UTC (user-directed new priority)
- Space programme gate implemented (see plan). Tests 4445 pass. The user asked to continue past 10:00 PT, so the overnight trigger is left enabled for now.
- 18:00-18:30: steps 1-5 of the user's "space is the prize of a world power" plan landed (power gate, upkeep/debt, prereq tech graph slice, era crises, HUD blocker line). Tests 4547 pass. Open: full tech tree depth, seed-23 no-orbit diagnosis, silent run deaths.

## FINAL REPORT (overnight task disabled 19:15 UTC)
Planned/built since the last report: power-rank gate and staged, funded space programme; upkeep scaled to income with debt; prerequisite tech graph (first slice); era-transition crises; wealth-funded unrest relief; HUD "Orbit: ..." blocker line; tools/orbit_blockers.gd.
Measured (civ_curve / orbit_blockers, final code except where noted): first orbit seed 21 tick 1621, seed 22 tick 2129, seed 23 not reached by tick 1600 but 4+ leading powers mid-programme (11-69%). Orbiters at end of run: 1-2 (was 29-37 before the gate). Earlier version of the gate showed every top-ranked civ pinned at unrest 2.0, fixed by wealth-funded order.
Open: Civ-7-depth tech tree (40-60 techs per branch, species-specific), tech loss/diffusion, trade embargoes and resource choke points, per-species ambition variety, Keeper 3D remediation (0/18 approved), silent death of very long runs, no seed-23 orbit confirmation beyond tick 1600.

## 2026-11-30 depth work (user-directed)
- Doctrines landed (sim/doctrine.gd, tests/test_doctrine.gd; 4678 tests pass). civ_curve seed 21: first orbit tick 1327 (target 1300-1500) with doctrines active.
- seven7 run was killed (out of memory) while tests ran in parallel; do not run tests and long runs together. Rerun pending.
- Roadmap: docs/plans/DEPTH_ROADMAP.md (next: wonders).
- Wonders + no-lock-in rules landed (4717 tests pass). Seed 21 measured: 32-34 wonders over ~1,900 ticks spread over 6+ peoples (max 6 each after the hoarding price); first orbit t1228 (Corvé Weave), second t1397 (Kell Hollow); 12 era-6 peoples, most stalled by rank or unrest.
- Bugs found by the runs: late-age upkeep put almost every realm at the debt floor (fixed: upkeep ratio capped 0.85); spaceport was starved by the structure cap (fixed: built whatever else crowds when a launcher is known).
