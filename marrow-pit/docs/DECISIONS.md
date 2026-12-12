# Decision Log

Format: ID, date, status (Accepted / Proposed / Superseded), context, decision, consequences. Append only; supersede rather than edit.

## D-001 — Project lives in `marrow-pit/` inside repo `lfg-2`
- Date: 2026-12-11. Status: Accepted (user choice).
- Context: the repo root already holds an unrelated Godot 4.4 project (LFG! Last Farm Standing, 652 tracked files).
- Decision: Marrow Pit gets its own project root `marrow-pit/` with its own `project.godot`, `CLAUDE.md`, `docs/`. The LFG project is left untouched.
- Consequences: Godot must be opened/run with `--path marrow-pit`. Root `.gitignore` also applies; `marrow-pit/.gitignore` adds Marrow Pit specifics. A future split into its own repo is a simple `git subtree split`.

## D-002 — Phase 0 produced docs and scaffolding only
- Date: 2026-12-11. Status: Accepted.
- Decision: no gameplay code, no scenes. `project.godot` is a minimal skeleton with no main scene yet.
- Consequences: "game always runs after each commit" starts applying at M1, when the boot scene lands.

## D-003 — Godot 4.7 not verified in the Phase 0 container
- Date: 2026-12-11. Status: Proposed (verify at M1 start).
- Context: no Godot binary was present in the container. See `docs/GODOT_47_NOTES.md` for what could be confirmed from documentation.
- Decision: treat `config/features=PackedStringArray("4.7", "Mobile")`, renderer keys and every API use as unverified until a real 4.7 editor/headless run opens the project. Mark unverified API use `# VERIFY-4.7`.
- Consequences: M1 task zero is installing headless Godot 4.7 and fixing whatever the first open reveals.

## D-004 — Test framework: pending
- Status: Proposed. See `docs/ARCHITECTURE.md` section on testing and `docs/OPEN_QUESTIONS.md`. Default until the user decides: a tiny in-house headless runner (no dependency).

## D-005 — Atomic saves use flush, not fsync
- Date: 2026-12-11. Status: Accepted. Source: docs/GODOT_47_NOTES.md (FileAccess has flush() only).
- Decision: write temp file, flush, re-read and verify checksum, then rename over the target, keeping a backup slot. CLAUDE.md wording corrected.

## D-006 — Godot version pin pending
- Status: Proposed. 4.7.2 is stable; a 4.8-stable listing dated 2026-12-10 exists (confirmed only by godotengine.org). Recommend pinning 4.7.x. See OPEN_QUESTIONS Q20.

## D-007 — Godot 4.8 (owner decision, supersedes D-006)
- Status: Accepted. Docs updated from 4.7 to 4.8. 4.8 stable was confirmed only by godotengine.org's archive page; M1 task zero is to download it, check its SHA512, and re-verify every `# VERIFY-4.7` item. Fallback: 4.7.2, with notice to the owner.

## Delegated decisions (owner: "you make the other decisions")
- D-008 Tests: in-house headless runner, no addon dependency.
- D-009 Orientation: portrait only. Arena is a portrait stage.
- D-010 Creatures: 2D cutout with ink/ash shaders and scar/mutation overlay layers. No 3D at runtime. Blender, if installable headless, is for offline baking only.
- D-011 Assets: Claude builds them. Procedural/scripted vector art rendered to atlases, synthesized audio, OFL fonts. All behind asset-manifest IDs so better art drops in later. Third-party files only if license is CC0/OFL and logged in ASSETS.md.
- D-012 Campaign: 12 weeks, legacy carried between campaigns, final tournament, multiple endings (per GDD).
- D-013 Monetization: premium paid (about USD 9.99), no ads, no IAP, no pay-to-win. Price is the owner's final call at M11.
- D-014 Languages: English at launch; every string via tr() keys so more can be added.
- D-015 Online: none in 1.0. Local saves only; cloud save and leaderboards are post-1.0.
- D-016 Analytics: none. Crash and error logs stay on-device.
- D-017 Difficulty: permadeath is always on. A "Gentle" option softens debt pressure and creditor claims only.
- D-018 Save-scum: autosave at state boundaries, one active run plus rotating backup, no manual save slots.
- D-019 Narrative: text only, no voice. Session target 5-15 minutes per phase.
- D-020 Fonts: Cinzel (display) and Source Sans 3 (body) as first candidates; license must be confirmed against upstream OFL at download.
- Not decidable by me: trademark clearance of "Marrow Pit", Apple and Google developer accounts, age-rating questionnaires, and final price. Needed at M11.

## D-021 — Godot 4.8 verified, project opens
- Date: 2026-12-11. Status: Accepted (supersedes D-003).
- Downloaded `Godot_v4.8-stable_linux.x86_64.zip` from github.com/godotengine/godot-builds, SHA512 matched `SHA512-SUMS.txt` (3b56f9fe...2193b). `godot --version` = `4.8.stable.official.6b1d9928d`. `config/features` is `("4.8", "Mobile")`; Godot did not rewrite it on import.

