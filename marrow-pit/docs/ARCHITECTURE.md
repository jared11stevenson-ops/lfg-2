# Marrow Pit: Architecture

Status: Phase 0 design. Nothing here has been run in an editor; the container that produced it had no Godot binary. Godot 4.7 API facts that could not be checked against current docs are marked `# VERIFY-4.7`. Verified facts get logged in `docs/DECISIONS.md` during M1. This document elaborates `CLAUDE.md` (sections 2, 4, 5) and must not contradict it. If they disagree, `CLAUDE.md` wins and this file gets fixed.

Items that need a user decision are marked **DECISION NEEDED**.

---

## 1. Principles and layering

1. **Rules are plain code, presentation is thin.** Anything that decides an outcome (damage, aging, price, verdict effect) lives in `core/` as `RefCounted` classes with static typing and no `Node` references. Scenes wire nodes and forward signals.
2. **Dependencies point downward only.** A lower layer never names a higher one. Upward communication is by signal.
3. **One owner of state.** `GameState` holds the save-able world. Systems mutate it through explicit methods and announce changes on `EventBus`.
4. **Data over code.** Stats, costs, text, and tuning are content. Code references IDs.
5. **Determinism.** Every random draw comes from a named, seeded stream. Same seed plus same inputs gives the same result.
6. **Pure simulation, dumb playback.** Combat produces an event log. The arena plays the log. Never the reverse.
7. **Always bootable.** Every commit leaves `main` runnable. Unfinished features are guarded by data flags.
8. **Mobile first.** Budgets (section 11) are design inputs, not end-of-project cleanup.

### 1.1 Layer diagram

```
+--------------------------------------------------------------+
| PRESENTATION   scenes/*.tscn  +  scripts/<feature>/*.gd      |
|   views, animation, input, theme, audio triggers, pooling    |
+------------------------------+-------------------------------+
                               | calls methods / listens to signals
+------------------------------v-------------------------------+
| LIFECYCLE      autoload/                                     |
|   GameState  EventBus  SaveService  AudioBus  Settings      |
|   ContentDB  RngService  SceneRouter                         |
|   (own lifecycles and signals; hold NO game rules)           |
+------------------------------+-------------------------------+
                               | instantiate / call
+------------------------------v-------------------------------+
| RULES          core/systems/   (RefCounted, no Node)         |
|   enclosure capture combat verdict economy campaign         |
|   core/services/  rng, save codec, migrations, l10n helpers |
+------------------------------+-------------------------------+
                               | read / write
+------------------------------v-------------------------------+
| MODELS         core/models/   (Resource or RefCounted)       |
|   CreatureData Mutation Scar Bond Grudge MemoryEntry ...    |
+------------------------------+-------------------------------+
                               | loaded by ContentDB
+------------------------------v-------------------------------+
| CONTENT        data/  (.tres / .json) + data/schemas/        |
+--------------------------------------------------------------+
```

Allowed arrows: presentation to anything below; autoload to `core/` and `data/`; `core/systems` to `core/models` and `core/services`. Forbidden: `core/` naming an autoload, `Node`, `SceneTree`, `Input`, or a scene path. `core/` receives what it needs as constructor or method arguments (a `GameState` snapshot object, an `RngStream`, a `ContentView` interface), which is also what makes it testable headless.

A thin interface keeps `core/` independent of the `ContentDB` autoload:

```gdscript
# core/services/content_view.gd
class_name ContentView
extends RefCounted

## Read-only content lookup handed to core systems. ContentDB implements it;
## tests implement it with a dictionary-backed fake.
func get_def(id: StringName) -> Resource:
	push_error("ContentView.get_def not implemented")
	return null

func has_def(id: StringName) -> bool:
	return false

func ids_of_type(type_name: StringName) -> Array[StringName]:
	return []
```

### 1.2 Cross-cutting rules

- Mutation path: `view -> system method -> GameState model -> EventBus signal -> views refresh`. Views never write models directly.
- A view that needs a value on creation reads it through a typed accessor (`GameState.get_creature(id)`), then subscribes to signals for later changes. No `_process` polling.
- Systems return result objects (`RefCounted`) describing what changed. The caller (usually an autoload or scene script) emits the matching events. Systems do not emit on the bus themselves, so they stay Node-free.

---

## 2. Autoloads

Exactly eight, registered in this order (order matters for `_ready` dependencies):

| # | Node name | File | Owns |
|---|---|---|---|
| 1 | `EventBus` | `autoload/event_bus.gd` | Typed signal catalogue (section 8). No state. |
| 2 | `Settings` | `autoload/settings.gd` | User prefs, accessibility, locale. Persisted separately from saves. |
| 3 | `ContentDB` | `autoload/content_db.gd` | Registry of content by ID, validation, asset manifest, localization load. |
| 4 | `RngService` | `autoload/rng_service.gd` | Seeded named streams. |
| 5 | `GameState` | `autoload/game_state.gd` | The save-able world. |
| 6 | `SaveService` | `autoload/save_service.gd` | Persistence, autosave, recovery. |
| 7 | `AudioBus` | `autoload/audio_bus.gd` | Buses, music/sfx playback by ID, ducking. |
| 8 | `SceneRouter` | `autoload/scene_router.gd` | Screen stack, transitions, safe-area broadcast. |

Autoloads own lifecycles and signals. They contain no game rules: no damage math, no price formulas. When an autoload needs logic, it calls a `core/` class.

### 2.1 EventBus

Pure signal hub. Full catalogue in section 8. Rules: signals are past-tense; payloads are typed; payloads are IDs or small value objects, never `Node`s.

### 2.2 Settings

```gdscript
# autoload/settings.gd
extends Node

signal setting_changed(key: StringName, value: Variant)

const PATH: String = "user://settings.cfg"
const TEXT_SCALE_MIN: float = 0.8
const TEXT_SCALE_MAX: float = 2.0

enum ColorblindMode { OFF, PROTAN, DEUTAN, TRITAN }

var text_scale: float = 1.0
var reduce_motion: bool = false
var high_contrast: bool = false
var haptics_enabled: bool = true
var colorblind_mode: ColorblindMode = ColorblindMode.OFF
var music_db: float = 0.0
var sfx_db: float = 0.0
var locale: String = "en"

func load_settings() -> void: ...
func save_settings() -> void: ...
func set_value(key: StringName, value: Variant) -> void: ...
```

Settings are device-level, not world-level, so they are not in the save file and do not roll back with a save restore. Defaults are read once from the OS (reduce motion, locale) on first run. # VERIFY-4.7: whether any `DisplayServer`/`OS` call exposes the platform "reduce motion" flag; if not, default to off and expose the toggle.

### 2.3 ContentDB

Loads and validates content, holds the ID registry, resolves asset IDs and localization. Implements `ContentView`. Details in section 4.

```gdscript
extends Node

signal content_loaded(report: ValidationReport)

func load_all() -> ValidationReport: ...
func get_def(id: StringName) -> Resource: ...
func get_typed(id: StringName, expected: StringName) -> Resource: ...
func ids_of_type(type_name: StringName) -> Array[StringName]: ...
func art(art_id: StringName) -> Texture2D: ...
func sfx(sfx_id: StringName) -> AudioStream: ...
func make_view() -> ContentView: ...   # adapter passed into core/
```

### 2.4 RngService

Owns a master seed and one `RngStream` per named stream. Details in section 6.

```gdscript
extends Node

func seed_new_campaign(master_seed: int) -> void: ...
func stream(name: StringName) -> RngStream: ...
func export_state() -> Dictionary: ...          # for save
func import_state(d: Dictionary) -> void: ...
```

### 2.5 GameState

Owns one `CampaignState` (section 3) and exposes typed accessors. It is the only object `SaveService` serializes.

```gdscript
extends Node

signal state_replaced()            # after load or new game
signal state_dirty(reason: StringName)  # autosave hint

var _campaign: CampaignState

func new_game(master_seed: int, difficulty: StringName) -> void: ...
func replace_state(s: CampaignState) -> void: ...
func get_campaign() -> CampaignState: ...
func get_creature(id: StringName) -> CreatureData: ...
func roster() -> Array[CreatureData]: ...
## The ONLY legal way for a system result to touch state:
func commit(result: SystemResult) -> void: ...
```

`commit()` applies a `SystemResult` (a list of typed mutations) and emits the corresponding `EventBus` signals, then emits `state_dirty`. Systems stay pure by returning results instead of reaching into the autoload.

### 2.6 SaveService

Write, read, migrate, backup, autosave. Section 5.

### 2.7 AudioBus

Wraps `AudioServer` buses (`Master`, `Music`, `Sfx`, `Ui`, `Ambience`, `Voice` reserved). API takes IDs only.

```gdscript
extends Node

func play_sfx(sfx_id: StringName, pitch_jitter: float = 0.0) -> void: ...
func play_music(track_id: StringName, fade_s: float = 1.0) -> void: ...
func duck_music(amount_db: float, duration_s: float) -> void: ...
func set_bus_volume_db(bus: StringName, db: float) -> void: ...
```

Uses a pool of `AudioStreamPlayer` nodes (section 10). Listens to `EventBus` for event-driven sounds through an `sfx_id` carried by data, so no scene holds audio logic.

### 2.8 SceneRouter

Screen stack, transitions, safe area. Section 9.

### 2.9 Boot order

`project.godot` boots `scenes/boot/boot.tscn`. Boot script: `Settings.load_settings()` -> `ContentDB.load_all()` (shows a fatal-content screen on errors in debug, logs and degrades in release) -> `SaveService.load_latest()` or title screen -> `SceneRouter.go_to(&"hub")`. Autoloads are ready before boot runs; they do not load heavy data in `_ready` themselves. Loading happens in the explicit boot sequence so errors can be shown.

---

## 3. Data model

Models live in `core/models/`. Static content definitions (`*Def`) are separate from runtime instances (`*Data`/state): a `CreatureDef` is the species template from content; `CreatureData` is a living individual.

Choice: runtime state models are `RefCounted` classes with `to_dict()` / `from_dict()` and an explicit `schema_version`-aware codec, **not** `Resource`. Rationale: save files are JSON (section 5), `Resource` serialization of typed arrays and nested subresources is brittle across versions, and a hand-written dict codec gives us migrations we control. Content definitions (`*Def`) are `Resource` (section 4).

All IDs are `StringName` in memory, `String` on disk. Instance IDs for individuals are generated by `RngService` stream `&"ids"` (so they are deterministic) and look like `c_00042`.

### 3.1 CreatureData

```gdscript
class_name CreatureData
extends RefCounted

enum Lifestage { WHELP, PRIME, ELDER, DYING }
enum Status { ENCLOSED, ON_EXPEDITION, BOUT_READY, INJURED, SOLD, DEAD, CLAIMED }

var instance_id: StringName            # "c_00042"
var species_id: StringName             # "creature.ash_hound"
var given_name: String                 # player-chosen or generated; not a tr() key
var sex: StringName                    # &"male" / &"female" / &"none"
var born_week: int
var age_weeks: int
var lifespan_weeks: int                # rolled at birth/capture, shifted by habitat
var lifestage: Lifestage
var status: Status
var base_stats: Dictionary             # StringName -> int (hp, power, guard, speed, nerve, ...)
var growth_size: float                 # 0.0..1.0 of species max
var marrow_exposure: int               # accumulated marrow dose; drives mutation rolls
var mutations: Array[MutationInstance]
var scars: Array[Scar]
var bonds: Array[Bond]
var grudges: Array[Grudge]
var memories: Array[MemoryEntry]
var kills: int
var wins: int
var losses: int
var spares_received: int
var titles: Array[StringName]          # "title.pit_darling"
var enclosure_id: StringName           # current home
var parent_ids: Array[StringName]      # [] for wild-caught
var art_variant: int                   # picks sprite variant; seeded at creation
var cause_of_death: StringName         # "" if alive
var death_week: int                    # -1 if alive

func effective_stat(stat: StringName, content: ContentView) -> int: ...
func to_dict() -> Dictionary: ...
static func from_dict(d: Dictionary) -> CreatureData: ...
```

