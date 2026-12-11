# Marrow Pit Roadmap

Read `CLAUDE.md` first. This roadmap is the plan of record; tick boxes as work lands and log decisions in `docs/DECISIONS.md`. One milestone at a time, never skip ahead. When this file and the GDD disagree, ask the user.

**1.0 content volume target:** 8 species, 25+ mutations, 5 habitats, 12-week campaign (plus final tournament).

## 1. Status

| Milestone | Name | Status | Size | Wait for user OK on plan? |
|---|---|---|---|---|
| M1 | Foundation and data model | Done (see notes) | L | Yes |
| M2 | Enclosure sim | Core done, UI basic | L | Yes |
| M3 | Capture (expedition) | Core done, UI basic | M | No |
| M4 | Arena combat | Core done, UI basic | L | Yes |
| M5 | Verdict and economy | Core done, UI basic | M | No |
| M6 | Progression and campaign | Partial (12-week season + reckoning only) | L | Yes |
| M7 | UI/UX and juice | Not started | L | Yes |
| M8 | Audio | Not started | M | No |
| M9 | Tutorial and onboarding | Not started | M | No |
| M10 | Performance and QA | Not started | L | Yes |
| M11 | Store release prep | Not started | M | No |

**Build status as of 2026-12-11 (autonomous build session).** 209 headless tests pass (`tools/ci.sh`). Save version is v7 (migrations v1-v7 all tested). Honest scope:
- M1: complete except `tools/validate_content.gd`, JSON schemas in `data/schemas/` (required-field checks in `ContentRegistry` plus tests stand in), the perf-capture doc stub, and a CI workflow file.
- M2: all enclosure rules implemented and tested (marrow, rations, neighbors, overcrowding, mutations, imprint, breach signs/response, keeper actions, aging with the Final Weeks guarantee). Workshop: 7 pen upgrades and 8 serums with a screen. Not built: Treat/Inspect actions, breeding, per-pen art backgrounds.
- M3: zones, Dread, event cards (8 of 40), Tether capture sim and touch view, Hands/injuries, loot, specimens. The Track stage is a two-button stand-in for the finger-drag. No Intake screen, no scouting.
- M4: deterministic combat core with 11 orders and 5 interventions, memory (grudge/pack), never-kills guarantee. Playback is a log with HP bars and portraits, not an animated arena. Deferred: dose/bribe interventions, Pin contest, most mutation specials, Pride/Trust/Trauma memory, Poison, Heat as a crowd system, 2v2 UI, in-bout intervention UI.
- M5: crowd vote, favor costs, Plead, bones, Bone Ceremony (queued, screen built), Hall of Bones, trophies, debt/interest/notices/claims, bone sale. Not built: patrons, breeding, trophy bonuses, claim-avoidance UI (logic exists in `LedgerSim.avoid_claim`).
- M6: 12-week season, Week-12 three-round final tournament, five endings (glory, legend, freedom, indenture, claimed), new-campaign flow. Not built: patrons, career arcs/retirement, legacy between campaigns, the other two endings, difficulty options beyond a stored Gentle flag (not yet wired to rules).
- M7 (partial): global theme, text scaling (80-200%), reduce-motion, high-contrast flag, portraits from the asset manifest. Not done: haptics wiring, colorblind modes, juice/animation, real art, safe-area verification on a device.
- M8 (partial): AudioBus plays pooled SFX and looping music by manifest ID using generated placeholder sounds; no mixing, ducking, or real assets.
- M9 (minimal): state-derived hint line on the hub. No guided tutorial.
- M10/M11: not started (desktop timings only, see DECISIONS D-027).


Status values: Not started, Plan approved, In progress, Needs playtest, Done.

## 2. Global Definition of Done (applies to every milestone)

A milestone is Done only when all of the following hold:

1. All acceptance criteria of the milestone are met and demonstrated (test name, measurement, or recorded playtest note).
2. Unit tests for all new `core/` code pass headless: `godot --headless --path marrow-pit -s tools/run_tests.gd` exits 0. No skipped or disabled tests without a logged reason.
3. Content validation passes: `godot --headless --path marrow-pit -s tools/validate_content.gd` exits 0.
4. The project opens and boots to the main scene with zero errors and zero warnings (strict typing warnings are errors); the game is bootable and playable end to end for everything built so far.
5. Static typing everywhere; no new autoload beyond the approved list; no rules in autoloads or scene scripts; `core/` references no `Node`.
6. No hard-coded stats, costs, or text; all player-facing strings use `tr()` keys; placeholders referenced via `art_id` / `sfx_id` through the asset manifest.
7. Save compatibility: any change to saved state bumps the save version, ships a migration, and a migration round-trip test (old fixture to current, load, save, reload, equal) passes. Fixtures for every shipped version are kept in `tests/fixtures/saves/`.
8. Determinism: any new randomness uses a named `RngService` stream; a same-seed replay-equality test exists for each new simulation.
9. Perf check run against the budgets in CLAUDE.md section 2 (60 fps, <150 draw calls, <1.5 GB RAM, no hitch >8 ms, 30-minute battery spot check where UI/art changed); results recorded in `docs/perf/M<n>.md` (ARCHITECTURE 11.7) and summarized in the milestone report. If no device is available, say so plainly and record desktop/headless numbers only.
10. Accessibility: new UI honors text scale 80-200%, reduce-motion, high-contrast, colorblind non-color cues, 48 dp tap targets, and safe areas.
11. Docs updated (ARCHITECTURE, DECISIONS, OPEN_QUESTIONS as needed), this roadmap ticked, CLAUDE.md commands section current.
12. Small vertical commits with clear messages; the game runs after each commit.
13. Final report states: what was built, what is untested, known issues, what to playtest. Then stop and wait for the user.

## 3. Risk register (top 10 project risks)