## D-022 — Strictness settings actually enforced
- Warnings set to Error: untyped_declaration, unsafe_property_access, unsafe_method_access, inference_on_variant. `INFERRED_DECLARATION` is deliberately left off (it flags `:=`, which we use). unsafe_cast and unsafe_call_argument are warnings. Test `test_strict_typing_rejects_untyped_script` proves an untyped script fails to compile.

## D-023 — Test runner defers to first frame
- `tools/run_tests.gd` runs tests via `call_deferred` so autoloads and scene `_ready` execute. A test file that fails to compile now fails the run (previously it was silently skipped).

## D-024 — JSON ints and 64-bit values
- JSON round-trips ints as floats; models restore ints explicitly (`JsonUtil.restore_ints`). RNG 64-bit state is stored as strings. `JsonUtil.parse` is used instead of `JSON.parse_string` to avoid engine error spam on corrupt saves.

## D-025 — Save versions
- v1 base; v2 pens; v3 hands/bones/vials; v4 trophies/hall/notices/wins; v5 season end. Every bump has a migration and a test. No manual save slots (D-018).

## D-026 — Content generated from the GDD
- `tools/gen_content.py` builds species (8) and mutations (35) from GDD tables so numbers stay faithful. Only stat deltas and lifespan % are machine-parsed; conditional mutation effects are deferred to combat work.

## D-027 — Measured (desktop, not device)
- 43 creatures: save 26.9 KB, encode 1.5 ms, decode 1.2 ms. 12 enclosure weeks: 3.4 ms. 50 combat bouts: 31 ms. Device numbers are unmeasured.

## D-028 — Combat core delivered by delegated agent
- `core/systems/combat/` was written by a subagent against GDD section 7 and reviewed only through its tests and my integration (`BoutFlow`). Known deferrals are listed in ROADMAP status notes. Treat balance as unplaytested.

## D-029 — Exit-time audio leak reports ignored by the boot smoke test
- With music playing at shutdown the headless run prints "ObjectDB instances were leaked" and "resources still in use at exit". It occurs only at process exit and is not a gameplay leak; AudioBus releases its players and cache in `_exit_tree`. `tools/ci.sh` ignores those exit lines but still fails on any SCRIPT ERROR or other ERROR. Revisit during M10 memory profiling.

## D-030 — Bone Ceremony is queued, not immediate
- Deaths (verdict, age) queue a ceremony in `pending_ceremonies` (save v6); bones are banked only when the ceremony resolves (Grind). Keep gives a trophy, Sow imprints a pen. The hub shows a prompt while any are pending.

## D-031 — Final tournament and endings
- Week 12 opens a three-round tournament (escalating opponents); a loss eliminates. Endings: glory (champion and debt-free), legend (champion, indebted), freedom (debt-free), indenture, claimed (no creatures). The GDD's remaining endings need patrons/legacy systems and are deferred.

## D-032 — Additive creature fields need no migration
- New optional creature fields (e.g. `last_growth`) default in `CreatureData.from_dict`, so they do not bump the save version. CampaignState-level additions do bump it.

## D-033 Patrons, titles, retirement (2026-12-11)
Patrons are derived from Favor thresholds (10/25/50), so they add no saved state. Each pays a weekly stipend and adds crowd pressure (net clamped to +/-10, GDD 8.1). Titles come from win counts (3/6/10). Retirement needs 60% of lifespan, never kills the last creature, pays half appraisal, gives a Hall entry, and queues no ceremony. Gentle mode (save v8) softens only debt interest and claim timing; permadeath is unchanged. Content validator `tools/validate_content.gd` is part of `tools/ci.sh`.

## D-034 Colorblind palettes (2026-12-11)
`Palette` (Okabe-Ito based) maps player/enemy/good/bad roles per mode (off/deutan/protan/tritan). A test caught that hue-only pairs had ~1.0 luminance contrast, so each pair now also differs in brightness (>=2:1) and reads >=3:1 on the background. Bout bars add YOU/FOE text labels, so color is never the only cue. Applied only to bout HP bars so far; other screens still use the base palette. Not checked with a real colorblind simulator or on device.

## D-035 Localization files are .txt, not .csv (2026-12-12)
Godot imports `.csv` into Translation resources and leaves the raw file out of exported builds, so the first web export showed raw keys (`HUB_WEEK_FMT`) while the editor and tests looked fine. Same CSV format, `.txt` extension, loaded by `L10n` at runtime. Lesson: boot-test the exported build, not just the editor.

## D-036 Playable builds (2026-12-12)
Presets: Web (single-threaded, forced gl_compatibility via `rendering_method.web`), Linux, Android (APK, arm64-v8a only, no Gradle, debug-signed, package `com.marrowpit.game` is a placeholder). Verified: the web build boots and plays through Bout Day in headless Chromium; the APK passes `apksigner verify` and its manifest is correct. NOT verified: the APK has never run on a phone or emulator (none here), so launch, touch input, safe areas, the Mobile renderer on device, frame rate and audio on Android are all unconfirmed. Release signing, AAB, iOS and the real package id are M11. Export needs `include_filter` for `data/*.txt/json` or content is missing from the pack.
