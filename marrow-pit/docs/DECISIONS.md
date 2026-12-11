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