| # | Risk | Likelihood | Impact | Mitigation | Owner milestone |
|---|---|---|---|---|---|
| R1 | Godot 4.8 binary or docs unobtainable in the container; API drift from 4.4 assumptions | Medium | High | M1 first task is obtaining the binary and recording version; mark unverified APIs `# VERIFY-4.7`; verified facts in DECISIONS.md; keep a pinned version file | M1 |
| R2 | Save corruption or irreversible migration breaks player progress | Medium | Critical | Atomic writes, checksum, backup slot, fixture for every version, round-trip tests, fuzz test with truncated and corrupted files | M1, every milestone |
| R3 | Combat balance is unfun, opaque, or unreadable on a phone screen | High | High | Pure deterministic sim plus headless batch balance harness; playtest at M4 with placeholder art; keep rules data-driven for fast tuning | M4, M6 |
| R4 | Scope creep from deep systems (memory, bonds, grudges, breeding, patrons) | High | High | Vertical slices, cut list in section 7, content volume fixed, "out of scope" per milestone enforced | all |
| R5 | Performance on mid-range phones (draw calls, GC hitches, thermals) | Medium | High | Budgets enforced per milestone, pooling from M1, atlases, perf capture procedure early, battery run at M10 | M7, M10 |
| R6 | Art and audio production is the bottleneck; placeholders ship by accident | High | High | Everything behind `art_id`/`sfx_id`; asset manifest with placeholder-flag lint that fails release builds (M11); ink-and-ash style tests with a few hero assets early | M7, M8, M11 |
| R7 | Permadeath and grim tone cause player frustration or store/age-rating issues | Medium | Medium | Clear warnings, mercy mechanics, rating questionnaire drafted in M11, no gratuitous gore beyond rating; playtest tone at M5 | M5, M11 |
| R8 | Cannot build or test iOS (needs macOS/Xcode); Android export tooling gaps | High | Medium | Android export in CI-able form early (M10 spike); iOS steps documented in OPEN_QUESTIONS and handed to the user; no iOS-only code paths in core | M10, M11 |
| R9 | Determinism breaks (float drift, unordered iteration, stray `randf`) and replays diverge | Medium | High | Lint forbidding global random calls in `core/`; integer or fixed-step math in combat; replay-equality tests in CI; sorted iteration of dictionaries | M1, M4 |
| R10 | Content authoring volume (8 species, 25+ mutations, 5 habitats, 12 weeks, localization) outpaces schemas and tooling | Medium | Medium | Schemas and validators in M1; content added incrementally each milestone; content linter for balance and missing keys; localization key coverage check | M1, M6 |

## 4. Dependency and critical path

Strict chain, each milestone depends only on earlier ones:

`M1 -> M2 -> M3 -> M4 -> M5 -> M6 -> M7 -> M10 -> M11`

M8 (Audio) depends on M4, M5 and M6 (tournament/ending) events and can run any time after M6; M9 (Tutorial) depends on M6 (needs the full loop) and M7 (final UI). Both must finish before M10 starts its full QA pass.

Critical path: M1 -> M2 -> M3 -> M4 -> M5 -> M6 -> M7 -> M9 -> M10 -> M11. M3 is short and feeds M4 (captured creatures need to exist to fight). Each milestone from M2 on is a playable vertical slice: the player can do everything built so far in a running game, with placeholder art. Slip in M4 (combat feel and balance) is the highest schedule threat; slip in M10 (device performance) the highest quality threat.

Order of play-slice growth: boot and save (M1) -> keep a creature (M2) -> acquire creatures (M3) -> fight (M4) -> consequences and money (M5) -> weeks, debt, ending (M6) -> final look and feel (M7-M9) -> hardened (M10) -> shipped (M11).

---

## M1 Foundation and data model

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** Establish a verified, testable Godot 4.8 project with strict typing, the test and content-validation toolchain, and the core services every later milestone needs. End state is a bootable app that loads content, saves and loads versioned state, and shows a minimal boot-to-stub-hub flow.

**Deliverables**
- [ ] Obtain Godot 4.8 headless (Linux) in the container; record exact version/build, download source, and checksum in `docs/DECISIONS.md`; add `tools/GODOT_VERSION`. If unobtainable, say so and stop for user guidance.
- [ ] Confirm project opens; fix `project.godot` (`config/features` for 4.7, Mobile renderer, portrait orientation, stretch mode, touch emulation for desktop testing).
- [ ] Project settings: untyped declaration, unsafe property/method/call access, inferred declaration set to Error; verified on a deliberately bad script in a test.
- [ ] Test runner `tools/run_tests.gd` (discovers `tests/unit` and `tests/integration`, `test_*.gd`, `test_*` methods, assert helpers, nonzero exit on failure, JUnit-style summary).
- [ ] Content validator `tools/validate_content.gd` plus JSON schemas in `data/schemas/` (creature, mutation, habitat, item, crowd, event, campaign, localization).
- [ ] `ContentDB` (autoload `ContentDB` in `autoload/content_db.gd`, registry in `core/services/`): load by ID, typed accessors, duplicate/missing-ID errors, reference integrity checks.
- [ ] Core models: `CreatureData` (stats, mutations, scars, kills, titles, bonds, grudges, age/lifespan), `CampaignState` (root of the save; week/season fields), week model; seed content: 1 species, 3 mutations, 1 habitat as proof.
- [ ] `RngService` (autoload `autoload/rng_service.gd` over `RngStream`/PCG32 in `core/services/`): named streams (expedition, combat, mutation, crowd, economy, events, ids, cosmetic), seed derivation, serialization of stream state, lint rule forbidding global `randi/randf` in `core/`.
- [ ] `SaveService`: versioned envelope, atomic write (temp, fsync, rename), backup slot, checksum, autosave on state boundaries and on app pause/focus loss, explicit migration chain `v1 -> vN`, corrupted-file fallback to backup.
- [ ] `EventBus` autoload with typed, past-tense signals; no game rules inside.
- [ ] `SceneRouter` (scene transitions with fade, back stack, loading guard, reduce-motion aware) and `scenes/boot/boot.tscn` as main scene: loads ContentDB, loads or creates save, routes to a stub hub.
- [ ] Autoloads (exactly 8, per ARCHITECTURE section 2): `EventBus`, `Settings`, `ContentDB`, `RngService`, `GameState`, `SaveService`, `AudioBus` stub, `SceneRouter`. Localization is the static `L10n` helper in `core/services/`, not an autoload.
- [ ] Localization scaffolding: CSV or `.po` source, key naming lint (`DOMAIN_SUBJECT_FIELD`), missing-key test.
- [ ] Asset manifest (`data/asset_manifest.json`) resolving `art_id`/`sfx_id`, placeholder flag per entry.
- [ ] Settings model: text scale, reduce-motion, high contrast, haptics toggle, persisted.
- [ ] `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`, `docs/OPEN_QUESTIONS.md`; CLAUDE.md commands section filled in.

