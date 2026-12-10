# Crash audit: "the phone crashes immediately" (10 Dec)

Auditor: crash-auditor agent. Nothing here has run on a phone: there is no device, emulator or KVM. All evidence comes from static inspection of the committed APK, the project and the boot code, plus runs on Linux (llvmpipe software GL). The work was interrupted by the account's usage limit (06:20 to 08:50 UTC), so the web search for Godot 4.7 Android issues did not finish. The one search that did return found no confirmed 4.5/4.6/4.7 launch-crash issue on GitHub.

## What was checked, and what it showed

| Check | Result |
|---|---|
| APK signature (`apksigner verify`) | v2 + v3 verify, debug cert. OK |
| `zipalign -c 4` | OK |
| Native libs | arm64-v8a only: libgodot_android.so 76 MB, libc++_shared 1.3 MB. Every ELF LOAD segment is aligned 0x4000 (16 KB). The libs are stored deflated, with `extractNativeLibs=true`. **16 KB page devices: ruled out.** |
| Manifest | min 24 / target 36, `glEsVersion 0x30000 required`, landscape, `isGame`, `debuggable`. Rendering meta `gl_compatibility`. Permissions: **INTERNET only** |
| Assets | 1.8 MB in total (scripts as .gdc, 8 icon .ctex files). No texture over 432 px, nothing large |
| Exported content on Linux | `godot --path <apk>/assets -- --touch` (the APK's own project.binary and .gdc files, opengl3) boots to a stable title; the run log matches a source run. **The exported script pack is not broken.** |
| Boot stalls, source, `--touch`, opengl3 (tools/boot_stalls.gd) | worst frame gap 666–733 ms at the first frame (script loading), plus 719 ms when the backdrop is built. Static memory 77–79 MB, video memory 42–45 MB. Peak RSS 428–472 MB, but that is the Linux editor binary plus llvmpipe, not a phone figure |
| Safe mode (the default) at boot | terrain uses a CPU-coloured RGB8 256x256 texture: no shader, no float texture. Atmosphere hides itself in `_init`. The Umwelt screen-shader rect was measured as **drawn in 0 frames** in safe mode (boot_stalls.gd counts it at frame_pre_draw), so its shader is never used at boot. No 3D, no particles, no music thread. Two 4 s 22 kHz audio loops (wind, water) are built in GDScript on the main thread |
| Java calls (core/exit_info.gd) | run only after a run that did not finish. Each call is bracketed by a flag file, so a call that kills the app is skipped from then on. Low risk |
| Vibration | `Touch.buzz` fires only on hits during play, never at launch. Godot's Java `vibrate()` checks the permission first (from memory of the Godot source, not re-verified) |

## Ranked hypotheses

Likelihoods are judgement, not measurement. They are rough shares of "the most likely cause" and add up to about 100%.

### H1 (~35%): the engine dies before any game code runs (GLES3 context or GPU driver on this phone)
- **Evidence:** the exported game content boots on Linux, and the safe-mode boot path is plain 2D (no custom shader, no float texture, tiny textures, about 80 MB). The game has crash-report layers (sentinel, run log, on-screen report, boot ladder), and the owner has never seen the report. That fits a crash before `main.gd._ready`, where none of those layers exist yet. It also fits an owner who did not open the app a second time. `glEsVersion required` is only a Play Store filter: a sideloaded APK installs on a GLES2-only GPU (Mali-400/450, PowerVR SGX) and dies at context creation. Godot 4.7.0 is also a new release, and a driver regression on one GPU family cannot be excluded.
- **Confirm/refute:** install the already-built `release/ASCENDANT-diag.apk`. It is a different main scene on the same engine and template. If it also closes at once, the cause is the engine or device, not the game. Also ask the owner for the phone model (it identifies the GPU).
- **Cheapest experiment:** the diag APK (already in the repo), then experiment B (renderer) and G (older Godot template) below.
- **Fix:** depends on the result: the Mobile/Vulkan renderer (which falls back to GLES3 when Vulkan is missing), or another Godot template version.

### H2 (~25%): not a native crash. A long frozen first launch that Android or the owner ends
- **Evidence:** on an x86 desktop core the boot already blocks the main thread twice for about 0.7 s: script loading, then `EcoSim.generate` + 30 steps + `PlayScene.start_from_sim` + the audio loops. A low-end ARM core runs GDScript about 3–5 times slower, so 2–4 s of black or frozen screen is plausible. A touch during a freeze over 5 s triggers the ANR "isn't responding" dialog, and a long black screen is easy to read as a crash. The boot ladder only goes lighter after a launch that did not reach "stable"; it does help on the 2nd and 3rd launch.
- **Confirm/refute:** check whether experiment C (light title) starts. The run log's `alive` heartbeat lines would show it, but the owner cannot read them.
- **Fix:** start phones at boot level 1 (no live backdrop world) and build the backdrop in slices after the title is up.

### H3 (~15%): the phone runs a 32-bit-only Android (arm64-only APK)
- **Evidence:** many budget phones (Android Go, some Samsung A0x/A1x, older MediaTek) have a 64-bit CPU but a 32-bit-only OS. The APK has `lib/arm64-v8a` only. The usual symptom is "App not installed" (INSTALL_FAILED_NO_MATCHING_ABIS), which a non-technical owner may report as "crashes".
- **Confirm:** ask the owner whether the app icon ever appeared, or try experiment D.
- **Fix:** add `armeabi-v7a` (about +27 MB compressed).

### H4 (~10%): something only the phone build does in GDScript
- **Evidence:** `OS.has_feature("mobile")`, `DisplayServer.is_touchscreen_available()`, `get_display_safe_area()` and `JavaClassWrapper` run only on Android. The `--touch` runs on Linux cover the touch layer but not those real Android values. All of them are read lazily and guarded, so no specific failure was found.
- **Confirm:** the on-screen last-run report appears on the next launch if this is the cause (the sentinel and run log are written before the title).
- **Fix:** none identified.

### H5 (~5%): manifest anomalies made by Godot's non-gradle exporter
- **Evidence:** in the exported manifest, `androidx.startup.InitializationProvider` has `authorities="com.ascendant.game.fileprovider"`, the same authority as the FileProvider. The template has `...androidx-startup`, so the exporter rewrote every provider's authority. `aapt2` also warns that `mipmap/themed_icon` points at `res/mipmap-anydpi-v26/themed_icon.xml`, which the exporter removed (it put that content into `icon.xml`). Nothing references `themed_icon`. Android's component resolver only warns on a duplicate authority within one package, and this is stock Godot 4.7 behaviour that every non-gradle export shares. Low likelihood.
- **Fix:** a gradle build (experiment E) produces a correct manifest.

### H6 (~5%): the committed APK is stale
- **Evidence:** `release/ASCENDANT-debug.apk` was built at 4d64055, before 1a345fd added VIBRATE, so its manifest has INTERNET only. Vibration never happens at launch, so this cannot explain a launch crash. Rebuild before shipping any variant.

### Ruled out or very unlikely (<5% together)
16 KB pages (aligned, and the libs are extracted). The signature. Huge assets or textures. Memory at boot (about 80 MB static + 45 MB video). Custom shaders at boot in safe mode (measured as never drawn). The exit-record Java calls (flag-guarded). Music threads (off in safe mode). The full-effects risk is real but comes later, only after the player turns effects on: `terrain.gdshader` samples an RGBA32F texture, and float textures are not filterable on many ES 3.0 Mali/Adreno GPUs (the shader uses texelFetch, so it is probably fine).

## Changes made
- `tools/boot_stalls.gd` (new): boots the real main scene and prints frame gaps over 100 ms with the boot-ladder stage, memory, and whether the Umwelt shader rect is drawn in safe mode.
- `tools/peak_mem.sh` (new): peak RSS of one command's own process tree (`/usr/bin/time` is missing on this box).
- **No boot-path or project-setting change.** Every candidate fix either changes boot behaviour (H2, starting at level 1) or needs a phone result to justify it (H1, H3), so each is offered as an experiment instead.

## APK experiments (for the lead to ship side by side)
Give each variant its own package name and launcher label (for example `com.ascendant.game.b` / "ASC B Vulkan") so they install alongside each other. Ask the owner to note which ones open.

| Id | Variant | Tests | Cost |
|---|---|---|---|
| A | the existing `release/ASCENDANT-diag.apk` | H1: engine vs game | none, already built |
| B | `rendering_method.mobile="mobile"` (Vulkan, GLES3 fallback on) | H1 GL driver | one export |
| C | light title: feature tag that starts `Touch.level` at 1 (no backdrop world, no audio loops) | H2 | ~5 lines + export |
| D | `armeabi-v7a` + `arm64-v8a` | H3 | one export, +27 MB |
| E | gradle build (`use_gradle_build=true`; the SDK is at /root/Android/Sdk) | H5 | longer build |
| F | minimal: an empty scene with one Label, same template | H1 at its smallest | tiny project |
| G | the same game on an older template (4.4.1 or 4.5.1) | a 4.7 regression | download a template; the project must still open |

Suggested order to hand over: A, F, D, B, C (one message, five APKs). The first one that opens narrows the cause to a single row of the table above.
