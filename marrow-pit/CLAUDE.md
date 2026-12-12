# CLAUDE.md — Marrow Pit

Read this file first in every session. Then read `docs/ROADMAP.md`. Project root is `marrow-pit/` inside the repo `lfg-2`. The sibling project in the repo root (LFG! Last Farm Standing, Godot 4.4) is unrelated: do not touch it, import from it, or copy its conventions.

## 1. Game brief

**Marrow Pit** is a premium dark-fantasy creature-gladiator management game for iOS and Android. Godot 4.8, typed GDScript, Mobile renderer. Target: AAA mobile quality, a complete shippable game, 60 fps on mid-range phones.

The player is a debt-slave lanista in **Vael**, a city built on a dead god's corpse whose **marrow-light** mutates creatures. They capture beasts, raise them in living enclosures, and fight them in an arena where the crowd votes on the loser's fate. **Death is permanent.** Tone: grim and oppressive, with rare tenderness between keeper and beast.

**Weekly loop**
1. **Expedition** (capture)
2. **Enclosure care**: marrow, size, diet, neighbors shape stats, mutations, lifespan; breach events
3. **Bout day**: pick matchups, set orders, limited interventions
4. **Verdict**: crowd vote; mercy costs favor; death yields bones
5. **Upkeep**: debt clock; the creditor claims a creature if payment is missed

**Key systems**
- Creature data: stats, mutations, scars, kills, titles, bonds, grudges
- Creature memory that affects combat
- Bone economy: serums, trophies, breeding
- Inherited habitat mutations
- Crowd favor and patrons
- Career arcs and retirement
- Seasonal campaign ending in a final tournament

**Art direction**: ink-and-ash illustration, heavy shadow, bone-white and dried-blood palette, faceless crowd silhouettes, scars that accumulate visibly on creatures.

Full design lives in `docs/GDD.md`. When this file and the GDD disagree, ask the user.

## 2. Technical standards

- Godot **4.8**, **static typing everywhere** (every var, param, return, `for` iterator, and `@export` typed). Project setting: untyped declaration, unsafe property/method/call access, and inferred-declaration warnings set to Error.
- **Signals over polling.** No `_process` loops that check state; use signals, timers, tweens, or `await`.
- **Thin scenes.** A scene script wires nodes and forwards signals. Rules and math live in plain `RefCounted` classes under `core/`, testable without the scene tree.
- **Autoload singletons** only for: state, save, audio, events, settings, localization. Max ~8. Autoloads hold no game rules; they own lifecycles and signals.
- **Data-driven content.** No hard-coded stats, costs, text, or tuning in code. Content is `Resource` (`.tres`) or JSON in `data/`, validated against schemas in `data/schemas/` at load and in CI. All player-facing text goes through `tr()` keys (localization-ready from day one).
- **Versioned save system** with explicit migrations, atomic writes (write temp, flush, verify, rename; GDScript FileAccess exposes flush() only, no fsync), a backup slot, checksum, and autosave on state boundaries and on app pause/focus loss.
- **Touch-first UI.** Safe areas via `DisplayServer.get_display_safe_area()`; minimum tap target 48 dp (about 9 mm); no hover-only information; one-handed portrait reachability for primary actions.
- **Accessibility** is a feature, not a polish item: text scaling (80–200%), colorblind-safe palettes with non-color cues (icons, patterns, labels), reduce-motion (no screen shake, flashes, or parallax), haptics toggle, high-contrast mode, no information conveyed by color alone.
- **Performance budgets** (mid-range phone, e.g. Snapdragon 6-series / A12-class): 60 fps; < 150 draw calls per frame; < 1.5 GB RAM peak; no GC-style hitches > 8 ms (avoid per-frame allocation, use pooling); texture atlases; ETC2/ASTC compression; battery profiled over a 30-minute session. Every milestone ends with a perf check against these.
- **Unit tests** for all core systems (`core/`), run headless. A milestone is not done with failing tests.
- **Verify Godot 4.8 APIs against current docs** (docs.godotengine.org/en/stable and the 4.8 release notes / class reference) before using an API that has changed between 4.x versions. Do not assume 4.2–4.4 behavior. Record verified facts and surprises in `docs/DECISIONS.md`. If docs cannot be reached, say so and mark the API use `# VERIFY-4.7`.

## 3. Naming conventions

| Thing | Convention | Example |
|---|---|---|
| Files, folders | `snake_case` | `creature_data.gd`, `enclosure_view.tscn` |
| Classes (`class_name`) | `PascalCase` | `CreatureData` |
| Functions, variables | `snake_case` | `apply_scar()` |
| Private members | leading underscore | `_roster` |
| Constants, enum values | `UPPER_SNAKE` | `MAX_ROSTER_SIZE` |
| Enum types | `PascalCase` | `enum Verdict { SPARE, SLAY }` |
| Signals | past-tense `snake_case` | `creature_died`, `verdict_cast` |
| Autoloads | `PascalCase` node names, `snake_case` files | `GameState` in `autoload/game_state.gd` |
| Data IDs | `snake_case` strings, namespaced by type | `creature.ash_hound`, `mutation.bone_spurs` |
| Localization keys | `DOMAIN_SUBJECT_FIELD` upper snake | `CREATURE_ASH_HOUND_NAME` |
| Scene root node | matches file name in PascalCase | `EnclosureView` |
| Tests | `test_<unit>.gd`, methods `test_<behavior>` | `test_scar_stacking` |
| Branches | `ccr-*` per session rule, or `feat/<milestone>-<topic>` when told | |
| Commits | imperative, scoped: `core: add creature aging` | |