**Acceptance criteria**
1. `godot --headless --version` output matches `tools/GODOT_VERSION`; recorded in DECISIONS.md.
2. `godot --headless --path marrow-pit --quit` exits 0 with no errors or warnings.
3. A deliberately untyped test script fails to parse/compile in the headless check (`test_strict_typing_enforced`).
4. `tools/run_tests.gd` runs at least 40 tests, all pass, and returns nonzero when a test fails (`test_runner_reports_failure`).
5. `test_content_db_loads_all_seed_content`, `test_content_db_rejects_duplicate_id`, `test_content_db_reference_integrity` pass; `validate_content.gd` rejects a fixture with a missing required field.
6. `test_rng_same_seed_same_sequence`, `test_rng_streams_independent` (drawing from combat does not alter mutation), `test_rng_state_roundtrip` pass.
7. `test_save_roundtrip_equality`, `test_save_atomic_write_survives_interrupted_write`, `test_save_checksum_detects_corruption`, `test_save_falls_back_to_backup`, `test_migration_v1_to_current_roundtrip` pass; a fuzz test with 200 random truncations/bit flips never crashes and always yields either valid state or a recoverable error.
8. `test_event_bus_signal_contract` (all declared signals exist, are past tense, typed).
9. `test_scene_router_transitions` and a boot integration test: boot scene to stub hub in under 2.0 s on desktop headless-equivalent, no errors.
10. Killing the app mid-session (simulated pause notification) writes a valid autosave; reload restores identical state.

**Test plan.** Unit tests for `core/` (models, rng, save codec, migrations, content registry). Integration tests for boot flow and autoload wiring. Lint tests: no global random in `core/`, no `Node` reference in `core/`, key naming. CI-style script runs tests and validator together.

**Performance/mobile checks.** Boot-to-hub time and peak RAM recorded; save of a full-size state under 20 ms and under 200 KB (measure and log); confirm Mobile renderer and ASTC/ETC2 import presets; set up the perf-capture procedure stub (`tools/perf_capture.md`). Safe-area helper written and tested with a simulated notch rect.

**Risks and mitigations.** Binary unobtainable (R1): stop and ask. 4.7 API drift: verify against docs, mark `# VERIFY-4.7`. Over-building the model: seed only 1 species; schemas allow extension. Save format churn: freeze envelope format early; payload evolves via migrations.

**Dependencies.** None.

**What the user should playtest.** Launch the app: boot screen, stub hub, change a setting, force-quit, relaunch and see it persisted; try the "corrupt save" debug action and confirm recovery.

**Out of scope.** Real gameplay, real art, audio, any enclosure or combat logic, cloud save, store integration.

---

## M2 Enclosure sim

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** The player owns a small roster of creatures kept in living enclosures. Marrow, size, diet, and neighbors shape stats, mutations, and lifespan during weekly care, and breach events can occur. This is the first playable slice: tend creatures and watch them change.

**Deliverables**
- [ ] `core/systems/enclosure/`: `EnclosureSim` (weekly tick), `MarrowModel`, `DietModel`, `NeighborModel`, `GrowthModel`, `MutationRoller` (uses `mutation` stream), `AgingModel`, `BreachModel`.
- [ ] Data: 3 species, 8 mutations, 2 habitats, diets/items, breach events (JSON/tres, schema-validated).
- [ ] Player-facing care actions (feed, adjust marrow dose, move creature, clean, calm) as system methods that emit events via `EventBus`.
- [ ] Inherited habitat mutation rules (habitat tags bias mutation pool).
- [ ] Scenes: `scenes/hub/hub.tscn`, `scenes/enclosure/enclosure_view.tscn` (portrait, tap-to-select, creature card with stats, scars, mutations), roster list, week-advance button; placeholder art via `art_id`.
- [ ] Creature memory fields recorded (fed-by, bonds, grudges) even though combat use lands in M4.
- [ ] Save schema v2 plus migration v1 -> v2; fixtures committed.
- [ ] Debug panel (data flag) for time skip and seed display.

**Acceptance criteria**
1. `test_enclosure_tick_deterministic`: same seed, same inputs, 52 weekly ticks produce byte-equal state.
2. `test_marrow_dose_changes_stats_within_bounds` and `test_overdose_triggers_instability`.
3. `test_neighbor_effects_symmetric_and_data_driven` (changing data file changes outcome with no code change).
4. `test_diet_affects_growth_and_lifespan`, `test_aging_death_at_lifespan` (natural death permanent, creature removed and recorded).
5. `test_breach_probability_matches_data` (10,000-trial statistical check within 3 percent tolerance of configured rate).
6. `test_mutation_inheritance_from_habitat`.
7. `test_save_migration_v1_to_v2_roundtrip`.
8. Playable: new game to 3 creatures, 10 weeks advanced, creatures visibly differ in stats; no console errors over a 10-minute session.
9. All tap targets are at least 48 dp (`test_ui_min_tap_target` scene audit).

**Test plan.** Unit tests per model; seeded statistical tests; integration test that loads a save, ticks N weeks, saves, reloads, and compares; UI audit script for tap sizes and safe areas.

**Performance/mobile checks.** Enclosure view with 12 creatures at 60 fps desktop-equivalent; under 60 draw calls; weekly tick for 12 creatures under 5 ms; zero per-frame allocations in the view (verify with profiler note); text scale 200% does not clip the creature card.

**Risks and mitigations.** Stat system too opaque (show cause breakdown tooltips as tap panels, not hover). Runaway complexity (lock model to 5 inputs: marrow, size, diet, neighbors, age). Balance (data-driven, tuning harness).

**Dependencies.** M1.