`effective_stat` composes base stats, mutation modifiers, scar penalties, age curve, and bonds. It lives in `core/systems/` (as `StatResolver`) in practice, and `CreatureData` stays a data holder; the signature above is shown so the dependency (`ContentView`) is explicit.

### 3.2 Mutation

Definition (content) and instance (state).

```gdscript
class_name MutationDef
extends Resource

@export var id: StringName
@export var name_key: String            # "MUTATION_BONE_SPURS_NAME"
@export var desc_key: String
@export var art_id: StringName
@export var tier: int = 1
@export var stat_mods: Dictionary = {}  # StringName -> int
@export var combat_tags: Array[StringName] = []   # "bleed_on_hit"
@export var inheritable: bool = true
@export var inherit_chance: float = 0.5
@export var requires_habitat_tags: Array[StringName] = []
@export var excludes: Array[StringName] = []      # mutually exclusive mutation ids
@export var visible_layer: StringName             # body overlay id

class_name MutationInstance
extends RefCounted
var mutation_id: StringName
var acquired_week: int
var source: StringName                  # &"marrow", &"habitat", &"inherited", &"serum"
var potency: int                        # stacks within tier rules
```

### 3.3 Scar

```gdscript
class_name Scar
extends RefCounted

var scar_id: StringName         # instance-unique: "s_0007"
var kind_id: StringName         # "scar.torn_ear" (content def)
var body_slot: StringName       # "head_l", "flank_r"; drives overlay placement
var acquired_week: int
var cause_bout_id: StringName   # which bout
var inflicted_by: StringName    # opponent instance_id or ""
var stat_penalty: Dictionary    # StringName -> int, usually small negative
var combat_tags: Array[StringName]
var is_badge: bool              # some scars grant crowd favor
```

Scars only accumulate. Cap per creature is data-driven (`balance.max_scars`); overflow merges into an existing scar of the same slot, raising its severity.

### 3.4 Bond

```gdscript
class_name Bond
extends RefCounted

enum Kind { KEEPER, PACKMATE, MENTOR, KIN, NEIGHBOR }

var other_id: StringName        # creature instance_id, or &"keeper"
var kind: Kind
var strength: int               # 0..100
var formed_week: int
var last_reinforced_week: int
var tags: Array[StringName]     # "rescued_me", "shared_enclosure"
```

### 3.5 Grudge

```gdscript
class_name Grudge
extends RefCounted

var target_id: StringName       # creature instance_id (or patron/rival ids)
var intensity: int              # 0..100, decays weekly by balance.grudge_decay
var cause: StringName           # "killed_bonded", "humiliated", "scarred_by"
var formed_week: int
var source_bout_id: StringName
```

### 3.6 MemoryEntry

Creature memory that feeds combat via tags the simulation reads.

```gdscript
class_name MemoryEntry
extends RefCounted

var memory_id: StringName       # "m_0310"
var kind: StringName            # "defeat_by_type", "mercy_received", "witnessed_death"
var subject_id: StringName      # species or instance id this memory is about
var week: int
var weight: int                 # 1..10; low weights are pruned first
var combat_effect: Dictionary   # e.g. {"vs_species.venom_cat": {"nerve": -2}}
```

Cap per creature from content (`balance.max_memories`). Pruning is deterministic: lowest weight, then oldest.

### 3.7 Enclosure and Habitat

```gdscript
class_name Enclosure
extends RefCounted

var enclosure_id: StringName
var habitat_id: StringName              # HabitatDef id
var capacity: int
var occupant_ids: Array[StringName]
var marrow_level: int                   # 0..100, drifts weekly
var cleanliness: int                    # 0..100
var fortification: int                  # breach resistance
var diet_plan: Dictionary               # creature instance_id -> item id
var upgrades: Array[StringName]
var breach_risk: float                  # derived, cached; recomputed on change
var inherited_traits: Array[StringName] # habitat mutations passed to offspring

class_name HabitatDef
extends Resource
@export var id: StringName
@export var name_key: String
@export var tags: Array[StringName]     # "damp", "marrow_vein", "cold"
@export var marrow_bias: int
@export var mutation_weights: Dictionary   # mutation id -> weight
@export var lifespan_mod_weeks: int
@export var growth_mod: float
@export var base_capacity: int
@export var upgrade_slots: int
@export var art_id: StringName
```

### 3.8 Inventory

```gdscript
class_name Inventory
extends RefCounted

var bones: int
var coin: int
var items: Dictionary           # item id (StringName) -> count (int)
var trophies: Array[TrophyData]
var serum_vials: Array[SerumData]

func add_item(id: StringName, count: int) -> void: ...
func remove_item(id: StringName, count: int) -> bool: ...
func count_of(id: StringName) -> int: ...
```

`TrophyData`: `trophy_id`, `source_creature_id`, `week`, `bout_id`, `effect_tags`. `SerumData`: `serum_id`, `source_mutation_id`, `potency`.

### 3.9 DebtLedger

```gdscript
class_name DebtLedger
extends RefCounted

var creditor_id: StringName
var principal: int
var interest_bp: int                    # basis points per week
var weekly_minimum: int
var next_due_week: int
var missed_payments: int
var history: Array[LedgerEntry]         # {week, kind, amount, note_key}
var seizure_pending: bool
var seizure_candidates: Array[StringName]  # creature ids the creditor may claim
```

The claim rule (which creature, when) is a system in `core/systems/economy/`, seeded from stream `&"economy"`.

### 3.10 CrowdFavor and Patron

```gdscript
class_name CrowdFavor
extends RefCounted

var favor: int                          # -100..100 global
var favor_by_faction: Dictionary        # StringName -> int
var recent_verdicts: Array[VerdictRecord]   # ring buffer, capped
var mercy_streak: int
var bloodlust_streak: int

class_name PatronState
extends RefCounted
var patron_id: StringName               # PatronDef id
var standing: int                       # -100..100
var tier: int
var active_demands: Array[PatronDemand]
var perks_unlocked: Array[StringName]
var last_contact_week: int
```

`PatronDef` (content): `id`, `name_key`, `faction`, `perks`, `demand_pool`, `art_id`, `likes_tags`, `dislikes_tags`.

### 3.11 CampaignState

The root of the save.

```gdscript
class_name CampaignState
extends RefCounted

var campaign_id: String                 # uuid-like, generated once
var save_version: int                   # == SaveCodec.CURRENT_VERSION when in memory
var master_seed: int
var difficulty: StringName
var week: int
var season: int
var phase: StringName                   # "expedition","care","bout_day","verdict","upkeep"
var roster: Dictionary                  # instance_id -> CreatureData
var graveyard: Array[CreatureData]      # dead; kept for memory/legacy
var enclosures: Dictionary              # enclosure_id -> Enclosure
var inventory: Inventory
var debt: DebtLedger
var crowd: CrowdFavor
var patrons: Dictionary                 # patron_id -> PatronState
var bout_schedule: Array[BoutSlot]
var bout_history: Array[BoutRecord]     # capped; full logs are not stored
var expedition_state: ExpeditionState   # null when idle
var tournament: TournamentState         # final tournament bracket
var flags: Dictionary                   # StringName -> Variant; story/tutorial flags
var next_instance_counter: int
var rng_state: Dictionary               # RngService.export_state()
var stats: Dictionary                   # lifetime counters
var play_time_s: int
```

Full combat logs are not persisted by default (they can be regenerated from seed and inputs); only a `BoutRecord` summary and the inputs needed to replay (section 7.4) are kept, bounded by a ring cap.

---

## 4. Content pipeline

### 4.1 Resource vs JSON: recommendation

**Recommendation: author content as JSON in `data/`, validate it against schemas in `data/schemas/`, and have `ContentDB` build typed `Resource` objects (`*Def`) from it at load time. Do not commit hand-edited `.tres` for tunable content.**

Rationale:

| Concern | JSON authored, Resource at runtime | `.tres` authored |
|---|---|---|
| Diff/review | Clean line diffs; easy to review balance changes | `.tres` is diffable but noisy (`ext_resource` ids, `load_steps`) |
| Tooling outside editor | Linters, spreadsheets, Python scripts, CI validation without Godot | Needs Godot to read |
| Schema validation | JSON Schema style files, checked in CI and at load | Typed exports only validate shape inside editor |
| Merge conflicts | Low | `uid://` and index shuffling cause conflicts |
| Version change risk | Stable text format we own | Resource format can shift across engine versions |
| Editor ergonomics | No inspector; edit text | Inspector UI, drag-and-drop textures |
| Runtime cost | Parse + build at boot (milliseconds for our scale; cache) | Native load |

Hybrid rule: use `.tres` only where the editor adds real value and the data is not tuning: UI `Theme`, `SpriteFrames`, `AudioStream` assets, shader materials, `Curve` resources for animation. Everything a designer or balancer will tune (stats, costs, weights, drop tables, dialogue keys, patron demands) is JSON.

The `*Def` classes shown in section 3 are the typed runtime form; `from_dict()` builds them. They remain `Resource` subclasses so they can be cached, referenced by exports in rare editor-built scenes, and later serialized if the decision changes. **DECISION NEEDED** only if the user prefers `.tres`-first authoring; otherwise this is the working default and gets logged in `DECISIONS.md`.

### 4.2 ID conventions

- Format: `type.snake_case_name`, regex `^[a-z]+\.[a-z0-9_]+$`. Examples: `creature.ash_hound`, `mutation.bone_spurs`, `habitat.marrow_vein`, `item.rendered_fat`, `patron.the_ossuary_guild`, `event.enclosure_breach_small`, `crowd.faction_butchers`.
- The type prefix is in a fixed registry: `creature, mutation, scar, habitat, item, serum, trophy, patron, crowd, event, campaign, title, tag, art, sfx, music`.
- IDs are immutable once shipped in a save. Renames use an alias table `data/id_aliases.json` consulted by migrations and by `ContentDB.resolve_alias()`.
- Runtime instance IDs differ: `c_00042` (creature), `e_003` (enclosure), `b_0120` (bout). They are not content IDs.
- Localization keys derive from the ID: `creature.ash_hound` -> `CREATURE_ASH_HOUND_NAME`, `_DESC`, `_FLAVOR`. The derivation is code (`L10n.key_for(id, field)`), so content JSON does not repeat keys unless overriding.
- Art/audio IDs: `art.creature.ash_hound.idle`, `sfx.hit.bone_heavy`. Resolved by the asset manifest, never by path.

### 4.3 Schemas

One schema file per content type: `data/schemas/creature.schema.json`, `mutation.schema.json`, and so on. We use a restricted JSON Schema subset that our validator implements itself (`type`, `required`, `properties`, `enum`, `minimum`, `maximum`, `items`, `pattern`, `additionalProperties`, plus a custom `x-ref` keyword naming the type an ID must reference). The subset is small enough that a validator is ~300 lines and runs identically in-game and in CI.

Example creature content file `data/creatures/ash_hound.json`:

