# Godot 4.7 research notes (as of 2026-12-11)

Method: WebSearch and WebFetch only. Nothing was downloaded or installed.
UPDATE 2026-12-11 (second pass): docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.7.html now fetched fine; first pass was rate limited (HTTP 429). Class-reference pages on docs.godotengine.org still returned 429, so class facts were read from raw files on github.com/godotengine/godot-docs and godot `master` (master = in-development 4.8+, not a 4.7 tag; treat as strong but not 4.7-exact evidence). Items still marked UNVERIFIED remain unconfirmed. Mark unconfirmed uses `# VERIFY-4.7`.

## (a) Release status
- 4.7 is released as stable. 4.7-stable on 18 Jun 2026; 4.7.1-stable 14 Jul 2026; 4.7.2-stable 18 Aug 2026. Source: https://godotengine.org/download/archive/ (archive page text), https://godotengine.org/releases/4.7/, https://phoronix.com/news/godot-4.7-released
- VERIFIED: 4.8-stable exists, dated 10 Dec 2026 (https://godotengine.org/download/archive/4.8-stable/ page exists; archive page also listed 4.8-rc3 on 8 Dec). Only godotengine.org sources; no independent news source checked. gdUnit4 README already lists a `v4.8.dev7` target. Recommendation: pin to 4.7.2 (latest 4.7.x on the archive list; a later 4.7.x may exist, UNVERIFIED) and decide deliberately about 4.8. CLAUDE.md says 4.7.
- 4.7.1 notes: "no known incompatibilities with the previous 4.7 release" (https://godotengine.org/article/maintenance-release-godot-4-7-1/, via search summary).
- `config/features`: PARTLY VERIFIED. Editor source (`project_dialog.cpp`, https://raw.githubusercontent.com/godotengine/godot/master/editor/project_manager/project_dialog.cpp) builds it from `ProjectSettings::get_required_features()` plus one renderer name ("Forward Plus", "Mobile" or "GL Compatibility"), then `sort()`s and stores it in `application/config/features`. The exact version element (believed `"4.7"`) is not shown in that file: UNVERIFIED. Expect `PackedStringArray("4.7", "Mobile")`; confirm in a real 4.7 editor.

## (b) Changes relevant to a 2D portrait mobile game
Verified from https://godotengine.org/releases/4.7/ (fetch summary; the page does not mention items marked "not covered"):
- Migration guide 4.6 to 4.7 (https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.7.html), VERIFIED: GDScript: setting one element of a packed array no longer calls the whole-property setter; overrides of typed-return methods inherit the return type and need an explicit `return` (e.g. `return null`). Input: mouse/keyboard device IDs are now `InputEvent.DEVICE_ID_MOUSE`/`DEVICE_ID_KEYBOARD` instead of 0. New projects default `display/window/stretch/mode`=`canvas_items` and `aspect`=`expand` (existing projects unchanged). Mobile/Forward+ `LinearToSRGB` no longer clamps; CanvasItem lines lose the antialiasing feather (thinner). `AudioStreamPlayer.area_mask` defaults to 0. No FileAccess or Input.vibrate_handheld changes listed.
- Renderer: Vulkan Mobile gets subsampled images for foveated rendering (XR-oriented); per-render-pass environment uniform buffer. No 2D batching changes mentioned. 2D batching specifics since 4.3: UNVERIFIED.
- Android: GABE (Godot Android Build Environment) stable, with Gradle export support; splash screen editable in export options without a Gradle build; Perfetto default tracing on Android. Target API level and current Google Play requirement: UNVERIFIED (check the Android export docs page and Play Console policy).
- iOS: HDR output; controller support via SDL3. Apple signing requirements: UNVERIFIED (macOS plus Xcode needed; see docs "Exporting for iOS").
- Accessibility: screen reader support builds on 4.5; 4.7 adds landmark navigation. The release page does not name AccessKit; AccessKit as the backend is UNVERIFIED here. Game-side (non-editor) coverage for custom controls: UNVERIFIED.
- Input/UI: built-in `VirtualJoystick` node (Fixed/Dynamic/Following); `Tween.tween_await()`; `GradientTexture2D` `FILL_CONIC`; `CollisionShape2D.one_way_collision_direction`; `TextureRect` AtlasTexture tiling; `DrawableTexture2D`. No 2D lighting changes listed. Ink-and-ash look via CanvasItem shaders, `CanvasModulate`, `PointLight2D`/`LightOccluder2D` remains the baseline approach (long-standing 4.x features; nothing 4.7-specific verified).
- GDScript: can implement/override Java interfaces on Android. Not covered by the release page: UID files, translations, abstract classes, testing/CLI.

Verified in second pass (sources are godot-docs/godot `master`, see header note):
- GDScript warning settings live in ProjectSettings section `debug/gdscript/warnings/*` (all int). Listed in https://raw.githubusercontent.com/godotengine/godot-docs/master/classes/class_projectsettings.rst: `untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_cast`, `unsafe_call_argument`, `inferred_declaration` (default 0 each). In project.godot these are written under `[debug]` as `gdscript/warnings/untyped_declaration=2` (section = first path segment; format inferred from ProjectSettings convention, not read from a sample file).
- Warning codes from https://raw.githubusercontent.com/godotengine/godot/master/modules/gdscript/gdscript_warning.h: UNTYPED_DECLARATION (default IGNORE), INFERRED_DECLARATION (IGNORE), UNSAFE_PROPERTY_ACCESS/UNSAFE_METHOD_ACCESS/UNSAFE_CAST/UNSAFE_CALL_ARGUMENT (IGNORE), UNSAFE_VOID_RETURN (WARN), INFERENCE_ON_VARIANT (ERROR by default; so its setting key is `debug/gdscript/warnings/inference_on_variant`, key derived by the lowercase-code pattern). Levels are IGNORE, WARN, ERROR in that enum order, so ints 0/1/2 (order inferred from default 0 = ignore and the enum; not quoted from docs). NOTE: CLAUDE.md mentions "inferred-declaration" as Error: that bans `:=` entirely (INFERRED_DECLARATION), which is stricter than INFERENCE_ON_VARIANT. Decide deliberately.
- `debug/gdscript/warnings/exclude_addons` does NOT exist in source. Replacement: `debug/gdscript/warnings/directory_rules` (Dictionary, default excludes `res://addons`) plus `debug/gdscript/warnings/enable` (https://raw.githubusercontent.com/godotengine/godot/master/modules/gdscript/gdscript.cpp). The earlier believed key was wrong.
- Typed Dictionary `Dictionary[KeyType, ValueType]` exists; `@abstract` available "since Godot 4.5" (https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/scripting/gdscript/gdscript_basics.rst). The "introduced in 4.4" date for typed Dictionary is UNVERIFIED.
- `.uid` files: official guidance is to commit them, do not gitignore `*.uid`; ignore only `.godot/` (https://godotengine.org/article/uid-changes-coming-to-godot-4-4/ and https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html, via search summary, pages not read in full).
- FileAccess (https://raw.githubusercontent.com/godotengine/godot-docs/master/classes/class_fileaccess.rst): `flush()` "writes the file's buffer to disk"; no fsync or OS-level sync is documented, so fsync is NOT reachable from GDScript (the CLAUDE.md "temp, fsync, rename" wording cannot be literally met; best effort is `flush()` then close then `DirAccess.rename`). All `store_*` return `bool`; failure leaves file position indeterminate. `FileAccess.open` returns null on failure, with static `get_open_error()`. `create_temp()` exists. No atomic-write helper documented. Whether DirAccess.rename overwrites an existing target on all platforms: UNVERIFIED.
- `DisplayServer.get_display_safe_area(screen: int = -1) const -> Rect2i` (class_displayserver.rst, signature verified; description text not read, so units/platform caveats UNVERIFIED; presumably pixels).
- `Input.vibrate_handheld(duration_ms: int = 500, amplitude: float = -1.0)` (class_input.rst, verified; platform semantics text not read).
- `Node.NOTIFICATION_APPLICATION_PAUSED` = 2015 (also RESUMED 2014, FOCUS_IN 2016, FOCUS_OUT 2017) defined in scene/main/node.h (https://raw.githubusercontent.com/godotengine/godot/master/scene/main/node.h). Which platforms emit it: UNVERIFIED (mobile expected).
- CLI flags verified (https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/editor/command_line_tutorial.rst; help text in main/main.cpp): `--headless` (headless display + Dummy audio), `--path <dir>`, `-s/--script <script>` (must extend SceneTree or MainLoop), `--check-only` (use with --script), `--import` (implies --editor --quit), `--quit`, `--quit-after <int>`, `--fixed-fps <fps>`, `--export-release <preset> <path>`, `--export-debug` (implies --import). Export needs the target directory to exist and templates installed.

Still UNVERIFIED:
- Translations: CSV vs PO, `tr_n()`: unchanged guidance from training; not rechecked.
- Profiler/monitors: `Performance.get_monitor`, `Performance.add_custom_monitor` unchecked.
- 2D batching changes since 4.3; Android target API / Play requirement; iOS signing; AccessKit backend.

## (c) APIs an AI trained on older docs might get wrong
The 4.7 migration guide is now read (see (b)); the 4.3 to 4.6 guides were not. Table:

| Area | Older assumption | Possible current reality | Status |
|---|---|---|---|
| Dictionary typing | untyped only | typed `Dictionary[K, V]` | verified exists; version UNVERIFIED |
| `.uid` sidecar files | none | commit them | verified (4.4 article) |
| `FileAccess.store_*` | returns void | returns bool | verified bool (version introduced UNVERIFIED) |
| Abstract classes | none | `@abstract` | verified since 4.5 |
| Screen reader | none | built into engine since 4.5 | partially verified (releases/4.7) |
| Tween waiting | `await tween.finished` | `Tween.tween_await()` for signals (new) | verified new in 4.7 |
| Virtual joystick | custom scripts | `VirtualJoystick` node | verified new in 4.7 |
| Android export | manual gradle | GABE, Gradle export | verified (releases/4.7) |
| Controller backend | older | SDL3 | verified (releases/4.7) |

## (d) Test frameworks
- GUT: versions are strictly tied to Godot versions. `godot_4_7` branch exists, GUT v9.7.x (README lists v9.7.1; docs site titled "Gut 9.7.0 (Godot 4.7)"). main branch still the 4.6 line. Sources: https://gut.readthedocs.io/en/v9.7.0/, https://raw.githubusercontent.com/bitwes/Gut/main/README.md, https://github.com/bitwes/Gut/tree/godot_4_7. Release date/notes not confirmed.
- gdUnit4: VERIFIED claims 4.7 support: README compatibility table lists v6.2.x for Godot 4.7 and 4.7.1, and master (v7.0.0) for 4.7, 4.7.1 and 4.8.dev7 (https://raw.githubusercontent.com/MikeSchulze/gdUnit4/master/README.md). 4.7.2 and 4.8 stable not listed. Latest published release number not confirmed. Repo: https://github.com/MikeSchulze/gdUnit4.
- Per CLAUDE.md rule 9, adding either is a dependency and needs user approval. A zero-dependency alternative is the planned `tools/run_tests.gd` runner.

## (e) Headless Godot 4.7 on Linux (not executed)
- Download URL pattern (from https://godotengine.org/download/archive/4.7.2-stable/): `https://downloads.godotengine.org/?version=4.7.2&flavor=stable&slug=linux.x86_64.zip&platform=linux.64` (editor; .NET variant `mono_linux_x86_64.zip`). Godot has no separate headless binary; run the editor binary with `--headless`. `--headless` on the editor binary is VERIFIED by the command line docs (see (b)): there is no separate headless binary.
- VERIFIED: release https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable exists (released 18 Aug). Assets include `SHA512-SUMS.txt` (33 lines) at https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/SHA512-SUMS.txt. Asset URL: `https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip`.
- SHA512 for `Godot_v4.7.2-stable_linux.x86_64.zip` (read from that file, fetched via WebFetch, not independently confirmed):
  `9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65`
  `Godot_v4.7.2-stable_export_templates.tpz`: `ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079`. Check with `sha512sum -c --ignore-missing SHA512-SUMS.txt`. Sandbox proxy reachability of the download itself: untested.
- Export templates are a separate asset (`Godot_v4.7.2-stable_export_templates.tpz`, VERIFIED listed in SHA512-SUMS); CLI docs confirm templates must be installed for export.

## Sources
https://godotengine.org/download/archive/ , https://godotengine.org/download/archive/4.7.2-stable/ , https://godotengine.org/releases/4.7/ , https://phoronix.com/news/godot-4.7-released , https://godotengine.org/article/maintenance-release-godot-4-7-1/ , https://gut.readthedocs.io/en/v9.7.0/ , https://github.com/bitwes/Gut , https://mikeschulze.github.io/gdUnit4/latest