**What the user should playtest.** Keep creatures for a simulated year; judge whether choices feel meaningful and readable; breach event tone; whether the creature card explains why a stat changed.

**Out of scope.** Capture, combat, money, verdict, campaign structure, final art, audio, breeding (deferred to M5/M6).

---

## M3 Capture (expedition)

**Size:** M. **Large: no (proceed after reporting plan).**

**Goal.** The player sends a keeper on an expedition into marrow-lit districts to capture new creatures, bringing them into the enclosures. The expedition is a short, choice-driven, deterministic-from-seed encounter chain with risk of loss.

**Deliverables**
- [ ] `core/systems/capture/`: `ExpeditionPlanner`, `ExpeditionResolver` (node graph of encounters, using `expedition` stream), `CaptureCheck` (gear, bait, creature temperament), `ExpeditionOutcome`.
- [ ] Data: 3 expedition zones, 5 species total (adds 2), 6 more mutations, gear/bait items, encounter and event tables.
- [ ] Scenes: `scenes/expedition/expedition_map.tscn` (choose route, supplies), encounter panel, result screen; creature intake into enclosure with a capacity check.
- [ ] Wound/loss consequences for keeper and gear (non-lethal for the player character in 1.0).
- [ ] Save schema v3 plus migration v2 -> v3.
- [ ] Expedition log stored for replay and debugging.

**Acceptance criteria**
1. `test_expedition_deterministic_replay`: same seed and choices give identical outcome log.
2. `test_capture_probability_reflects_gear_and_temperament` (statistical, 10,000 trials, 3 percent tolerance).
3. `test_expedition_cannot_exceed_enclosure_capacity` (overflow forces release or swap decision).
4. `test_expedition_zone_tables_reference_valid_ids` (validator).
5. `test_save_migration_v2_to_v3_roundtrip`.
6. Playable: full loop expedition -> intake -> care for 3 weeks without errors; expedition completes in under 3 minutes of real play.
7. 8 species not yet required; 5 species all appear in some zone table.

**Test plan.** Unit tests for planner, resolver, probabilities; integration test running a scripted expedition then enclosure tick; content validator on zone tables.

**Performance/mobile checks.** Map scene under 80 draw calls; zero hitches above 8 ms when resolving an encounter (log frame times); single-thumb reachability: all primary choices in the bottom 40 percent of screen (ARCHITECTURE 9.4) (layout audit).

**Risks and mitigations.** Expeditions feel like menus (give each zone a distinct mechanic modifier via data). Too much randomness (show odds before committing). Content volume (reuse encounter templates).

**Dependencies.** M1, M2.

**What the user should playtest.** Do 5 expeditions; are odds understandable; does capture feel earned; does a failed run still produce story.

**Out of scope.** Combat, arena, verdict, money economy beyond expedition costs as simple placeholders, final map art, audio.

---

## M4 Arena combat

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** Creatures fight in the arena. Combat is a pure deterministic simulation emitting a replayable event log; the arena scene only plays it back. The player picks matchups, sets orders, and has a limited number of interventions. Creature memory (grudges, bonds, scars) affects outcomes.

**Deliverables**
- [ ] `core/systems/combat/`: `CombatSim` (fixed-step, integer or fixed-point math), `CombatEvent` log types, `OrdersModel`, `InterventionModel` (limited per bout), `MemoryModifiers` (grudge, bond, fear, scars), `StatusEffects`, `AiBrain` (data-driven behavior profiles), `ReplayPlayer` (log to timeline).
- [ ] Data: ability definitions, order types, AI profiles, 8 species all with combat kits (completes species roster at 8), 14 more mutations (25+ total) with combat effects, arena modifiers.
- [ ] Scenes: `scenes/arena/arena.tscn` plays back event log with pooled hit FX, floating text, camera shake (disabled by reduce-motion), speed control (1x, 2x, skip), result summary.
- [ ] Bout setup screen: matchups, orders, intervention budget.
- [ ] Scars accumulate and persist onto `CreatureData` and show visibly (placeholder overlays by `art_id`).
- [ ] Batch balance harness `tools/sim_balance.gd` (N thousand bouts, win-rate matrix by species).
- [ ] Save schema v4 plus migration v3 -> v4.

**Acceptance criteria**
1. `test_combat_deterministic_replay_equality`: same seed, same inputs, same event log (hash equal) across 100 random matchups.
2. `test_combat_log_playback_matches_final_state` (replaying log yields same HP/status as sim end state).
3. `test_combat_terminates` (every bout ends within max ticks across 5,000 random matchups).
4. `test_grudge_bond_scar_modify_outcome_per_data`.
5. `test_interventions_limited_and_logged`.
6. Balance: in `sim_balance` over 20,000 bouts, no species has an overall win rate above 58 percent or below 42 percent against the field at equal tier (recorded in DECISIONS.md; waiver allowed with note).
7. A single bout simulation completes in under 10 ms for 1v1 (headless measurement), never on the main thread frame budget during playback.
8. `test_save_migration_v3_to_v4_roundtrip`.
9. Playable: expedition -> care -> bout -> return to hub, 3 consecutive loops without error.
10. Reduce-motion test: no camera shake or flash when setting enabled (`test_arena_reduce_motion_respected`).

**Test plan.** Heavy unit coverage of combat core; property-style randomized tests; replay-hash regression fixtures in `tests/fixtures/combat/`; balance harness in CI nightly; scene test confirming playback has no rules (static check: arena scripts do not call combat rule functions).

**Performance/mobile checks.** Arena at 60 fps with 2 creatures plus 40 crowd silhouettes (crowd placeholders pooled, single batched draw); under 120 draw calls; zero per-frame allocation during playback (pool hit rates logged); peak RAM below 900 MB at this stage; 8 ms hitch check during hit FX bursts.

**Risks and mitigations.** Combat unreadable on small screens (large telegraphs, icons plus color, log ticker). Balance (harness plus data tuning). Determinism drift (R9: fixed-point, sorted iteration, replay-hash tests). Scope (cap at 1v1 for 1.0 baseline; see cut list for 2v2).

**Dependencies.** M1, M2, M3.