```json
{
  "id": "creature.ash_hound",
  "schema": 1,
  "art_id": "art.creature.ash_hound",
  "tier": 1,
  "base_stats": { "hp": 40, "power": 8, "guard": 4, "speed": 9, "nerve": 6 },
  "growth": { "weeks_to_prime": 20, "lifespan_weeks": [180, 260] },
  "diet_tags": ["meat", "carrion"],
  "habitat_affinity": { "habitat.ash_kennel": 1.0, "habitat.marrow_vein": 0.6 },
  "mutation_pool": { "mutation.bone_spurs": 10, "mutation.ember_lungs": 4 },
  "combat": { "role": "skirmisher", "action_set": "action_set.hound_basic" },
  "capture": { "difficulty": 3, "zones": ["zone.ash_flats"] },
  "sfx": { "hurt": "sfx.hurt.hound", "death": "sfx.death.hound" }
}
```

Schema excerpt:

```json
{
  "$id": "creature.schema.json",
  "type": "object",
  "required": ["id", "schema", "art_id", "tier", "base_stats", "growth"],
  "additionalProperties": false,
  "properties": {
    "id": { "type": "string", "pattern": "^creature\\.[a-z0-9_]+$" },
    "schema": { "type": "integer", "minimum": 1 },
    "tier": { "type": "integer", "minimum": 1, "maximum": 5 },
    "art_id": { "type": "string", "x-ref": "art" },
    "mutation_pool": { "type": "object", "x-ref-keys": "mutation" }
  }
}
```

### 4.4 Validation

Two layers.

1. **Structural** (schema): types, ranges, required fields, patterns.
2. **Referential and semantic** (code): every `x-ref` resolves to an existing ID of the right type; no duplicate IDs; every localization key exists in the default locale; every `art_id`/`sfx_id` resolves in the manifest (placeholders count as resolved); weights are positive; mutation `excludes` are symmetric; habitat affinity keys exist; no cycles in prerequisites.

```gdscript
# core/services/content_validator.gd
class_name ContentValidator
extends RefCounted

class Issue extends RefCounted:
	var severity: int            # 0 info, 1 warning, 2 error
	var content_id: String
	var path: String             # "mutation_pool.mutation.bone_spurs"
	var message: String

func validate(records: Array[Dictionary], schemas: Dictionary, manifest: AssetManifest, strings: Dictionary) -> ValidationReport: ...
```

`tools/validate_content.gd` (headless entry, `-s`) runs the same validator over `data/` and exits non-zero on any error. At runtime, debug builds fail loudly on errors; release builds log them, skip the offending record, and continue if the record is non-essential (never silently, see section 14).

### 4.5 ContentDB registry

```gdscript
# autoload/content_db.gd (excerpt)
extends Node

var _defs: Dictionary = {}            # StringName id -> Resource
var _by_type: Dictionary = {}         # StringName type -> Array[StringName]
var _manifest: AssetManifest
var _loaded: bool = false

func load_all() -> ValidationReport:
	var report: ValidationReport = ValidationReport.new()
	var records: Array[Dictionary] = ContentLoader.read_dir_recursive("res://data", [".json"])
	var schemas: Dictionary = ContentLoader.read_schemas("res://data/schemas")
	_manifest = AssetManifest.load_from("res://data/asset_manifest.json")
	report.merge(ContentValidator.new().validate(records, schemas, _manifest, _load_strings()))
	if report.has_errors() and OS.is_debug_build():
		content_loaded.emit(report)
		return report
	for rec: Dictionary in records:
		var def: Resource = DefFactory.build(rec)   # dispatch on id prefix
		if def != null:
			_register(StringName(rec["id"]), def)
	_loaded = true
	content_loaded.emit(report)
	return report

func get_def(id: StringName) -> Resource:
	var def: Resource = _defs.get(id, null)
	if def == null:
		Log.error("content", "unknown id %s" % id)
	return def
```

On export, `.json` files must be included: add `*.json,*.csv,*.po` to the export preset's "Filters to export non-resource files". # VERIFY-4.7: exact field label in the export dialog. Directory listing at runtime with `DirAccess` works in `res://` for exported builds, but ordering is not guaranteed, so loaders sort file lists. For speed on devices, a build step (`tools/pack_content.gd`) can pre-merge all content into a single `data/content_pack.json`; the loader prefers it when present.

### 4.6 Localization key flow

Flow: content JSON holds IDs only -> `L10n.key_for(id, field)` derives a key -> `tr(key)` returns text at the view.

**Format recommendation: CSV for the source of truth during development, with PO as the interchange format for translators later.** Godot 4.x supports both:

- **CSV**: imported by the editor into `.translation` resources. Simple, spreadsheet-friendly, one file per domain (`data/localization/creatures.csv`, `ui.csv`, ...), header `keys,en,fr,de,...`. Weakness: no plural forms, no per-string context beyond key naming, merge conflicts in wide rows.
- **PO (gettext)**: supported natively since 4.0, with plurals and message context, and translator tooling (Weblate, Poedit, Crowdin). `msgid` can still be our `UPPER_SNAKE` key. Weakness: more tooling, and key-as-msgid workflows need care.

