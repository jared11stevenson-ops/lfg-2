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