**What the user should playtest.** Fight 10 bouts with varied species; judge readability, pacing (target bout 30-60 s), whether orders and interventions feel meaningful, whether scars and grudges are noticeable.

**Out of scope.** Verdict vote, bones, economy, campaign weeks, final VFX art, audio, tournament format.

---

## M5 Verdict and economy

**Size:** M. **Large: no (proceed after reporting plan).**

**Goal.** After each bout the crowd votes on the loser's fate. Mercy costs favor, death is permanent and yields bones, and bones feed a serum/trophy/breeding economy. A debt clock introduces upkeep and the creditor claiming a creature on missed payment.

**Deliverables**
- [ ] `core/systems/verdict/`: `CrowdModel` (favor, mood, per-faction preferences, `crowd` stream), `VerdictResolver`, `FavorLedger`.
- [ ] `core/systems/economy/`: `BoneLedger`, `SerumCrafting`, `TrophyModel`, `BreedingModel` (basic, inherited traits and habitat mutations), `UpkeepModel`, `DebtClock`, `CreditorClaim`.
- [ ] Data: crowd archetypes, serums, trophies, shop/market tables, prize purses, debt schedule, patron stubs.
- [ ] Scenes: `scenes/verdict/verdict_view.tscn` (crowd thumbs, decision input with hold-to-confirm for slay), result with bones, market/workshop screen, ledger screen, debt warning.
- [ ] Permadeath handling: death record (memorial list), kills and titles update, grudges propagate to other creatures.
- [ ] Save schema v5 plus migration v4 -> v5.

**Acceptance criteria**
1. `test_verdict_deterministic_given_seed`.
2. `test_mercy_costs_favor_and_slay_yields_bones_per_data`.
3. `test_death_is_permanent_no_resurrection_path` (state check: dead creature absent from roster, present in memorial, cannot be loaded into a bout).
4. `test_economy_conserves_currency` (property test: sum of transactions equals balance delta).
5. `test_debt_missed_payment_triggers_claim` and `test_creditor_claim_chooses_per_rules` (deterministic).
6. `test_breeding_inherits_habitat_mutation`.
7. `test_save_migration_v4_to_v5_roundtrip`.
8. Playable: complete loop (expedition, care, bout, verdict, upkeep) for 6 simulated weeks with no soft-locks; a bankrupt state is recoverable (`test_no_softlock_when_broke`: player can always take a minimum-yield action).
9. Slay input requires deliberate confirmation (no accidental taps), 48 dp targets, verified by UI audit.

**Test plan.** Unit and property tests for ledger math; seeded crowd tests; integration test running 6-week scripted loop; soft-lock explorer script that random-walks actions and asserts progress remains possible.

**Performance/mobile checks.** Verdict scene with 60 crowd silhouettes under 100 draw calls, pooled; market screen list virtualized at 100 items; 60 fps; RAM under 1.0 GB.

**Risks and mitigations.** Economy inflation/deflation (spreadsheet-like tuning harness in `tools/economy_sim.gd`). Tone and frustration over permadeath (mercy path viable, clear warning text, memorial gives meaning). Soft-lock (guaranteed minimum income action).

**Dependencies.** M1-M4.

**What the user should playtest.** Spare and slay in different situations; does the choice sting; is the debt pressure motivating rather than punishing; does the economy feel fair over 6 weeks.

**Out of scope.** Full campaign structure and ending, patron storylines, retirement arcs, final art, audio, tutorial.

---

## M6 Progression and campaign

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** Turn the loop into a complete 12-week campaign culminating in a final tournament, with career arcs, titles, retirement, patrons, and difficulty settings. Content reaches 1.0 volume: 8 species, 25+ mutations, 5 habitats.

**Deliverables**
- [ ] `core/systems/campaign/`: `CampaignClock` (12 weeks), `WeeklyScheduler`, `EventDirector` (story and random events, `events` stream), `TournamentBracket`, `EndingResolver`, `CareerArc` (rise, prime, decline, retirement), `PatronModel`, `TitleModel`.
- [ ] Data: full 12-week campaign script, 5 habitats (adds 3), all 25+ mutations balanced, patron definitions (3), 20+ narrative events, tournament rules, endings (at least 3 outcomes), difficulty presets.
- [ ] Scenes: campaign calendar, weekly summary, patron screen, retirement and hall-of-fame screen, tournament bracket, ending sequence (text and stills, placeholder).
- [ ] New Game+ flag or "carry one creature" meta-progression (data-flagged, may remain disabled if on cut list).
- [ ] Save schema v6 plus migration v5 -> v6.
- [ ] Campaign balance harness `tools/campaign_sim.gd` (autoplay bots at 3 skill levels).

**Acceptance criteria**
1. `test_campaign_deterministic_full_run`: scripted bot plus seed reaches the same ending and final state hash twice.
2. `test_campaign_reaches_tournament_by_week_12` for all difficulty presets with the baseline bot.
3. Content counts verified by validator: species >= 8, mutations >= 25, habitats >= 5, campaign weeks == 12 (`test_content_volume_targets_met`).
4. `test_no_unreachable_endings` and `test_every_event_reachable_or_flagged`.
5. `test_retirement_removes_from_active_roster_keeps_legacy`.
6. Balance: across 1,000 bot campaigns, median bot reaches the tournament in 40-80 percent of runs on Normal (log result, tune data until in range).
7. `test_save_migration_v5_to_v6_roundtrip` and a "save at week 7 from v5 build loads in v6" fixture test.
8. Playable: a full 12-week campaign, start to ending, completes in 4-8 hours target (estimate from bot action counts plus assumed human timings; confirmed by user playtest).
9. No soft-locks (`test_campaign_softlock_explorer` random walks 500 runs).

**Test plan.** Bot-driven full-campaign simulations in CI nightly; unit tests for every campaign system; validator rules for content links; migration fixtures; endings coverage report.

**Performance/mobile checks.** Save size after a full campaign under 500 KB, save time under 30 ms; weekly transition under 1 s; 60 fps on all new screens; RAM under 1.2 GB; battery spot check 30 minutes of mixed play if device available.