Recommendation: start with CSV (fast, zero tooling, matches `CLAUDE.md`'s key convention), keep text out of code and out of content so a later move to PO is a pipeline change only. Plural-sensitive strings ("%d bones") should be written as separate keys (`..._ONE`, `..._OTHER`) from day one, or use `tr_n()` once PO is adopted. # VERIFY-4.7: confirm `tr_n()`/`TranslationServer` plural handling and that CSV import settings (compress, delimiter) are unchanged. Registration of imported translations is done in Project Settings, Localization; programmatic additions use `TranslationServer.add_translation()`. # VERIFY-4.7

Rules:
- No literal player-facing text in `.gd` or `.tscn`. Labels set `text` to a key, with `auto_translate` left on. Dynamic text uses `tr(key) % args` or named-placeholder `.format()` in `L10n.fmt(key, dict)`.
- Names typed by the player (creature names) are data, not keys.
- A pseudo-locale (`en_XA`, accented and 40% longer) is generated by `tools/gen_pseudo_locale.gd` for layout testing at 200% text scale.
- Fonts: the default locale needs only Latin plus punctuation; font fallbacks are configured in the theme (section 9.6) so future CJK/Cyrillic adds are a content change.

### 4.7 Asset manifest (hiding placeholders)

`data/asset_manifest.json` maps logical IDs to resource paths with a status:

```json
{
  "schema": 1,
  "entries": {
    "art.creature.ash_hound": {
      "path": "res://assets/art/placeholder/creatures/ash_hound.svg",
      "status": "placeholder",
      "atlas": "creatures_t1"
    },
    "sfx.hit.bone_heavy": {
      "path": "res://assets/audio/placeholder/hit_heavy.ogg",
      "status": "placeholder"
    }
  },
  "fallbacks": {
    "art": "art.fallback.unknown",
    "sfx": "sfx.fallback.click"
  }
}
```

```gdscript
class_name AssetManifest
extends RefCounted

enum Status { MISSING, PLACEHOLDER, FINAL }

func resolve(id: StringName) -> String:    # returns res:// path or the type fallback
func status_of(id: StringName) -> Status: ...
func ids_with_status(s: Status) -> Array[StringName]: ...
```

Code and content only ever reference `art_id` / `sfx_id`. Swapping a placeholder is editing one manifest entry and dropping a file; no code or scene change. A tool (`tools/report_assets.gd`) lists every `PLACEHOLDER` and `MISSING` id, feeding `docs/ASSETS.md`. Release builds fail CI if any `MISSING` id is referenced; `PLACEHOLDER` is allowed until M11 (store release prep), where a flag flips it to an error.

Textures load through `ContentDB.art(id)` with a cache. Atlas membership (section 11.3) is declared in the manifest, not in scenes, so re-atlasing is a data change.

---

## 5. Save system

### 5.1 File format

JSON in a single envelope, UTF-8, pretty-printed only in debug builds:

```json
{
  "magic": "MARROWPIT",
  "version": 3,
  "game_version": "0.4.1",
  "engine": "4.7",
  "saved_at_unix": 1766000000,
  "slot": 0,
  "checksum": "sha256:3f9a...",
  "payload": { "...CampaignState dict..." }
}
```

JSON over `var_to_bytes`/binary: human-diffable for debugging, resistant to engine version changes, trivially migratable, and safe to load (`var_to_bytes` with objects is an injection hazard; `bytes_to_var_with_objects` must never be used on saves). Size is small (hundreds of KB at most); the payload may be gzip-compressed through `FileAccess.open_compressed()` if profiling shows need. # VERIFY-4.7: `FileAccess.open_compressed` signature and `COMPRESSION_*` constants.

Checksum: SHA-256 over the canonical serialization of `payload` only (keys sorted, `JSON.stringify(payload, "", true)` where the third argument sorts keys). # VERIFY-4.7: `JSON.stringify(data, indent, sort_keys, full_precision)` argument order. Checksum is tamper-evidence and corruption detection, not security; a determined player can edit and recompute it. Large integers: JSON parses numbers as float in Godot, so 64-bit values (the master seed, RNG states) are stored as decimal **strings** and converted explicitly. This is a known trap.

### 5.2 Paths and slots

```
user://saves/slot_0.json        current
user://saves/slot_0.json.bak    previous good (backup slot)
user://saves/slot_0.json.tmp    in-flight write; never read except for recovery
user://saves/slot_0.json.bak2   second backup (rolling, written weekly boundary)
user://settings.cfg             settings (separate)
```

Multiple slots are supported by the API (`slot: int`), one slot is exposed in v1 UI.

### 5.3 Codec and migration chain

```gdscript
# core/services/save_codec.gd
class_name SaveCodec
extends RefCounted

const CURRENT_VERSION: int = 3
const MAGIC: String = "MARROWPIT"

class LoadResult extends RefCounted:
	var ok: bool
	var state: CampaignState
	var error_code: StringName   # &"io", &"parse", &"magic", &"checksum", &"version_newer", &"migrate", &"schema"
	var migrated_from: int = -1

static func encode(state: CampaignState, slot: int) -> String: ...
static func decode(text: String) -> LoadResult: ...
```

Migrations are pure functions `Dictionary -> Dictionary`, one per version step (the v1->v2 and v2->v3 steps and `CURRENT_VERSION = 3` below are illustrative only; the real schedule is v1 at M1, then one bump per milestone M2-M6 and M9, see ROADMAP), registered in order and applied sequentially. Never skip a step; never edit an old migration after release.

```gdscript
# core/services/migrations.gd
class_name Migrations
extends RefCounted

## Each entry upgrades payload from version N to N+1.
static func steps() -> Array[Callable]:
	return [
		Callable(Migrations, "_v1_to_v2"),
		Callable(Migrations, "_v2_to_v3"),
	]

static func migrate(payload: Dictionary, from_version: int, to_version: int) -> Dictionary:
	var p: Dictionary = payload
	var all: Array[Callable] = steps()
	for v: int in range(from_version, to_version):
		p = all[v - 1].call(p)
		p["save_version"] = v + 1
	return p

# v1 -> v2: creature "scars" were an int count; now typed Scar records.
static func _v1_to_v2(p: Dictionary) -> Dictionary:
	for cid: String in p.get("roster", {}):
		var c: Dictionary = p["roster"][cid]
		var n: int = int(c.get("scars", 0))
		var list: Array = []
		for i: int in n:
			list.append({
				"scar_id": "s_mig_%s_%d" % [cid, i],
				"kind_id": "scar.generic",
				"body_slot": "flank_l",
				"acquired_week": int(c.get("born_week", 0)),
				"cause_bout_id": "", "inflicted_by": "",
				"stat_penalty": {}, "combat_tags": [], "is_badge": false
			})
		c["scars"] = list
	return p

# v2 -> v3: rename an id and add a new field with a default.
static func _v2_to_v3(p: Dictionary) -> Dictionary:
	for cid: String in p.get("roster", {}):
		var c: Dictionary = p["roster"][cid]
		if c.get("species_id", "") == "creature.cinder_hound":
			c["species_id"] = "creature.ash_hound"
		if not c.has("memories"):
			c["memories"] = []
	if not p.has("patrons"):
		p["patrons"] = {}
	return p
```

Rules for migrations:
- Every release that changes persisted shape bumps `CURRENT_VERSION` and adds a step plus a fixture: `tests/fixtures/saves/v1.json`, `v2.json`, ... Tests load each fixture and assert the migrated result equals the expected current-shape state.
- A save with `version > CURRENT_VERSION` is refused with a clear message (never loaded "best effort"), and is not overwritten.
- ID renames in content go through `id_aliases.json`, applied during decode, so old saves resolve.
- After migration the state is validated (`SaveCodec.validate_state`): referenced IDs exist in `ContentDB`, counters consistent. Unknown content IDs (mod removed, bad alias) are quarantined into `state.flags["quarantine"]` and logged, not crashed on.

### 5.4 Atomic write

Sequence: serialize -> write `.tmp` -> flush -> verify by re-reading and checking the checksum -> rotate `current` to `.bak` -> rename `.tmp` to `current`.

```gdscript
# autoload/save_service.gd (excerpt)
func _write_atomic(slot: int, text: String) -> Error:
	var dir: String = "user://saves"
	DirAccess.make_dir_recursive_absolute(dir)
	var cur: String = "%s/slot_%d.json" % [dir, slot]
	var tmp: String = cur + ".tmp"
	var bak: String = cur + ".bak"

	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()            # push to OS; true fsync is not exposed. # VERIFY-4.7
	f.close()

	# Verify what we wrote before touching the good file.
	var check: String = FileAccess.get_file_as_string(tmp)
	if check != text:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT

	if FileAccess.file_exists(cur):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var e1: Error = DirAccess.rename_absolute(cur, bak)
		if e1 != OK:
			return e1
	return DirAccess.rename_absolute(tmp, cur)
```

Honest caveat: `CLAUDE.md` asks for fsync. As far as we know GDScript exposes `FileAccess.flush()` but not a guaranteed `fsync`. # VERIFY-4.7: check whether `flush()` calls `fsync` on Android/iOS in 4.7, and whether any newer API exists. If not, the write-verify-rename-with-backup sequence above is the mitigation: a crash between steps leaves either the old `current`, a `.bak`, or a fully-written `.tmp`, and recovery (5.6) handles all three. Record the finding in `DECISIONS.md`. `rename_absolute` is atomic on the same filesystem on Linux, Android, and iOS; on Windows (dev only) it may fail if the target exists, hence the explicit rotation order.

### 5.5 Autosave triggers

Autosave on state boundaries, never mid-simulation:

- Phase transitions (`EventBus.phase_changed`).
- After a verdict is committed.
- After any irreversible action: death recorded, purchase of a unique item, debt payment, creature sale.
- On leaving a screen that changed state (SceneRouter hook).
- Weekly rollover.
- Periodic safety timer: every 120 s of active play if `GameState` is dirty. A `Timer` node, not a `_process` check.

Mobile lifecycle: the app can be killed with no further warning once backgrounded.

```gdscript
# autoload/save_service.gd
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:         # mobile: going to background
			save_now(&"app_paused")
		NOTIFICATION_APPLICATION_FOCUS_OUT:      # focus lost (incl. desktop)
			save_now(&"focus_out")
		NOTIFICATION_WM_CLOSE_REQUEST:           # desktop quit
			save_now(&"close_request")
		NOTIFICATION_CRASH:
			pass  # no reliable I/O here; rely on the last autosave. # VERIFY-4.7
```

# VERIFY-4.7: exact set of mobile lifecycle notifications on Android and iOS (`NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_RESUMED`, `NOTIFICATION_APPLICATION_FOCUS_IN/OUT`, `NOTIFICATION_WM_GO_BACK_REQUEST`) and which are delivered to autoload nodes. Also `get_tree().set_auto_accept_quit(false)` is needed on desktop if we want to save before quitting; on Android, `application/config/quit_on_go_back` governs the back button.

`save_now(reason)` is synchronous and fast (small JSON, a few ms to tens of ms). If profiling shows hitching on large saves, serialization stays on the main thread (it reads the live model) and only the file write moves to a `Thread`, with a guard so a pause notification waits for the in-flight write. Saves are skipped while a combat playback is mid-simulation only if state is inconsistent; combat results are committed atomically at bout end, so a pause mid-playback saves the pre-bout state plus a `pending_bout` record containing the seed and inputs, and the bout is deterministically resimulated on resume (this is a direct payoff of section 7).

Debounce: multiple triggers within 500 ms collapse into one write, except `app_paused`, which always writes.

### 5.6 Corruption recovery

`load_latest(slot)` order of attempts:

1. `slot_N.json`: parse, check magic, verify checksum, check version, migrate, validate.
2. If it fails: `slot_N.json.tmp` (a complete write that crashed before rename), same checks.
3. `slot_N.json.bak`.
4. `slot_N.json.bak2`.
5. Fail: show a recovery screen. Offer "start new campaign" and "export broken save for support" (copy to a readable location where the platform allows). **Never delete or overwrite a file that failed to load**; move it to `user://saves/quarantine/slot_N_<unix>.json`.

Each failure logs the `error_code` and which file. If a fallback was used, the UI tells the player ("Your latest save was damaged. Restored from a recent backup, about N minutes older"). The result object records `recovered_from` so tests can assert it.

### 5.7 Cloud-save hook (future)

Not built in v1. The seam:

```gdscript
# core/services/save_backend.gd
class_name SaveBackend
extends RefCounted

func read(slot: int) -> PackedByteArray: return PackedByteArray()
func write(slot: int, data: PackedByteArray, meta: Dictionary) -> Error: return ERR_UNAVAILABLE
func list_slots() -> Array[Dictionary]: return []
```

`SaveService` talks to a `LocalFileBackend` today. A future `CloudBackend` (iCloud key-value/CloudKit on iOS, Play Games Saved Games on Android, via a plugin, which is a new dependency and therefore needs user approval) would be layered with conflict resolution by `saved_at_unix`, `play_time_s`, and campaign `week`, never silent overwrite: on conflict the player chooses. The envelope already carries `campaign_id`, `saved_at_unix`, and `slot` for this.

---

## 6. Deterministic RNG streams

### 6.1 Streams

One independent stream per system so that adding a draw in one system never shifts results in another: `expedition`, `combat`, `mutation`, `crowd`, `economy`, `events`, `ids`, `cosmetic`. `cosmetic` is the only stream allowed in presentation (screen-shake jitter, ambient crowd motion); it is not saved and not deterministic across sessions. Simulation code must never use `randi()`, `randf()`, `RandomNumberGenerator.new()` unseeded, or `Array.shuffle()`/`pick_random()` (which use the global RNG). A lint in `tools/lint_rng.gd` greps `core/` for these names and fails CI.

### 6.2 Derivation

Streams seed from the master seed by hashing the name, so adding a new stream does not disturb existing ones:

```gdscript
# core/services/rng_stream.gd
class_name RngStream
extends RefCounted

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(master_seed: int, stream_name: StringName) -> void:
	_rng.seed = hash("%d|%s" % [master_seed, stream_name])   # 64-bit seed from a 32-bit hash; see note
	_rng.state = _rng.state  # keep default state derivation
	
func randi_range(lo: int, hi: int) -> int: return _rng.randi_range(lo, hi)
func randf() -> float: return _rng.randf()
func chance(p: float) -> bool: return _rng.randf() < p
func pick_weighted(weights: Dictionary) -> StringName: ...   # iterates keys in sorted order
func pick(items: Array) -> Variant: ...
func shuffle(items: Array) -> void: ...                       # Fisher-Yates using this stream
func fork(label: StringName) -> RngStream: ...                # child stream, e.g. per-bout
func get_state() -> int: return _rng.state
func set_state(s: int) -> void: _rng.state = s
```

Notes:
- `hash()` returns a 32-bit int in GDScript; for better dispersion derive the seed with a documented 64-bit mix (e.g. SplitMix64 implemented in GDScript on the string's bytes) in `core/services/seed_mix.gd`. The sketch above is illustrative. # VERIFY-4.7: `RandomNumberGenerator.seed`/`.state` semantics and whether `randi_range` results are guaranteed stable across engine versions (this matters for saves and replays; if not guaranteed, implement our own PCG32 in GDScript and own the algorithm, which costs little).
- **Cross-version stability is a real risk.** Replays and "same seed same result" tests assume the algorithm never changes under us. Recommended default: implement PCG32 in `core/services/pcg32.gd` (about 40 lines) and not depend on `RandomNumberGenerator` for simulation. **DECISION NEEDED: no**, this is an internal implementation choice within an existing rule; it is recorded in `DECISIONS.md` rather than asked.
- `pick_weighted` and every dictionary iteration in simulation sorts keys first. GDScript dictionaries preserve insertion order, but insertion order can differ after load/migration; sorting removes that dependency.
- Floats in simulation: prefer integers (fixed point, per-mille) for anything that decides an outcome, to avoid cross-platform float divergence between arm64 devices and x86 CI. Where floats are unavoidable, quantize before comparing.

### 6.3 Persistence and forks

The stream states are saved in `CampaignState.rng_state` as `{name: state_string}`. Resuming restores each stream exactly.

Per-bout forks isolate combat from everything else: `combat_rng = RngService.stream(&"combat").fork(bout_id)`. The bout seed (a string) is stored in the `BoutRecord`, so a bout can be re-simulated without the rest of the stream history, and the combat stream advances by exactly one draw (the fork) per bout regardless of how long the fight runs.

Test for determinism: simulate 1000 seeds twice and compare event-log hashes; simulate once, save, load, continue, and compare against an uninterrupted run.

---

## 7. Combat simulation

### 7.1 Pure core

```
core/systems/combat/
  combat_sim.gd        entry point; steps the fight
  combatant.gd         runtime combat state for one creature
  action_def.gd        content: moves, costs, ranges, tags
  ai_policy.gd         orders -> chosen action (data-driven)
  damage_calc.gd       pure functions
  combat_event.gd      event types
  combat_log.gd        append-only list + hash
  intervention.gd      limited player interventions
```

```gdscript
class_name CombatSim
extends RefCounted

class Setup extends RefCounted:
	var bout_id: StringName
	var side_a: Array[CombatantInit]
	var side_b: Array[CombatantInit]
	var arena_id: StringName
	var orders_a: OrderSet
	var orders_b: OrderSet
	var interventions: Array[Intervention]   # scheduled by tick, from the player
	var seed_string: String
	var max_ticks: int = 600

func run(setup: Setup, content: ContentView) -> CombatLog: ...
```

The sim is a fixed-timestep tick loop (`TICK_MS = 100` of sim time, not wall-clock) running to completion in one call. It has no concept of frames, tweens, or real time, and takes no `Node`. Player interventions are inputs scheduled for a tick. Because the fight is a pure function of `(Setup, content, seed)`, intervention in "real time" works as: the player acts during playback at playback tick T; the arena re-invokes `run()` with the new intervention list and swaps to the new log from tick T onward (the log prefix before T is identical by determinism, so playback does not visibly change). Interventions are capped (`balance.max_interventions`) and cost a resource, which keeps resimulation bounded.

Rule: never put rules in animation code. If a visual needs a fact (who is stunned, how much damage), it is in the log.

### 7.2 Event log

Events are small typed records. Representation is a `RefCounted` with a `kind` enum and a compact payload; a log is `Array[CombatEvent]`.

```gdscript
class_name CombatEvent
extends RefCounted

enum Kind {
	BOUT_START, TICK_ADVANCED, ACTION_STARTED, ACTION_RESOLVED, HIT, MISS, BLOCK,
	DAMAGE_APPLIED, STATUS_APPLIED, STATUS_EXPIRED, MEMORY_TRIGGERED, GRUDGE_TRIGGERED,
	SCAR_INFLICTED, STAGGER, FLEE_ATTEMPT, INTERVENTION_APPLIED, CROWD_REACTED,
	COMBATANT_DOWNED, BOUT_END
}

var tick: int
var kind: Kind
var actor: int           # combatant index, -1 for none
var target: int
var amount: int          # damage, heal, etc.
var tag: StringName      # action id, status id, scar kind id, memory id
var extra: Dictionary    # small; only for rare events

func to_dict() -> Dictionary: ...
```

`BOUT_END` carries the outcome (`a_won`, `b_won`, `draw`, `timeout`) and a `downed_ids` list; the verdict system (section 8) takes it from there. Scars, memory triggers, and grudges are events too, so the presentation can show "the old wound opens" at the right moment, and the persistence layer applies the same log to the models (`CombatOutcomeApplier` in `core/systems/verdict/`), meaning the log is the single source of truth for what happened.

`CombatLog` provides `hash() -> int` (FNV-1a over the canonical event dicts) for tests and desync checks.

### 7.3 Playback layer

```gdscript
# scripts/arena/arena_playback.gd
class_name ArenaPlayback
extends Node

signal playback_finished()
signal event_played(index: int)

var _log: CombatLog
var _cursor: int = 0
var _speed: float = 1.0

func start(log: CombatLog) -> void: ...
func set_speed(s: float) -> void: ...    # 1x, 2x, skip
func skip_to_end() -> void: ...           # applies remaining events instantly
```

Playback consumes events by tick using a `Timer`-driven or tween-driven scheduler (no per-frame polling): it computes the delay to the next event's tick and awaits it. Each event maps to a handler (`_on_hit`, `_on_scar_inflicted`) that spawns pooled FX, plays sounds by ID, and tweens sprites. **Skip** and **speed** are free because the log is complete: skipping applies end-state visuals. Reduce-motion replaces shake/flash handlers with static alternatives (`Settings.reduce_motion`), and every handler has a text caption path for the combat log panel (accessibility, non-visual cue).

### 7.4 Replay and tests

A replay file is `{setup_inputs, seed_string, content_hash, game_version}`; the log is regenerated, not stored. Uses:

- **Regression tests**: golden replays in `tests/fixtures/replays/` with the expected `log.hash()` and outcome. A balance change that alters outcomes breaks them deliberately; updating a golden is an explicit, reviewed act.
- **Balance simulation**: `tools/sim_balance.gd` runs N thousand bouts headless across matchups and prints win-rate tables; used for tuning.
- **Bug reports**: the debug menu exports the replay for a bout.
- **Resume mid-bout** (section 5.5).

`content_hash` (hash of the relevant defs) lets us tell "different content" from "nondeterminism bug" when a golden fails.

---

## 8. Event bus: typed signal catalogue

All in `autoload/event_bus.gd`. Names are past-tense. Payloads are typed; IDs are `StringName`. Systems do not emit directly (they return results; `GameState.commit()` and the controllers emit). Views connect in `_ready` and disconnect automatically on `queue_free` (use `CONNECT_ONE_SHOT` or `Callable` bound to the node; Godot disconnects freed-object connections).

```gdscript
extends Node

# --- lifecycle / flow
signal game_started(campaign_id: String)
signal game_loaded(slot: int, migrated_from: int)
signal game_saved(slot: int, reason: StringName)
signal save_failed(slot: int, error_code: StringName)
signal week_advanced(week: int, season: int)
signal phase_changed(phase: StringName, previous: StringName)
signal season_ended(season: int)

# --- creatures
signal creature_acquired(creature_id: StringName, source: StringName)
signal creature_aged(creature_id: StringName, lifestage: int)
signal creature_stat_changed(creature_id: StringName, stat: StringName, old_value: int, new_value: int)
signal creature_mutated(creature_id: StringName, mutation_id: StringName, source: StringName)
signal creature_scarred(creature_id: StringName, scar_id: StringName, kind_id: StringName)
signal creature_renamed(creature_id: StringName, new_name: String)
signal creature_titled(creature_id: StringName, title_id: StringName)
signal creature_injured(creature_id: StringName, severity: int)
signal creature_died(creature_id: StringName, cause: StringName)
signal creature_sold(creature_id: StringName, price: int)
signal creature_claimed(creature_id: StringName, creditor_id: StringName)
signal creature_retired(creature_id: StringName)
signal bond_formed(creature_id: StringName, other_id: StringName, kind: int)
signal bond_broken(creature_id: StringName, other_id: StringName, reason: StringName)
signal grudge_formed(creature_id: StringName, target_id: StringName)
signal memory_recorded(creature_id: StringName, memory_id: StringName)

# --- enclosure
signal enclosure_changed(enclosure_id: StringName)
signal enclosure_upgraded(enclosure_id: StringName, upgrade_id: StringName)
signal creature_moved(creature_id: StringName, from_id: StringName, to_id: StringName)
signal breach_occurred(enclosure_id: StringName, severity: int)
signal breach_resolved(enclosure_id: StringName, outcome: StringName)
signal marrow_level_changed(enclosure_id: StringName, level: int)

# --- expedition
signal expedition_started(zone_id: StringName, party_ids: Array[StringName])
signal expedition_step_resolved(step_index: int, outcome: StringName)
signal capture_attempted(zone_id: StringName, species_id: StringName)
signal capture_succeeded(creature_id: StringName)
signal expedition_ended(result: StringName)

# --- bout / verdict
signal bout_scheduled(bout_id: StringName)
signal bout_started(bout_id: StringName)
signal bout_event_played(bout_id: StringName, event_index: int)
signal intervention_used(bout_id: StringName, intervention_id: StringName, tick: int)
signal bout_ended(bout_id: StringName, outcome: StringName)
signal verdict_requested(bout_id: StringName, loser_id: StringName)
signal verdict_cast(bout_id: StringName, loser_id: StringName, verdict: int)  # Verdict enum

# --- economy
signal currency_changed(kind: StringName, old_value: int, new_value: int)
signal item_changed(item_id: StringName, old_count: int, new_count: int)
signal bones_gained(amount: int, source: StringName)
signal debt_payment_made(amount: int, remaining: int)
signal debt_payment_missed(missed_count: int)
signal seizure_warned(creature_id: StringName, weeks_left: int)

# --- crowd / patrons
signal crowd_favor_changed(old_value: int, new_value: int, faction: StringName)
signal patron_standing_changed(patron_id: StringName, old_value: int, new_value: int)
signal patron_demand_issued(patron_id: StringName, demand_id: StringName)
signal patron_demand_resolved(patron_id: StringName, demand_id: StringName, success: bool)

# --- campaign
signal tournament_started()
signal tournament_round_resolved(round_index: int)
signal campaign_ended(ending_id: StringName)

# --- UI / platform
signal screen_pushed(screen_id: StringName)
signal screen_popped(screen_id: StringName)
signal safe_area_changed(insets: Rect2i)
signal setting_applied(key: StringName, value: Variant)
signal toast_requested(text_key: String, args: Dictionary)
signal haptic_requested(kind: StringName)       # &"light", &"heavy", &"error"
signal sfx_requested(sfx_id: StringName)
signal tutorial_hint_triggered(hint_id: StringName)
signal error_reported(domain: StringName, message: String, fatal: bool)
```

Conventions: a signal fires after the state change is committed, never before. `*_changed` carries old and new values so views can animate deltas. Signals with Variant payloads are limited to `setting_applied`. When the catalogue grows, new signals are added here and nowhere else; a unit test (`test_event_bus_catalogue`, run alongside ROADMAP's `test_event_bus_signal_contract`) asserts the docs table and the node's `get_signal_list()` agree. # VERIFY-4.7: typed-array signal parameter support (`Array[StringName]`) in signal declarations.

---

## 9. Scene architecture

### 9.1 Structure

```
scenes/
  boot/boot.tscn                   root, runs boot sequence
  hub/hub.tscn                     week overview, navigation
  enclosure/enclosure_view.tscn    tabs: creatures, habitat, feed
  enclosure/creature_card.tscn
  expedition/expedition_view.tscn
  arena/arena.tscn, bout_setup.tscn
  verdict/verdict_view.tscn
  ui/                              reusable: button, panel, toast, modal, stat_bar, safe_area_root
scripts/<feature>/                 one script per scene, thin
```

Rules: each scene's script exposes an `init(args: Dictionary)` or a typed `setup(...)` called by the router, emits typed signals for outward intent (`signal back_requested`), and has no `get_node` outside its own subtree (use `%UniqueName` nodes and `@onready var x: Label = %Title`). Scene scripts never call another scene; they ask `SceneRouter` or emit to `EventBus`.

### 9.2 SceneRouter and screen stack

Two layers: **screens** (full-page, one active, with a history stack) and **modals/overlays** (stacked above, block input below).

```gdscript
# autoload/scene_router.gd
extends Node

signal transition_started(from_id: StringName, to_id: StringName)
signal transition_finished(to_id: StringName)

@onready var _screen_layer: CanvasLayer = $ScreenLayer
@onready var _modal_layer: CanvasLayer = $ModalLayer
@onready var _fade: ColorRect = $FadeLayer/Fade

var _stack: Array[ScreenEntry] = []
var _busy: bool = false

func go_to(screen_id: StringName, args: Dictionary = {}) -> void: ...   # replace root of stack
func push(screen_id: StringName, args: Dictionary = {}) -> void: ...    # keep previous (hidden, not freed if cheap)
func pop(result: Variant = null) -> void: ...
func show_modal(modal_id: StringName, args: Dictionary = {}) -> Signal: ...  # returns signal that yields a result
func current_id() -> StringName: ...
```

Screen scenes are resolved from a `data/screens.json` registry (`screen.hub -> res://scenes/hub/hub.tscn`), keeping paths out of code (rule 6 spirit). Loading uses `ResourceLoader.load_threaded_request()` with polling replaced by a `Timer` at 50 ms (no per-frame check), showing the fade overlay and a lightweight loading indicator only if the load exceeds 250 ms. # VERIFY-4.7: `ResourceLoader.load_threaded_get_status` usage and whether a signal-based API now exists.

Back handling: Android back button / swipe-back arrives as `NOTIFICATION_WM_GO_BACK_REQUEST` (# VERIFY-4.7) and maps to `pop()` or the top modal's cancel; at the root, it shows a "quit?" modal. iOS has no back button, so every screen provides its own visible back control (touch-first rule).

Transitions: `Tween`-based fade through black (dark-fantasy ink wipe shader later via the manifest). Duration comes from `Settings` (0 when reduce-motion). Input is blocked during a transition via a full-rect `Control` with `mouse_filter = STOP`.

### 9.3 Safe area

`SafeAreaRoot` (`scenes/ui/safe_area_root.tscn`) is the root `MarginContainer` of every screen. It reads insets from the router, which computes them once per window size change and when orientation changes.

```gdscript
# scripts/ui/safe_area_root.gd
class_name SafeAreaRoot
extends MarginContainer

func _ready() -> void:
	EventBus.safe_area_changed.connect(_apply)
	_apply(SceneRouter.current_insets())

func _apply(insets: Rect2i) -> void:
	add_theme_constant_override("margin_left", insets.position.x)
	add_theme_constant_override("margin_top", insets.position.y)
	add_theme_constant_override("margin_right", insets.size.x)
	add_theme_constant_override("margin_bottom", insets.size.y)
```

Router side:

```gdscript
func _compute_insets() -> Rect2i:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var win: Vector2i = get_window().size
	# Convert screen-space safe rect to window pixels, then to viewport (content-scale) units.
	var left: int = safe.position.x
	var top: int = safe.position.y
	var right: int = screen.x - (safe.position.x + safe.size.x)
	var bottom: int = screen.y - (safe.position.y + safe.size.y)
	var scale: float = float(win.x) / float(get_viewport().get_visible_rect().size.x)
	return Rect2i(int(left / scale), int(top / scale), int(right / scale), int(bottom / scale))
```

Here `Rect2i.size` is reused as (right, bottom) insets for compactness; the real implementation should use a small `Insets` class instead. # VERIFY-4.7: behavior of `get_display_safe_area()` on Android cutouts and iOS notch, orientation handling, and the relationship between screen size, window size, and content scale. Full-bleed backgrounds ignore the safe area (art extends under notch); interactive and text content respects it. Recompute on `NOTIFICATION_WM_SIZE_CHANGED` and `size_changed` of the root viewport.

### 9.4 Layout, orientation, scaling

- Portrait primary (one-handed play). Design resolution 1080x1920 portrait; landscape is a decision for the arena only. **DECISION NEEDED** (orientation policy): portrait-only, or portrait with landscape arena. Default assumption: portrait-only until the user decides; recorded in `OPEN_QUESTIONS.md`.
- Stretch: `display/window/stretch/mode = "canvas_items"`, `aspect = "expand"` so tall phones gain vertical space rather than letterboxing, and layouts use anchors/containers, never absolute positions. # VERIFY-4.7: setting names and values for 4.7 (`canvas_items` vs `viewport`, `expand`).
- Primary actions in the bottom 40% of the screen (thumb reach); destructive actions require a hold-to-confirm or confirm modal.
- Minimum tap target 48 dp: dp to px conversion uses `DisplayServer.screen_get_dpi()` (160 dpi = 1 dp = 1 px). The `UiMetrics` helper converts `dp(48)` to viewport units, and the base `Button` theme sets `custom_minimum_size`. A debug overlay highlights controls smaller than 48 dp. # VERIFY-4.7: whether `screen_get_dpi()` is reliable on both platforms; fall back to `DisplayServer.screen_get_scale()`.
- No hover-only information: tooltips are replaced by tap-to-inspect panels; long-press is optional sugar, never the only path.

### 9.5 Text scaling and accessibility plumbing

- Text scale 80-200%: implemented through the theme, not per label. `UiTheme.apply(settings)` builds font sizes from a base table multiplied by `Settings.text_scale` and assigns the theme to the root `Window`'s `theme` property, so every `Control` inherits it. Layouts use containers and `custom_minimum_size` in `dp` that scale with text; buttons grow vertically. `Label.autowrap_mode` is on by default. Verified by running the UI at 200% with the pseudo-locale in a screenshot test.
- Colorblind: a palette resource per mode (`assets/themes/palette_*.tres` or `data/palettes.json`) and a rule that any color-coded state also carries an icon, pattern, or label. A `StatusChip` control always renders `icon + text + color`. Combat log text mirrors visual cues.
- Reduce-motion: central `Motion` helper: `Motion.tween_duration(d)` returns 0 or a short crossfade when enabled, `Motion.allow_shake()`, `allow_flash()`, `allow_parallax()` return false. Particles use a calmer preset. No code calls `Tween` for decorative effects without going through it.
- High contrast: swaps the theme to a high-contrast variant with thicker borders, a solid background behind text on illustrations, and a minimum 7:1 text contrast ratio. Signal `setting_applied` triggers re-theming live.
- Haptics: `Input.vibrate_handheld(duration_ms)` for Android/iOS. # VERIFY-4.7: signature (4.x added an `amplitude` parameter) and iOS behavior. Wrapped in `Haptics.pulse(kind)` which checks `Settings.haptics_enabled`; nothing else calls the Input API directly.
- Screen readers: Godot 4.5+ added accessibility (AccessKit) support for `Control` nodes. # VERIFY-4.7: current state, mobile coverage, and whether we should set accessibility names/descriptions on key controls. Plan: every interactive control sets a localized accessible name via a helper once confirmed; until then, text labels are always present on interactive controls.
- Input: touch only needs to work; gamepad/keyboard focus navigation is supported by correct `focus_neighbor` setup for desktop dev and for accessibility switch devices. Gestures (swipe, pinch) always have a button alternative.

### 9.6 Theme

One `Theme` resource per variant (`default`, `high_contrast`), generated or hand-authored, with type variations (`ButtonPrimary`, `ButtonDanger`, `PanelOssuary`). Styleboxes use `StyleBoxFlat` or 9-patch textures from the manifest. Fonts: placeholder open-license fonts until the real ones land, referenced via `FontVariation` and a fallback chain; no `.ttf` path appears in code. Dynamic font rasterization has a startup and memory cost on mobile; prefer a small set of sizes and `FontFile` with `multichannel_signed_distance_field` only if profiling shows benefit. # VERIFY-4.7

---

## 10. Pooling

A generic `ObjectPool` in `scripts/ui/object_pool.gd` (it is Node-based, so it is presentation, not `core/`).

```gdscript
class_name ObjectPool
extends Node

var _scene: PackedScene
var _free: Array[Node] = []
var _in_use: int = 0
var _max_total: int

func _init(scene: PackedScene, prewarm: int, max_total: int) -> void: ...
func acquire(parent: Node) -> Node: ...      # reuses, or instantiates under the cap
func release(n: Node) -> void: ...           # resets, hides, removes from tree processing
```

Poolable objects implement a tiny contract: `reset()` (restore defaults, stop tweens/particles, clear connections), and `signal finished` so the pool can reclaim without the owner caring.

What is pooled: hit FX, floating damage text, blood/ash particles, crowd silhouettes (also see 11.4: crowd is mostly baked or instanced via `MultiMesh`/shared texture), projectiles, toasts, list rows in long scroll lists (virtualized, only visible rows plus a margin exist), `AudioStreamPlayer` voices (fixed polyphony, steal the oldest).

Rules: prewarm during scene setup, not mid-fight; pools have hard caps (drop the new or recycle the oldest, per type); when released, objects are hidden and `process_mode = DISABLED`, not freed; no `queue_free()` in a hot path. Pool counts are logged in debug builds and appear in the perf overlay (`in_use` and `peak`). A test asserts that acquiring beyond the cap does not allocate.

---

## 11. Performance plan

### 11.1 Budgets (mid-range target: Snapdragon 6-series / A12-class)

| Resource | Budget |
|---|---|
| Frame time | 16.6 ms (60 fps), p99 < 20 ms, no single frame > 25 ms outside loads |
| CPU main thread | < 8 ms per frame in arena (the heaviest scene) |
| GC/alloc hitch | no hitch > 8 ms; zero per-frame allocation in steady state |
| Draw calls | < 150 per frame (arena worst case), target < 100 in hub/menus |
| Vertices / overdraw | < 100k verts; overdraw average < 2.5x on screen |
| RAM peak | < 1.5 GB total; target < 1.0 GB (iOS jetsam kills earlier than Android) |
| Texture memory | < 400 MB resident; < 120 MB per scene |
| Install size | < 400 MB (stay under OTA download limits where possible) |
| Cold start to interactive | < 4 s on the target device (ROADMAP M10/M11) |
| Scene transition | < 500 ms perceived (fade covers load) |
| Battery | < 12% per 30 min of play at 50% brightness, 60 fps; no thermal throttle (sustained frame time stable over 30 min) |
| Save | < 50 ms on main thread |

GDScript is not GC'd in the Java sense; "GC hitch" here means allocation and `queue_free` bursts, `Variant` boxing in hot loops, string building, and array growth. Reference-counted objects are freed deterministically, so the main hazard is bursts of `RefCounted` creation (e.g. thousands of `CombatEvent` objects in a frame). Mitigation: the sim runs off the render path (in a worker `Thread` or spread over frames at bout start behind a short "the crowd settles" beat), and the event log can use packed arrays (structure of arrays) if profiling demands.

### 11.2 Renderer settings (Mobile renderer)

In `project.godot` (names to verify against 4.7):

- `rendering/renderer/rendering_method = "mobile"` and `rendering_method.mobile = "mobile"`. # VERIFY-4.7
- 2D-first game: the Mobile renderer is used with 2D canvas items; 3D features are off. Avoid `Environment` glow/SSAO/SSR (not needed in 2D; glow in 2D via `WorldEnvironment` is expensive on mobile, so use baked glows or additive sprites).
- MSAA off in 2D (`rendering/anti_aliasing/quality/msaa_2d = 0`); use art authored with soft edges. FXAA off.
- `rendering/textures/canvas_textures/default_texture_filter`: linear with mipmaps for downscaled art; nearest only for pixel elements (none expected).
- `rendering/driver/threads/thread_model`: multi-threaded rendering where stable; test on target devices. # VERIFY-4.7
- VRAM compression: enable import of **ASTC** (and ETC2 as the Android baseline) in `rendering/textures/vram_compression/import_etc2_astc = true`. Use ASTC 6x6 or 8x8 for large illustrations, ETC2 fallback for older Android, and lossless/uncompressed only for tiny UI and gradients that band. # VERIFY-4.7: exact settings names and ASTC availability on iOS exports.
- 2D batching is automatic; avoid anything that breaks batches: mixed materials, per-item `CanvasItemMaterial` variations, `clip_children`, `CanvasGroup`, and `SubViewport` overuse.
- Physics: no `RigidBody2D` simulation for gameplay; the sim is separate. Set `physics/common/physics_ticks_per_second` to a low value if physics is only used for UI/particles, or disable 2D physics server activity entirely. # VERIFY-4.7
- Disable unused modules in a custom export template build only if size matters. Custom templates are a later optimization and a "large change", so it requires asking.
- V-sync on; `application/run/max_fps = 60` (or 0 with vsync) and a 30 fps option in Settings for battery. Low-power mode (iOS) is queried and halves the particle budget. # VERIFY-4.7

### 11.3 Atlas strategy

Atlases are per scene-group, sized to fit in one draw call per layer:

- `atlas_ui` (all UI chrome, icons): 2048x2048.
- `atlas_creatures_t1..tN`: creatures grouped by tier/zone so only the active groups are resident. Each creature has body layer sprites plus **scar and mutation overlay** layers; overlays are separate atlas regions composited at runtime (scars accumulate visibly without baking new textures).
- `atlas_arena_<arena_id>`: arena background layers, crowd silhouettes, FX.
- Atlas builds are done offline by `tools/build_atlases.*` (any tool is fine; output is checked in or generated in CI) and referenced through the manifest (`"atlas": "creatures_t1"`). Godot's `AtlasTexture` regions are the runtime form. # VERIFY-4.7: whether the editor offers a built-in 2D atlas packer; otherwise use an external packer in `tools/`.
- Max atlas size 2048 (safe on all mid-range GPUs; 4096 only on devices known to handle it). Padding 2 px with edge bleed to avoid mip seams.

### 11.4 Draw-call control

- Layer budget for the arena: background (1-2), ground/dust (1), creatures (2-6 incl. overlays), FX (pooled, shared atlas, additive group: 2), crowd (1-3, see below), UI (5-15). Target about 40-80 in practice.
- **Crowd** (faceless silhouettes): do not instantiate hundreds of nodes. Use a few pre-rendered tiers with parallax-free sway, or a single `MultiMeshInstance2D` (one draw call) with per-instance transform/color data and a shader-driven sway. Reaction to the verdict is a shader parameter (thumbs gesture as animated UV region), not per-node logic. Reduce-motion removes sway. # VERIFY-4.7: `MultiMeshInstance2D` per-instance custom data on the Mobile renderer.
- UI: avoid deep nesting of `Control` trees in lists; use virtualized lists. Keep `Label` count modest; text is a notable batch breaker. Use `RichTextLabel` sparingly (it is heavy to rebuild: update on change only).
- Keep the visible `CanvasItem` count in check (`visible = false` on off-screen panels, not just `modulate.a = 0`).
- Check with the Visual Profiler and `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`.

### 11.5 Shader rules

- Fragment shaders must be cheap: no loops with dynamic bounds, minimal texture reads (at most 2-3 per effect), `mediump`/`lowp` precision where possible (`precision` hints), avoid `discard` over large areas (breaks early-z on tilers), avoid screen-space reads (`hint_screen_texture`) except in one controlled post effect, because it forces a framebuffer copy that is costly on tile-based GPUs.
- Full-screen post effects: at most one (vignette/ink-wipe), at the final composite, half-resolution where possible. No blur passes.
- Shader variants compile on first use and cause hitches on device. Mitigation: a **shader warm-up** scene at boot that draws each material once offscreen; ubershader style with uniforms instead of many variants; Godot's pipeline precompilation features (ubershaders on Mobile renderer in 4.4+) should be checked. # VERIFY-4.7
- Parameters via uniforms and `instance uniform` for per-sprite variation (no new material per sprite).
- Every shader has a header comment: purpose, cost estimate, and its reduce-motion/high-contrast behavior. Flashing effects are gated by `Settings.reduce_motion` through a global uniform.
- Shader files live in `assets/shaders/`; a lint forbids `hint_screen_texture` outside an allowlist.

### 11.6 Memory

- Per-scene resource ownership: scenes load their atlases on enter and release on exit (`ResourceLoader` cache honors refs; dropping the last reference frees). The router asserts counts in debug builds.
- Audio: music streamed (Ogg Vorbis, `AudioStreamOggVorbis`), short SFX decoded in memory (WAV or low-bitrate Ogg); cap decoded audio at ~40 MB.
- Texture streaming is not automatic in Godot; budget via atlas grouping instead.
- Avoid holding `CombatLog`s beyond the playing bout.
- Watch `Performance.MEMORY_STATIC` and `RENDER_TEXTURE_MEM_USED` (debug overlay).
- Low-memory events: handle `NOTIFICATION_APPLICATION_RESUMED`/OS memory warnings (# VERIFY-4.7: whether Godot forwards the iOS memory warning, `NOTIFICATION_OS_MEMORY_WARNING`) by dropping caches (art cache, unused atlas groups).

### 11.7 Profiling procedure

Every milestone ends with this checklist, results appended to `docs/perf/M<n>.md`:

1. Build a release-like export (`--export-release` Android APK, or debug export with profiler stripped, per the checklist) and install on the reference low-mid device(s). In the Linux container only editor/desktop measurements are possible; device numbers require the user's device (record "not measured" if so, per rule 7 of `CLAUDE.md`).
2. Run the scripted perf scenario (`tools/perf_capture.md`): hub -> enclosure with 6 creatures -> bout with 4 combatants and full crowd -> verdict -> hub, repeated 5 times.
3. Capture with the in-game debug overlay (FPS, frame time, draw calls via `Performance.get_monitor`, memory, pool stats) logged to CSV every second via a `Timer`, and with the remote debugger Profiler/Visual Profiler for a sample run.
4. On Android: `adb shell dumpsys gfxinfo <pkg> framestats`, `dumpsys batterystats`, and Android Studio/Perfetto traces for a 30-minute soak. On iOS (needs macOS): Instruments (Time Profiler, Allocations, Energy Log, Metal System Trace).
5. Compare against section 11.1; any breach becomes a tracked issue before the milestone closes.
6. Thermal: run 30 minutes; frame-time p95 in the last 5 minutes must not exceed the first 5 by more than 10%.

A `PerfOverlay` (debug builds only, toggled by a 3-finger tap) reads `Performance.get_monitor()` on a 1 s `Timer`, never per frame.

---

## 12. Testing

### 12.1 Test approach: options and recommendation

| | In-house tiny runner | GUT | gdUnit4 |
|---|---|---|---|
| Dependency | None (about 150 lines in `tools/`) | Addon (third-party, MIT) | Addon (third-party, MIT) |
| Godot 4.7 support | Ours to keep working | Depends on maintainers' release timing | Depends on maintainers' release timing |
| Features | Assertions, discovery, JUnit XML output, filtering | Mature: doubles/stubs/spies, parameterized tests, orphan detection | Rich: scene runner, mocks, fuzzers, parameterized, good CI reports |
| Headless CI | Trivial (own entry script) | Supported via CLI | Supported via CLI |
| Learning/maintenance | We maintain; no surprise breakage | Update churn per Godot version | Update churn per Godot version |
| Fits "core is pure RefCounted" | Yes: need little more than asserts | Overkill for pure functions; useful for node tests | Same |
| UI/scene tests | We would need to write a small harness | Good | Good (scene runner is a strength) |

**Recommendation: start with an in-house tiny headless runner (`tools/run_tests.gd`, matching the command in `CLAUDE.md` section 8), because our architecture makes the bulk of tests pure `RefCounted` logic where assertions plus discovery are all we need, it adds no dependency, and it cannot break when a new Godot version lands. Re-evaluate adopting gdUnit4 only if we start needing heavy scene-runner or mocking facilities in presentation tests.**

**DECISION NEEDED (user approval):** adopting GUT or gdUnit4 adds an addon dependency, which `CLAUDE.md` rule 9 forbids without asking. The in-house runner requires no approval; it is the default unless the user says otherwise.

Runner design:

```gdscript
# tools/run_tests.gd
extends SceneTree

const TEST_DIRS: PackedStringArray = ["res://tests/unit", "res://tests/integration"]

func _initialize() -> void:
	var failures: int = 0
	var total: int = 0
	for dir_path: String in TEST_DIRS:
		for path: String in _find_tests(dir_path):
			var script: GDScript = load(path) as GDScript
			var t: TestCase = script.new() as TestCase
			for m: Dictionary in script.get_script_method_list():
				var name: String = m["name"]
				if not name.begins_with("test_"):
					continue
				total += 1
				t.before_each()
				t.call(name)
				if not t.failures.is_empty():
					failures += 1
					for msg: String in t.failures:
						printerr("FAIL %s::%s: %s" % [path, name, msg])
					t.failures.clear()
				t.after_each()
	print("tests: %d run, %d failed" % [total, failures])
	quit(1 if failures > 0 else 0)
```

```gdscript
# tools/test_case.gd
class_name TestCase
extends RefCounted

var failures: PackedStringArray = []

func before_each() -> void: pass
func after_each() -> void: pass
func assert_true(cond: bool, msg: String = "") -> void:
	if not cond: failures.append("assert_true failed. " + msg)
func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("expected %s got %s. %s" % [expected, actual, msg])
func assert_near(a: float, b: float, eps: float = 0.0001) -> void: ...
```

# VERIFY-4.7: running a script via `-s` that `extends SceneTree` with `_initialize()` and calling `quit(code)`; `get_script_method_list()` availability on a `GDScript` instance; autoloads are not available under `-s` unless the script is run as the main loop, so tests of `core/` must not need them (consistent with the layering).

Test layers:
- **Unit** (`tests/unit/`): one file per `core/` class: `test_creature_aging.gd`, `test_scar_stacking`, `test_migrations`, `test_rng_streams`, `test_damage_calc`, `test_content_validator`. Pure, fast, thousands per second.
- **Integration** (`tests/integration/`): simulate a week, a full bout from a golden replay, save/load round trip, migration fixtures, content validation of the whole `data/` tree, EventBus catalogue match.
- **Property-style** tests with seeded loops (1000 random bouts: no negative HP, always terminates, determinism).
- **Scene smoke tests** (`tests/integration/test_scene_smoke.gd`): instantiate each scene headless, add to a `SceneTree`, run one frame, assert no errors printed and no node leaks. Only possible in the engine runner, so these run with the project loaded: `godot --headless --path marrow-pit -s tools/run_tests.gd -- --with-scenes`.

A milestone is not done with failing tests (`CLAUDE.md`).

### 12.2 Static checks

- Typing warnings as errors (project settings in `CLAUDE.md` section 2). Headless `--check-only` per script: `godot --headless --path marrow-pit --check-only -s <script>` catches parse errors. # VERIFY-4.7: `--check-only` flag and `--script` combination.
- `tools/lint_rng.gd` (no global RNG in `core/`), `tools/lint_layers.gd` (no `Node`, `autoload` names, or `get_node` in `core/`; a simple grep over `core/**/*.gd`), `tools/lint_text.gd` (no quoted player-facing literals in scenes/scripts, heuristic), `validate_content.gd`.

### 12.3 CI sketch

CI target: GitHub Actions (assumed; the repo is on GitHub). Godot is downloaded as a pinned headless Linux binary (or an `export_templates`-free editor build) and cached.

```yaml
# .github/workflows/marrow-pit-ci.yml  (sketch; not yet created, needs user OK to add CI)
name: marrow-pit
on:
  push: { paths: ["marrow-pit/**"] }
  pull_request: { paths: ["marrow-pit/**"] }
jobs:
  test:
    runs-on: ubuntu-latest
    env:
      GODOT_VERSION: "4.7-stable"     # pin; VERIFY the real release tag and URL
    steps:
      - uses: actions/checkout@v4
      - name: Cache Godot
        uses: actions/cache@v4
        with: { path: ~/godot, key: "godot-${{ env.GODOT_VERSION }}" }
      - name: Install Godot
        run: |
          mkdir -p ~/godot && cd ~/godot
          # download Godot_v${GODOT_VERSION}_linux.x86_64.zip from the official releases, verify checksum
          # unzip, chmod +x, ln -s to /usr/local/bin/godot
      - name: Import project (build .godot cache)
        run: godot --headless --path marrow-pit --import
      - name: Validate content
        run: godot --headless --path marrow-pit -s tools/validate_content.gd
      - name: Lint
        run: godot --headless --path marrow-pit -s tools/lint_all.gd
      - name: Unit + integration tests
        run: godot --headless --path marrow-pit -s tools/run_tests.gd
      - name: Upload test report
        if: always()
        uses: actions/upload-artifact@v4
        with: { name: test-report, path: marrow-pit/build/test_report.xml }
  export-check:           # optional, later: verifies export presets are valid, builds Android debug APK
    needs: test
    runs-on: ubuntu-latest
    steps: [ "... install export templates, Android SDK, run --export-debug ..." ]
```

Notes: first run needs `--import` so `.godot/` exists (class_name registry, imports); without it, `class_name` lookups fail headless. # VERIFY-4.7: whether `--import` plus `--quit` is the right incantation, and a global-class-cache rebuild flag. Adding CI workflows is a repository change; ask before adding it. Headless runs use the dummy renderer/audio drivers, so rendering, shaders, and perf cannot be tested in CI. Those remain manual device checks (section 11.7). A weekly scheduled job can run `tools/sim_balance.gd` and publish win-rate tables.

---

## 13. Build and export

### 13.1 Common

- Export presets live in `export_presets.cfg` (committed, but with **no** secrets: keystore paths and passwords are injected from environment variables or kept in the editor-local `export_credentials.cfg`, which is gitignored). # VERIFY-4.7: where credentials are stored in 4.x.
- Versioning: `application/config/version` in `project.godot`, mapped to Android `version/code` (monotonic int) and `version/name`, iOS `short_version`/`version`. A script in `tools/` derives them from a single source (`config/version`) before export.
- Same engine version in editor, export templates, and CI (4.7-stable).
- Release flags: strip debug overlay, enable crash-safe logging, disable the dev console.

### 13.2 Android

- Requirements: Android SDK (command-line tools, platform, build-tools), JDK 17, export templates, and for Gradle builds the Android build template. Set paths in Editor Settings (Export, Android). # VERIFY-4.7: required JDK and SDK API levels for 4.7.
- Formats: **AAB** for Play Store, APK for sideload tests. Architectures: arm64-v8a (required), armeabi-v7a only if the audience needs it (it increases size; Play requires 64-bit).
- `Use Gradle Build` enabled, target SDK per Play's current requirement, minimum SDK per Godot's floor. Permissions: none beyond defaults (no network, storage, or vibrate unless needed; `VIBRATE` is required for haptics).
- Signing: release keystore generated once with `keytool`, stored outside the repo and backed up (losing it can end updates, unless Play App Signing is used, which is recommended: upload key + Google-held app signing key). Debug keystore for dev builds.
- Screen/safe-area: `display/window/handheld/orientation` set per orientation decision; immersive mode on; edge-to-edge display handling is version-dependent. # VERIFY-4.7
- Back button: `application/config/quit_on_go_back = false` so `SceneRouter` handles it.
- Compression: ASTC/ETC2 import enabled; Play Asset Delivery splits are future work.
- Commands: `godot --headless --path marrow-pit --export-release "Android" build/marrow_pit.aab`.

### 13.3 iOS

- Requires **macOS with Xcode**. Godot exports an Xcode project; Xcode builds, signs, and uploads. Needs an Apple Developer Program membership, an App ID, provisioning profiles, and certificates (development and distribution). Team ID goes in the export preset.
- Export: `godot --headless --path marrow-pit --export-release "iOS" build/ios/marrow_pit.ipa` (writes an Xcode project/archive; # VERIFY-4.7 exact output and flags). Then Xcode -> Archive -> TestFlight.
- Required in preset: bundle identifier, version/build numbers, minimum iOS version, launch screen/storyboard assets, app icons set, privacy usage descriptions (none if no permissions), App Tracking not used. Metal only (the Mobile renderer uses Vulkan on Android and Metal via MoltenVK or native on iOS in 4.x). # VERIFY-4.7: iOS Mobile renderer backend and any known limitations.
- Safe area: notch and home indicator; `DisplayServer.get_display_safe_area()` covers them.
- Orientation, status bar hidden, high-refresh-rate (ProMotion) opt-in plist key if we choose 120 Hz (not planned; 60 is the target).

### 13.4 What cannot be done in the Linux container

- **No iOS build, signing, or run.** Needs macOS and Xcode (CLAUDE.md section 9). Nothing in the iOS export path can be verified here.
- **No device testing at all**: no Android emulator with GPU in this container; no real-world performance, thermal, battery, touch feel, or safe-area verification. Desktop/headless results are not device results and must be reported as such.
- **Android builds** are possible only if the SDK, JDK, and export templates can be installed (network permitting); not assumed. Signing keys must be provided by the user and must never be committed or pasted into chat.
- **Rendering tests**: headless uses a dummy renderer; screenshots, shader correctness, and draw-call counts cannot be collected headless. A Godot binary was not present in the Phase 0 container, so nothing in this document has been run.
- **Store submission**, TestFlight, Play Console, store listing, and age rating are manual user tasks.
- **Crash symbolication** and real crash reporting require platform tooling (and a dependency if a crash reporter is added; ask first).

Where a step cannot run, the milestone report says so plainly.

---

## 14. Error handling and logging

### 14.1 Logger

A small static `Log` class in `core/services/log.gd` (no `Node`, usable from `core/` and tests). It does not depend on autoloads; the output sink is injected.

```gdscript
class_name Log
extends RefCounted

enum Level { DEBUG, INFO, WARN, ERROR, FATAL }

static var min_level: Level = Level.DEBUG if OS.is_debug_build() else Level.INFO
static var sink: Callable = Callable()         # optional: autoload installs a file/ring sink
static var _ring: Array[String] = []           # last 200 lines, attached to bug reports

static func debug(domain: String, msg: String) -> void: _emit(Level.DEBUG, domain, msg)
static func info(domain: String, msg: String) -> void: _emit(Level.INFO, domain, msg)
static func warn(domain: String, msg: String) -> void: _emit(Level.WARN, domain, msg)
static func error(domain: String, msg: String) -> void: _emit(Level.ERROR, domain, msg)
static func fatal(domain: String, msg: String) -> void: _emit(Level.FATAL, domain, msg)

static func _emit(level: Level, domain: String, msg: String) -> void: ...
```

Domains: `content`, `save`, `sim`, `rng`, `ui`, `audio`, `net` (reserved), `perf`. Format: `[t+12.345][WARN][save] message key=value`. `push_error`/`push_warning` are used for ERROR/WARN so they appear in the editor Debugger; `print` for the rest. Files: `user://logs/marrow_pit.log` with rotation (3 files x 512 KB), also readable from the in-game "Report a problem" screen. # VERIFY-4.7: Godot's own file logging (`debug/file_logging/enable_file_logging`) can cover engine errors; ours covers game-level events.

No `print()` calls left in committed code except in `tools/`; a lint enforces it.

### 14.2 Policy

- **Programmer errors** (broken invariants, wrong types, null where never null): `assert()` in debug, plus `Log.error` and a safe fallback in release. These are bugs, not conditions to recover from silently.
- **Recoverable runtime conditions** (missing optional asset, a save slot unreadable, a content record failing validation): return an `Error`/result object, log WARN or ERROR, degrade gracefully (fallback art id, skip record, offer recovery UI). Never swallow: every failure path logs once with enough context (ids, file, error code).
- **Fatal** (no content loaded, core autoload missing): show a minimal error screen (no dependence on content or theme), with a "copy log" action, and stop. Better than a hung black screen.
- **Result types over exceptions**: GDScript has no exceptions. Functions that can fail return a `Result` (`ok: bool`, `error_code: StringName`, `message: String`, `value: Variant`) or an `Error` enum plus out-param objects. Typed `Result` subclasses where the value type matters.
- `push_error` in `core/` is allowed (it is an engine call, not a Node dependency) but tests treat any `push_error` during a test as a failure by routing through `Log.sink`. # VERIFY-4.7: whether engine `push_error` can be intercepted; if not, `core/` uses `Log.error` exclusively.
- Errors cross layers by `EventBus.error_reported(domain, message, fatal)`, which `SceneRouter` turns into a toast (non-fatal) or the fatal screen. Strings shown to players are keys; technical detail goes to the log only.

### 14.3 Diagnostics

- Debug menu (debug builds only): add bones/coin, advance week, set seed, export replay, force breach, unlock all, toggle perf overlay, dump `GameState` JSON. It lives under `scenes/ui/debug/`, loads only if `OS.is_debug_build()`, and is excluded from release exports via export filter (`scripts/debug/*`). # VERIFY-4.7: feature tag `debug` / `OS.has_feature("debug")`.
- Crash reporting: none by default. A third-party crash service is a dependency and a privacy decision; ask first. The log ring buffer and "copy diagnostics" button are the baseline.
- Privacy: no analytics or network calls in v1. Logs never include personal data.

---

## 15. Folder layout

This matches `CLAUDE.md` section 5 exactly; the second level elaborates files introduced in this document.

```
marrow-pit/
  CLAUDE.md  project.godot  export_presets.cfg (later)
  autoload/        singletons (state, save, audio, events, settings, content)
    event_bus.gd  settings.gd  content_db.gd  rng_service.gd
    game_state.gd  save_service.gd  audio_bus.gd  scene_router.gd
  core/models/     plain data classes (Resource/RefCounted): CreatureData, etc.
    creature_data.gd  mutation_def.gd  mutation_instance.gd  scar.gd  bond.gd
    grudge.gd  memory_entry.gd  enclosure.gd  habitat_def.gd  inventory.gd
    debt_ledger.gd  crowd_favor.gd  patron_state.gd  patron_def.gd  campaign_state.gd
  core/systems/    rules: enclosure, capture, combat, verdict, economy, campaign
    enclosure/  capture/  combat/  verdict/  economy/  campaign/
  core/services/   rng, save codec, migrations, localization helpers
    rng_stream.gd  pcg32.gd  seed_mix.gd  save_codec.gd  migrations.gd
    save_backend.gd  content_view.gd  content_validator.gd  asset_manifest.gd
    l10n.gd  log.gd  result.gd
  data/            creatures, mutations, habitats, items, crowd, events, campaign, localization, schemas
    asset_manifest.json  id_aliases.json  screens.json  balance.json
  scenes/          .tscn by feature (boot, hub, enclosure, expedition, arena, verdict, ui)
  scripts/         scene scripts by feature (thin)
  assets/          art, audio, fonts, shaders, themes (placeholder/ subfolders until real assets land)
  tests/           unit/ and integration/ (headless)
    unit/  integration/  fixtures/ (saves/, replays/)
  tools/           validators, content linters, test runner, perf capture
    run_tests.gd  test_case.gd  validate_content.gd  lint_*.gd  sim_balance.gd
    build_atlases.*  report_assets.gd  perf_capture.md
  docs/            GDD, ARCHITECTURE, ROADMAP, DECISIONS, OPEN_QUESTIONS, ASSETS
```

Items not in `CLAUDE.md` section 5 (`data/asset_manifest.json`, `docs/perf/`, `tests/fixtures/`, `.github/workflows/`) are additions inside existing top-level folders, except the CI workflow, which sits outside `marrow-pit/` and needs the user's go-ahead. The `addons/` folder exists in the scaffold and stays empty unless a dependency is approved.

---

## Appendix: open decisions and verification list

**DECISION NEEDED (user):**
1. Test framework: in-house runner (default) vs GUT vs gdUnit4 (section 12.1).
2. Orientation: portrait only vs portrait with landscape arena (section 9.4).
3. Content authoring: JSON-first with runtime `Resource` build (default) vs `.tres`-first (section 4.1).
4. Adding CI workflow files in the repo root `.github/` (section 12.3).
5. Any crash reporter, cloud-save plugin, or custom export templates (each is a dependency or large change).

**Internal decisions to log in `DECISIONS.md` once verified:** own PCG32 instead of `RandomNumberGenerator` (6.2); JSON saves with string-encoded 64-bit ints (5.1); runtime state as `RefCounted` with dict codec (3).

**First verification pass in M1 (all `# VERIFY-4.7` items):** `FileAccess.flush` vs fsync; mobile lifecycle notifications; `get_display_safe_area` semantics; `Input.vibrate_handheld` signature; `JSON.stringify` argument order; `RandomNumberGenerator` stability; stretch settings names; ASTC/ETC2 settings names; `--import` and `--check-only` headless flags; `-s` SceneTree test runner behavior; `ResourceLoader` threaded API; typed-array signal parameters; AccessKit/accessibility support level; shader precompile behavior on Mobile renderer; `MultiMeshInstance2D` custom data.