## 4. Architecture rules

Full detail in `docs/ARCHITECTURE.md`. Hard rules:

1. **Layering** (dependencies point downward only): `scenes/ + scripts/` (presentation) → `autoload/` (lifecycle, signals) → `core/systems` (rules) → `core/models` (data) → `data/` (content). `core/` never references `Node`, scenes, or autoloads.
2. **State has one owner.** `GameState` owns the save-able world; everything else reads it through typed accessors and mutates it only through system methods that emit events.
3. **Events bus**: cross-system communication goes through `EventBus` typed signals. No `get_node("../../..")` chains; no scene reaching into a sibling.
4. **Determinism**: all simulation randomness goes through a seeded `RngService` with a named stream per system (expedition, combat, mutation, crowd). Same seed + same inputs = same result. This makes combat testable and saves reproducible.
5. **Combat is a pure simulation** (`core/systems/combat/`) that emits a replayable event log; the arena scene only plays the log back. Never put rules in animation code.
6. **Content is loaded via a registry** (`ContentDB`) keyed by ID. Code references IDs, never file paths or literal stats.
7. **Placeholders live behind data.** Art, audio, and fonts are referenced from data (`art_id`, `sfx_id`) resolved by an asset manifest. Replacing a placeholder is a data/asset change with zero code change.
8. **Pooling** for anything spawned repeatedly (hit FX, floating text, crowd members, projectiles).
9. **No new dependency or addon, and no large architectural change, without asking the user first.**
10. **The game must run after every commit.** Keep `main` scene bootable; guard unfinished features behind data flags.

## 5. Repository layout

```
marrow-pit/
  CLAUDE.md  project.godot
  autoload/        singletons (state, save, audio, events, settings, content)
  core/models/     plain data classes (Resource/RefCounted): CreatureData, etc.
  core/systems/    rules: enclosure, capture, combat, verdict, economy, campaign
  core/services/   rng, save codec, migrations, localization helpers
  data/            creatures, mutations, habitats, items, crowd, events, campaign, localization, schemas
  scenes/          .tscn by feature (boot, hub, enclosure, expedition, arena, verdict, ui)
  scripts/         scene scripts by feature (thin)
  assets/          art, audio, fonts, shaders, themes (placeholder/ subfolders until real assets land)
  tests/           unit/ and integration/ (headless)
  tools/           validators, content linters, test runner, perf capture
  docs/            GDD, ARCHITECTURE, ROADMAP, DECISIONS, OPEN_QUESTIONS, ASSETS
```

## 6. Workflow for every milestone

1. Read CLAUDE.md and `docs/ROADMAP.md`; restate the milestone's goal and acceptance criteria.
2. Plan: list the tasks and files you will touch. For large milestones, wait for the user's OK.
3. Build in small vertical steps. Commit after each working step with a clear message.
4. Write tests alongside the code and run them. Do not mark anything done with failing tests.
5. Check performance and mobile constraints before finishing.
6. Update docs, tick off the roadmap, and log decisions in `docs/DECISIONS.md`.
7. End with a short report: what was built, what is untested, known issues, and what the user should playtest. Then stop and wait before the next milestone.

## 7. Rules

- Never skip ahead or build multiple milestones at once.
- Ask before big architectural changes or adding dependencies.
- If a requirement is ambiguous, ask one concise question instead of guessing.
- Placeholder art and audio are fine, but isolate them behind data.
- Keep everything shippable: the game always runs after each commit.
- Report faithfully: if a test fails or a step was skipped or could not be run (for example no Godot binary in the container), say so plainly.
- Do not create PRs unless the user asks.

## 8. Commands

Available now:
- Full check (import, all tests, boot smoke): `tools/ci.sh` (from `marrow-pit/`). Godot 4.8-stable is at `/usr/local/bin/godot` in the cloud container; fetch it from github.com/godotengine/godot-builds releases (verify SHA512-SUMS.txt) in a fresh container.
- Tests only: `godot --headless --path . -s tools/run_tests.gd`. Run `godot --headless --path . --import` first whenever a new `class_name` is added.
- Screenshot a scene: `xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 540x960 -s tools/capture.gd -- res://scenes/hub/hub.tscn out.png`
- Regenerate species/mutation data from the GDD tables: `python3 tools/gen_content.py`. Placeholder art/audio: `tools/gen_art.py`, `tools/gen_audio.py`.
- Playable debug builds (web, android, linux): `tools/build.sh`. Content validator: `tools/validate_content.gd` (runs in ci.sh). Perf capture procedure: not yet written.

## 9. Environment notes

- Godot 4.8-stable was downloaded and checksum-verified during M1 and runs here (project opens, 165 tests pass). The Mobile renderer cannot be exercised in the container (screenshots use the GL Compatibility renderer under Xvfb), and there is no real device, so frame rate, battery and thermals are unmeasured.
- iOS builds require macOS and Xcode; they cannot be produced in this container. See `docs/OPEN_QUESTIONS.md`.

## 10. Owner decisions (2026-12-11)

The owner delegated all open decisions to the lead engineer and chose Godot 4.8. Authoritative record: `docs/DECISIONS.md` D-007 to D-020. `# VERIFY-4.7` markers in older docs mean "verify against current 4.8 docs". `docs/GODOT_47_NOTES.md` is the research baseline; re-check each item against 4.8 at M1. If a 4.8 stable binary cannot be obtained, fall back to 4.7.2 and tell the owner.