**Risks and mitigations.** Content volume (templates, data-driven, writing in batches; cut list). Pacing (bot metrics plus user playtest). Narrative tone (events reviewed with user in OPEN_QUESTIONS). Large plan, so wait for OK.

**Dependencies.** M1-M5.

**What the user should playtest.** A whole campaign on Normal (or at least weeks 1-12 on a fast-forward debug flag); the tournament; whether endings feel earned; difficulty fairness; whether any week is boring.

**Out of scope.** Final art/UI polish, audio, tutorial, localization beyond keys-in-place, store prep, post-1.0 modes.

---

## M7 UI/UX and juice

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** Replace placeholder presentation with the final ink-and-ash look and feel: theme, typography, animations, haptics, transitions, and visual feedback, while keeping everything accessible and within the mobile budget. All screens from M1-M6 are reskinned in vertical slices, hub first.

**Deliverables**
- [ ] Global theme in `assets/themes/` (palette: bone-white, dried-blood, ash; fonts; panel, button, tooltip-as-tap-panel styles); high-contrast and colorblind-safe variants with icons/patterns.
- [ ] Final or near-final art for 8 species, 5 habitats, crowd silhouettes, arena, scar overlay system, UI icon set, atlas packing (`tools/` script) with ETC2/ASTC settings.
- [ ] Juice: hit-stop, screen transitions, tweened number counters, creature idle animations, scar-appears moment, verdict tension build-up; all gated by reduce-motion.
- [ ] Haptics service (`core/` policy plus thin adapter) with toggle; patterns per event.
- [ ] Settings screen: text scale 80-200%, reduce-motion, high contrast, colorblind palette, haptics, language, credits.
- [ ] Safe-area and aspect-ratio support: 16:9 to 21:9 phones, tablets, notches; landscape optional decision logged.
- [ ] Localization pass: all strings in `tr()`, one extra test language (pseudo-locale with expansion) to prove layout.
- [ ] Screen-reader/accessibility labels where Godot 4.8 supports them (VERIFY-4.7).

**Acceptance criteria**
1. `test_all_strings_use_tr_keys` (lint: no raw player-facing literals in scripts/scenes).
2. `test_pseudo_locale_no_clipping` (+40 percent text expansion at 200% text scale, automated layout overflow audit on all screens).
3. `test_ui_min_tap_target` passes on every screen.
4. `test_reduce_motion_disables_shake_flash_parallax` across arena, verdict, hub.
5. `test_high_contrast_contrast_ratio_ge_7` for text on background (computed from theme), and normal mode >= 4.5.
6. `test_colorblind_palette_distinct_with_icons` (every status/favor indicator has an icon or pattern; static check against theme data).
7. Atlas and draw call budgets: no screen above 150 draw calls (`tools/perf_capture` reports), arena under 120.
8. 60 fps on target-class device, p99 frame time under 20 ms (1 percent low >= 50 fps, ARCHITECTURE 11.1) in a 5-minute arena session; no hitch above 8 ms during juice bursts.
9. Every previous milestone's tests still pass; a full campaign playthrough bot test shows no regressions.

**Test plan.** Automated UI audits (tap size, overflow, contrast, tr-lint); screenshot regression set for key screens at 3 aspect ratios and 3 text scales (reviewed by user); perf capture on every major screen.

**Performance/mobile checks.** Texture memory budget (under 400 MB resident, 120 MB per scene), atlas usage, shader cost (no heavy fullscreen shaders on Mobile renderer without a quality toggle), overdraw check, particle pooling and count caps, battery trend over 30 minutes.

**Risks and mitigations.** Art volume (R6): prioritize hero screens (arena, enclosure, verdict), others at lower fidelity; style test first. Shader cost on mid-range phones: quality tiers. Layout fragility: pseudo-locale tests. Large plan, so wait for OK.

**Dependencies.** M1-M6.

**What the user should playtest.** All screens at several text sizes and with reduce-motion/high-contrast on; does the grim tone land; is anything unreadable one-handed; is the juice satisfying without being exhausting.

**Out of scope.** Audio, tutorial, store assets (screenshots/trailer), new gameplay features.

---

## M8 Audio

**Size:** M. **Large: no (proceed after reporting plan).**

**Goal.** Add music, ambience, and SFX through the `AudioBus` autoload and `sfx_id`/`music_id` data, with dynamic layers reacting to game state (week tension, arena intensity, verdict) and full user controls. All audio swappable via the asset manifest.

**Deliverables**
- [ ] `AudioBus` autoload (lifecycle, buses, volume, ducking) and `core/` policy (`MusicDirector` rules: state to layer mapping, cooldowns, no-repeat).
- [ ] Bus layout: Master, Music, Ambience, SFX, UI, Voice (reserved); settings sliders and mute persisted.
- [ ] SFX set (UI, creature vocals per species, hits, crowd roars/jeers, verdict sting, bone clatter), music (hub, expedition, arena, verdict, tournament, ending) at least as high-quality placeholders; formats Ogg Vorbis for music, WAV/Ogg for short SFX.
- [ ] Pooled `AudioStreamPlayer` pool; per-event cooldowns and voice limits.
- [ ] Respect OS audio focus, interruptions (calls), silent switch behavior; pause audio on app background.
- [ ] Credits and license tracking in `docs/ASSETS.md` for every audio file.
- [ ] Event-to-sound map in data (no audio calls from rules code; audio listens to `EventBus`).

**Acceptance criteria**
1. `test_every_sfx_id_resolves_in_manifest` and `test_no_missing_audio_files`.
2. `test_music_director_layer_selection` (state to layers deterministic table test).
3. `test_audio_voice_limit_enforced` (spam 200 events, concurrent voices <= configured cap).
4. `test_audio_settings_persist`.
5. `test_audio_pauses_on_app_background` (simulated notification).
6. Audio memory: total decoded audio resident under 40 MB (measured); music streamed, not preloaded.
7. No audible clipping: peak at or below -1 dBFS on mastered files (checked by a tool script, `tools/audio_lint`).
8. Playable: arena bout with distinct sounds for hit, crit, death, crowd; accessible cue equivalents (visual indicator or haptic) for critical sounds (`test_critical_cues_have_nonaudio_equivalent`).

