# Godot 4.7 research notes (as of 2026-12-11)

Method: WebSearch and WebFetch only. Nothing was downloaded or installed.
IMPORTANT: docs.godotengine.org returned HTTP 429 (rate limited) for every direct fetch (command line tutorial, ProjectSettings class page, warning system page, upgrading_to_godot_4.7 migration guide, including the es mirror). So class-reference and migration-guide claims below are UNVERIFIED unless a source says otherwise. Re-check those pages before relying on them, and mark uses `# VERIFY-4.7`.

## (a) Release status
- 4.7 is released as stable. 4.7-stable on 18 Jun 2026; 4.7.1-stable 14 Jul 2026; 4.7.2-stable 18 Aug 2026. Source: https://godotengine.org/download/archive/ (archive page text), https://godotengine.org/releases/4.7/, https://phoronix.com/news/godot-4.7-released
- NEW FACT: the same archive page lists 4.8-stable dated 10 Dec 2026 (yesterday), preceded by 4.8-rc3 (8 Dec). Not cross-checked on a second source: treat as UNVERIFIED-but-listed. Recommendation: pin to 4.7.2 (latest 4.7.x on the archive list; a later 4.7.x may exist, UNVERIFIED) and decide deliberately about 4.8. CLAUDE.md says 4.7.
- 4.7.1 notes: "no known incompatibilities with the previous 4.7 release" (https://godotengine.org/article/maintenance-release-godot-4-7-1/, via search summary).
- `config/features` string: UNVERIFIED. By the long-standing pattern it is `PackedStringArray("4.7", "Mobile")` (major.minor, plus renderer name). Confirm by opening a project in a real 4.7 editor; the editor writes it. Not confirmed from docs.

## (b) Changes relevant to a 2D portrait mobile game
Verified from https://godotengine.org/releases/4.7/ (fetch summary; the page does not mention items marked "not covered"):
- Renderer: Vulkan Mobile gets subsampled images for foveated rendering (XR-oriented); per-render-pass environment uniform buffer. No 2D batching changes mentioned. 2D batching specifics since 4.3: UNVERIFIED.
- Android: GABE (Godot Android Build Environment) stable, with Gradle export support; splash screen editable in export options without a Gradle build; Perfetto default tracing on Android. Target API level and current Google Play requirement: UNVERIFIED (check the Android export docs page and Play Console policy).
- iOS: HDR output; controller support via SDL3. Apple signing requirements: UNVERIFIED (macOS plus Xcode needed; see docs "Exporting for iOS").
- Accessibility: screen reader support builds on 4.5; 4.7 adds landmark navigation. The release page does not name AccessKit; AccessKit as the backend is UNVERIFIED here. Game-side (non-editor) coverage for custom controls: UNVERIFIED.
- Input/UI: built-in `VirtualJoystick` node (Fixed/Dynamic/Following); `Tween.tween_await()`; `GradientTexture2D` `FILL_CONIC`; `CollisionShape2D.one_way_collision_direction`; `TextureRect` AtlasTexture tiling; `DrawableTexture2D`. No 2D lighting changes listed. Ink-and-ash look via CanvasItem shaders, `CanvasModulate`, `PointLight2D`/`LightOccluder2D` remains the baseline approach (long-standing 4.x features; nothing 4.7-specific verified).
- GDScript: can implement/override Java interfaces on Android. Not covered by the release page: UID files, translations, abstract classes, testing/CLI.

UNVERIFIED (docs unreachable; knowledge from training, may be stale), each needs a docs check:
- Warning settings keys (believed): `debug/gdscript/warnings/untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_call_argument`, `unsafe_cast`, `inferred_declaration`; values 0=Ignore, 1=Warn, 2=Error. Also `debug/gdscript/warnings/exclude_addons`.
- Typed Dictionary (`Dictionary[String, int]`) introduced 4.4; typed arrays since 4.0. Lambdas since 4.0. `@abstract` annotation for classes/methods arrived in 4.5 (believed).
- `.uid` files: introduced 4.4; commit them to VCS alongside scripts/shaders; do not gitignore (believed; matches Godot's own guidance).
- Atomic saves: `FileAccess.open` to temp path, `flush()`, `DirAccess.rename`; `FileAccess.store_*` return bool since 4.4 (believed). `FileAccess` has no verified fsync API; check class reference. `ResourceSaver.save` returns Error.
- Translations: CSV import or PO files, `TranslationServer`, `tr()`/`tr_n()`; PO recommended for plurals/context. Unverified for 4.7 changes.
- `DisplayServer.get_display_safe_area()` (Rect2i, pixels) exists in 4.x; confirm on 4.7. Haptics: `Input.vibrate_handheld(duration_ms, amplitude)`; amplitude param added 4.3 (believed).
- Headless/CLI (believed): `--headless`, `--path`, `-s/--script`, `--check-only`, `--import`, `--quit`, `--quit-after N`, `--fixed-fps`, `--export-release`. Profiler/monitors: editor Debugger Profiler/Monitors, `Performance.get_monitor`, `Performance.add_custom_monitor`.

## (c) APIs an AI trained on older docs might get wrong
Mostly UNVERIFIED because the migration guide (https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.7.html) and the 4.3 to 4.6 guides could not be fetched. Candidate list to verify, do not trust as-is:

| Area | Older assumption | Possible current reality | Status |
|---|---|---|---|
| Dictionary typing | untyped only | typed `Dictionary[K, V]` | UNVERIFIED (4.4) |
| `.uid` sidecar files | none | commit them | UNVERIFIED (4.4) |
| `FileAccess.store_*` | returns void | returns bool | UNVERIFIED (4.4) |
| Abstract classes | none | `@abstract` | UNVERIFIED (4.5) |
| Screen reader | none | built into engine since 4.5 | partially verified (releases/4.7) |
| Tween waiting | `await tween.finished` | `Tween.tween_await()` for signals (new) | verified new in 4.7 |
| Virtual joystick | custom scripts | `VirtualJoystick` node | verified new in 4.7 |
| Android export | manual gradle | GABE, Gradle export | verified (releases/4.7) |
| Controller backend | older | SDL3 | verified (releases/4.7) |

## (d) Test frameworks
- GUT: versions are strictly tied to Godot versions. `godot_4_7` branch exists, GUT v9.7.x (README lists v9.7.1; docs site titled "Gut 9.7.0 (Godot 4.7)"). main branch still the 4.6 line. Sources: https://gut.readthedocs.io/en/v9.7.0/, https://raw.githubusercontent.com/bitwes/Gut/main/README.md, https://github.com/bitwes/Gut/tree/godot_4_7. Release date/notes not confirmed.
- gdUnit4: no source found confirming 4.7 support. v6.0.0 requires at least Godot 4.5; v6.1.x docs exist at https://godot-gdunit-labs.github.io/gdUnit4/latest (supported Godot list not read). 4.7 compatibility UNVERIFIED. Repos: https://github.com/MikeSchulze/gdUnit4, https://mikeschulze.github.io/gdUnit4/latest.
- Per CLAUDE.md rule 9, adding either is a dependency and needs user approval. A zero-dependency alternative is the planned `tools/run_tests.gd` runner.

## (e) Headless Godot 4.7 on Linux (not executed)
- Download URL pattern (from https://godotengine.org/download/archive/4.7.2-stable/): `https://downloads.godotengine.org/?version=4.7.2&flavor=stable&slug=linux.x86_64.zip&platform=linux.64` (editor; .NET variant `mono_linux_x86_64.zip`). Godot has no separate headless binary; run the editor binary with `--headless`. The page did not state this; it is long-standing behavior, UNVERIFIED for 4.7.
- Legacy pattern, UNVERIFIED for 4.7: `https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` and `SHA512-SUMS.txt` in the same release.
- Checksum: the download page shows no checksum info. Believed: fetch `SHA512-SUMS.txt` from the godot-builds release and run `sha512sum -c --ignore-missing SHA512-SUMS.txt`. UNVERIFIED. The sandbox proxy may block downloads.downloads.godotengine.org/github; check network allowlist first.
- Export templates are separate (`Godot_v4.7.2-stable_export_templates.tpz`), needed for Android/iOS export. UNVERIFIED.

## Sources
https://godotengine.org/download/archive/ , https://godotengine.org/download/archive/4.7.2-stable/ , https://godotengine.org/releases/4.7/ , https://phoronix.com/news/godot-4.7-released , https://godotengine.org/article/maintenance-release-godot-4-7-1/ , https://gut.readthedocs.io/en/v9.7.0/ , https://github.com/bitwes/Gut , https://mikeschulze.github.io/gdUnit4/latest