**Test plan.** Unit tests for director logic and pooling; manifest lint; manual listening checklist on headphones and phone speaker; interruption tests on device where possible.

**Performance/mobile checks.** CPU cost of audio under 3 percent in arena; no hitch above 8 ms on stream start (preload short SFX, stream long); loudness consistency across files (LUFS targets recorded); battery check includes audio on.

**Risks and mitigations.** Audio licensing or production gaps (placeholders flagged, license log); mobile interruption bugs (test matrix); memory (streaming, Ogg).

**Dependencies.** M1, M4, M5, M6 (tournament/ending events). Can run any time after M6; scheduled before M9 and M10.

**What the user should playtest.** Headphones and phone speaker: do music layers shift believably, is the crowd chilling, is anything fatiguing, do mute and sliders work, incoming-call behavior.

**Out of scope.** Voice acting, adaptive spatial audio, licensed music, new gameplay.

---

## M9 Tutorial and onboarding

**Size:** M. **Large: no (proceed after reporting plan).**

**Goal.** A new player learns the weekly loop in the first 20-30 minutes through a guided, skippable first week with contextual hints, without hand-holding experienced players. Includes first-run flow, language/accessibility prompt, and difficulty choice.

**Deliverables**
- [ ] `core/systems/tutorial/`: `TutorialDirector` (step graph in data, triggers on `EventBus` signals, completion flags in save), `HintModel` (contextual hints with cooldown and dismissal memory).
- [ ] Data: tutorial script (first week: first creature, first care, first expedition, first bout, first verdict, first upkeep), hint library, glossary entries.
- [ ] Scenes: first-run flow (title, language, accessibility defaults, content/age notice, difficulty), overlay highlighter (pointer, dimmed mask, tap-through rules), in-game codex/glossary and "replay tutorial" in settings.
- [ ] Scripted tutorial seed and fixed first bout so outcome is safe (first creature cannot die in tutorial bout, data-flagged).
- [ ] Save schema v7 plus migration v6 -> v7 (tutorial flags).
- [ ] Analytics-free telemetry stub (local only: step durations, drop-off) behind setting for playtest builds.

**Acceptance criteria**
1. `test_tutorial_steps_complete_in_order` (scripted input drives full tutorial to completion).
2. `test_tutorial_skippable_at_any_step_without_softlock` (skip at each of N steps, then play 3 weeks).
3. `test_tutorial_state_survives_save_load_midstep`.
4. `test_tutorial_first_bout_deterministic_and_safe`.
5. `test_hint_cooldown_and_dismissal_persist`.
6. `test_save_migration_v6_to_v7_roundtrip`.
7. Fresh-install to first completed bout in 20 minutes or less, measured by the user (target) and by a scripted bot (lower bound under 10 minutes).
8. Tutorial text passes `test_pseudo_locale_no_clipping` and all targets 48 dp; every highlight has non-color cue.

**Test plan.** Scripted-input integration tests; skip/resume matrix; migration fixture; fresh-user playtest with at least 1 person who has not seen the game (user to arrange; if impossible, report plainly).

**Performance/mobile checks.** Overlay uses a single mask draw; no per-frame polling for target positions (use signals/resizes); 60 fps; no allocation per frame; safe-area aware pointer placement on notch devices.

**Risks and mitigations.** Over-long tutorial (cap at the first week, rest via hints). Fragile UI references (target nodes by stable IDs in data, validated). Tutorial breaks when UI changes (integration test in CI).

**Dependencies.** M1-M7 (final UI and complete loop); M8 recommended for audio cues but not required.

**What the user should playtest.** Fresh install with no help from you: do you understand debt, care, bouts, verdict by the end of week 1; is skipping obvious; is it too slow.

**Out of scope.** Video tutorials, localization translation work, store listing content.

---

## M10 Performance and QA

**Size:** L. **Large: wait for user OK on plan.**

**Goal.** Harden the game for release: meet all performance budgets on target hardware, eliminate crashes and soft-locks, validate save robustness, finish accessibility audits, and prove Android (and iOS where possible) export. No new features.

**Deliverables**
- [ ] `tools/perf_capture.md` and scripts: frame-time capture, draw-call and memory logging, 30-minute battery/thermal run procedure, results table by device.
- [ ] Android export pipeline (presets, keystore handling documented without secrets, AAB and APK, ASTC/ETC2 settings, min SDK, 64-bit); iOS export steps documented (needs macOS/Xcode; handed to user).
- [ ] Optimization pass from profiling: pooling audit, atlas audit, shader tiers, texture sizes, startup time, load hitches, GC/allocation hotspots.
- [ ] Soak and fuzz tests: 12-hour bot soak (memory growth under 5 percent), save corruption fuzz, interruption tests (background/foreground 1,000 times), low-storage and permission failure behavior.
- [ ] Full regression suite, full-campaign bot matrix across difficulties and seeds, balance sign-off report in `docs/`.
- [ ] Accessibility audit checklist completed (text scale, reduce-motion, contrast, colorblind, tap targets, haptics toggle, screen reader where supported).
- [ ] Crash/error reporting policy (local logs, optional opt-in reporter only with user approval; no new dependency without asking).
- [ ] Device matrix recorded (at least 1 low/mid Android; iOS device if user can supply).

**Acceptance criteria**
1. On the reference mid-range device: median 60 fps, 1 percent low >= 50 fps, across hub, enclosure, expedition, arena, verdict for 10 minutes each (logged).
2. Draw calls < 150 on every screen (`perf_capture` report); peak RAM < 1.5 GB over a full-campaign soak.
3. No hitch > 8 ms attributable to GC/allocation in steady state (frame-time log analysis, count of >8 ms spikes under 0.5 percent of frames).
4. 30-minute battery run: drain at or below 12 percent on reference device at 50 percent brightness (record; adjust target with user if hardware differs), no thermal throttling below 45 fps.
5. Cold start to hub under 4 s on reference device; warm resume under 1.5 s.
6. `test_save_fuzz_never_crashes` (2,000 mutated saves), `test_all_historic_save_fixtures_migrate_to_current`.
7. 12-hour bot soak: zero crashes, zero errors in log, memory growth under 5 percent after warm-up.
8. Android AAB builds and installs; boots to hub; at least one full week played on device. iOS: documented and, if device available, verified; otherwise reported as unverified.
9. Zero known crash or soft-lock bugs; open bug list triaged in `docs/KNOWN_ISSUES.md`.
10. All tests from M1-M9 green in a single run; test count and runtime recorded.

**Test plan.** Automated regression plus soak; scripted device playthroughs; manual QA checklist (interruptions, rotation lock, notch, low memory, airplane mode, time/clock change exploits); accessibility checklist; exploratory sessions logged.

**Performance/mobile checks.** This milestone is the performance check: profile with Godot's profiler and platform tools; thermal and battery logs; startup trace; storage footprint (install size target under 400 MB; log).

**Risks and mitigations.** No device or no macOS (R8): ask user for a device, document gaps, never claim unverified results. Late perf surprises (R5): spot checks since M1 keep the delta small. Fixing bugs introduces regressions: full suite per fix.

**Dependencies.** M1-M9.

**What the user should playtest.** On a real phone for a week of calendar time: weak-spot hunting, crashes, interruptions, heat and battery, any confusing moment; report device model.

**Out of scope.** New features, new content, store listing and legal.

---

## M11 Store release prep

**Size:** M. **Large: no (proceed after reporting plan).**

**Goal.** Prepare the shippable build and store presence: release builds, metadata, assets, legal and rating requirements, and a final release checklist. Placeholders must be gone from the shipped build.

**Deliverables**
- [ ] Release build configuration (versioning scheme, build number automation, signing documented, release export presets, debug flags and cheats stripped via data flag).
- [ ] Placeholder audit: `tools/asset_audit` fails release if any manifest entry is flagged placeholder (or user explicitly waives with a logged exception).
- [ ] Store listing text, short/long descriptions, keywords, localized as available, via `docs/STORE_LISTING.md`; screenshots set (portrait, 2+ device sizes), icon (adaptive Android icon, iOS icon set), feature graphic, trailer storyboard (trailer production optional).
- [ ] Privacy policy and terms (user supplies legal review), data safety (Google Play) and App Privacy (Apple) answers, age rating questionnaire answers (violence/mature themes), content warnings in-game.
- [ ] Third-party license screen and credits (fonts, audio, Godot license text).
- [ ] Monetization decision implemented per user: premium paid app (no IAP) is default; any IAP or ads require asking the user and a new dependency approval.
- [ ] Crash-free beta plan: internal testing track (Google Play), TestFlight (user-run), feedback form.
- [ ] Release checklist `docs/RELEASE_CHECKLIST.md` and post-launch support plan (patch process with save migration safety).
- [ ] Final version tag preparation (no tagging or PR unless the user asks).

**Acceptance criteria**
1. `test_release_build_has_no_placeholder_assets` and `test_release_build_has_no_debug_flags`.
2. `test_third_party_licenses_cover_all_assets` (every asset has a license/credit row).
3. Release AAB passes Google Play pre-launch checks (user-run) with no blocking issues; metadata complete per `docs/STORE_LISTING.md` checklist.
4. Install size under 400 MB (target) and recorded; cold start under 4 s on the reference device with the release build.
5. Upgrading from the previous internal build keeps saves (`test_all_historic_save_fixtures_migrate_to_current` re-run on the release build).
6. Release checklist 100 percent ticked or each unticked item has a logged waiver from the user.
7. Privacy and rating answers reviewed and signed off by the user.
8. A clean-clone build from repo reproduces the release artifact (documented steps; hash comparison where deterministic).

**Test plan.** Release-build smoke test on device: install, play a week, save, upgrade over previous build, uninstall/reinstall; store metadata lint; asset/license audit scripts; final full-suite run.

**Performance/mobile checks.** Repeat M10 perf and battery capture on the release build (not editor/debug); verify no debug overlays, logging overhead removed, correct compression and architecture (arm64).

**Risks and mitigations.** Rejection by store review (rating, content, permissions: request minimal permissions, accurate descriptors); missing legal text (user-supplied); iOS inability to build here (R8): produce a handover guide and wait for the user to run.

**Dependencies.** M1-M10.

**What the user should playtest.** The release candidate from the internal track as a normal player, from fresh install through at least the first 3 campaign weeks, and the upgrade path from the previous build.

**Out of scope.** Marketing campaigns, community management, post-launch content, console/PC ports.

---

## 7. Post-1.0 / cut list

Drop in this order if the schedule slips (earlier entries are cut first). None of these may be required by a shipped milestone; each should be behind a data flag so cutting is a data change.

1. New Game+ / carry-over meta progression.
2. Landscape layout and tablet-optimized layouts (portrait phone first).
3. Extra localization languages beyond English plus the pseudo-locale (keys stay in place).
4. Breeding depth (keep basic inheritance; drop cross-species breeding and lineage UI).
5. Patron storylines beyond the 3 stubs (keep favor effects).
6. Trailer production and extra store assets (keep required screenshots and icon).
7. 2v2 and group bouts (1v1 only) and arena modifiers beyond 3.
8. Hall-of-fame cosmetics, titles beyond functional set, extra endings (keep 3).
9. Creature-memory subtleties (fear, rivalry chains); keep grudges, bonds, scars.
10. Haptic pattern variety (keep on/off with a few patterns).
11. Dynamic music layers (fall back to per-scene looped tracks).
12. Cloud save, achievements/leaderboards, analytics, IAP or ads (all post-1.0, require new dependency approval).
13. Species 7-8 (last resort; drops the 8-species target to 6 and needs user sign-off).

Hard floor (never cut): deterministic saves with migrations, accessibility settings, permadeath and verdict loop, 12-week campaign with ending, 60 fps budget.


**Update 2026-12-11:** save v8 (Gentle wired); content validator in CI; patrons (stipend + crowd pressure), titles and retirement built. 223 tests pass. Still missing: breeding, trophy bonuses, legacy, 2 of 7 endings, tutorial, juice, device perf.

**Update 2026-12-11 (b):** colorblind palette cycle in Settings, applied to bout bars with YOU/FOE labels. 229 tests pass.
